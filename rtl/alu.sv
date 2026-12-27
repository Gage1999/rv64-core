/* Integer ALU for the RV64I register and immediate operations.
   Purely combinational. With word_i set, the operation uses the low 32 bits of
   both operands and result_o is the 32-bit result sign-extended to 64 bits. */
module alu
  import rv64_pkg::*;
(
    input  alu_op_e op_i,
    input  logic    word_i,
    input  xlen_t   a_i,
    input  xlen_t   b_i,
    output xlen_t   result_o
);

  xlen_t res;
  logic [5:0] sh_am;

  always_comb begin

    sh_am = word_i ? {1'b0, b_i[4:0]} :  b_i[5:0];

    case (op_i)
      ALU_ADD: res = a_i + b_i;
      ALU_SUB: res = a_i - b_i;
      ALU_SLT: res = $signed(a_i) < $signed(b_i) ? 1 : '0;
      ALU_SLTU: res = a_i < b_i ? 1 : '0;
      ALU_XOR: res = a_i ^ b_i;
      ALU_SLL: res = a_i << sh_am;
      ALU_SRL: res = word_i ? {{32{1'b0}}, a_i[31:0] >> sh_am} : a_i >> sh_am;
      ALU_SRA: if(word_i) begin
        res = {{32{a_i[31]}}, ($signed(a_i[31:0]) >>> sh_am)};
      end else begin
        res = ($signed(a_i) >>> sh_am);
      end
      ALU_OR: res = a_i | b_i;
      ALU_AND: res = a_i & b_i;
      default: res = '0;
    endcase
  end

  assign result_o = word_i ? {{32{res[31]}}, res[31:0]} : res;

endmodule
