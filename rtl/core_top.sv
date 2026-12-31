/* Processor core: fetches from RESET_PC after reset and executes RV64I.
   Both memory ports use a valid/ready request and an in-order response.
   retire_o reports completed instructions in program order, lane 0 oldest. */
module core_top
  import rv64_pkg::*;
(
    input  logic                       clk_i,
    input  logic                       rst_ni,

    output mem_req_t                   imem_req_o,
    input  logic                       imem_req_ready_i,
    input  mem_rsp_t                   imem_rsp_i,

    output mem_req_t                   dmem_req_o,
    input  logic                       dmem_req_ready_i,
    input  mem_rsp_t                   dmem_rsp_i,

    output retire_t [RETIRE_WIDTH-1:0] retire_o
);

  xlen_t pc;

  logic taken;
  logic redirect;
  xlen_t alu_out;

  logic id_rdy;
  logic ex_rdy;
  logic mem_rdy;
  logic wb_rdy;

  logic ex_mem_rdy;
  logic mem_wb_rdy;

  typedef struct packed {
    logic valid;
    logic waiting;
    xlen_t pc;
    logic [31:0] insn;
  } pc_buffer_t;

  pc_buffer_t pc_buffer[4];

  typedef struct packed {
    logic valid;
    xlen_t pc;
    logic [31:0] insn;
  } if_id_t;

  if_id_t if_id;

  typedef struct packed {
    logic valid;
    xlen_t pc;
    logic [31:0] insn;
    xlen_t rs1_data;
    xlen_t rs2_data;
    xlen_t imm;
    alu_op_e alu_op;
    logic word;
    op_a_sel_e op_a_sel;
    op_b_sel_e op_b_sel;
    logic [4:0] rd;
    logic we_rd;
    logic mem_write;
    logic mem_read;
    logic branch;
    logic jmp;
    logic jmp_r;
  } id_ex_t;

  id_ex_t id_ex_d;
  id_ex_t id_ex_q;

  imm_type_e imm_type;

  typedef struct packed {
    logic valid;
    xlen_t pc;
    logic [31:0] insn;
    xlen_t result;
    logic [4:0] rd;
    logic we_rd;
    logic mem_write;
    logic mem_read;
    xlen_t rs2_data;
  } ex_mem_t;

  ex_mem_t ex_mem_d;
  ex_mem_t ex_mem_q;

  typedef struct packed {
    logic valid;
    xlen_t pc;
    logic [31:0] insn;
    xlen_t result;
    logic [4:0] rd;
    logic we_rd;
    logic mem_write;
    logic mem_read;
    xlen_t mem_wdata;
    logic [1:0] mem_size;
  } mem_wb_t;

  mem_wb_t mem_wb;

  typedef struct packed {
    xlen_t pc;
    logic valid;
  } waiting_pc_t;

  waiting_pc_t waiting_pc;

  xlen_t rs1_fwd;
  xlen_t rs2_fwd;

  // Fetch

  logic pc_buffer_full;
  logic [1:0] cur_pc_ptr;
  logic [1:0] cur_fetch_pc_ptr;
  logic [1:0] cur_dec_pc_ptr;
  logic [31:0] fetched_insn;

  logic [2:0] num_flush_imem_reqs;
  logic mem_rsp_keep;
  logic dec_take;

  xlen_t target_addr;

  assign imem_req_o = '{
    valid: !pc_buffer_full,
    write: 1'b0,
    addr: pc,
    default: '0
  };

  assign redirect = ((taken && id_ex_q.branch) || id_ex_q.jmp) && id_ex_q.valid && ex_rdy;
  assign fetched_insn = pc_buffer[cur_fetch_pc_ptr].pc[2] ? imem_rsp_i.rdata[63:32] : imem_rsp_i.rdata[31:0];
  assign pc_buffer_full = pc_buffer[0].valid && pc_buffer[1].valid && pc_buffer[2].valid && pc_buffer[3].valid;

  assign mem_rsp_keep = !redirect && imem_rsp_i.valid && num_flush_imem_reqs == 0;
  assign target_addr = id_ex_q.jmp_r ? alu_out & ~1 : alu_out;
  assign dec_take = pc_buffer[cur_dec_pc_ptr].valid && (!pc_buffer[cur_dec_pc_ptr].waiting || mem_rsp_keep) && id_rdy;

  always_ff @(posedge clk_i) begin
    if(!rst_ni) num_flush_imem_reqs <= '0;
    else if(redirect) begin
      num_flush_imem_reqs <= 3'(pc_buffer[0].waiting)
                            + 3'(pc_buffer[1].waiting)
                            + 3'(pc_buffer[2].waiting)
                            + 3'(pc_buffer[3].waiting)
                            - (imem_rsp_i.valid ? 3'b1 : '0)
                            + (imem_req_o.valid ? 3'b1 : '0);
    end
    else if(imem_rsp_i.valid && num_flush_imem_reqs != 0) num_flush_imem_reqs <= num_flush_imem_reqs - 1;
  end

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      if_id.valid <= '0;
      pc <= RESET_PC;
      waiting_pc.valid <= '0;
    end else begin
      if(redirect) begin
        if(imem_req_o.valid && !imem_req_ready_i) begin
          waiting_pc.pc <= target_addr;
          waiting_pc.valid <= 1'b1;
        end
        else pc <= target_addr;
        if_id.valid <= '0;
      end else begin
        if(imem_req_o.valid && imem_req_ready_i) begin
          if(waiting_pc.valid) begin
            pc <= waiting_pc.pc;
            waiting_pc.valid <= '0;
          end
          else pc <= pc + 4;
        end
        if(dec_take) begin
          if_id.insn <= pc_buffer[cur_dec_pc_ptr].waiting ? fetched_insn : pc_buffer[cur_dec_pc_ptr].insn;
          if_id.pc <= pc_buffer[cur_dec_pc_ptr].pc;
          if_id.valid <= 1'b1;
        end
        else if(id_rdy) if_id.valid <= '0;
      end
    end
  end

  always_ff @(posedge clk_i) begin
    if(!rst_ni || redirect) begin
      cur_pc_ptr <= '0;
      cur_fetch_pc_ptr <= '0;
      cur_dec_pc_ptr <= '0;
      pc_buffer[0].valid <= '0;
      pc_buffer[1].valid <= '0;
      pc_buffer[2].valid <= '0;
      pc_buffer[3].valid <= '0;
      pc_buffer[0].waiting <= '0;
      pc_buffer[1].waiting <= '0;
      pc_buffer[2].waiting <= '0;
      pc_buffer[3].waiting <= '0;
    end else begin
      if(imem_req_o.valid && imem_req_ready_i && waiting_pc.valid == 0) begin
        pc_buffer[cur_pc_ptr] <= '{valid: 1'b1, waiting: 1'b1, pc: pc, default: '0};
        cur_pc_ptr <= cur_pc_ptr + 1;
      end
      if(mem_rsp_keep) begin
        pc_buffer[cur_fetch_pc_ptr].waiting <= '0;
        pc_buffer[cur_fetch_pc_ptr].insn <= fetched_insn;
        cur_fetch_pc_ptr <= cur_fetch_pc_ptr + 1;
      end
      if(dec_take) begin
        pc_buffer[cur_dec_pc_ptr].valid <= '0;
        cur_dec_pc_ptr <= cur_dec_pc_ptr + 1;
      end
    end
  end


  // Decode
  xlen_t wb_data;

  decoder u_decoder (
    .insn_i(if_id.insn),
    .alu_op_o(id_ex_d.alu_op),
    .word_o(id_ex_d.word),
    .imm_type_o(imm_type),
    .we_rd_o(id_ex_d.we_rd),
    .op_a_sel_o(id_ex_d.op_a_sel),
    .op_b_sel_o(id_ex_d.op_b_sel),
    .mem_write_o(id_ex_d.mem_write),
    .mem_read_o(id_ex_d.mem_read),
    .branch_o(id_ex_d.branch),
    .jmp_o(id_ex_d.jmp),
    .jmp_r_o(id_ex_d.jmp_r)
  );

  imm_gen u_imm_gen(
    .insn_i(if_id.insn[31:7]),
    .type_i(imm_type),
    .imm_o(id_ex_d.imm)
  );

  regfile u_regfile(
    .clk_i(clk_i),
    .we_i(mem_wb.we_rd && mem_wb.valid && wb_rdy),
    .waddr_i(mem_wb.rd),
    .wdata_i(wb_data),
    .raddr1_i(if_id.insn[19:15]),
    .raddr2_i(if_id.insn[24:20]),
    .rdata1_o(id_ex_d.rs1_data),
    .rdata2_o(id_ex_d.rs2_data)
  );

  assign id_rdy = ex_rdy || !id_ex_q.valid;

  assign id_ex_d.valid = if_id.valid;
  assign id_ex_d.pc = if_id.pc;
  assign id_ex_d.insn = if_id.insn;
  assign id_ex_d.rd = if_id.insn[11:7];

  always_ff @(posedge clk_i) begin
    if(!rst_ni) id_ex_q.valid <= '0;
    else if(id_rdy) id_ex_q <= id_ex_d;
    else begin    // Held Instruction must save its forwarding operands
      id_ex_q.rs1_data <= rs1_fwd;
      id_ex_q.rs2_data <= rs2_fwd;
    end
    if(redirect) id_ex_q.valid <= '0;
  end


  // Execute
  xlen_t op_a;
  xlen_t op_b;

  logic ex_stall;
  logic mem_rs1;
  logic mem_rs2;
  logic wb_rs1;
  logic wb_rs2;

  alu u_alu (
      .op_i(id_ex_q.alu_op),
      .word_i(id_ex_q.word),
      .a_i(op_a),
      .b_i(op_b),
      .result_o(alu_out)
  );

  branch_cmp u_branch_cmp (
    .funct3_i(id_ex_q.insn[14:12]),
    .rs1_i   (rs1_fwd),
    .rs2_i   (rs2_fwd),
    .taken_o (taken)
  );

  assign mem_rs1 = ex_mem_q.valid && ex_mem_q.we_rd && ex_mem_q.rd != 0 && ex_mem_q.rd == id_ex_q.insn[19:15];
  assign mem_rs2 = ex_mem_q.valid && ex_mem_q.we_rd && ex_mem_q.rd != 0 && ex_mem_q.rd == id_ex_q.insn[24:20];
  assign wb_rs1 = mem_wb.valid && mem_wb.we_rd && mem_wb.rd != 0 && mem_wb.rd == id_ex_q.insn[19:15];
  assign wb_rs2 = mem_wb.valid && mem_wb.we_rd && mem_wb.rd != 0 && mem_wb.rd == id_ex_q.insn[24:20];

  assign ex_stall = ((wb_rs1 || wb_rs2) && !wb_rdy) || ((mem_rs1 || mem_rs2) && ex_mem_q.mem_read);
  assign ex_rdy = ex_mem_rdy && !ex_stall;

  always_comb begin
    if(mem_rs1)
      rs1_fwd = ex_mem_q.result;
    else if (wb_rs1)
      rs1_fwd = wb_data;
    else
      rs1_fwd = id_ex_q.rs1_data;

    if(mem_rs2)
      rs2_fwd = ex_mem_q.result;
    else if (wb_rs2)
      rs2_fwd = wb_data;
    else
      rs2_fwd = id_ex_q.rs2_data;
  end

  assign ex_mem_d.valid = id_ex_q.valid;
  assign ex_mem_d.pc = id_ex_q.pc;
  assign ex_mem_d.insn = id_ex_q.insn;
  assign ex_mem_d.rd = id_ex_q.rd;
  assign ex_mem_d.we_rd = id_ex_q.we_rd;
  assign ex_mem_d.rs2_data = rs2_fwd;
  assign ex_mem_d.mem_write = id_ex_q.mem_write;
  assign ex_mem_d.mem_read = id_ex_q.mem_read;
  assign ex_mem_d.result = id_ex_q.jmp ? id_ex_q.pc + 4 : alu_out;

  always_comb begin
    case(id_ex_q.op_a_sel)
      OP_A_RS1: op_a = rs1_fwd;
      OP_A_PC: op_a = id_ex_q.pc;
      OP_A_ZERO: op_a = '0;
      default: op_a = '0;
    endcase

    op_b = (id_ex_q.op_b_sel == OP_B_RS2) ? rs2_fwd : id_ex_q.imm;
  end

  always_ff @(posedge clk_i) begin
    if(!rst_ni) ex_mem_q.valid <= '0;
    else if(ex_mem_rdy) begin
      if(ex_stall) ex_mem_q.valid <= '0;
      else ex_mem_q <= ex_mem_d;
    end
  end


  // Mem
  logic [7:0] size_mask;

  assign mem_rdy = ((!ex_mem_q.mem_read && !ex_mem_q.mem_write) || (dmem_req_o.valid && dmem_req_ready_i)) && mem_wb_rdy;
  assign ex_mem_rdy = mem_rdy || !ex_mem_q.valid;

  assign dmem_req_o = '{
    valid: ex_mem_q.valid && (ex_mem_q.mem_write || ex_mem_q.mem_read) && mem_wb_rdy,
    write: ex_mem_q.mem_write,
    addr: ex_mem_q.result,
    wdata: ex_mem_q.rs2_data << {ex_mem_q.result[2:0], 3'b000},
    wstrb: size_mask << ex_mem_q.result[2:0]
  };

  always_comb begin
    case (ex_mem_q.insn[13:12])
      2'b00: size_mask = 8'h01;
      2'b01: size_mask = 8'h03;
      2'b10: size_mask = 8'h0F;
      2'b11: size_mask = 8'hFF;
      default: size_mask = '0;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if(!rst_ni) mem_wb.valid <= '0;
    else if(!mem_rdy && wb_rdy) mem_wb.valid <= '0;
    else if (mem_rdy) begin
      mem_wb <= '{
        valid: ex_mem_q.valid,
        pc: ex_mem_q.pc,
        insn: ex_mem_q.insn,
        result: ex_mem_q.result,
        rd: ex_mem_q.rd,
        we_rd: ex_mem_q.we_rd,
        mem_write: ex_mem_q.mem_write,
        mem_read: ex_mem_q.mem_read,
        mem_wdata: ex_mem_q.rs2_data,
        mem_size: ex_mem_q.insn[13:12]
      };
    end
  end


  // Writeback
  assign wb_rdy = (!mem_wb.mem_read && !mem_wb.mem_write) || dmem_rsp_i.valid;
  assign mem_wb_rdy = wb_rdy || !mem_wb.valid;

  always_comb begin
    wb_data = mem_wb.result;
    if(dmem_rsp_i.valid && mem_wb.mem_read)
      case(mem_wb.insn[14:12])
        3'b000: wb_data = xlen_t'(signed'(dmem_rsp_i.rdata[{mem_wb.result[2:0], 3'b000} +: 8]));
        3'b100: wb_data = xlen_t'(dmem_rsp_i.rdata[{mem_wb.result[2:0], 3'b000} +: 8]);
        3'b001: wb_data = xlen_t'(signed'(dmem_rsp_i.rdata[{mem_wb.result[2:1], 4'b0000} +: 16]));
        3'b101: wb_data = xlen_t'(dmem_rsp_i.rdata[{mem_wb.result[2:1], 4'b0000} +: 16]);
        3'b010: wb_data = xlen_t'(signed'(dmem_rsp_i.rdata[{mem_wb.result[2], 5'b00000} +: 32]));
        3'b110: wb_data = xlen_t'(dmem_rsp_i.rdata[{mem_wb.result[2], 5'b00000} +: 32]);
        3'b011: wb_data = dmem_rsp_i.rdata;
        default: ;
      endcase
  end

  assign retire_o[0] = '{
    valid: mem_wb.valid && wb_rdy,
    pc: mem_wb.pc,
    insn: mem_wb.insn,
    rd_we: mem_wb.we_rd,
    rd: mem_wb.rd,
    rd_wdata: wb_data,
    mem_write: mem_wb.mem_write,
    mem_addr: mem_wb.result,
    mem_size: mem_wb.mem_size,
    mem_read: mem_wb.mem_read,
    mem_wdata: mem_wb.mem_wdata
  };

endmodule
