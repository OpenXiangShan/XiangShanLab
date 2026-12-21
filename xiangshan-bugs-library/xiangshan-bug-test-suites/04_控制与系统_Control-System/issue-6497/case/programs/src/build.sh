#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"

if [[ -n "${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-}" ]]; then
  export PATH="$RISCV64_UNKNOWN_ELF_TOOLCHAIN:$PATH"
fi

CC="${RISCV64_UNKNOWN_ELF_GCC:-riscv64-unknown-elf-gcc}"
if ! command -v "$CC" >/dev/null 2>&1; then
  echo "$CC not found; set RISCV64_UNKNOWN_ELF_TOOLCHAIN" >&2
  exit 1
fi

OBJCOPY="${RISCV64_UNKNOWN_ELF_OBJCOPY:-}"
if [[ -z "$OBJCOPY" ]]; then
  for candidate in riscv64-unknown-elf-objcopy riscv-none-elf-objcopy; do
    if command -v "$candidate" >/dev/null 2>&1; then
      OBJCOPY="$candidate"
      break
    fi
  done
fi
if [[ -z "$OBJCOPY" ]]; then
  CC_PATH="$(command -v "$CC")"
  CC_REAL="$(readlink -f "$CC_PATH" 2>/dev/null || printf '%s' "$CC_PATH")"
  CC_DIR="$(dirname "$CC_REAL")"
  for candidate in riscv-none-elf-objcopy riscv64-unknown-elf-objcopy; do
    if [[ -x "$CC_DIR/$candidate" ]]; then
      OBJCOPY="$CC_DIR/$candidate"
      break
    fi
  done
fi
if [[ -z "$OBJCOPY" ]]; then
  echo "RISC-V objcopy not found; set RISCV64_UNKNOWN_ELF_OBJCOPY" >&2
  exit 1
fi

MARCH="rv64imafdc_zicsr_zifencei"
"$CC" -march="$MARCH" -mabi=lp64d \
  -nostdlib -static -no-pie -mno-relax -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld lcofip-lost-poc-riscv64-xs.s -o "$OUT_DIR/lcofip-lost-poc-riscv64-xs.elf"
"$OBJCOPY" -O binary "$OUT_DIR/lcofip-lost-poc-riscv64-xs.elf" "$OUT_DIR/lcofip-lost-poc-riscv64-xs.bin"
sha256sum "$OUT_DIR/lcofip-lost-poc-riscv64-xs.bin" "$OUT_DIR/lcofip-lost-poc-riscv64-xs.elf"
