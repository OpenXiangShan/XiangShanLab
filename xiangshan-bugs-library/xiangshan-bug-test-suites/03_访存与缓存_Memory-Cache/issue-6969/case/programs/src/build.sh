#!/bin/sh
# Rebuild the reconstructed ELFs/BINs from the lossless .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
OBJCOPY=$(riscv64-unknown-elf-gcc -print-prog-name=objcopy)
for stem in bcv-d0 bcv-d1 bcv-d2 bcv-u1; do
  riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -nostdlib -nostartfiles -static \
    -Wl,-T,"$HERE/link.ld" -Wl,-e,_start "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
