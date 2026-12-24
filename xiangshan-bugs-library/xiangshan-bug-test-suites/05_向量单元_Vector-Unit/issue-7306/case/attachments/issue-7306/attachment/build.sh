#!/bin/sh
# Rebuild all bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CC="${CC:-riscv64-unknown-linux-gnu-gcc}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
CFLAGS="-march=rv64gcv_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2"

img() {
  out=$1; shift
  "$CC" $CFLAGS "$@" -T link.ld vload-need-gpa-livelock.S -o "$out.elf"
  "$OBJCOPY" -O binary "$out.elf" "$out.bin"
  rm -f "$out.elf"
}

img vload-need-gpa-livelock -DGPF_ELEM=4 -DN_YOUNG=48 -DMUL_N=12
img control-elem3 -DGPF_ELEM=3 -DN_YOUNG=48 -DMUL_N=12
img control-no-young -DGPF_ELEM=4 -DN_YOUNG=0 -DMUL_N=12
sha256sum -c SHA256SUMS
