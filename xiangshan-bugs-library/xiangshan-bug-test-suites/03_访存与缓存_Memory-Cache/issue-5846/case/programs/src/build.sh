#!/usr/bin/env bash
# Rebuild test.elf / test.bin / test.disasm from test.s + test.ld.
# The original archive provides test.elf/test.bin/test.disasm; test.s and
# test.ld reconstruct the program layout and instruction stream so that the
# rebuilt BIN matches the archived BIN byte-for-byte. Rebuilt ELF metadata
# (section layout/attributes/symbol table) differs from the older archived
# ELF and is NOT expected to be byte-identical; see case/programs/programs.json.
set -euo pipefail
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${1:?usage: build.sh <output-dir>}"
OUT_DIR="$(mkdir -p "$OUT_DIR" && cd "$OUT_DIR" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

find_tool() {
  local name="$1" cand
  if [ -n "${RISCV_TOOLCHAIN_BIN:-}" ] && [ -x "${RISCV_TOOLCHAIN_BIN}/riscv-none-elf-${name}" ]; then
    printf '%s\n' "${RISCV_TOOLCHAIN_BIN}/riscv-none-elf-${name}"
    return 0
  fi
  if command -v "riscv-none-elf-${name}" >/dev/null 2>&1; then
    command -v "riscv-none-elf-${name}"
    return 0
  fi
  if command -v "riscv64-unknown-elf-${name}" >/dev/null 2>&1; then
    command -v "riscv64-unknown-elf-${name}"
    return 0
  fi
  for cand in "$HOME"/.local/xPacks/riscv-none-elf-gcc/*/bin/riscv-none-elf-"$name"; do
    if [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  echo "error: cannot find riscv-none-elf-${name} (set RISCV_TOOLCHAIN_BIN)" >&2
  return 1
}

AS="$(find_tool as)"
LD="$(find_tool ld)"
OBJCOPY="$(find_tool objcopy)"
OBJDUMP="$(find_tool objdump)"

cp "$SRC_DIR/test.s" "$TMP_DIR/test.s"
cp "$SRC_DIR/test.ld" "$TMP_DIR/test.ld"
(
  cd "$TMP_DIR"
  "$AS" -march=rv64gcv_zicbop_zicsr_zifencei_zmmul -mabi=lp64 -o test.o test.s
  "$LD" -m elf64lriscv -T test.ld -o test.elf test.o
)
cp "$TMP_DIR/test.elf" "$OUT_DIR/test.elf"
(
  cd "$OUT_DIR"
  "$OBJCOPY" -O binary test.elf test.bin
  "$OBJDUMP" -d test.elf > test.disasm
)
echo "rebuilt: $OUT_DIR/test.elf $OUT_DIR/test.bin $OUT_DIR/test.disasm"
