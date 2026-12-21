#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"

if [[ -n "${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-}" ]]; then
  export PATH="$RISCV64_UNKNOWN_ELF_TOOLCHAIN:$PATH"
fi

CC="${RISCV64_UNKNOWN_ELF_GCC:-riscv64-unknown-elf-gcc}"
if ! command -v "$CC" >/dev/null 2>&1; then
  echo "$CC not found; set RISCV64_UNKNOWN_ELF_TOOLCHAIN" >&2
  exit 1
fi

OBJCOPY="${RISCV64_UNKNOWN_ELF_OBJCOPY:-}"
if [[ -z "$OBJCOPY" ]]; then
  for candidate in riscv64-unknown-elf-objcopy riscv64-unknown-linux-gnu-objcopy riscv-none-elf-objcopy; do
    if command -v "$candidate" >/dev/null 2>&1; then
      OBJCOPY="$candidate"
      break
    fi
  done
fi
if [[ -z "$OBJCOPY" ]]; then
  echo "RISC-V objcopy not found; set RISCV64_UNKNOWN_ELF_OBJCOPY" >&2
  exit 1
fi

MARCH="rv64imafdcv_zicsr_zifencei_zmmul_zfh_zfhmin_zbb_zbc_zbkb_zbkx_zbs_zknd_zkne_zknh"
"$CC" -march="$MARCH" -mabi=lp64d \
  -mno-relax -c seeds_28_.s -o "$OUT_DIR/seeds_28_.o"
"$CC" -march="$MARCH" -mabi=lp64d \
  -nostdlib -static -no-pie -mno-relax -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld "$OUT_DIR/seeds_28_.o" -o "$OUT_DIR/seeds_28_.elf"
"$OBJCOPY" -O binary "$OUT_DIR/seeds_28_.elf" "$OUT_DIR/seeds_28_.bin"
sha256sum "$OUT_DIR/seeds_28_.bin" "$OUT_DIR/seeds_28_.elf"
