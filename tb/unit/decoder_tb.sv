/* Unit test for decoder: every RV64I instruction, with the bits that do not identify it random.
   Reports each instruction separately, with its first wrong result. */
module decoder_tb;
  import rv64_pkg::*;

  localparam int unsigned TRIES = 200;

  logic [31:0] insn_i;
  alu_op_e alu_op_o;
  logic word_o;
  imm_type_e imm_type_o;
  logic we_rd_o;
  op_a_sel_e op_a_sel_o;
  op_b_sel_e op_b_sel_o;
  logic mem_write_o;
  logic mem_read_o;
  logic branch_o;
  logic jmp_o;
  logic jmp_r_o;
  int errors = 0;
  int checks = 0;
  int passed = 0;
  string passed_names = "";

  decoder u_dut (
      .insn_i     (insn_i),
      .alu_op_o   (alu_op_o),
      .word_o     (word_o),
      .imm_type_o (imm_type_o),
      .we_rd_o    (we_rd_o),
      .op_a_sel_o (op_a_sel_o),
      .op_b_sel_o (op_b_sel_o),
      .mem_write_o(mem_write_o),
      .mem_read_o (mem_read_o),
      .branch_o   (branch_o),
      .jmp_o      (jmp_o),
      .jmp_r_o    (jmp_r_o)
  );

  /* A value outside the enum has an empty name. */
  function automatic string label(string name);
    return name == "" ? "invalid" : name;
  endfunction

  task automatic report(string name, string first_error);
    if (first_error != "") $display("  WRONG %-6s %s", name, first_error);
    else begin
      passed++;
      passed_names = {passed_names, " ", name};
    end
  endtask

  /* Checks one instruction. Bits clear in mask are random. use_imm is 0 when the
     instruction has no immediate: ALU input b is then rs2, and imm_type may have any value.
     The opcode in match sets the expected memory, branch and jump outputs. */
  task automatic check(string name, logic [31:0] match, logic [31:0] mask, logic exp_we,
                       alu_op_e exp_op, logic exp_word, op_a_sel_e exp_a, logic use_imm,
                       imm_type_e exp_imm);
    string first_error, wrong;
    op_b_sel_e exp_b;
    logic exp_load, exp_store, exp_branch, exp_jmp, exp_jmp_r;
    exp_b = use_imm ? OP_B_IMM : OP_B_RS2;
    exp_load = match[6:0] == 7'h03;
    exp_store = match[6:0] == 7'h23;
    exp_branch = match[6:0] == 7'h63;
    exp_jmp_r = match[6:0] == 7'h67;
    exp_jmp = match[6:0] == 7'h6f || exp_jmp_r;
    first_error = "";
    repeat (TRIES) begin
      insn_i = match | ($urandom & ~mask);
      #1;
      wrong = "";
      if (we_rd_o !== exp_we) wrong = {wrong, $sformatf(" we_rd_o=%b not %b", we_rd_o, exp_we)};
      if (alu_op_o !== exp_op)
        wrong = {wrong, $sformatf(" alu_op_o=%s not %s", label(alu_op_o.name()), exp_op.name())};
      if (word_o !== exp_word) wrong = {wrong, $sformatf(" word_o=%b not %b", word_o, exp_word)};
      if (op_a_sel_o !== exp_a)
        wrong = {wrong, $sformatf(" op_a_sel_o=%s not %s", label(op_a_sel_o.name()), exp_a.name())};
      if (op_b_sel_o !== exp_b)
        wrong = {wrong, $sformatf(" op_b_sel_o=%s not %s", op_b_sel_o.name(), exp_b.name())};
      if (use_imm && imm_type_o !== exp_imm)
        wrong = {wrong, $sformatf(" imm_type_o=%s not %s", label(imm_type_o.name()),
                                  exp_imm.name())};
      if (mem_write_o !== exp_store)
        wrong = {wrong, $sformatf(" mem_write_o=%b not %b", mem_write_o, exp_store)};
      if (mem_read_o !== exp_load)
        wrong = {wrong, $sformatf(" mem_read_o=%b not %b", mem_read_o, exp_load)};
      if (branch_o !== exp_branch)
        wrong = {wrong, $sformatf(" branch_o=%b not %b", branch_o, exp_branch)};
      if (jmp_o !== exp_jmp) wrong = {wrong, $sformatf(" jmp_o=%b not %b", jmp_o, exp_jmp)};
      if (jmp_r_o !== exp_jmp_r)
        wrong = {wrong, $sformatf(" jmp_r_o=%b not %b", jmp_r_o, exp_jmp_r)};
      checks++;
      if (wrong != "") begin
        errors++;
        if (first_error == "") first_error = $sformatf("insn_i=%h%s", insn_i, wrong);
      end
    end
    report(name, first_error);
  endtask

  /* Checks that an instruction the core does not act on writes no register, makes
     no memory access and does not redirect fetch. */
  task automatic check_no_write(string name, logic [31:0] match, logic [31:0] mask);
    string first_error;
    first_error = "";
    repeat (TRIES) begin
      insn_i = match | ($urandom & ~mask);
      #1;
      checks++;
      if ({we_rd_o, mem_write_o, mem_read_o, branch_o, jmp_o, jmp_r_o} !== '0) begin
        errors++;
        if (first_error == "")
          first_error = $sformatf(
              "insn_i=%h we_rd_o=%b mem_write_o=%b mem_read_o=%b branch_o=%b jmp_o=%b jmp_r_o=%b not 0",
              insn_i, we_rd_o, mem_write_o, mem_read_o, branch_o, jmp_o, jmp_r_o);
      end
    end
    report(name, first_error);
  endtask

  initial begin
    // name, fixed bits, mask, writes rd, ALU operation, word, ALU input a, has immediate, format
    check("addi", 32'h00000013, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("slti", 32'h00002013, 32'h0000707f, 1, ALU_SLT, 0, OP_A_RS1, 1, IMM_I);
    check("sltiu", 32'h00003013, 32'h0000707f, 1, ALU_SLTU, 0, OP_A_RS1, 1, IMM_I);
    check("xori", 32'h00004013, 32'h0000707f, 1, ALU_XOR, 0, OP_A_RS1, 1, IMM_I);
    check("ori", 32'h00006013, 32'h0000707f, 1, ALU_OR, 0, OP_A_RS1, 1, IMM_I);
    check("andi", 32'h00007013, 32'h0000707f, 1, ALU_AND, 0, OP_A_RS1, 1, IMM_I);
    check("slli", 32'h00001013, 32'hfc00707f, 1, ALU_SLL, 0, OP_A_RS1, 1, IMM_I);
    check("srli", 32'h00005013, 32'hfc00707f, 1, ALU_SRL, 0, OP_A_RS1, 1, IMM_I);
    check("srai", 32'h40005013, 32'hfc00707f, 1, ALU_SRA, 0, OP_A_RS1, 1, IMM_I);

    check("lui", 32'h00000037, 32'h0000007f, 1, ALU_ADD, 0, OP_A_ZERO, 1, IMM_U);
    check("auipc", 32'h00000017, 32'h0000007f, 1, ALU_ADD, 0, OP_A_PC, 1, IMM_U);

    check("add", 32'h00000033, 32'hfe00707f, 1, ALU_ADD, 0, OP_A_RS1, 0, IMM_I);
    check("sub", 32'h40000033, 32'hfe00707f, 1, ALU_SUB, 0, OP_A_RS1, 0, IMM_I);
    check("sll", 32'h00001033, 32'hfe00707f, 1, ALU_SLL, 0, OP_A_RS1, 0, IMM_I);
    check("slt", 32'h00002033, 32'hfe00707f, 1, ALU_SLT, 0, OP_A_RS1, 0, IMM_I);
    check("sltu", 32'h00003033, 32'hfe00707f, 1, ALU_SLTU, 0, OP_A_RS1, 0, IMM_I);
    check("xor", 32'h00004033, 32'hfe00707f, 1, ALU_XOR, 0, OP_A_RS1, 0, IMM_I);
    check("srl", 32'h00005033, 32'hfe00707f, 1, ALU_SRL, 0, OP_A_RS1, 0, IMM_I);
    check("sra", 32'h40005033, 32'hfe00707f, 1, ALU_SRA, 0, OP_A_RS1, 0, IMM_I);
    check("or", 32'h00006033, 32'hfe00707f, 1, ALU_OR, 0, OP_A_RS1, 0, IMM_I);
    check("and", 32'h00007033, 32'hfe00707f, 1, ALU_AND, 0, OP_A_RS1, 0, IMM_I);

    check("addiw", 32'h0000001b, 32'h0000707f, 1, ALU_ADD, 1, OP_A_RS1, 1, IMM_I);
    check("slliw", 32'h0000101b, 32'hfe00707f, 1, ALU_SLL, 1, OP_A_RS1, 1, IMM_I);
    check("srliw", 32'h0000501b, 32'hfe00707f, 1, ALU_SRL, 1, OP_A_RS1, 1, IMM_I);
    check("sraiw", 32'h4000501b, 32'hfe00707f, 1, ALU_SRA, 1, OP_A_RS1, 1, IMM_I);
    check("addw", 32'h0000003b, 32'hfe00707f, 1, ALU_ADD, 1, OP_A_RS1, 0, IMM_I);
    check("subw", 32'h4000003b, 32'hfe00707f, 1, ALU_SUB, 1, OP_A_RS1, 0, IMM_I);
    check("sllw", 32'h0000103b, 32'hfe00707f, 1, ALU_SLL, 1, OP_A_RS1, 0, IMM_I);
    check("srlw", 32'h0000503b, 32'hfe00707f, 1, ALU_SRL, 1, OP_A_RS1, 0, IMM_I);
    check("sraw", 32'h4000503b, 32'hfe00707f, 1, ALU_SRA, 1, OP_A_RS1, 0, IMM_I);

    check("lb", 32'h00000003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("lh", 32'h00001003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("lw", 32'h00002003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("ld", 32'h00003003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("lbu", 32'h00004003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("lhu", 32'h00005003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("lwu", 32'h00006003, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);
    check("sb", 32'h00000023, 32'h0000707f, 0, ALU_ADD, 0, OP_A_RS1, 1, IMM_S);
    check("sh", 32'h00001023, 32'h0000707f, 0, ALU_ADD, 0, OP_A_RS1, 1, IMM_S);
    check("sw", 32'h00002023, 32'h0000707f, 0, ALU_ADD, 0, OP_A_RS1, 1, IMM_S);
    check("sd", 32'h00003023, 32'h0000707f, 0, ALU_ADD, 0, OP_A_RS1, 1, IMM_S);

    check("beq", 32'h00000063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("bne", 32'h00001063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("blt", 32'h00004063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("bge", 32'h00005063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("bltu", 32'h00006063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("bgeu", 32'h00007063, 32'h0000707f, 0, ALU_ADD, 0, OP_A_PC, 1, IMM_B);
    check("jal", 32'h0000006f, 32'h0000007f, 1, ALU_ADD, 0, OP_A_PC, 1, IMM_J);
    check("jalr", 32'h00000067, 32'h0000707f, 1, ALU_ADD, 0, OP_A_RS1, 1, IMM_I);

    check_no_write("fence", 32'h0000000f, 32'h0000707f);
    check_no_write("zeros", 32'h00000000, 32'hffffffff);
    check_no_write("ones", 32'hffffffff, 32'hffffffff);

    if (passed != 0) $display("  ok    (%0d)%s", passed, passed_names);
    $display("UNIT: %s decoder checks=%0d errors=%0d", errors == 0 ? "PASS" : "FAIL", checks,
             errors);
    $finish;
  end

endmodule
