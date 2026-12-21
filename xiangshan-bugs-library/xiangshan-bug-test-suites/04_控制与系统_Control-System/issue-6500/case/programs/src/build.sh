#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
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
  -c wfi-ld-min.s -o "$OUT_DIR/wfi-ld-min.o"
"${PREFIX}gcc" -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static \
  -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld "$OUT_DIR/wfi-ld-min.o" \
  -o "$OUT_DIR/wfi-ld-min.elf"

"${PREFIX}objcopy" -O binary "$OUT_DIR/wfi-ld-min.elf" "$OUT_DIR/wfi-ld-min.bin"
(cd "$OUT_DIR" && "${PREFIX}objdump" -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 \
  wfi-ld-min.bin > wfi-ld-min.disasm)

sha256sum "$OUT_DIR/wfi-ld-min.bin" "$OUT_DIR/wfi-ld-min.elf" "$OUT_DIR/wfi-ld-min.disasm"
