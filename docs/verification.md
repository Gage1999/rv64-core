# Verification

How the core is tested, and how to work through a failure.

## Levels

| Command | Checks |
|---|---|
| `make lint` | Yosys reads the RTL as synthesis does and rejects loops and latches, then Verilator runs with all warnings. `UNIT=alu` checks one module, without it the whole design |
| `make unit` | Each datapath module against a reference expression, on corner cases and random values |
| `make sim TEST=<name>` | One program on the whole core |
| `make regress` | Every program of the selected suites |

## Working on one module

1. `make lint UNIT=alu`: fix syntax errors and warnings
2. `make unit UNIT=alu`: find wrong results, one line per operation
3. Repeat until both pass, then move to the next module

`make lint` without `UNIT` reports unused signals until every module, including `core_top`, uses
all of its inputs. An empty module fails `make unit`, and an empty core reports `HANG`.

## Program suites

| Suite | Source | Needs |
|---|---|---|
| `smoke` | `sw/tests/` | RV64I. `first` and `stores` need no forwarding, `loads` needs forwarding but no stall, `hazards` targets the pipeline, `branches` targets flushes, `jalr` targets and return addresses |
| `ui` | riscv-tests `rv64ui` | RV64I and `fence.i` |
| `um` | riscv-tests `rv64um` | Multiply and divide |

- `make regress` runs `smoke` and `ui`. Choose others with `SUITE='um'`
- The programs use the environment in `sw/env/bare/`, which needs no CSRs or traps
- `ma_data` is left out because it needs misaligned access support or a trap handler

## Checks on every run

1. The program checks its own results and stores 1 to `tohost` when they are right
2. The retire trace must match Spike on every instruction: pc, encoding, register write, address
   and store data
3. Every store request must carry the bytes of the store that retires, in the right byte lanes.
   This assumes one request per store, so a data cache needs a different check
4. The memory model reports any request that changes before it is accepted, and any store outside
   memory

The second check finds wrong values that the program itself never looks at.

Each program runs once per value in `STALL`, by default `0,30`: with an ideal memory, then with
ready and responses randomly delayed in 30% of cycles. `SEED` picks the random sequence.

## Reading a failure

```
FAIL  ui/lwu           stall  0%       236 cycles  CPI  3.19
  TB: FAIL test=3 cycles=236 retired=74 last_pc=00000000800003d0
  mismatch at instruction 47
      ok    ...
      core  00000000800000bc 00416703 x14=ffffffffff00ff00 load@0000000080002004
      spike 00000000800000bc 00416703 x14=00000000ff00ff00 load@0000000080002004
```

1. Start from the first mismatch, not from the test number
2. Find the pc in `<build>/sw/ui/lwu.dump`
3. Rerun with a waveform: `make sim TEST=lwu STALL=0 WAVES=1`
4. Open `<build>/run/verilator/ui/lwu.stall0/wave.vcd` in Surfer or GTKWave

| Verdict | Meaning |
|---|---|
| `FAIL` | The program found a wrong result. `test` is the number of the check in its source |
| `HANG` | No instruction retired for 2000 cycles |
| `TIMEOUT` | Instructions still retire but the program never ends |
| `no result` | The simulator stopped, usually on a combinational loop: run `make lint` |

A failure only at 30% stall means the core depends on memory timing.
