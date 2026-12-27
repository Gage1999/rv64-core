/* Integer register file: two combinational read ports, one clocked write port.
   x0 always reads zero. A read of the register being written in the same cycle
   returns the new value. Contents are undefined until written. */
module regfile
  import rv64_pkg::*;
(
    input  logic       clk_i,
    input  logic       we_i,
    input  logic [4:0] waddr_i,
    input  xlen_t      wdata_i,
    input  logic [4:0] raddr1_i,
    input  logic [4:0] raddr2_i,
    output xlen_t      rdata1_o,
    output xlen_t      rdata2_o
);

  xlen_t regs [31:0];

  always_comb begin
    if(raddr1_i == '0) begin
      rdata1_o = '0;
    end else begin
      rdata1_o = we_i && (waddr_i == raddr1_i) ? wdata_i : regs[raddr1_i];
    end
    
    if(raddr2_i == '0) begin
      rdata2_o = '0;
    end else begin
      rdata2_o = (we_i && waddr_i == raddr2_i) ? wdata_i : regs[raddr2_i];
    end
  end

  always_ff @(posedge clk_i) begin
    if(we_i && waddr_i != '0) begin
      regs[waddr_i] <= wdata_i;
    end
  end

endmodule
