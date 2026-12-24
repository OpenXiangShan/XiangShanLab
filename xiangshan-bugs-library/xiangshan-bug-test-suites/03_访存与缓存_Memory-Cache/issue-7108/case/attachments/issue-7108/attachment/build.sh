#!/bin/sh
# Rebuild the three images (bare metal, load address 0x80000000) and check them against SHA256SUMS. clang 19 + llvm-objcopy 19.
set -e
cd "$(dirname "$0")"
cc() { clang-19 --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax "$@"; }
img() { out=$1; shift; cc "$@" -c -o "$out.o" fwd-err.S && llvm-objcopy-19 -O binary --only-section=.text.init "$out.o" "$out.bin" && rm "$out.o"; }
img fwd-err                       # error injection armed, store overlaps the load
img control-noerr  -DNOINJ        # control: no injection
img control-nonuke -DNONUKE       # control: injection armed, store does not overlap the load
sha256sum -c SHA256SUMS
