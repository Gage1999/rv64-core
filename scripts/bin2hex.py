#!/usr/bin/env python3
"""Convert a flat binary to a $readmemh file of little-endian 64-bit words."""
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: bin2hex.py <in.bin> <out.hex>", file=sys.stderr)
        return 2
    with open(sys.argv[1], "rb") as source:
        data = source.read()
    data += bytes(-len(data) % 8)
    with open(sys.argv[2], "w") as out:
        for i in range(0, len(data), 8):
            out.write(f"{int.from_bytes(data[i:i + 8], 'little'):016x}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
