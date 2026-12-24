#!/usr/bin/env bash
# Rebuild program.elf/program.bin/program.disasm from program.s + program.ld.
# The GNU AS 2.42 DWARF strings in the original archive record the original
# absolute source layout; -fdebug-prefix-map reproduces them byte-for-byte
# from an isolated temporary directory without writing outside <output-dir>.
set -euo pipefail
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${1:?usage: build.sh <output-dir>}"
OUT_DIR="$(mkdir -p "$OUT_DIR" && cd "$OUT_DIR" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
ORIG_ROOT="/home/yanming/projects/projects/riscv_fuzz_test-f10b457-rvv-float-block"
REL_PATH="exp/xiangshan-difftest-10h-20260419/bug-report/case_000079/candidate_03_tail_window"
mkdir -p "$TMP_DIR/$REL_PATH"
cp "$SRC_DIR/program.s" "$TMP_DIR/$REL_PATH/program.S"
(
  cd "$TMP_DIR"
  riscv64-linux-gnu-gcc -gdwarf-2 -march=rv64gcv_zfa_zca_zcd -mabi=lp64 \
    -fno-pic -no-pie -fdebug-prefix-map="$TMP_DIR=$ORIG_ROOT" \
    -c "$TMP_DIR/$REL_PATH/program.S" -o program.o
  riscv64-linux-gnu-ld -T "$SRC_DIR/program.ld" -o program.elf program.o
)
cp "$TMP_DIR/program.elf" "$OUT_DIR/program.elf"
(
  cd "$OUT_DIR"
  riscv64-linux-gnu-objcopy -O binary program.elf program.bin
  riscv64-linux-gnu-objdump -d program.elf > program.disasm
)
