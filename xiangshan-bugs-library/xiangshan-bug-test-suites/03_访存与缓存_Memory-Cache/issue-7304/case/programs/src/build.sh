#!/bin/sh
# Rebuild the two bare-metal images (load address 0x80000000) from the .s sources.
# The .s sources keep the original C-preprocessor macros; -x assembler-with-cpp enables them.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
CLANG=${CLANG:-clang}
LD=${LD:-riscv64-unknown-linux-gnu-ld}
OBJCOPY=${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}
OBJDUMP=${OBJDUMP:-riscv64-unknown-elf-objdump}
ASFLAGS="--target=riscv64-unknown-elf -march=rv64gcv_zicboz -mabi=lp64d -mno-relax"
mkdir -p "$OUT"
for stem in btot-lost-store control-noprobe; do
  "$CLANG" $ASFLAGS -x assembler-with-cpp -c "$HERE/$stem.s" -o "$OUT/$stem.o"
  "$LD" -T "$HERE/link.ld" "$OUT/$stem.o" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary --only-section=.text.init "$OUT/$stem.elf" "$OUT/$stem.bin"
  "$OBJDUMP" -d "$OUT/$stem.elf" > "$OUT/$stem.disasm"
  rm -f "$OUT/$stem.o"
done
