#!/usr/bin/env python3
"""Run compiled test programs on a simulator binary and check them against Spike.

A test passes when the testbench reports PASS and the retire trace matches the
Spike log. Each test runs once per stall setting. Exit status is 0 only when
every run passes.
"""
import argparse
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from compare_trace import compare

VERDICT = re.compile(r"^TB: (PASS|FAIL|HANG|TIMEOUT)\b.*$", re.M)
PROTOCOL_ERROR = re.compile(r"^TB: ERROR .*$", re.M)
COUNTS = re.compile(r"cycles=(\d+) retired=(\d+)")


def run_one(args, program: Path, stall: int):
    """Run one program and return (name, ok, cycles, retired, message)."""
    name = f"{program.parent.name}/{program.stem}"
    tohost = program.with_suffix(".tohost").read_text().strip()
    out = args.out / program.parent.name / f"{program.stem}.stall{stall}"
    out.mkdir(parents=True, exist_ok=True)
    trace = out / "core.trace"
    trace.unlink(missing_ok=True)
    command = [str(args.sim), f"+hex={program}", f"+tohost={tohost}", f"+stall={stall}",
               f"+seed={args.seed}", f"+max_cycles={args.max_cycles}"]
    if not args.gate:
        command.append(f"+trace={trace}")
    if args.period:
        command.append(f"+period={args.period}")
    if args.wave:
        command.append(f"+wave={out / args.wave}")
    command += args.sim_arg
    try:
        run = subprocess.run(command, cwd=out, text=True, timeout=args.timeout,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        log = run.stdout
    except subprocess.TimeoutExpired:
        return name, False, 0, 0, f"simulator still running after {args.timeout} s"
    (out / "sim.log").write_text(log)

    verdict = VERDICT.search(log)
    if not verdict:
        errors = [line for line in log.splitlines() if "Error" in line] or log.splitlines()
        return name, False, 0, 0, "\n".join(errors[:3] + [f"no result, see {out / 'sim.log'}"])
    counts = COUNTS.search(verdict[0])
    cycles, retired = int(counts[1]), int(counts[2])
    problems = [] if verdict[1] == "PASS" else [verdict[0]]
    problems += PROTOCOL_ERROR.findall(log)[:3]
    if not args.gate:
        same, message = compare(str(trace), str(program.with_suffix(".spike")), int(tohost, 16))
        if not same:
            problems.append(message)
    return name, not problems, cycles, retired, "\n".join(problems)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("programs", nargs="+", type=Path, help=".hex files")
    parser.add_argument("--sim", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--stall", default="0", help="comma-separated stall percentages")
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--period", type=float, help="clock period in ns")
    parser.add_argument("--max-cycles", type=int, default=500000)
    parser.add_argument("--timeout", type=int, default=300, help="wall-clock limit per run in s")
    parser.add_argument("--jobs", type=int, default=os.cpu_count())
    parser.add_argument("--wave", help="waveform file name, written next to each log")
    parser.add_argument("--gate", action="store_true", help="netlist run: no trace to compare")
    parser.add_argument("--sim-arg", action="append", default=[])
    args = parser.parse_args()
    args.sim = args.sim.resolve()
    args.out = args.out.resolve()
    programs = [program.resolve() for program in args.programs]
    stalls = [int(value) for value in args.stall.split(",")]

    runs = [(program, stall) for program in programs for stall in stalls]
    failed = 0
    with ThreadPoolExecutor(args.jobs) as pool:
        results = pool.map(lambda run: (run, run_one(args, *run)), runs)
        for (_, stall), (name, ok, cycles, retired, message) in results:
            cpi = f"CPI {cycles / retired:5.2f}" if retired else ""
            print(f"{'PASS' if ok else 'FAIL'}  {name:<16} stall {stall:>2}%  "
                  f"{cycles:>8} cycles  {cpi}".rstrip())
            if not ok:
                failed += 1
                print("  " + message.replace("\n", "\n  "))
    print(f"{len(runs) - failed} passed, {failed} failed  (logs in {args.out})")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
