#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-/nfs/home/yaoliping/xs_workspace/TASK/Simular/riscv-toolchain/bin}"
export PATH="$TOOLCHAIN:$PATH"
MARCH="rv64gcv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh"
riscv64-unknown-elf-gcc -march="$MARCH" -mabi=lp64d \
  -nostdlib -static -no-pie -mno-relax -Wl,--no-relax -Wl,--build-id=none \
  -T seeds_894_.ld seeds_894_.s \
  -o "$OUT_DIR/seeds_894_.elf"
riscv64-unknown-elf-objcopy -O binary "$OUT_DIR/seeds_894_.elf" "$OUT_DIR/seeds_894_.bin"
sha256sum "$OUT_DIR/seeds_894_.bin" "$OUT_DIR/seeds_894_.elf"
