/* Synthesis top: core_top with plain vector ports and no retire trace.
   Leaving retire_o open lets synthesis remove the logic that only feeds it. */
module rv64_asic_top
  import rv64_pkg::*;
(
    input  logic        clk_i,
    input  logic        rst_ni,

    output logic        imem_req_valid_o,
    input  logic        imem_req_ready_i,
    output logic [63:0] imem_req_addr_o,
    input  logic        imem_rsp_valid_i,
    input  logic [63:0] imem_rsp_rdata_i,

    output logic        dmem_req_valid_o,
    input  logic        dmem_req_ready_i,
    output logic        dmem_req_write_o,
    output logic [63:0] dmem_req_addr_o,
    output logic [63:0] dmem_req_wdata_o,
    output logic [7:0]  dmem_req_wstrb_o,
    input  logic        dmem_rsp_valid_i,
    input  logic [63:0] dmem_rsp_rdata_i
);

  mem_req_t imem_req;
  mem_req_t dmem_req;
  mem_rsp_t imem_rsp;
  mem_rsp_t dmem_rsp;

  assign imem_req_valid_o = imem_req.valid;
  assign imem_req_addr_o  = imem_req.addr;
  assign imem_rsp         = '{valid: imem_rsp_valid_i, rdata: imem_rsp_rdata_i};

  assign dmem_req_valid_o = dmem_req.valid;
  assign dmem_req_write_o = dmem_req.write;
  assign dmem_req_addr_o  = dmem_req.addr;
  assign dmem_req_wdata_o = dmem_req.wdata;
  assign dmem_req_wstrb_o = dmem_req.wstrb;
  assign dmem_rsp         = '{valid: dmem_rsp_valid_i, rdata: dmem_rsp_rdata_i};

  core_top u_core (
      .clk_i,
      .rst_ni,
      .imem_req_o      (imem_req),
      .imem_req_ready_i,
      .imem_rsp_i      (imem_rsp),
      .dmem_req_o      (dmem_req),
      .dmem_req_ready_i,
      .dmem_rsp_i      (dmem_rsp),
      .retire_o        ()
  );

endmodule
