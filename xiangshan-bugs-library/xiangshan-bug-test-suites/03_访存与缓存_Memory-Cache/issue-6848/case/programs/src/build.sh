#!/bin/sh
set -eu

OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"

PREFIX=${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-riscv64-unknown-elf}
OBJCOPY=$("${PREFIX}-gcc" -print-prog-name=objcopy)

"${PREFIX}-gcc" -march=rv64imac_zicsr_zifencei_h -mabi=lp64 -nostdlib -nostartfiles -static -fno-pic \
  -Wl,-T,"$HERE/link.ld" -Wl,-e,_start -o "$OUT/mm007f1b.elf" "$HERE/mm007f1b.s"
"$OBJCOPY" -O binary "$OUT/mm007f1b.elf" "$OUT/mm007f1b.bin"
