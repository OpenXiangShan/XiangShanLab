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
OBJDUMP="${RISCV64_UNKNOWN_ELF_OBJDUMP:-}"
if [[ -z "$OBJDUMP" ]]; then
  for candidate in riscv64-unknown-elf-objdump riscv64-unknown-linux-gnu-objdump riscv-none-elf-objdump; do
    if command -v "$candidate" >/dev/null 2>&1; then
      OBJDUMP="$candidate"
      break
    fi
  done
fi
if [[ -z "$OBJCOPY" || -z "$OBJDUMP" ]]; then
  echo "RISC-V objcopy/objdump not found; set RISCV64_UNKNOWN_ELF_OBJCOPY/OBJDUMP" >&2
  exit 1
fi

MARCH="rv64gcv"
"$CC" -march="$MARCH" -mabi=lp64d \
  -nostdlib -nostartfiles -static -fno-pic -mno-relax -Wl,--no-relax -Wl,--build-id=none \
  -Wl,-T,link.ld -Wl,-e,_start poc.s -o "$OUT_DIR/poc.elf"
"$OBJCOPY" -O binary "$OUT_DIR/poc.elf" "$OUT_DIR/poc.bin"
(cd "$OUT_DIR" && "$OBJDUMP" -d poc.elf > poc.disasm)
sha256sum "$OUT_DIR/poc.bin" "$OUT_DIR/poc.elf" "$OUT_DIR/poc.disasm"
