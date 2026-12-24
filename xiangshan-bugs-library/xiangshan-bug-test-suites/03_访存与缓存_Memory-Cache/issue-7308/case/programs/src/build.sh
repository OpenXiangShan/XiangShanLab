#!/bin/sh
# Rebuild the three bare-metal images (load address 0x80000000) from per-stem .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
CFLAGS="-x assembler-with-cpp -march=rv64gc_zicsr_zifencei_svinval_svpbmt -mabi=lp64d -mcmodel=medany -mno-relax -nostdlib -nostartfiles -ffreestanding -fno-pic -no-pie -Wl,--build-id=none -Wl,--no-relax"
for stem in sinval-port2-deadlock control-pma control-delay50; do
  "$CC" $CFLAGS -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
