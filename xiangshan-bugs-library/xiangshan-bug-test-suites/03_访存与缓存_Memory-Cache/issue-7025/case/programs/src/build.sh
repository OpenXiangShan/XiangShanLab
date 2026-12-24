#!/usr/bin/env bash
# Rebuild retained programs byte-identically from their .s sources.
#
# Usage: build.sh [OUT_ROOT]
#   OUT_ROOT defaults to the parent programs/ directory. For each stem
#   (SQ6976D01, SQ6976D01_repro) outputs are written to
#   <OUT_ROOT>/elf/<stem>.elf, <OUT_ROOT>/bin/<stem>.bin, and
#   <OUT_ROOT>/disasm/<stem>.disasm.
#
# Override the toolchain with CC=/path/to/riscv64-unknown-elf-gcc and
# OBJDUMP=/path/to/riscv64-unknown-elf-objdump.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_ROOT="${1:-$(cd "$SRC_DIR/.." && pwd)}"
CC="${CC:-riscv64-unknown-elf-gcc}"
OBJDUMP="${OBJDUMP:-riscv64-unknown-elf-objdump}"
STEMS=(SQ6976D01 SQ6976D01_repro)

mkdir -p "$OUT_ROOT/elf" "$OUT_ROOT/bin" "$OUT_ROOT/disasm"
for stem in "${STEMS[@]}"; do
  python3 "$SRC_DIR/build_elf.py" \
    "$SRC_DIR/$stem.s" \
    "$OUT_ROOT/elf/$stem.elf" \
    "$OUT_ROOT/bin/$stem.bin" \
    --cc "$CC"

  (cd "$OUT_ROOT/elf" && "$OBJDUMP" -d "$stem.elf") > "$OUT_ROOT/disasm/$stem.disasm"

  echo "built $OUT_ROOT/elf/$stem.elf"
  echo "built $OUT_ROOT/bin/$stem.bin"
  echo "built $OUT_ROOT/disasm/$stem.disasm"
done
