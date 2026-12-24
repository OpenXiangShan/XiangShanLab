#!/bin/sh
# Rebuild issue-7252 bare-metal images (load address 0x80000000) from the .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
CFLAGS="-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -nostdlib -nostartfiles"
for stem in mcontrol6_spurious_victim_ld ctrl_no_trigger_match; do
  "$CC" $CFLAGS -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
