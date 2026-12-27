/* Processor core: fetches from RESET_PC after reset and executes RV64I.
   Both memory ports use a valid/ready request and an in-order response.
   retire_o reports completed instructions in program order, lane 0 oldest. */
module core_top
  import rv64_pkg::*;
(
    input  logic                       clk_i,
    input  logic                       rst_ni,

    output mem_req_t                   imem_req_o,
    input  logic                       imem_req_ready_i,
    input  mem_rsp_t                   imem_rsp_i,

    output mem_req_t                   dmem_req_o,
    input  logic                       dmem_req_ready_i,
    input  mem_rsp_t                   dmem_rsp_i,

    output retire_t [RETIRE_WIDTH-1:0] retire_o
);

  assign imem_req_o = '0;
  assign dmem_req_o = '0;
  assign retire_o   = '0;

endmodule
