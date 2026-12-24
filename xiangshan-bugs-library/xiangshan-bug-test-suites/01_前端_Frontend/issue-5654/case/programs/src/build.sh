#!/bin/sh
# Rebuild repro.bin, repro.elf and repro.disasm from repro.s and repro.ld.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
OBJDUMP=${OBJDUMP:-$("$CC" -print-prog-name=objdump)}
# Copy sources into the output directory and assemble with relative names so
# the ELF STT_FILE entry (and thus the rebuilt ELF bytes) does not depend on
# the checkout path or the assembler temporary filename.
cp "$HERE/repro.s" "$OUT/repro.s"
cp "$HERE/repro.ld" "$OUT/repro.ld"
(
  cd "$OUT"
  "$CC" -march=rv64gc -mabi=lp64 -c repro.s -o repro.o
  "$CC" -march=rv64gc -mabi=lp64 -nostdlib -nostartfiles \
    -T repro.ld -o repro.elf repro.o
  "$OBJCOPY" -O binary repro.elf repro.bin
  "$OBJDUMP" -d -M no-aliases repro.elf > repro.disasm
)
