/* Unit test for alu: corner operands plus random operands for every operation.
   Reports each operation separately, with its first wrong result. */
module alu_tb;
  import rv64_pkg::*;

  alu_op_e op;
  logic word;
  xlen_t a, b, result;
  int errors = 0;
  int checks = 0;
  int op_errors [16][2];
  string first_error [16][2];

  alu u_dut (
      .op_i    (op),
      .word_i  (word),
      .a_i     (a),
      .b_i     (b),
      .result_o(result)
  );

  localparam int unsigned CORNERS = 10;
  localparam xlen_t CORNER [CORNERS] = '{
      64'h0,
      64'h1,
      64'h1f,
      64'h20,
      64'h3f,
      64'h0000_0000_7fff_ffff,
      64'h0000_0000_8000_0000,
      64'h7fff_ffff_ffff_ffff,
      64'h8000_0000_0000_0000,
      64'hffff_ffff_ffff_ffff
  };

  function automatic xlen_t expected();
    longint sa, sb;
    int wa, wr;
    sa = longint'(a);
    sb = longint'(b);
    wa = int'(a[31:0]);
    if (word) begin
      case (op)
        ALU_ADD: wr = wa + int'(b[31:0]);
        ALU_SUB: wr = wa - int'(b[31:0]);
        ALU_SLL: wr = wa << b[4:0];
        ALU_SRL: wr = int'(a[31:0] >> b[4:0]);
        ALU_SRA: wr = wa >>> b[4:0];
        default: wr = 0;
      endcase
      return xlen_t'(longint'(wr));
    end
    case (op)
      ALU_ADD:  return a + b;
      ALU_SUB:  return a - b;
      ALU_SLL:  return a << b[5:0];
      ALU_SLT:  return xlen_t'(sa < sb);
      ALU_SLTU: return xlen_t'(a < b);
      ALU_XOR:  return a ^ b;
      ALU_SRL:  return a >> b[5:0];
      ALU_SRA:  return xlen_t'(sa >>> b[5:0]);
      ALU_OR:   return a | b;
      default:  return a & b;
    endcase
  endfunction

  function automatic logic has_word_form(alu_op_e o);
    return o inside {ALU_ADD, ALU_SUB, ALU_SLL, ALU_SRL, ALU_SRA};
  endfunction

  task automatic check(xlen_t x, xlen_t y);
    a = x;
    b = y;
    for (int o = 0; o <= int'(ALU_AND); o++) begin
      op = alu_op_e'(o);
      for (int w = 0; w <= int'(has_word_form(op)); w++) begin
        word = (w == 1);
        #1;
        checks++;
        if (result !== expected()) begin
          errors++;
          if (op_errors[o][w] == 0)
            first_error[o][w] = $sformatf("a=%h b=%h got %h expected %h", a, b, result, expected());
          op_errors[o][w]++;
        end
      end
    end
  endtask

  task automatic report();
    alu_op_e o;
    for (int i = 0; i <= int'(ALU_AND); i++) begin
      o = alu_op_e'(i);
      for (int w = 0; w <= int'(has_word_form(o)); w++) begin
        if (op_errors[i][w] == 0) $display("  ok    %-8s %s", o.name(), w == 0 ? "64-bit" : "word");
        else
          $display("  WRONG %-8s %s  %s", o.name(), w == 0 ? "64-bit" : "word  ", first_error[i][w]);
      end
    end
  endtask

  initial begin
    for (int i = 0; i < CORNERS; i++) for (int j = 0; j < CORNERS; j++) check(CORNER[i], CORNER[j]);
    repeat (5000) check({$urandom, $urandom}, {$urandom, $urandom});
    report();
    $display("UNIT: %s alu checks=%0d errors=%0d", errors == 0 ? "PASS" : "FAIL", checks, errors);
    $finish;
  end

endmodule
