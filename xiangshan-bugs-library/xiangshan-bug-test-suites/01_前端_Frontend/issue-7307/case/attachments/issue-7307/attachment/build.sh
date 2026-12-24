#!/bin/sh
# Rebuild all bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CC="${CC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
CFLAGS="-march=rv64gc_h_zicsr_zifencei_svinval -mabi=lp64d -mcmodel=medany -mno-relax -nostdlib -nostartfiles -ffreestanding -fno-pic -no-pie -Wl,--build-id=none -Wl,--no-relax"

img() {
  out=$1; shift
  "$CC" $CFLAGS "$@" -T link.ld sinval-prefetchi-deadlock.S -o "$out.elf"
  "$OBJCOPY" -O binary "$out.elf" "$out.bin"
  rm -f "$out.elf"
}

img sinval-prefetchi-deadlock
img control-sfence -DCONTROL_SFENCE
img control-no-gpf -DCONTROL_NO_GPF
sha256sum -c SHA256SUMS
