#!/bin/sh
# Rebuild the issue 7027 images from the per-stem .s sources.
# chmod +x build.sh; ./build.sh <output-dir>
set -e
cd "$(dirname "$0")"
OUT=${1:-.}
mkdir -p "$OUT"
cc() { clang-19 --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax -x assembler-with-cpp "$@"; }
for stem in nc-err nc-control io-err io-control; do
  cc -c -o "$OUT/$stem.o" "$stem.s"
  riscv64-linux-gnu-ld -T link.ld -o "$OUT/$stem.elf" "$OUT/$stem.o"
  llvm-objcopy-19 -O binary --only-section=.text.init "$OUT/$stem.o" "$OUT/$stem.bin"
  riscv64-unknown-elf-objdump -d "$OUT/$stem.elf" > "$OUT/$stem.disasm"
  rm -f "$OUT/$stem.o"
done
