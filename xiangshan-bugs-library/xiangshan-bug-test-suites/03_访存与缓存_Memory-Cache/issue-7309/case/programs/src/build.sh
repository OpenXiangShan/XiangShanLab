#!/bin/sh
# Rebuild the two bare-metal images (load address 0x80000000) and verify SHA256SUMS.
# Usage: ./build.sh [output-dir]
set -eu
OUT=${1:-build}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$OUT"
CC="${CC:-riscv64-unknown-elf-gcc}"
OBJCOPY="${OBJCOPY:-$(riscv64-unknown-elf-gcc -print-prog-name=objcopy)}"
CFLAGS="-march=rv64gcvh_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2 -DEVICT_PAIRS=28 -DD_DELAY=3 -DREMOVE_Q_ADDS=1 -DPOST_PAD=0 -DVSP_EARLY=0"
build_one() {
  stem=$1; bubble=$2
  "$CC" $CFLAGS -DFETCH_BUBBLE="$bubble" -T "$HERE/link.ld" "$HERE/$stem.s" -o "$OUT/$stem.elf"
  "$OBJCOPY" -O binary "$OUT/$stem.elf" "$OUT/$stem.bin"
}
build_one itlb-port2-deadlock 1
build_one control-nobubble 0
cat > "$OUT/SHA256SUMS" <<'SUMS'
cc4bd1fa3d369fbfa2cd480ca8d53243c560dd0f7004b500aabf49ef1835161c  control-nobubble.bin
a2af604830973033ddbe48ed7eb05343f47e938bcf93b62938494ab5ee1f8985  itlb-port2-deadlock.bin
SUMS
(cd "$OUT" && sha256sum -c SHA256SUMS)
