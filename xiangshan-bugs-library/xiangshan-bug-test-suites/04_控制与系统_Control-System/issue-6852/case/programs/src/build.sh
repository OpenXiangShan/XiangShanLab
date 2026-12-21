#!/bin/sh
set -eu

OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"

PREFIX=${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-riscv64-unknown-elf}
OBJCOPY=$("${PREFIX}-gcc" -print-prog-name=objcopy)

"${PREFIX}-gcc" -x assembler-with-cpp -march=rv64gc_zicsr_zicntr -mabi=lp64 -nostdlib -nostartfiles -static -fno-pic \
  -Wl,-T,"$HERE/link.ld" -Wl,-e,_start -o "$OUT/instret.elf" "$HERE/instret.s"
"$OBJCOPY" -O binary "$OUT/instret.elf" "$OUT/instret.bin"
