/* Immediate decoder.
   Purely combinational. Extracts the immediate of the selected format from
   insn_i and sign-extends it to 64 bits. The opcode bits are not needed. */
module imm_gen
  import rv64_pkg::*;
(
    input  logic [31:7] insn_i,
    input  imm_type_e   type_i,
    output xlen_t       imm_o
);

  always_comb begin
    case(type_i)
      IMM_I: imm_o = {{52{insn_i[31]}}, insn_i[31:20]};
      IMM_S: imm_o = {{52{insn_i[31]}}, insn_i[31:25], insn_i[11:7]};
      IMM_B: imm_o = {{51{insn_i[31]}}, insn_i[31], insn_i[7], insn_i[30:25], insn_i[11:8], 1'b0};
      IMM_U: imm_o = {{32{insn_i[31]}}, insn_i[31:12], 12'b0};
      IMM_J: imm_o = {{43{insn_i[31]}}, insn_i[31], insn_i[19:12], insn_i[20], insn_i[30:21], 1'b0};
      default: imm_o = '0;
    endcase
  end

endmodule
