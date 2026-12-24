#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
STEM=fof_debug_trigger
riscv64-unknown-elf-gcc \
  -march=rv64gcv_zicsr_zifencei -mabi=lp64d \
  -nostdlib -nostartfiles -static -Wl,--build-id=none -Wl,--no-relax \
  -Wl,-T,link.ld -o "$OUT_DIR/$STEM.elf" "$STEM.s"
riscv64-unknown-elf-objcopy -O binary \
  "$OUT_DIR/$STEM.elf" "$OUT_DIR/$STEM.bin"
riscv64-unknown-elf-objdump -d -M no-aliases \
  "$OUT_DIR/$STEM.elf" > "$OUT_DIR/$STEM.disasm"
sha256sum "$OUT_DIR/$STEM.bin" "$OUT_DIR/$STEM.elf" "$OUT_DIR/$STEM.disasm"
