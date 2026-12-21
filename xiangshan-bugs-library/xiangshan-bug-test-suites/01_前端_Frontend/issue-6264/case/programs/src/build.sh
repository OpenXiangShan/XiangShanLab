#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"

GCC="${RISCV64_GCC:-/usr/bin/riscv64-linux-gnu-gcc}"
OBJCOPY="${RISCV64_OBJCOPY:-/usr/bin/riscv64-linux-gnu-objcopy}"
TMP_DIR="$(mktemp -d "$PWD/.build.XXXXXX")"
cleanup() {
  find "$TMP_DIR" -depth -delete 2>/dev/null || true
}
trap cleanup EXIT

"$GCC" -march=rv64gcv_zicsr_zifencei -mabi=lp64d \
  -fno-ident -fno-pic -fno-pie \
  -c bug-canonical-fetch-fallthrough-riscv64-xs.s -o "$TMP_DIR/program.o"
"$GCC" -march=rv64gcv_zicsr_zifencei -mabi=lp64d \
  -nostdlib -nostartfiles -static -no-pie \
  -Wl,--build-id=none -Wl,-T,"$PWD/link.ld" "$TMP_DIR/program.o" \
  -o "$OUT_DIR/bug-canonical-fetch-fallthrough-riscv64-xs.elf"
"$OBJCOPY" -O binary "$OUT_DIR/bug-canonical-fetch-fallthrough-riscv64-xs.elf" \
  "$OUT_DIR/bug-canonical-fetch-fallthrough-riscv64-xs.bin"
sha256sum \
  "$OUT_DIR/bug-canonical-fetch-fallthrough-riscv64-xs.bin" \
  "$OUT_DIR/bug-canonical-fetch-fallthrough-riscv64-xs.elf"
