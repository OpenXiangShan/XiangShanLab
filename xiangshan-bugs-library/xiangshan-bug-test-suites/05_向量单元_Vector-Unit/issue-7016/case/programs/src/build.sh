#!/bin/sh
# Rebuild all nine vle8ff variants from the standalone .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
OBJCOPY=$(riscv64-unknown-elf-gcc -print-prog-name=objcopy)
for stem in u_inv15 u_inv8 u_inv1 u_ptr15 u_inv15_nr ctl_u_ok ctl_inv_inv ctl_u_u ctl_ok_inv; do
  riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -static \
    -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
