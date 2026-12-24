#!/bin/sh
# Rebuild the three bare-metal images (load address 0x80000000) from the .s sources.
# The .s sources keep the original C-preprocessor macros; -x assembler-with-cpp enables them.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CLANG=${CLANG:-clang-19}
RVLD=${RVLD:-riscv64-linux-gnu-ld}
OBJCOPY=${OBJCOPY:-llvm-objcopy-19}
for stem in repro_ld repro_st control; do
  "$CLANG" --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax \
    -x assembler-with-cpp -c "$HERE/$stem.s" -o "$OUT/$stem.o"
  "$RVLD" -m elf64lriscv -Ttext=0x80000000 -e _start --no-relax -o "$OUT/$stem.elf" "$OUT/$stem.o"
  "$OBJCOPY" -O binary --only-section=.text "$OUT/$stem.elf" "$OUT/$stem.bin"
  rm -f "$OUT/$stem.o"
done
