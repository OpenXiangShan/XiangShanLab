#!/bin/sh
# Rebuild the bare-metal image repro.bin (load address 0x80000000) from repro.s.
#
# Toolchain note: GNU assembler 2.42 (Ubuntu binutils) is required for the
# trailing .nc_text section-alignment padding to be zero-filled exactly as in
# the original attachment. Newer assemblers (e.g. binutils 2.45+) pad the tail
# with RVC NOPs, producing a different BIN tail. The link/objcopy step works
# with either xPack GNU RISC-V Embedded GCC 15.2.0 or the Simular toolchain.
#
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
AS=${AS:-riscv64-unknown-linux-gnu-as}
CC=${CC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-$("$CC" -print-prog-name=objcopy)}
ARCH="-march=rv64gc_zifencei_zicsr -mabi=lp64d"
"$AS" $ARCH "$HERE/repro.s" -o "$OUT/repro.o"
"$CC" $ARCH -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2 \
  -T "$HERE/link.ld" "$OUT/repro.o" -o "$OUT/repro.elf"
"$OBJCOPY" -O binary "$OUT/repro.elf" "$OUT/repro.bin"
