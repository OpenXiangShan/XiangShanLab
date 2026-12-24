#!/usr/bin/env bash
set -euo pipefail
# Rebuild the issue-7185 self-check program from source.
# Usage: build.sh <output-dir>
OUT="${1:?usage: build.sh <output-dir>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLCHAIN="${RISCV_TOOLCHAIN:-riscv64-unknown-elf}"
CC="${CLANG_19:-clang-19}"
OBJCOPY="${LLVM_OBJCOPY_19:-llvm-objcopy-19}"
if [ -d "${TOOLCHAIN:-}" ]; then
  LD="$TOOLCHAIN/riscv64-unknown-elf-ld"
  OBJDUMP="$TOOLCHAIN/riscv64-unknown-elf-objdump"
else
  LD="${LD_RISCV:-riscv64-unknown-elf-ld}"
  OBJDUMP="${OBJDUMP_RISCV:-riscv64-unknown-elf-objdump}"
fi
stem="branchunit_fault_selfcheck"
mkdir -p "$OUT/bin" "$OUT/elf" "$OUT/disasm"
"$CC" --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax -x assembler-with-cpp -c -o "$OUT/$stem.o" "$HERE/$stem.s"
"$LD" -m elf64lriscv -T "$HERE/link.ld" -e _start -o "$OUT/elf/$stem.elf" "$OUT/$stem.o"
"$OBJCOPY" -O binary --only-section=.text.init "$OUT/elf/$stem.elf" "$OUT/bin/$stem.bin"
"$OBJDUMP" -d "$OUT/elf/$stem.elf" > "$OUT/disasm/$stem.disasm"
rm -f "$OUT/$stem.o"
