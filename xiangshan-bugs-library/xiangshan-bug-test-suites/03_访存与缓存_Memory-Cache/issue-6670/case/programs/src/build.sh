#!/usr/bin/env bash
set -euo pipefail

src_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="${1:-$src_dir/build-output}"
mkdir -p "$out_dir"

march='rv64gcv_b_h_zicbom_zicbop_zicboz_zicond_zawrs_zfa_zfh_zfhmin_zbc_zbkb_zbkc_zbkx_zkn_zknd_zkne_zknh_zks_zksed_zksh_zvfh_zvfhmin_svinval'

build_one() {
  local name="$1"
  riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d -c "$src_dir/startup.s" -o "$out_dir/${name}-startup.o"
  riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d -c "$src_dir/${name}.s" -o "$out_dir/${name}.o"
  riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d \
    -nostdlib -nostartfiles -static -Wl,--no-warn-rwx-segments \
    -T "$src_dir/link.ld" -o "$out_dir/${name}.elf" \
    "$out_dir/${name}-startup.o" "$out_dir/${name}.o"
  riscv64-linux-gnu-objcopy -O binary "$out_dir/${name}.elf" "$out_dir/${name}.bin"
}

for name in xs_ppn_high_perm xs_ppn_high_perm_s4 xs_ppn_high_perm_s5; do
  build_one "$name"
  echo "compare $name:"
  cmp -s "$out_dir/${name}.bin" "$src_dir/../bin/${name}.bin"
  echo "  byte-identical"
done
sha256sum "$out_dir"/*.bin "$src_dir"/../bin/*.bin
