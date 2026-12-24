#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <output-dir>" >&2
  exit 2
fi

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="$1"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

GCC="${RISCV64_UNKNOWN_ELF_GCC:-$(command -v riscv64-unknown-elf-gcc || true)}"
if [[ -z "$GCC" || ! -x "$GCC" ]]; then
  echo "riscv64-unknown-elf-gcc not found; set RISCV64_UNKNOWN_ELF_GCC" >&2
  exit 1
fi

TOOL_DIR="$(cd "$(dirname "$(readlink -f "$GCC")")" && pwd)"
find_tool() {
  local name="$1"
  shift
  local candidate
  for candidate in "$@"; do
    if [[ -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
    if command -v "$candidate" >/dev/null 2>&1; then
      command -v "$candidate"
      return 0
    fi
  done
  return 1
}

OBJCOPY="$(find_tool objcopy \
  "$TOOL_DIR/riscv-none-elf-objcopy" \
  "$TOOL_DIR/riscv64-unknown-elf-objcopy" \
  riscv64-unknown-elf-objcopy \
  llvm-objcopy \
  objcopy)"
OBJDUMP="$(find_tool objdump \
  "$TOOL_DIR/riscv-none-elf-objdump" \
  "$TOOL_DIR/riscv64-unknown-elf-objdump" \
  riscv64-unknown-elf-objdump \
  llvm-objdump \
  objdump)"

cd "$SRC_DIR"
"$GCC" \
  -march=rv64gcv -mabi=lp64d \
  -nostdlib -nostartfiles \
  -c repro_imsic_vstopei_claim_broadcast.s \
  -o "$OUT_DIR/repro_imsic_vstopei_claim_broadcast.o"
"$GCC" \
  -march=rv64gcv -mabi=lp64d \
  -nostdlib -nostartfiles -Wl,--no-relax \
  -T link.ld \
  -o "$OUT_DIR/repro_imsic_vstopei_claim_broadcast.elf" \
  "$OUT_DIR/repro_imsic_vstopei_claim_broadcast.o"
"$OBJCOPY" -O binary \
  "$OUT_DIR/repro_imsic_vstopei_claim_broadcast.elf" \
  "$OUT_DIR/repro_imsic_vstopei_claim_broadcast.bin"
(
  cd "$OUT_DIR"
  "$OBJDUMP" -d -M no-aliases,numeric repro_imsic_vstopei_claim_broadcast.elf > repro_imsic_vstopei_claim_broadcast.disasm
)
