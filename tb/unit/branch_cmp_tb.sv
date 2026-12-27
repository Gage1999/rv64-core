/* Unit test for branch_cmp: every branch funct3 on equal, ordered and random operands. */
module branch_cmp_tb;
  import rv64_pkg::*;

  logic [2:0] funct3;
  xlen_t rs1, rs2;
  logic taken;
  int errors = 0;
  int checks = 0;

  branch_cmp u_dut (
      .funct3_i(funct3),
      .rs1_i   (rs1),
      .rs2_i   (rs2),
      .taken_o (taken)
  );

  localparam logic [2:0] FUNCT3 [6] = '{3'b000, 3'b001, 3'b100, 3'b101, 3'b110, 3'b111};

  function automatic logic expected();
    case (funct3)
      3'b000:  return rs1 == rs2;
      3'b001:  return rs1 != rs2;
      3'b100:  return longint'(rs1) < longint'(rs2);
      3'b101:  return longint'(rs1) >= longint'(rs2);
      3'b110:  return rs1 < rs2;
      default: return rs1 >= rs2;
    endcase
  endfunction

  task automatic check(xlen_t x, xlen_t y);
    rs1 = x;
    rs2 = y;
    for (int i = 0; i < 6; i++) begin
      funct3 = FUNCT3[i];
      #1;
      checks++;
      if (taken !== expected()) begin
        errors++;
        if (errors <= 10)
          $display("  funct3=%b rs1=%h rs2=%h got %b expected %b", funct3, rs1, rs2, taken, expected());
      end
    end
  endtask

  initial begin
    xlen_t x;
    check('0, '0);
    check('0, '1);
    check('1, '0);
    check(64'h8000_0000_0000_0000, 64'h7fff_ffff_ffff_ffff);
    check(64'h0000_0000_8000_0000, 64'hffff_ffff_8000_0000);
    repeat (5000) begin
      x = {$urandom, $urandom};
      check(x, {$urandom, $urandom});
      check(x, x);
      check(x, x + 1);
    end
    $display("UNIT: %s branch_cmp checks=%0d errors=%0d", errors == 0 ? "PASS" : "FAIL", checks,
             errors);
    $finish;
  end

endmodule
