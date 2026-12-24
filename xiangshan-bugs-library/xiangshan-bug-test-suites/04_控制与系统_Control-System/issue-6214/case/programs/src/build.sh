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

for stem in pm-load-trigger-len16 trigger-control-untagged; do
  riscv64-unknown-elf-as -march="$MARCH" -mabi="$MABI" \
    -o "$OUT_DIR/$stem.o" "$SCRIPT_DIR/$stem.s"
  riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all \
    -T "$SCRIPT_DIR/link.ld" -o "$OUT_DIR/$stem.elf" "$OUT_DIR/$stem.o"
  riscv64-unknown-elf-objcopy -O binary \
    "$OUT_DIR/$stem.elf" "$OUT_DIR/$stem.bin"
  (cd "$OUT_DIR" && riscv64-unknown-elf-objdump -d "$stem.elf" > "$stem.disasm")
  rm -f "$OUT_DIR/$stem.o"
  sha256sum "$OUT_DIR/$stem.bin" "$OUT_DIR/$stem.elf" "$OUT_DIR/$stem.disasm"
done
