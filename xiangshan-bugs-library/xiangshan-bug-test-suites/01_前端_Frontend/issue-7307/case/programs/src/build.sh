#!/bin/sh
# Rebuild the three bare-metal images (load address 0x80000000) from the .s sources.
# Each .s keeps its control-selection macro at the top; -x assembler-with-cpp enables it.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
CFLAGS="-march=rv64gc_h_zicsr_zifencei_svinval -mabi=lp64d -mcmodel=medany -mno-relax -nostdlib -nostartfiles -ffreestanding -fno-pic -no-pie -Wl,--build-id=none -Wl,--no-relax"
for stem in sinval-prefetchi-deadlock control-sfence control-no-gpf; do
  "$CC" -x assembler-with-cpp $CFLAGS \
    -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
done
