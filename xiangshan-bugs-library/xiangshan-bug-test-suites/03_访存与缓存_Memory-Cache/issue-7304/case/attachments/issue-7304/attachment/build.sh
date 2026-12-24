#!/bin/sh
# Rebuild the two bare-metal images (load address 0x80000000) and verify SHA256SUMS.
set -e
cd "$(dirname "$0")"
CLANG="${CLANG:-clang}"
LD="${LD:-riscv64-unknown-linux-gnu-ld}"
OBJCOPY="${OBJCOPY:-riscv64-unknown-linux-gnu-objcopy}"
ASFLAGS="--target=riscv64-unknown-elf -march=rv64gcv_zicboz -mabi=lp64d -mno-relax"
img() {
  out=$1; shift
  "$CLANG" $ASFLAGS "$@" -c btot-lost-store.S -o "$out.o"
  "$LD" -T link.ld "$out.o" -o "$out.elf"
  "$OBJCOPY" -O binary --only-section=.text.init "$out.elf" "$out.bin"
  rm -f "$out.o" "$out.elf"
}
img btot-lost-store
img control-noprobe -DCONTROL_NOPROBE
sha256sum -c SHA256SUMS
