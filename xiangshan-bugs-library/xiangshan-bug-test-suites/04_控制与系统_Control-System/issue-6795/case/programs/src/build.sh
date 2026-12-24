#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <output-dir>" >&2
  exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="$1"
mkdir -p "$OUT_DIR"

TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
MARCH="rv64im_zicsr_zifencei"
MABI="lp64"

riscv64-unknown-elf-as -march="$MARCH" -mabi="$MABI" \
  -o "$OUT_DIR/dte-sdt-sie.o" "$SCRIPT_DIR/dte-sdt-sie.s"
riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all \
  -T "$SCRIPT_DIR/link.ld" -o "$OUT_DIR/dte-sdt-sie.elf" "$OUT_DIR/dte-sdt-sie.o"
riscv64-unknown-elf-objcopy -O binary \
  "$OUT_DIR/dte-sdt-sie.elf" "$OUT_DIR/dte-sdt-sie.bin"
(cd "$OUT_DIR" && riscv64-unknown-elf-objdump -d dte-sdt-sie.elf > dte-sdt-sie.disasm)
rm -f "$OUT_DIR/dte-sdt-sie.o"
sha256sum "$OUT_DIR/dte-sdt-sie.bin" "$OUT_DIR/dte-sdt-sie.elf" "$OUT_DIR/dte-sdt-sie.disasm"
