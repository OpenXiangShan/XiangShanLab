#!/bin/sh
# Rebuild all bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CC="${CC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
CFLAGS="-march=rv64gcv_h -mabi=lp64d -nostdlib -nostartfiles -ffreestanding -static -no-pie -fno-pic -Wl,--build-id=none -Wl,-n"

img() {
  out=$1; shift
  "$CC" $CFLAGS "$@" -T link.ld vleff-need-gpa-stale-mtval2.S -o "$out.elf"
  "$OBJCOPY" -O binary "$out.elf" "$out.bin"
  rm -f "$out.elf"
}

img vleff-stale-mtval2
img control-no-vleff -DCONTROL_NO_VLEFF
sha256sum -c SHA256SUMS
