#!/usr/bin/env python3
"""Compare the retire trace of the core with a Spike commit log.

Both sides are reduced to the same record per instruction: pc, instruction word,
integer register write, and memory access. The first difference is reported with
the instructions that led up to it.
"""
import argparse
import re
import sys
from collections import deque
from typing import Iterator, NamedTuple, Optional, Tuple

SPIKE_LINE = re.compile(r"^core\s+\d+: \d 0x([0-9a-f]+) \(0x([0-9a-f]+)\)(.*)$")
SPIKE_REG = re.compile(r"\bx(\d+)\s+0x([0-9a-f]+)")
SPIKE_MEM = re.compile(r"\bmem 0x([0-9a-f]+)(?: 0x([0-9a-f]+))?")


class Commit(NamedTuple):
    pc: int
    insn: int
    reg: Optional[Tuple[int, int]]
    load: Optional[int]
    store: Optional[Tuple[int, int]]

    def __str__(self) -> str:
        text = f"{self.pc:016x} {self.insn:08x}"
        if self.reg:
            text += f" x{self.reg[0]}={self.reg[1]:016x}"
        if self.load is not None:
            text += f" load@{self.load:016x}"
        if self.store:
            text += f" store@{self.store[0]:016x}={self.store[1]:016x}"
        return text


def read_spike(path: str, start_pc: int) -> Iterator[Commit]:
    """Yield commits from a Spike --log-commits file, skipping its boot ROM."""
    started = False
    with open(path) as log:
        for line in log:
            match = SPIKE_LINE.match(line)
            if not match:
                continue
            pc, insn, rest = int(match[1], 16), int(match[2], 16), match[3]
            started = started or pc == start_pc
            if not started:
                continue
            reg = SPIKE_REG.search(rest)
            mem = SPIKE_MEM.search(rest)
            yield Commit(
                pc,
                insn,
                (int(reg[1]), int(reg[2], 16)) if reg and int(reg[1]) else None,
                int(mem[1], 16) if mem and not mem[2] else None,
                (int(mem[1], 16), int(mem[2], 16)) if mem and mem[2] else None,
            )


def read_core(path: str) -> Iterator[Commit]:
    """Yield commits from the trace file written by the testbench."""
    with open(path) as log:
        for line in log:
            fields = line.split()
            reg = load = store = None
            i = 2
            while i < len(fields):
                if fields[i] == "R":
                    load = int(fields[i + 1], 16)
                    i += 2
                elif fields[i] == "W":
                    store = (int(fields[i + 1], 16), int(fields[i + 2], 16))
                    i += 3
                else:
                    reg = (int(fields[i][1:]), int(fields[i + 1], 16))
                    i += 2
            yield Commit(int(fields[0], 16), int(fields[1], 16), reg, load, store)


def compare(core_path: str, spike_path: str, tohost: int, start_pc: int = 0x80000000):
    """Return (ok, message). The traces must agree up to the store that ends the program."""
    history = deque(maxlen=5)
    count = 0
    spike = read_spike(spike_path, start_pc)
    for got in read_core(core_path):
        want = next(spike, None)
        if want is None:
            return False, f"core retired more than Spike's {count} instructions"
        if got != want:
            lines = [f"mismatch at instruction {count}"]
            lines += [f"    ok    {commit}" for commit in history]
            lines += [f"    core  {got}", f"    spike {want}"]
            return False, "\n".join(lines)
        history.append(got)
        count += 1
        if got.store and got.store[0] == tohost and got.store[1] & 0xFFFFFFFF:
            return True, f"{count} instructions match"
    return False, f"trace ends after {count} instructions, before the store to tohost"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("core", help="trace written by the testbench")
    parser.add_argument("spike", help="Spike --log-commits output")
    parser.add_argument("--tohost", required=True, type=lambda text: int(text, 16))
    args = parser.parse_args()
    ok, message = compare(args.core, args.spike, args.tohost)
    print(message)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
