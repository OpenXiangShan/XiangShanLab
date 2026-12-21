#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:?usage: build.sh /path/to/output-dir}"
mkdir -p "$OUT_DIR"
TOOLCHAIN="${RISCV64_UNKNOWN_LINUX_GNU_TOOLCHAIN:-/nfs/home/share/riscv/bin}"
export PATH="$TOOLCHAIN:$PATH"
riscv64-unknown-linux-gnu-gcc \
  -march=rv64gc -mabi=lp64d -mcmodel=medany \
  -nostdlib -nostartfiles -static \
  -Wl,--build-id=none -Wl,-Tlinker.ld \
  kmh-v2-vector-replay-min-poc.s \
  -o "$OUT_DIR/kmh-v2-vector-replay-min-poc.elf"
riscv64-unknown-linux-gnu-objcopy -O binary \
  "$OUT_DIR/kmh-v2-vector-replay-min-poc.elf" \
  "$OUT_DIR/kmh-v2-vector-replay-min-poc.bin"
sha256sum "$OUT_DIR/kmh-v2-vector-replay-min-poc.bin" "$OUT_DIR/kmh-v2-vector-replay-min-poc.elf"
