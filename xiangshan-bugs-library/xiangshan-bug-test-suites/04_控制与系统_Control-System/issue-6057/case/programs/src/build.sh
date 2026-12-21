#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
riscv64-unknown-elf-as \
  -march=rv64gcv_zicsr_zifencei_zfh_zba_zbb_zbkc_zbc_zbkb_zbs_zmmul_zknh_zkne_zknd_zbkx_zfhmin \
  -c mtval_wrong_instruction_repro.s \
  -o "$OUT_DIR/mtval_wrong_instruction_repro.o"
riscv64-unknown-elf-ld \
  -T link.ld \
  "$OUT_DIR/mtval_wrong_instruction_repro.o" \
  -o "$OUT_DIR/mtval_wrong_instruction_repro.elf"
riscv64-unknown-elf-objcopy \
  -O binary \
  "$OUT_DIR/mtval_wrong_instruction_repro.elf" \
  "$OUT_DIR/mtval_wrong_instruction_repro.bin"
sha256sum \
  "$OUT_DIR/mtval_wrong_instruction_repro.elf" \
  "$OUT_DIR/mtval_wrong_instruction_repro.bin"
