/* Behavioral memory with independent request ports sharing one array.
   Responses return in order, at least one cycle after the request is accepted.
   stall_pct_i randomly delays ready and response on every port, from a fixed
   seed so that a failing run can be repeated on any simulator. */
module tb_mem
  import rv64_pkg::*;
#(
    parameter int unsigned PORTS = 2,
    parameter int unsigned DWORDS = 1 << 18,
    parameter xlen_t BASE = RESET_PC
) (
    input  logic                 clk_i,
    input  logic                 rst_ni,
    input  int unsigned          stall_pct_i,
    input  logic [31:0]          seed_i,
    input  mem_req_t [PORTS-1:0] req_i,
    output logic     [PORTS-1:0] req_ready_o,
    output mem_rsp_t [PORTS-1:0] rsp_o
);

  localparam int unsigned IDX_W = $clog2(DWORDS);

  logic [63:0] mem [DWORDS];
  xlen_t rsp_queue [PORTS][$];
  logic [31:0] lfsr;
  int unsigned bad_stores = 0;

  function automatic logic in_range(xlen_t addr);
    return addr >= BASE && (addr - BASE) < xlen_t'(DWORDS) * 8;
  endfunction

  function automatic logic [IDX_W-1:0] index(xlen_t addr);
    return IDX_W'((addr - BASE) >> 3);
  endfunction

  /* Advances the random state and returns 1 for a stalled cycle. */
  function automatic logic next_stall();
    lfsr ^= lfsr << 13;
    lfsr ^= lfsr >> 17;
    lfsr ^= lfsr << 5;
    return (lfsr % 100) < stall_pct_i;
  endfunction

  always @(posedge clk_i) begin
    if (!rst_ni) begin
      // zero is a fixed point of the generator: the seed must be nonzero
      lfsr = (seed_i == '0) ? 32'd1 : seed_i;
      for (int p = 0; p < PORTS; p++) rsp_queue[p].delete();
      req_ready_o <= '0;
      rsp_o <= '0;
    end else begin
      for (int p = 0; p < PORTS; p++) begin
        if (req_i[p].valid && req_ready_o[p]) begin
          rsp_queue[p].push_back(in_range(req_i[p].addr) ? mem[index(req_i[p].addr)] : '0);
          if (req_i[p].write && in_range(req_i[p].addr)) begin
            for (int b = 0; b < 8; b++)
              if (req_i[p].wstrb[b]) mem[index(req_i[p].addr)][8*b+:8] = req_i[p].wdata[8*b+:8];
          end
          if (req_i[p].write && !in_range(req_i[p].addr)) begin
            if (bad_stores < 5)
              $display("TB: ERROR store outside memory, port %0d address %016h", p, req_i[p].addr);
            bad_stores++;
          end
        end
        if (rsp_queue[p].size() != 0 && !next_stall()) begin
          rsp_o[p].valid <= 1'b1;
          rsp_o[p].rdata <= rsp_queue[p].pop_front();
        end else begin
          rsp_o[p] <= '0;
        end
        req_ready_o[p] <= !next_stall();
      end
    end
  end

  for (genvar p = 0; p < PORTS; p++) begin : g_protocol
    a_request_stable :
    assert property (@(posedge clk_i) disable iff (!rst_ni)
        req_i[p].valid && !req_ready_o[p] |=> req_i[p].valid && $stable(req_i[p]))
    else $display("TB: ERROR port %0d changed a request before it was accepted", p);
  end

endmodule
