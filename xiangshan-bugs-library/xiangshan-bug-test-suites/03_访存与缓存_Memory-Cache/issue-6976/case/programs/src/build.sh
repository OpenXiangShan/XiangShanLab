#!/bin/sh
# Rebuild repro.elf/repro.bin and control.elf/control.bin from the standalone .s sources.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
OBJCOPY=$(riscv64-unknown-elf-gcc -print-prog-name=objcopy)
build() {
  stem=$1
  clang --target=riscv64-unknown-elf -march=rv64gcv -mabi=lp64d -mno-relax -c "$HERE/$stem.s" -o "$OUT/$stem.o"
  riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -static \
    -Wl,-T,"$HERE/link.ld" -Wl,-e,_start "$OUT/$stem.o" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary --only-section=.text.init "$OUT/$stem.elf" "$OUT/$stem.bin"
  rm -f "$OUT/$stem.o"
}
build repro
build control
