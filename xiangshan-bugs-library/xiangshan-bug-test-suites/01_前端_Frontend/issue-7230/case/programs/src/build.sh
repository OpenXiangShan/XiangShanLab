#!/usr/bin/env bash
# Rebuild IFUNCTV01/02/03 ELF+BIN from the reconstructed assembly sources.
# Usage: RISCV_TOOLCHAIN_PREFIX=/path/to/riscv64-unknown-elf- bash build.sh [out-dir]
set -euo pipefail
cd "$(dirname "$0")"

PREFIX="${RISCV_TOOLCHAIN_PREFIX:-riscv64-unknown-elf-}"
OUT_DIR="${1:-rebuild}"
mkdir -p "$OUT_DIR"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

for stem in IFUNCTV01 IFUNCTV02 IFUNCTV03; do
  "${PREFIX}as" -march=rv64g_zifencei -o "$TMP_DIR/$stem.o" "$stem.s"
  python3 build_elf.py "$TMP_DIR/$stem.o" "$OUT_DIR/$stem.elf"
  "${PREFIX}objcopy" -O binary "$OUT_DIR/$stem.elf" "$OUT_DIR/$stem.bin"
done
