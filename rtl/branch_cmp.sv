/* Branch condition evaluator.
   Purely combinational. funct3_i is the branch funct3 field, taken_o is high
   when the condition holds for rs1_i and rs2_i. */
module branch_cmp
  import rv64_pkg::*;
(
    input  logic [2:0] funct3_i,
    input  xlen_t      rs1_i,
    input  xlen_t      rs2_i,
    output logic       taken_o
);

  localparam [2:0] BEQ = 3'b000;
  localparam [2:0] BNE = 3'b001;
  localparam [2:0] BLT = 3'b100;
  localparam [2:0] BGE = 3'b101;
  localparam [2:0] BLTU = 3'b110;
  localparam [2:0] BGEU = 3'b111;

  always_comb begin
    case (funct3_i)
      BEQ: taken_o = rs1_i == rs2_i;
      BNE: taken_o = rs1_i != rs2_i;
      BLT: taken_o = $signed(rs1_i) < $signed(rs2_i);
      BGE: taken_o = $signed(rs1_i) >= $signed(rs2_i);
      BLTU: taken_o = rs1_i < rs2_i;
      BGEU: taken_o = rs1_i >= rs2_i;
      default: taken_o = 0;
    endcase
  end

endmodule
