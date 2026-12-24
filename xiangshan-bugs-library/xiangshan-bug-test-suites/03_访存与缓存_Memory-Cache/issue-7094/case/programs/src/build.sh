#!/usr/bin/env bash
set -euo pipefail
# Rebuild both issue-7094 raw images from the attached assembly source.
# Usage: build.sh <output-dir>
OUT="${1:?usage: build.sh <output-dir>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLCHAIN="${RISCV_TOOLCHAIN:-$HOME/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
CC="${CLANG_19:-clang-19}"
OBJCOPY="${LLVM_OBJCOPY_19:-llvm-objcopy-19}"
LD="$TOOLCHAIN/riscv64-unknown-elf-ld"
OBJDUMP="$TOOLCHAIN/riscv64-unknown-elf-objdump"
mkdir -p "$OUT/bin" "$OUT/elf" "$OUT/disasm"
for spec in "raw-age-wrap:" "raw-control:-DCONTROL"; do
  stem="${spec%%:*}"
  define="${spec#*:}"
  src="$HERE/$stem.s"
  cc_args=(--target=riscv64-unknown-elf -march=rv64gcv -mabi=lp64d -mno-relax -x assembler-with-cpp -c)
  if [ -n "$define" ]; then cc_args+=("$define"); fi
  "$CC" "${cc_args[@]}" -o "$OUT/$stem.o" "$src"
  "$LD" -m elf64lriscv -T "$HERE/link.ld" -e _start -o "$OUT/elf/$stem.elf" "$OUT/$stem.o"
  "$OBJCOPY" -O binary --only-section=.text.init "$OUT/elf/$stem.elf" "$OUT/bin/$stem.bin"
  (cd "$OUT" && "$OBJDUMP" -d "elf/$stem.elf") > "$OUT/disasm/$stem.disasm"
  rm -f "$OUT/$stem.o"
done
