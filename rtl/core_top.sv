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
  xlen_t fetch_pc;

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
    xlen_t mem_wdata;
    logic [1:0] mem_size;
  } mem_wb_t;

  mem_wb_t mem_wb;

  // Fetch
  assign imem_req_o = '{valid: 1'b1, write: 1'b0, addr: pc, default: '0};

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      if_id.valid <= '0;
      pc <= RESET_PC;
    end else begin
      if_id.valid <= imem_rsp_i.valid;
      if(imem_req_ready_i) begin
        fetch_pc <= pc;
        pc <= pc + 4;
      end
      if(imem_rsp_i.valid) begin
        if_id.insn <= fetch_pc[2] ? imem_rsp_i.rdata[63:32] : imem_rsp_i.rdata[31:0];
        if_id.pc <= fetch_pc;
      end
    end
  end


  // Decode
  decoder u_decoder (
    .insn_i(if_id.insn),
    .alu_op_o(id_ex_d.alu_op),
    .word_o(id_ex_d.word),
    .imm_type_o(imm_type),
    .we_rd_o(id_ex_d.we_rd),
    .op_a_sel_o(id_ex_d.op_a_sel),
    .op_b_sel_o(id_ex_d.op_b_sel),
    .mem_write_o(id_ex_d.mem_write)
  );

  imm_gen u_imm_gen(
    .insn_i(if_id.insn[31:7]),
    .type_i(imm_type),
    .imm_o(id_ex_d.imm)
  );

  regfile u_regfile(
    .clk_i(clk_i),
    .we_i(mem_wb.we_rd && mem_wb.valid),
    .waddr_i(mem_wb.rd),
    .wdata_i(mem_wb.result),
    .raddr1_i(if_id.insn[19:15]),
    .raddr2_i(if_id.insn[24:20]),
    .rdata1_o(id_ex_d.rs1_data),
    .rdata2_o(id_ex_d.rs2_data)
  );

  assign id_ex_d.valid = if_id.valid;
  assign id_ex_d.pc = if_id.pc;
  assign id_ex_d.insn = if_id.insn;
  assign id_ex_d.rd = if_id.insn[11:7];

  always_ff @(posedge clk_i) begin
    id_ex_q <= id_ex_d;
    if(!rst_ni) id_ex_q.valid <= '0;
  end


  // Execute
  xlen_t op_a;
  xlen_t op_b;

  alu u_alu (
      .op_i(id_ex_q.alu_op),
      .word_i(id_ex_q.word),
      .a_i(op_a),
      .b_i(op_b),
      .result_o(ex_mem_d.result)
  );

  assign ex_mem_d.valid = id_ex_q.valid;
  assign ex_mem_d.pc = id_ex_q.pc;
  assign ex_mem_d.insn = id_ex_q.insn;
  assign ex_mem_d.rd = id_ex_q.rd;
  assign ex_mem_d.we_rd = id_ex_q.we_rd;
  assign ex_mem_d.rs2_data = id_ex_q.rs2_data;
  assign ex_mem_d.mem_write = id_ex_q.mem_write;

  always_comb begin
    case(id_ex_q.op_a_sel)
      OP_A_RS1: op_a = id_ex_q.rs1_data;
      OP_A_PC: op_a = id_ex_q.pc;
      OP_A_ZERO: op_a = '0;
      default: op_a = '0;
    endcase

    op_b = (id_ex_q.op_b_sel == OP_B_RS2) ? id_ex_q.rs2_data : id_ex_q.imm;
  end

  always_ff @(posedge clk_i) begin
    ex_mem_q <= ex_mem_d;
    if(!rst_ni) ex_mem_q.valid <= '0;
  end


  // Mem
  logic [7:0] size_mask;

  assign dmem_req_o = '{
    valid: ex_mem_q.valid && ex_mem_q.mem_write,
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
    mem_wb <= '{
      valid: ex_mem_q.valid,
      pc: ex_mem_q.pc,
      insn: ex_mem_q.insn,
      result: ex_mem_q.result,
      rd: ex_mem_q.rd,
      we_rd: ex_mem_q.we_rd,
      mem_write: ex_mem_q.mem_write,
      mem_wdata: ex_mem_q.rs2_data,
      mem_size: ex_mem_q.insn[13:12]
    };
    if(!rst_ni) mem_wb.valid <= '0;
  end


  // Writeback
  assign retire_o[0]  = '{
    valid: mem_wb.valid,
    pc: mem_wb.pc,
    insn: mem_wb.insn,
    rd_we: mem_wb.we_rd,
    rd: mem_wb.rd,
    rd_wdata: mem_wb.result,
    mem_write: mem_wb.mem_write,
    mem_addr: mem_wb.result,
    mem_size: mem_wb.mem_size,
    mem_read: '0,
    mem_wdata: mem_wb.mem_wdata
  };

endmodule
