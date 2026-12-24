#!/bin/sh
# Rebuild h5_0/h5_1/h5_2 ELF and BIN from the verified sources in this directory.
# Usage: build.sh [output-dir]   (default: ../elf and ../bin)
set -eu
H=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
P=$(CDPATH= cd -- "$H/.." && pwd)
OUT=${1:-$P}
PFX=${RISCV_PREFIX:-riscv64-unknown-elf-}
mkdir -p "$OUT/elf" "$OUT/bin" "$OUT/disasm"
for v in 0 1 2; do
  "${PFX}gcc" -x assembler-with-cpp -march=rv64gc -mabi=lp64d -mcmodel=medany \
    -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none \
    -I"$H" -T "$H/link.ld" -o "$OUT/elf/h5_$v.elf" "$H/h5_$v.s"
  "${PFX}objcopy" -O binary "$OUT/elf/h5_$v.elf" "$OUT/bin/h5_$v.bin"
  "${PFX}objdump" -d "$OUT/elf/h5_$v.elf" > "$OUT/disasm/h5_$v.disasm"
done
