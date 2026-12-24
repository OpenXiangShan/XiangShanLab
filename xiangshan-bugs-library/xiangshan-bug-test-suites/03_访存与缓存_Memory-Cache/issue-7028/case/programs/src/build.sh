#!/bin/sh
# Rebuild all four smb-crosspage-flush images (load address 0x80000000) from src/.
# Original issue build.sh used riscv64-linux-gnu-gcc 14.2.0; Ubuntu 13.3.0 + binutils 2.42
# also reproduces all four BINs byte-for-byte.
# Explicit `-c -o <stem>.o` keeps gcc from embedding a random temporary object name in the
# ELF FILE symbol, so both ELF and BIN are deterministic.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../out}"
mkdir -p "$out"
CC="${RISCV_CC:-/usr/bin/riscv64-linux-gnu-gcc}"
OBJCOPY="${RISCV_OBJCOPY:-/usr/bin/riscv64-linux-gnu-objcopy}"
for t in smbs2_ncbr smbs2_nc48br smbs2_ncnb smbs2_cbr; do
  "$CC" -x assembler-with-cpp -march=rv64gcv_h_zicboz -mabi=lp64d -nostdlib -nostartfiles -fno-pic -I"$here" \
    -c "$here/$t.s" -o "$out/$t.o"
  "$CC" -march=rv64gcv_h_zicboz -mabi=lp64d -nostdlib -nostartfiles -static -no-pie -fno-pic \
    -Wl,-N -Wl,-Ttext=0x80000000 -Wl,--build-id=none -o "$out/$t.elf" "$out/$t.o"
  "$OBJCOPY" -O binary "$out/$t.elf" "$out/$t.bin"
  rm -f "$out/$t.o"
done
sha256sum "$out"/*.bin
