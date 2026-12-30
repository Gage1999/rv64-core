# rv64-core

A 64-bit RISC-V processor written from scratch in SystemVerilog, taken from RTL to layout with
open-source tools on sky130 and with the Synopsys flow on SAED32.

## Status

| Stage | Adds | State |
|---|---|---|
| 1 | RV64I, five-stage in-order pipeline | in progress |
| 2 | Multiply and divide, CSRs, traps, timer interrupts | planned |
| 3 | Compressed instructions, branch prediction | planned |
| 4 | Instruction and data caches, AXI4 bus, clock domain crossing | planned |
| 5 | Virtual memory and atomics, to boot Linux | planned |
| 6 | Out-of-order execution with a non-blocking data cache | planned |
| 7 | Custom instructions | planned |
| 8 | Multicore | planned |

The ALU, branch comparator, immediate decoder, instruction decoder and register file are written
and pass their unit tests. `core_top` connects them into a pipeline that runs arithmetic, loads
and stores, with forwarding and a load-use stall: the `first`, `stores` and `loads` programs pass
with `STALL=0`, and `hazards` runs correctly up to its first taken branch.
Branches, jumps and memory stalls are still to come, so `make regress` fails for now, and
`make lint` reports an unused input.

## Layout

| Folder | Contents |
|---|---|
| `rtl/` | The core. `files.f` is the one file list every flow reads |
| `tb/` | Core testbench, memory model and module unit tests |
| `sw/` | Test programs and the test environment for a core without CSRs |
| `scripts/` | Test runner and the comparison with Spike |
| `pnr/sky130/` | Open-source layout with LibreLane |
| `syn/` | Synthesis with Design Compiler |
| `docs/` | Interfaces, verification method and flows |

## Quick start

```bash
git clone --recurse-submodules https://github.com/Gage1999/rv64-core
cd rv64-core
cp config.mk.example config.mk    # then set the tool paths
make lint
make unit
make sim TEST=first STALL=0
make regress
```

`make help` lists every target. [docs/flows.md](docs/flows.md) lists the tools and versions.

## Documentation

- [Interfaces](docs/interfaces.md): memory ports, retire trace and module contracts
- [Verification](docs/verification.md): what is tested, how, and how to debug a failure
- [Flows](docs/flows.md): tool setup, sky130 layout and SAED32 synthesis
