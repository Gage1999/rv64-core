/* Shared types and constants for the RTL and the testbench.
   Every type that crosses a module boundary is defined here. */
package rv64_pkg;

  parameter int unsigned XLEN = 64;
  parameter int unsigned RETIRE_WIDTH = 1;
  parameter logic [XLEN-1:0] RESET_PC = 64'h0000_0000_8000_0000;

  typedef logic [XLEN-1:0] xlen_t;

  typedef enum logic [3:0] {
    ALU_ADD,
    ALU_SUB,
    ALU_SLL,
    ALU_SLT,
    ALU_SLTU,
    ALU_XOR,
    ALU_SRL,
    ALU_SRA,
    ALU_OR,
    ALU_AND
  } alu_op_e;

  typedef enum logic [1:0] {
    OP_A_RS1,
    OP_A_PC,
    OP_A_ZERO
  } op_a_sel_e;

  typedef enum logic {
    OP_B_RS2,
    OP_B_IMM
  } op_b_sel_e;

  typedef enum logic [2:0] {
    IMM_I,
    IMM_S,
    IMM_B,
    IMM_U,
    IMM_J
  } imm_type_e;

  typedef struct packed {
    logic       valid;
    logic       write;
    xlen_t      addr;
    xlen_t      wdata;
    logic [7:0] wstrb;
  } mem_req_t;

  typedef struct packed {
    logic  valid;
    xlen_t rdata;
  } mem_rsp_t;

  typedef struct packed {
    logic        valid;
    xlen_t       pc;
    logic [31:0] insn;
    logic        rd_we;
    logic [4:0]  rd;
    xlen_t       rd_wdata;
    logic        mem_read;
    logic        mem_write;
    logic [1:0]  mem_size;
    xlen_t       mem_addr;
    xlen_t       mem_wdata;
  } retire_t;

endpackage
