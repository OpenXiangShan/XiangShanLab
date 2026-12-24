#!/bin/sh
# Rebuild the two bare-metal reproducers (load address 0x80000000) from per-stem .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
OUT=$(CDPATH= cd -- "$OUT" && pwd)
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
OBJDUMP=${OBJDUMP:-$("$CC" -print-prog-name=objdump)}
CFLAGS="-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -nostdlib -nostartfiles -static -fno-pic"
for stem in s1_vse32_single_elem1_mret s2_vle32_single_elem1_mret; do
  "$CC" $CFLAGS -c "$HERE/$stem.s" -o "$OUT/$stem.o"
  "$CC" $CFLAGS -Wl,-T,"$HERE/link.ld" -Wl,-e,_start "$OUT/$stem.o" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
  rm -f "$OUT/$stem.o"
  (cd "$OUT" && "$OBJDUMP" -d "$stem.elf" > "$stem.disasm")
done
