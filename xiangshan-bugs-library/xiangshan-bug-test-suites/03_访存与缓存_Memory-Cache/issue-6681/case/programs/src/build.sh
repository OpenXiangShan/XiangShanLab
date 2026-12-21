#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"

if [[ -n "${RISCV_TOOLCHAIN:-}" ]]; then
  export PATH="$RISCV_TOOLCHAIN:$PATH"
fi

CC="${RISCV64_UNKNOWN_LINUX_GNU_GCC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${RISCV64_UNKNOWN_LINUX_GNU_OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
OBJDUMP="${RISCV64_UNKNOWN_LINUX_GNU_OBJDUMP:-riscv64-unknown-linux-gnu-objdump}"
for tool in "$CC" "$OBJCOPY" "$OBJDUMP"; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool not found; set RISCV_TOOLCHAIN or the RISCV64_UNKNOWN_LINUX_GNU_* variables" >&2
    exit 1
  fi
done

"$CC" -nostdlib -nostartfiles -static -fno-pic -fno-pie -no-pie \
  -mcmodel=medany -march=rv64gcvh -mabi=lp64d -Wl,--build-id=none \
  -T link.ld gvma_addr_sel.S -o "$OUT_DIR/gvma_addr_sel.elf"
"$OBJCOPY" -O binary "$OUT_DIR/gvma_addr_sel.elf" "$OUT_DIR/gvma_addr_sel.bin"
"$OBJDUMP" -d "$OUT_DIR/gvma_addr_sel.elf" > "$OUT_DIR/gvma_addr_sel.disasm"

sha256sum "$OUT_DIR/gvma_addr_sel.bin" "$OUT_DIR/gvma_addr_sel.elf" "$OUT_DIR/gvma_addr_sel.disasm"
