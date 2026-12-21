#!/usr/bin/env python3
"""Reconstruct a byte-exact assembler source from the retained raw RV64 image."""

from pathlib import Path
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <input.bin> <output.s>", file=sys.stderr)
        return 2
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    data = src.read_bytes()
    end = len(data)
    while end and data[end - 1] == 0:
        end -= 1

    lines = [
        f"# Rebuildable reconstruction of raw RV64 image {src.name} ({len(data)} bytes).",
        "# Generated from the retained binary so the exact instruction/data bytes and",
        "# trailing zero padding can be verified with build.sh.",
        "",
        '.section .image, "a", @progbits',
        ".globl _start",
        "_start:",
    ]
    offset = 0
    while offset < end:
        zero_run = 0
        while offset + zero_run < end and data[offset + zero_run] == 0:
            zero_run += 1
        if zero_run >= 4:
            lines.append(f"    .zero {zero_run}")
            offset += zero_run
            continue
        if offset + 2 > end:
            lines.append(f"    .byte 0x{data[offset]:02x}")
            offset += 1
            continue
        half = int.from_bytes(data[offset : offset + 2], "little")
        if (half & 0x3) != 0x3:
            lines.append(f"    .half 0x{half:04x}  # 0x{0x80000000 + offset:08x}")
            offset += 2
        elif offset + 4 <= end:
            word = int.from_bytes(data[offset : offset + 4], "little")
            lines.append(f"    .word 0x{word:08x}  # 0x{0x80000000 + offset:08x}")
            offset += 4
        else:
            lines.append(f"    .half 0x{half:04x}  # 0x{0x80000000 + offset:08x}")
            offset += 2
    if len(data) > end:
        lines.append(f"    .zero {len(data) - end}")
    dst.write_text("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
