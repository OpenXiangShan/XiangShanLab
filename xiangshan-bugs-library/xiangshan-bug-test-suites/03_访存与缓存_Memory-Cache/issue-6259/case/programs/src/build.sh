#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV_NONE_ELF_TOOLCHAIN:-/nfs/home/yaoliping/.local/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin}"
export PATH="$TOOLCHAIN:$PATH"
MARCH="rv64imafdc_zicsr_zifencei"
riscv-none-elf-gcc -march="$MARCH" -mabi=lp64d \
  -c bug-6126-hlv-spvp-pmp-riscv64-xs.s \
  -o "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.o"
riscv-none-elf-gcc -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static \
  -Wl,--no-relax -Wl,--build-id=none -Wl,--no-warn-rwx-segments \
  -T link.ld "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.o" \
  -o "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.elf"
riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents \
  -O binary "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.elf" \
  "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.bin"
sha256sum "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.bin" "$OUT_DIR/bug-6126-hlv-spvp-pmp-riscv64-xs.elf"
