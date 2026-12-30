/* Instruction decoder: turns a 32-bit instruction into control signals for the
   ALU, operand muxes, immediate generator and register write. Combinational. */
module decoder
  import rv64_pkg::*;
(
    input logic [31:0] insn_i,
    output alu_op_e alu_op_o,
    output logic word_o,
    output imm_type_e imm_type_o,
    output logic we_rd_o,
    output op_a_sel_e op_a_sel_o,
    output op_b_sel_e op_b_sel_o,
    output logic mem_write_o,
    output logic mem_read_o,
    output logic branch_o,
    output logic jmp_o,
    output logic jmp_r_o
);

  typedef enum logic [6:0] {
    ALU_OP = 7'b0110011,
    ALU_I_OP = 7'b0010011,
    ALU_32_OP = 7'b0111011,
    ALU_32_I_OP = 7'b0011011,
    LUI = 7'b0110111,
    AUIPC = 7'b0010111,
    LD = 7'b0000011,
    ST = 7'b0100011,
    BR = 7'b1100011,
    JAL = 7'b1101111,
    JALR = 7'b1100111
  } opcode_e;

  opcode_e opcode;
  assign opcode = opcode_e'(insn_i[6:0]);

  logic [2:0] funct_3;
  assign funct_3 = insn_i[14:12];

  logic is_reg_op;
  assign is_reg_op = opcode == ALU_OP || opcode == ALU_32_OP;

  always_comb begin
    alu_op_o = ALU_ADD;
    word_o = '0;
    imm_type_o = IMM_I;
    we_rd_o = '0;
    op_a_sel_o = OP_A_RS1;
    op_b_sel_o = OP_B_IMM;
    mem_write_o = '0;
    mem_read_o = '0;
    branch_o = '0;
    jmp_o = '0;
    jmp_r_o = '0;

    case (opcode)
      ALU_OP, ALU_32_OP, ALU_I_OP, ALU_32_I_OP: begin
        we_rd_o = 1'b1;
        word_o = (opcode == ALU_32_OP) || (opcode == ALU_32_I_OP);
        if(is_reg_op) op_b_sel_o = OP_B_RS2;

        case (funct_3)
          3'b000: begin
            if((is_reg_op) && insn_i[30]) alu_op_o = ALU_SUB;
            else alu_op_o = ALU_ADD;
          end
          3'b001: alu_op_o = ALU_SLL;
          3'b010: alu_op_o = ALU_SLT;
          3'b011: alu_op_o = ALU_SLTU;
          3'b100: alu_op_o = ALU_XOR;
          3'b101: begin
            if(insn_i[30]) alu_op_o = ALU_SRA;
            else alu_op_o = ALU_SRL;
          end
          3'b110: alu_op_o = ALU_OR;
          3'b111: alu_op_o = ALU_AND;
          default: alu_op_o = ALU_ADD;
        endcase
      end
      LUI: begin
        we_rd_o = 1'b1;
        imm_type_o = IMM_U;
        op_a_sel_o = OP_A_ZERO;
      end
      AUIPC: begin
        we_rd_o = 1'b1;
        imm_type_o = IMM_U;
        op_a_sel_o = OP_A_PC;
      end
      LD: begin
        we_rd_o = 1'b1;
        mem_read_o = 1'b1;
      end
      ST: begin
        imm_type_o = IMM_S;
        mem_write_o = 1'b1;
      end
      BR: begin
        imm_type_o = IMM_B;
        op_a_sel_o = OP_A_PC;
        branch_o = 1'b1;
      end
      JAL: begin
        we_rd_o = 1'b1;
        imm_type_o = IMM_J;
        op_a_sel_o = OP_A_PC;
        jmp_o = 1'b1;
      end
      JALR: begin
        we_rd_o = 1'b1;
        jmp_o = 1'b1;
        jmp_r_o = 1'b1;
      end
      default: ;
    endcase
  end
endmodule
