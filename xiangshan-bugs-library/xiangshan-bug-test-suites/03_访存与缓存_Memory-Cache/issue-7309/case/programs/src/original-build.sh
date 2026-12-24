#!/bin/sh
# Rebuild the two bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CC="${CC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
CFLAGS="-march=rv64gcvh_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2 -DEVICT_PAIRS=28 -DD_DELAY=3 -DREMOVE_Q_ADDS=1 -DPOST_PAD=0 -DVSP_EARLY=0"
img() {
  out=$1; shift
  "$CC" $CFLAGS "$@" -T link.ld itlb-port2-deadlock.S -o "$out.elf"
  "$OBJCOPY" -O binary "$out.elf" "$out.bin"
  rm -f "$out.elf"
}
img itlb-port2-deadlock -DFETCH_BUBBLE=1
img control-nobubble    -DFETCH_BUBBLE=0
sha256sum -c SHA256SUMS
