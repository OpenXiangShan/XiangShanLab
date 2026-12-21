#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"

if [[ -n "${RISCV64_UNKNOWN_ELF_TOOLCHAIN:-}" ]]; then
  export PATH="$RISCV64_UNKNOWN_ELF_TOOLCHAIN:$PATH"
fi

CC="${RISCV64_UNKNOWN_ELF_GCC:-}"
if [[ -z "$CC" ]]; then
  for candidate in riscv64-unknown-elf-gcc riscv-none-elf-gcc; do
    if command -v "$candidate" >/dev/null 2>&1; then
      CC="$candidate"
      break
    fi
  done
fi
if [[ -z "$CC" ]]; then
  for candidate in \
    "$HOME/.local/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc" \
    /opt/riscv/bin/riscv64-unknown-elf-gcc; do
    if [[ -x "$candidate" ]]; then
      CC="$candidate"
      break
    fi
  done
fi
if [[ -z "$CC" ]]; then
  echo "RISC-V gcc not found; set RISCV64_UNKNOWN_ELF_GCC or RISCV64_UNKNOWN_ELF_TOOLCHAIN" >&2
  exit 1
fi

OBJCOPY="${RISCV64_UNKNOWN_ELF_OBJCOPY:-}"
if [[ -z "$OBJCOPY" ]]; then
  CC_REAL="$(readlink -f "$(command -v "$CC")" 2>/dev/null || printf '%s' "$CC")"
  CC_DIR="$(dirname "$CC_REAL")"
  for candidate in riscv64-unknown-elf-objcopy riscv-none-elf-objcopy; do
    if command -v "$candidate" >/dev/null 2>&1; then
      OBJCOPY="$(command -v "$candidate")"
      break
    fi
    if [[ -x "$CC_DIR/$candidate" ]]; then
      OBJCOPY="$CC_DIR/$candidate"
      break
    fi
  done
fi
if [[ -z "$OBJCOPY" ]]; then
  echo "RISC-V objcopy not found; set RISCV64_UNKNOWN_ELF_OBJCOPY or RISCV64_UNKNOWN_ELF_TOOLCHAIN" >&2
  exit 1
fi

MARCH="rv64imafdcv_zicsr_zifencei_zfh_zbb_zbc_zbkb_zbkx_zbs_zknd_zkne_zknh"
OBJ="$OUT_DIR/nmie0_deleg_minimal.o"
"$CC" -march="$MARCH" -mabi=lp64d -mno-relax -c nmie0_deleg_minimal.s -o "$OBJ"
"$CC" -march="$MARCH" -mabi=lp64d \
  -nostdlib -static -no-pie -mno-relax -Wl,--no-relax -Wl,--build-id=none \
  -T link.ld "$OBJ" -o "$OUT_DIR/nmie0_deleg_minimal.elf"
"$OBJCOPY" -O binary "$OUT_DIR/nmie0_deleg_minimal.elf" "$OUT_DIR/nmie0_deleg_minimal.bin"
sha256sum "$OUT_DIR/nmie0_deleg_minimal.elf" "$OUT_DIR/nmie0_deleg_minimal.bin"
