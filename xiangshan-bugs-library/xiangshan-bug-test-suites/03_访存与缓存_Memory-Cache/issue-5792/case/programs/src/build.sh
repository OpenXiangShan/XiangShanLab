#!/bin/sh
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
OBJDUMP=${OBJDUMP:-$("$CC" -print-prog-name=objdump)}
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
