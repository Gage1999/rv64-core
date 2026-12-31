/* Core-level testbench: runs one program and reports PASS, FAIL or HANG.
   Plusargs: +hex=<file> +tohost=<hex address> [+trace=<file>] [+stall=<percent>]
   [+seed=<n>] [+max_cycles=<n>] [+period=<ns>] [+wave=<file>].
   A program ends by storing to tohost: 1 is a pass, any other value a failure.
   Define GATE to run the synthesized netlist, which has no retire trace. */
`timescale 1ns / 1ps
module tb_core;
  import rv64_pkg::*;

  localparam int unsigned MIN_DRAIN_CYCLES = 50;
  localparam int unsigned DRAIN_CYCLES = 1000;
  localparam int unsigned HANG_CYCLES = 2000;

  string hex_path;
  string trace_path;
  string wave_path;
  xlen_t tohost;
  int unsigned stall_pct = 0;
  int unsigned seed = 1;
  int unsigned max_cycles = 500000;
  real period = 10.0;
  int trace_fd = 0;

  logic clk = 1'b0;
  logic rst_n = 1'b0;

  mem_req_t [1:0] req;
  logic     [1:0] ready;
  mem_rsp_t [1:0] rsp;
  retire_t [RETIRE_WIDTH-1:0] retire;

  int unsigned cycles = 0;
  int unsigned retired = 0;
  int unsigned idle = 0;
  int unsigned drain = 0;
  logic done = 1'b0;
`ifdef GATE
  // The netlist has no retire trace, so there is no retire to wait for
  logic exit_retired = 1'b1;
`else
  logic exit_retired = 1'b0;
`endif
  logic [31:0] exit_code = '0;
  xlen_t last_pc = '0;

  mem_req_t store_requests[$];
  retire_t store_retires[$];
  int unsigned bad_stores = 0;

  tb_mem u_mem (
      .clk_i      (clk),
      .rst_ni     (rst_n),
      .stall_pct_i(stall_pct),
      .seed_i     (seed),
      .req_i      (req),
      .req_ready_o(ready),
      .rsp_o      (rsp)
  );

`ifdef GATE
  // Inputs must move away from the clock edge: the netlist has real hold times
  localparam real DRIVE_DELAY = 0.1;
  logic [1:0] ready_d;
  mem_rsp_t [1:0] rsp_d;
  logic rst_n_d;
  assign #(DRIVE_DELAY) ready_d = ready;
  assign #(DRIVE_DELAY) rsp_d = rsp;
  assign #(DRIVE_DELAY) rst_n_d = rst_n;

  rv64_asic_top u_dut (
      .clk_i           (clk),
      .rst_ni          (rst_n_d),
      .imem_req_valid_o(req[0].valid),
      .imem_req_ready_i(ready_d[0]),
      .imem_req_addr_o (req[0].addr),
      .imem_rsp_valid_i(rsp_d[0].valid),
      .imem_rsp_rdata_i(rsp_d[0].rdata),
      .dmem_req_valid_o(req[1].valid),
      .dmem_req_ready_i(ready_d[1]),
      .dmem_req_write_o(req[1].write),
      .dmem_req_addr_o (req[1].addr),
      .dmem_req_wdata_o(req[1].wdata),
      .dmem_req_wstrb_o(req[1].wstrb),
      .dmem_rsp_valid_i(rsp_d[1].valid),
      .dmem_rsp_rdata_i(rsp_d[1].rdata)
  );
  assign req[0].write = 1'b0;
  assign req[0].wdata = '0;
  assign req[0].wstrb = '0;
  assign retire = '0;
`else
  core_top u_dut (
      .clk_i           (clk),
      .rst_ni          (rst_n),
      .imem_req_o      (req[0]),
      .imem_req_ready_i(ready[0]),
      .imem_rsp_i      (rsp[0]),
      .dmem_req_o      (req[1]),
      .dmem_req_ready_i(ready[1]),
      .dmem_rsp_i      (rsp[1]),
      .retire_o        (retire)
  );
`endif

  /* Writes one trace line: pc insn [x<rd> value] [R addr] [W addr data]. */
  task automatic write_trace(retire_t r);
    xlen_t mask;
    mask = (r.mem_size == 2'd3) ? '1 : (xlen_t'(1) << (8 << r.mem_size)) - 1;
    $fwrite(trace_fd, "%016h %08h", r.pc, r.insn);
    if (r.rd_we && r.rd != '0) $fwrite(trace_fd, " x%0d %016h", r.rd, r.rd_wdata);
    if (r.mem_read) $fwrite(trace_fd, " R %016h", r.mem_addr);
    if (r.mem_write) $fwrite(trace_fd, " W %016h %016h", r.mem_addr, r.mem_wdata & mask);
    $fwrite(trace_fd, "\n");
  endtask

  /* Checks that the bytes sent to memory are the bytes of the store that retired.
     The retire trace alone cannot show a wrong byte position. */
  task automatic check_store(mem_req_t sent, retire_t r);
    logic [7:0] wstrb;
    xlen_t wdata, lanes;
    wstrb = 8'((16'd1 << (4'd1 << r.mem_size)) - 16'd1) << r.mem_addr[2:0];
    wdata = r.mem_wdata << {r.mem_addr[2:0], 3'b000};
    for (int b = 0; b < 8; b++) lanes[8*b+:8] = {8{wstrb[b]}};
    if (sent.addr[63:3] !== r.mem_addr[63:3] || sent.wstrb !== wstrb
        || (sent.wdata & lanes) !== (wdata & lanes)) begin
      if (bad_stores < 5) begin
        $display("TB: ERROR store of %0d bytes at pc %h", 1 << r.mem_size, r.pc);
        $display("TB: ERROR   sent addr=%h wstrb=%b wdata=%h", sent.addr, sent.wstrb, sent.wdata);
        $display("TB: ERROR   want addr=%h wstrb=%b wdata=%h", r.mem_addr, wstrb, wdata & lanes);
      end
      bad_stores++;
    end
  endtask

  task automatic finish_run(string verdict);
    $display("TB: %s cycles=%0d retired=%0d last_pc=%016h", verdict, cycles, retired, last_pc);
    if (trace_fd != 0) $fclose(trace_fd);
    $finish;
  endtask

  initial begin
    if (!$value$plusargs("hex=%s", hex_path) || !$value$plusargs("tohost=%h", tohost)) begin
      $display("TB: ERROR +hex and +tohost are required");
      $finish;
    end
    void'($value$plusargs("stall=%d", stall_pct));
    void'($value$plusargs("seed=%d", seed));
    void'($value$plusargs("max_cycles=%d", max_cycles));
    void'($value$plusargs("period=%f", period));
    if ($value$plusargs("trace=%s", trace_path)) trace_fd = $fopen(trace_path, "w");
    if ($value$plusargs("wave=%s", wave_path)) begin
      $dumpfile(wave_path);
      $dumpvars(0, tb_core);
    end
    $readmemh(hex_path, u_mem.mem);
    repeat (5) @(negedge clk);
    rst_n = 1'b1;
  end

  initial forever #(period / 2.0) clk = ~clk;

  always @(posedge clk) begin
    if (rst_n) begin
      cycles <= cycles + 1;

      idle <= idle + 1;
      for (int i = 0; i < RETIRE_WIDTH; i++) begin
        if (retire[i].valid) begin
          retired = retired + 1;
          last_pc = retire[i].pc;
          idle <= 0;
          if (trace_fd != 0) write_trace(retire[i]);
          if (retire[i].mem_write) store_retires.push_back(retire[i]);
          if (retire[i].mem_write && retire[i].mem_addr[63:3] == tohost[63:3]
              && retire[i].mem_wdata[31:0] != '0) exit_retired <= 1'b1;
        end
      end

`ifndef GATE
      // A store may reach memory before or after it retires, so pair them in order
      if (req[1].valid && ready[1] && req[1].write) store_requests.push_back(req[1]);
      while (store_requests.size() != 0 && store_retires.size() != 0)
        check_store(store_requests.pop_front(), store_retires.pop_front());
`endif

      if (!done && req[1].valid && ready[1] && req[1].write && req[1].wstrb[0]
          && req[1].addr[63:3] == tohost[63:3] && req[1].wdata[31:0] != '0) begin
        done <= 1'b1;
        exit_code <= req[1].wdata[31:0];
      end

      // The store can reach memory before it retires, so keep tracing for a while
      if (done) drain <= drain + 1;
      if (drain == DRAIN_CYCLES || (drain >= MIN_DRAIN_CYCLES && exit_retired)) begin
        if (exit_code == 32'd1) finish_run("PASS");
        else finish_run($sformatf("FAIL test=%0d", exit_code >> 1));
      end else if (!done && cycles >= max_cycles) begin
        finish_run("TIMEOUT");
      end
`ifndef GATE
      else if (!done && idle >= HANG_CYCLES) finish_run("HANG");
`endif
    end
  end

endmodule
