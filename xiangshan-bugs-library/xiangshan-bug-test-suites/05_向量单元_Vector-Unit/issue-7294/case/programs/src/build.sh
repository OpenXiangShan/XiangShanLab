#!/bin/sh
# Rebuild the four bare-metal reproducers (load address 0x80000000) from per-stem .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
OUT=$(CDPATH= cd -- "$OUT" && pwd)
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
OBJDUMP=${OBJDUMP:-$("$CC" -print-prog-name=objdump)}
CFLAGS="-march=rv64gcv -mabi=lp64d -O2 -nostdlib -nostartfiles"
for stem in vse32_pmp_af_elem0_trig_elem1 vle32_pmp_af_elem0_trig_elem1 vse32_sv39_pf_elem1_trig_elem2 vle32_sv39_pf_elem1_trig_elem2; do
  "$CC" $CFLAGS -c "$HERE/$stem.s" -o "$OUT/$stem.o"
  "$CC" $CFLAGS -T "$HERE/link.ld" "$OUT/$stem.o" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
  rm -f "$OUT/$stem.o"
  (cd "$OUT" && "$OBJDUMP" -d "$stem.elf" > "$stem.disasm")
done
