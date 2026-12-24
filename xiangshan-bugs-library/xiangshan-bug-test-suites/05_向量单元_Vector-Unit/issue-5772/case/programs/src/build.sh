#!/usr/bin/env bash
# Rebuild vmv4r_illInstr.bin / .elf / .disasm from vmv4r_illInstr.s.
# Usage: [TOOLCHAIN_BIN=/path/to/rt-gcc/bin] bash build.sh [output-dir]
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$SCRIPT_DIR/../..}"
STEM=vmv4r_illInstr
PREFIX="${TOOLCHAIN_BIN:+$TOOLCHAIN_BIN/}riscv64-unknown-elf-"
MARCH="rv64imafdcv_zicsr_zifencei_zfh_zfhmin_zba_zbb_zbc_zbs_zbkb_zbkx_zvbb_zvbc_zvkg_zvkned_zvknha_zvksed_zvksh"
mkdir -p "$OUT"
"${PREFIX}gcc" -march="$MARCH" -mabi=lp64d -c "$SCRIPT_DIR/$STEM.s" -o "$OUT/$STEM.o"
"${PREFIX}ld" -m elf64lriscv -T "$SCRIPT_DIR/$STEM.ld" "$OUT/$STEM.o" -o "$OUT/$STEM.elf"
"${PREFIX}objcopy" -O binary "$OUT/$STEM.elf" "$OUT/$STEM.bin"
(cd "$OUT" && "${PREFIX}objdump" -d "$STEM.elf" > "$STEM.disasm")
rm -f "$OUT/$STEM.o"
