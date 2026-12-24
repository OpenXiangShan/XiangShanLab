#!/bin/sh
# Rebuild the issue 7212 image from the verified .s source.
# chmod +x build.sh; ./build.sh <output-dir>
set -e
cd "$(dirname "$0")"
OUT=${1:-.}
mkdir -p "$OUT"
cc() { clang-19 --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax -x assembler-with-cpp "$@"; }
stem=repro_misaligned_pbmt
cc -c -o "$OUT/$stem.o" "$stem.s"
riscv64-linux-gnu-ld -T link.ld -o "$OUT/$stem.elf" "$OUT/$stem.o"
llvm-objcopy-19 -O binary --only-section=.text.init "$OUT/$stem.elf" "$OUT/$stem.bin"
(cd "$OUT" && riscv64-unknown-elf-objdump -d "$stem.elf" > "$stem.disasm")
rm -f "$OUT/$stem.o"
