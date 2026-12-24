#!/usr/bin/env bash
set -euo pipefail
# Rebuild the two minimal reproducers from assembly.
# Usage: build.sh <output-dir>
OUT="${1:?usage: build.sh <output-dir>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLCHAIN="${RISCV_TOOLCHAIN:-$HOME/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
CC="$TOOLCHAIN/riscv64-unknown-elf-gcc"
OBJDUMP="$TOOLCHAIN/riscv64-unknown-elf-objdump"
OBJCOPY="$TOOLCHAIN/riscv64-unknown-elf-objcopy"
mkdir -p "$OUT/bin" "$OUT/elf" "$OUT/disasm"
for stem in repro_ld_cross16b_eq repro_vst_cross16b_eq; do
  "$CC" -nostdlib -nostartfiles -static -fno-pic \
    -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
    -Wl,-T,"$HERE/link.ld" -Wl,-e,_start \
    -o "$OUT/elf/$stem.elf" "$HERE/$stem.s"
  "$OBJCOPY" -O binary "$OUT/elf/$stem.elf" "$OUT/bin/$stem.bin"
  "$OBJDUMP" -d "$OUT/elf/$stem.elf" > "$OUT/disasm/$stem.disasm"
done
