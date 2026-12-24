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
OBJCOPY="${TOOL_DIR}/riscv64-unknown-elf-objcopy"
OBJDUMP="${TOOL_DIR}/riscv64-unknown-elf-objdump"

build_one() {
  local stem="$1"
  shift
  "$GCC" \
    -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
    -nostdlib -nostartfiles -static \
    -x assembler-with-cpp \
    "$@" \
    -T "$SRC_DIR/link.ld" \
    "$SRC_DIR/$stem.s" \
    -o "$OUT_DIR/$stem.elf"
  "$OBJCOPY" -O binary "$OUT_DIR/$stem.elf" "$OUT_DIR/$stem.bin"
  "$OBJDUMP" -d -M no-aliases,numeric "$OUT_DIR/$stem.elf" > "$OUT_DIR/$stem.disasm"
}

build_one hgpf_v4_m  -DVAR=4
build_one hgpf_v5_m  -DVAR=5
build_one hgpf_v4_hs -DVAR=4 -DDELEG
build_one hgpf_v5_hs -DVAR=5 -DDELEG
