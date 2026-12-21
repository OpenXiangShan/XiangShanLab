#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:?usage: rebuild-original.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

PREFIX="${RISCV_PREFIX:-riscv64-unknown-elf-}"
for tool in gcc objcopy objdump; do
  if ! command -v "${PREFIX}${tool}" >/dev/null 2>&1; then
    echo "missing RISC-V toolchain command: ${PREFIX}${tool}" >&2
    exit 1
  fi
done

MARCH="rv64imafdc_zicsr_zifencei"
"${PREFIX}gcc" -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static \
  -Wl,--no-relax -Wl,--build-id=none \
  -c csr-misc-poc-riscv64-xs.s -o "$OUT_DIR/csr-misc-poc-riscv64-xs.o"
"${PREFIX}gcc" -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static \
  -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld "$OUT_DIR/csr-misc-poc-riscv64-xs.o" \
  -o "$OUT_DIR/csr-misc-poc-riscv64-xs.elf"

"${PREFIX}objcopy" -O binary "$OUT_DIR/csr-misc-poc-riscv64-xs.elf" \
  "$OUT_DIR/csr-misc-poc-riscv64-xs.bin"
(cd "$OUT_DIR" && "${PREFIX}objdump" -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 \
  csr-misc-poc-riscv64-xs.bin > csr-misc-poc-riscv64-xs.disasm)

sha256sum \
  "$OUT_DIR/csr-misc-poc-riscv64-xs.bin" \
  "$OUT_DIR/csr-misc-poc-riscv64-xs.elf" \
  "$OUT_DIR/csr-misc-poc-riscv64-xs.disasm"
