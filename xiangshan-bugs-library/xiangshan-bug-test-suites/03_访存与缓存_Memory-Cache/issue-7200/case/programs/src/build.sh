#!/usr/bin/env bash
set -euo pipefail
# Rebuild probe.bin byte-for-byte from the reconstructed probe.s.
# Thread-safe: writes only into the directory given as $1 (default ./rebuild).
SRC_DIR=$(cd "$(dirname "$0")" && pwd)
OUT_DIR=${1:-"$PWD/rebuild"}
if [ -d /nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin ]; then
  TC=/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin/riscv64-unknown-elf-
else
  TC=${RISCV_TOOLCHAIN_PREFIX:-riscv64-unknown-elf-}
fi
mkdir -p "$OUT_DIR"
cp "$SRC_DIR/probe.s" "$SRC_DIR/link.ld" "$OUT_DIR/"
cd "$OUT_DIR"
"${TC}gcc" -march=rv64ima -mabi=lp64 -mcmodel=medany -mno-relax -c probe.s -o probe.o
"${TC}gcc" -march=rv64ima -mabi=lp64 -mcmodel=medany -nostdlib -nostartfiles -static \
  -Wl,--build-id=none -Wl,--no-relax -Wl,-T,link.ld probe.o -o probe.elf
"${TC}objcopy" -O binary probe.elf probe.bin
"${TC}objdump" -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 probe.bin > probe.disasm
sha256sum probe.elf probe.bin probe.disasm
