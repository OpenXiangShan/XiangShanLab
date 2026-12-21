#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV_NONE_ELF_TOOLCHAIN:-/nfs/home/yaoliping/.local/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin}"
export PATH="$TOOLCHAIN:$PATH"
MARCH="rv64imafdc_zicsr_zifencei_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh_zkr_zksed_zksh_zkt"
riscv-none-elf-gcc -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static \
  -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld hlvx-pma-xperm-riscv64-xs.s \
  -o "$OUT_DIR/hlvx-pma-xperm-riscv64-xs.elf"
riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents \
  -O binary "$OUT_DIR/hlvx-pma-xperm-riscv64-xs.elf" \
  "$OUT_DIR/hlvx-pma-xperm-riscv64-xs.bin"
sha256sum "$OUT_DIR/hlvx-pma-xperm-riscv64-xs.bin" "$OUT_DIR/hlvx-pma-xperm-riscv64-xs.elf"
