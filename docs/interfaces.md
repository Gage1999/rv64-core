# Interfaces

The contracts between the core, the testbench and the implementation flows.

All shared types are in `rtl/rv64_pkg.sv`.

## Core boundary

`rtl/core_top.sv` is the core. `rtl/rv64_asic_top.sv` wraps it for synthesis: it turns the struct
ports into plain vectors and leaves the retire trace open, so logic that only feeds the trace is
removed.

- `clk_i`: all state changes on the rising edge
- `rst_ni`: active low, held for several cycles, released on a falling clock edge in simulation
- The first instruction is fetched from `RESET_PC`, `0x80000000`

## Memory ports

The instruction port and the data port use the same protocol.

| Signal | Driven by | Meaning |
|---|---|---|
| `req.valid` | core | A request is offered |
| `req_ready` | memory | The request is taken on a clock edge where valid and ready are both high |
| `req.addr` | core | Byte address. The memory ignores bits 2:0 and works on the aligned doubleword |
| `req.write` | core | 1 for a store |
| `req.wdata`, `req.wstrb` | core | Store data and byte enables, positioned within the doubleword |
| `rsp.valid`, `rsp.rdata` | memory | One response per accepted request, loads and stores alike |

Rules:

- Once `valid` is high, the request must not change until it is accepted
- Responses come back in request order, at least one cycle after the request is accepted
- The core cannot refuse a response: do not request what there is no room to receive
- Several requests can be outstanding on a port
- `rdata` is the whole aligned doubleword: selecting and extending the bytes is the core's job

After a taken branch, responses to wrong-path fetches still arrive and must be discarded.

## Retire trace

`retire_o` reports each instruction once, when it completes, in program order. Lane 0 is the
oldest instruction of the cycle. An in-order core uses one lane, and a superscalar one raises
`RETIRE_WIDTH`. The order requirement also holds for an out-of-order core: it is the commit order.

| Field | Meaning |
|---|---|
| `valid` | An instruction completes in this cycle |
| `pc`, `insn` | Its address and its 32-bit encoding |
| `rd_we`, `rd`, `rd_wdata` | Register write. Writes to `x0` are ignored |
| `mem_read`, `mem_write` | It is a load or a store |
| `mem_size` | log2 of the access size in bytes |
| `mem_addr` | Byte address of the access |
| `mem_wdata` | Store data in the low bits, not shifted into its byte lane |

Instructions that trap, and wrong-path instructions, must not appear.

## Datapath modules

Each has a unit test in `tb/unit/`.

| Module | Contract |
|---|---|
| `alu` | Combinational. `word_i` selects the 32-bit form with a sign-extended result |
| `branch_cmp` | Combinational. Decodes the branch `funct3` directly |
| `imm_gen` | Combinational. Sign-extends to 64 bits |
| `regfile` | Combinational read, clocked write, `x0` reads zero |
| `decoder` | Combinational. Turns an instruction into the ALU operation, operand selects, immediate format, register write enable, memory read and write enables, and branch and jump flags. `jmp_o` is set for `jal` and `jalr`, `jmp_r_o` only for `jalr` |

`regfile` returns the new value when a register is read in the cycle it is written. This gives a
combinational path from the write data to the read data. In a pipeline the two belong to different
instructions. In a core that reads and writes in the same cycle it is a combinational loop.
