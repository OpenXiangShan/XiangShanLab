#!/bin/sh
# Rebuild the four bare-metal images (load address 0x80000000) from the .s sources.
# Each .s carries the preprocessor #define selecting its variant, so -x assembler-with-cpp is used.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
CFLAGS="-march=rv64gc_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2"
for stem in prefetch-nc-dram prefetch-nc-mmio control-io-dram control-io-mmio; do
  "$CC" -x assembler-with-cpp $CFLAGS -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
