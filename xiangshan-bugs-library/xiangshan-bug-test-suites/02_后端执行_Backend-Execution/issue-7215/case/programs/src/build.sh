#!/bin/sh
# Rebuild the bare-metal images (load address 0x80000000) from the .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
for stem in repro control_valid_ram; do
  "$CC" -nostdlib -nostartfiles -static -fno-pic \
    -march=rv64gcv_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
    -Wl,-T,"$HERE/linker.ld" -Wl,-e,_start -o "$OUT/$stem.elf" "$HERE/$stem.s"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
