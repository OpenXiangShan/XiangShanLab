#!/usr/bin/env bash
# Rebuild the reconstructed ELF/BIN/DISASM images from src/<stem>.s + link.ld.
# Both original attachments are raw BIN files loaded at 0x80000000 with no original
# ELF or source; the .s files are reconstructed from the raw bytes/disassembly and
# the rebuilt BIN images must match the retained originals byte-for-byte.
set -euo pipefail
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${1:?usage: build.sh <output-dir> [stem...]}"
shift || true
OUT_DIR="$(mkdir -p "$OUT_DIR" && cd "$OUT_DIR" && pwd)"
STEMS=("${@:-cross16b_off44 cross16b_off60}")
if [ $# -eq 0 ]; then
  STEMS=(cross16b_off44 cross16b_off60)
fi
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

cp "$SRC_DIR/link.ld" "$TMP_DIR/link.ld"
for stem in "${STEMS[@]}"; do
  cp "$SRC_DIR/$stem.s" "$TMP_DIR/$stem.s"
  (
    cd "$TMP_DIR"
    "$AS" -march=rv64gc -mabi=lp64 -o "$stem.o" "$stem.s"
    "$LD" -m elf64lriscv -T link.ld -o "$stem.elf" "$stem.o"
  )
  cp "$TMP_DIR/$stem.elf" "$OUT_DIR/$stem.elf"
  (
    cd "$OUT_DIR"
    "$OBJCOPY" -O binary "$stem.elf" "$stem.bin"
    "$OBJDUMP" -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 "$stem.bin" > "$stem.disasm"
  )
  echo "rebuilt: $OUT_DIR/$stem.elf $OUT_DIR/$stem.bin $OUT_DIR/$stem.disasm"
done
