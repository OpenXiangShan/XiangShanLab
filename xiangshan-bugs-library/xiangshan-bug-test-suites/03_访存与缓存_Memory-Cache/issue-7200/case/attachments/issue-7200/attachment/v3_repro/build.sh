#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
COMMON_DIR="$SCRIPT_DIR/../common"
CC="${CC:-riscv64-unknown-elf-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-elf-objcopy}"
if ! command -v "$CC" >/dev/null 2>&1; then
  CC="riscv64-linux-gnu-gcc"
  OBJCOPY="riscv64-linux-gnu-objcopy"
fi
"$CC" -march=rv64ima -mabi=lp64 -mcmodel=medany -mno-relax \
  -ffreestanding -fno-pic -O2 -Wall -Wextra \
  -ffunction-sections -fdata-sections -nostdlib -static \
  -Wl,-T,"$COMMON_DIR/link.ld" -Wl,--gc-sections -Wl,-z,max-page-size=4096 \
  -I"$COMMON_DIR" \
  "$COMMON_DIR/start.S" "$COMMON_DIR/platform.c" \
  "$COMMON_DIR/trap_entry.S" "$COMMON_DIR/trap.c" \
  "$COMMON_DIR/guest_probe.c" "$COMMON_DIR/guest_entry.S" \
  "$SCRIPT_DIR/probe.c" "$SCRIPT_DIR/hs.S" \
  -o "$SCRIPT_DIR/probe_rebuilt.elf"
"$OBJCOPY" -O binary "$SCRIPT_DIR/probe_rebuilt.elf" "$SCRIPT_DIR/probe_rebuilt.bin"
echo "Built $SCRIPT_DIR/probe_rebuilt.elf and probe_rebuilt.bin"
