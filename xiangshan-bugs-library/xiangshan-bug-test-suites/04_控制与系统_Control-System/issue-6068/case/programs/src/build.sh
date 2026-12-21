#!/usr/bin/env bash
set -euo pipefail

# Rebuild the attached PoC's exact raw image from the reconstructed assembly.
# The original attached C/entry.S were compiled in an isolated copy with:
#   AM_HOME=/nfs/home/yaoliping/xs-env/nexus-am ARCH=riscv64-xs \
#   make CROSS_COMPILE=/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin/riscv64-unknown-elf- -j8
# That build produced aia-wfi-vstopi-poc-riscv64-xs.bin with SHA256
# 285fd7a49fb042afd90468c31e8ce218bdb803d9a265575aa8b70ae91fd0c0fc.

SRC_DIR=$(cd "$(dirname "$0")" && pwd)
OUT_DIR=${1:-"$PWD/rebuild"}
TC=${RISCV_TOOLCHAIN_PREFIX:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin/riscv64-unknown-elf-}
MARCH=rv64gcv_zba_zbb_zbc_zbs_zbkb_zbkc_zbkx_zknd_zkne_zknh_zkr_zksed_zksh_zkt

mkdir -p "$OUT_DIR"
cp "$SRC_DIR/aia-wfi-vstopi-poc.s" "$SRC_DIR/link.ld" "$OUT_DIR/"
cd "$OUT_DIR"

"${TC}gcc" -march="$MARCH" -mabi=lp64d -c \
  aia-wfi-vstopi-poc.s -o aia-wfi-vstopi-poc.o
"${TC}gcc" -march="$MARCH" -mabi=lp64d -nostdlib -nostartfiles -static \
  -Wl,--build-id=none -Wl,--no-relax -Wl,-T,link.ld \
  aia-wfi-vstopi-poc.o -o aia-wfi-vstopi-poc.elf
"${TC}objcopy" -S --set-section-flags .bss=alloc,contents -O binary \
  aia-wfi-vstopi-poc.elf aia-wfi-vstopi-poc.bin
"${TC}objdump" -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 \
  aia-wfi-vstopi-poc.bin > aia-wfi-vstopi-poc.disasm

sha256sum aia-wfi-vstopi-poc.elf aia-wfi-vstopi-poc.bin aia-wfi-vstopi-poc.disasm
