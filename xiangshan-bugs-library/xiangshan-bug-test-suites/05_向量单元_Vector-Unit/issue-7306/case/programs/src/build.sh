#!/bin/sh
# Rebuild the three bare-metal images (load address 0x80000000) from the .s sources.
# Each .s fixes the original build macros (GPF_ELEM/N_YOUNG/MUL_N) at the top;
# -x assembler-with-cpp enables them.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
CFLAGS="-march=rv64gcv_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2"
for stem in vload-need-gpa-livelock control-elem3 control-no-young; do
  "$CC" $CFLAGS -x assembler-with-cpp -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
