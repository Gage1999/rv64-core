# Flows

Tool setup, and the two implementation flows.

## Tools

Set the paths in `config.mk`, starting from `config.mk.example`.

| Tool | Version used | Needed for |
|---|---|---|
| Verilator and Yosys, from OSS CAD Suite | 2026-05-28 build | lint and simulation |
| xPack `riscv-none-elf-gcc` | 15.2.0-1 | building the test programs |
| Spike | commit `7d673bd` | reference traces |
| LibreLane container | 3.0.20 | sky130 layout |
| sky130 PDK, through Ciel | `8afc834` | sky130 layout |
| Synopsys VCS and Design Compiler | W-2024.09 | SAED32 flow |

Building Spike with GCC 11 needs `CXXFLAGS="-O2 -Wno-error=maybe-uninitialized"` on the `make`
command line: the compiler reports a false warning that the Spike build treats as an error.

## sky130

```bash
make sta    # synthesis and timing before placement
make pnr    # synthesis to GDS, with DRC and LVS
```

- Settings are in `pnr/sky130/config.yaml`. The clock period is `CLOCK_PERIOD`, in ns
- The period starts relaxed, at 50 ns. Tighten it with `make sta` first: when the target is far out
  of reach, `make pnr` spends most of its time on timing repair that cannot succeed
- Output goes to `<build>/sky130/<sta or pnr>/`, with the final views in `run/final/`
- `make pnr` succeeds even with setup, slew or capacitance violations in the slow corner: they are
  only warnings. Read the warnings at the end of the run, and `run/final/metrics.json`

## SAED32

This runs on a machine with the Synopsys tools and the SAED32 EDK. The EDK is licensed: its files
must not be copied into this repository.

1. On the development machine, set `REMOTE` in `config.mk` and run `make push`. It copies the
   sources and the built test programs, because the server has no RISC-V compiler
2. On the server, create `config.mk` with `SIM := vcs` and `SAED32_LIB`
3. Run the RTL regression with `make regress`
4. Synthesize with `make syn`, or `PERIOD=1.5 make syn` for another clock period in ns

| Variable | Default | Meaning |
|---|---|---|
| `PERIOD` | `2.0` | Clock period in ns |
| `CORNER` | `ss0p95v125c` | Library corner |
| `VT` | `rvt,lvt,hvt` | Threshold voltages the tool may mix |

The corner is 0.95 V because the SAED32 SRAM macros have no slower-voltage corner, and the cells
and macros must be timed at the same voltage.
