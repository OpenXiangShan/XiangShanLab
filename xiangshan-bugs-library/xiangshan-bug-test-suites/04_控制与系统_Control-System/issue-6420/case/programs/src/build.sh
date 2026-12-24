#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
STEM=cbo_trigger_match
riscv64-unknown-elf-gcc \
  -march=rv64imafdc_zicsr_zifencei_zicboz_zicbom -I . -mabi=lp64d \
  -c -o "$OUT_DIR/$STEM.o" "$STEM.s"
riscv64-unknown-elf-gcc \
  -mabi=lp64d -nostdlib -nostartfiles -static \
  -Wl,--build-id=none -Wl,--no-relax \
  -T link.ld -o "$OUT_DIR/$STEM.elf" "$OUT_DIR/$STEM.o"
rm -f "$OUT_DIR/$STEM.o"
riscv64-unknown-elf-objcopy -O binary \
  "$OUT_DIR/$STEM.elf" "$OUT_DIR/$STEM.bin"
( cd "$OUT_DIR" && riscv64-unknown-elf-objdump -d "$STEM.elf" > "$STEM.disasm" )
sha256sum "$OUT_DIR/$STEM.bin" "$OUT_DIR/$STEM.elf" "$OUT_DIR/$STEM.disasm"
