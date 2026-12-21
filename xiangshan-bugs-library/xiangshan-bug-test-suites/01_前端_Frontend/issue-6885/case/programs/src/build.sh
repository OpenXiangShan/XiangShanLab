#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
MARCH="rv64gv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh"

for prog in IGPFOFF01 IGPFOFF06; do
  riscv64-unknown-elf-as -march="$MARCH" -mabi=lp64 -o "$OUT_DIR/$prog.o" "$prog.s"
  riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all \
    -T "link_$prog.ld" -o "$OUT_DIR/$prog.elf" "$OUT_DIR/$prog.o"
  riscv64-unknown-elf-objcopy -O binary "$OUT_DIR/$prog.elf" "$OUT_DIR/$prog.bin"
done

riscv64-unknown-elf-as -march=rv64im_zicsr_zifencei -mabi=lp64 \
  -o "$OUT_DIR/boot.o" boot.s
riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all \
  -T link_boot.ld -o "$OUT_DIR/boot.elf" "$OUT_DIR/boot.o"
riscv64-unknown-elf-objcopy -O binary "$OUT_DIR/boot.elf" "$OUT_DIR/boot.bin"

sha256sum \
  "$OUT_DIR/IGPFOFF01.bin" "$OUT_DIR/IGPFOFF01.elf" \
  "$OUT_DIR/IGPFOFF06.bin" "$OUT_DIR/IGPFOFF06.elf" \
  "$OUT_DIR/boot.bin" "$OUT_DIR/boot.elf"
