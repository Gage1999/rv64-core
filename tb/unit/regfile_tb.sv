/* Unit test for regfile: random writes and reads against a shadow copy,
   including x0 and reads of the register being written. */
module regfile_tb;
  import rv64_pkg::*;

  logic clk = 1'b0;
  logic we = 1'b0;
  logic [4:0] waddr = '0, raddr1 = '0, raddr2 = '0;
  xlen_t wdata = '0;
  xlen_t rdata1, rdata2;
  xlen_t shadow [32];
  int errors = 0;
  int checks = 0;

  regfile u_dut (
      .clk_i   (clk),
      .we_i    (we),
      .waddr_i (waddr),
      .wdata_i (wdata),
      .raddr1_i(raddr1),
      .raddr2_i(raddr2),
      .rdata1_o(rdata1),
      .rdata2_o(rdata2)
  );

  function automatic xlen_t expected(logic [4:0] addr);
    if (addr == '0) return '0;
    if (we && addr == waddr) return wdata;
    return shadow[addr];
  endfunction

  task automatic check_port(int port, logic [4:0] addr, xlen_t got);
    checks++;
    if (got !== expected(addr)) begin
      errors++;
      if (errors <= 10)
        $display("  port %0d x%0d we=%b waddr=%0d got %h expected %h", port, addr, we, waddr, got,
                 expected(addr));
    end
  endtask

  /* Applies one cycle: checks both read ports before the clock edge, then clocks the write. */
  task automatic cycle(logic w, logic [4:0] wa, logic [4:0] r1, logic [4:0] r2, logic do_check);
    we = w;
    waddr = wa;
    wdata = {$urandom, $urandom};
    raddr1 = r1;
    raddr2 = r2;
    #1;
    if (do_check) begin
      check_port(1, raddr1, rdata1);
      check_port(2, raddr2, rdata2);
    end
    clk = 1'b1;
    if (we) shadow[waddr] = wdata;
    #1;
    clk = 1'b0;
    #1;
  endtask

  initial begin
    for (int i = 0; i < 32; i++) cycle(1'b1, 5'(i), 5'd0, 5'd0, 1'b0);
    for (int i = 0; i < 32; i++) cycle(1'b0, 5'd0, 5'(i), 5'(31 - i), 1'b1);
    for (int i = 0; i < 32; i++) cycle(1'b1, 5'(i), 5'(i), 5'(i), 1'b1);
    repeat (5000) cycle(1'($urandom), 5'($urandom), 5'($urandom), 5'($urandom), 1'b1);
    $display("UNIT: %s regfile checks=%0d errors=%0d", errors == 0 ? "PASS" : "FAIL", checks, errors);
    $finish;
  end

endmodule
