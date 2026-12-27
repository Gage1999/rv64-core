/* Unit test for imm_gen: encodes random immediates in every format and checks that
   they decode back. Bits outside the immediate are random. */
module imm_gen_tb;
  import rv64_pkg::*;

  logic [31:0] insn;
  imm_type_e kind;
  xlen_t imm;
  int errors = 0;
  int checks = 0;

  imm_gen u_dut (
      .insn_i(insn[31:7]),
      .type_i(kind),
      .imm_o (imm)
  );

  task automatic check(logic [31:0] value, logic [31:0] noise);
    longint signed_value;
    signed_value = longint'(int'(value));
    insn = noise;
    case (kind)
      IMM_I: begin
        signed_value = longint'($signed(value[11:0]));
        insn[31:20] = value[11:0];
      end
      IMM_S: begin
        signed_value = longint'($signed(value[11:0]));
        {insn[31:25], insn[11:7]} = value[11:0];
      end
      IMM_B: begin
        signed_value = longint'($signed({value[12:1], 1'b0}));
        {insn[31], insn[7], insn[30:25], insn[11:8]} = value[12:1];
      end
      IMM_U: begin
        signed_value = longint'(int'({value[31:12], 12'b0}));
        insn[31:12] = value[31:12];
      end
      default: begin
        signed_value = longint'($signed({value[20:1], 1'b0}));
        {insn[31], insn[19:12], insn[20], insn[30:21]} = value[20:1];
      end
    endcase
    #1;
    checks++;
    if (imm !== xlen_t'(signed_value)) begin
      errors++;
      if (errors <= 10)
        $display("  %s insn=%h got %h expected %h", kind.name(), insn, imm, signed_value);
    end
  endtask

  initial begin
    for (int k = 0; k <= int'(IMM_J); k++) begin
      kind = imm_type_e'(k);
      check('0, '1);
      check('1, '0);
      for (int i = 0; i < 32; i++) check(32'd1 << i, $urandom);
      repeat (2000) check($urandom, $urandom);
    end
    $display("UNIT: %s imm_gen checks=%0d errors=%0d", errors == 0 ? "PASS" : "FAIL", checks, errors);
    $finish;
  end

endmodule
