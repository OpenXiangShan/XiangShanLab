#!/bin/sh
# Rebuild all bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CC="${CC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
CFLAGS="-march=rv64gc_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2"

img() {
  out=$1; shift
  "$CC" $CFLAGS "$@" -T link.ld prefetch-pbmt-nc.S -o "$out.elf"
  "$OBJCOPY" -O binary "$out.elf" "$out.bin"
  rm -f "$out.elf"
}

img prefetch-nc-dram
img prefetch-nc-mmio -DMODE_MMIO
img control-io-dram -DCONTROL_PBMT_IO
img control-io-mmio -DMODE_MMIO -DCONTROL_PBMT_IO
sha256sum -c SHA256SUMS
