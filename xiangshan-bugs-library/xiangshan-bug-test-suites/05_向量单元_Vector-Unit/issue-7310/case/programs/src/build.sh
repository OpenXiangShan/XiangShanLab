#!/bin/sh
# Rebuild the two bare-metal images (load address 0x80000000) from the .s sources.
# The .s sources keep the original C-preprocessor macros; -x assembler-with-cpp enables them.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
for stem in vleff-stale-mtval2 control-no-vleff; do
  "$CC" -x assembler-with-cpp -march=rv64gcv_h -mabi=lp64d -nostdlib -nostartfiles \
    -ffreestanding -static -no-pie -fno-pic -Wl,--build-id=none -Wl,-n \
    -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
