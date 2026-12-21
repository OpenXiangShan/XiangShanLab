#!/usr/bin/env bash
set -euo pipefail

src_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="${1:-$src_dir/build-output}"
mkdir -p "$out_dir"

march='rv64gcv_b_h_zicbom_zicbop_zicboz_zicond_zawrs_zfa_zfh_zfhmin_zbc_zbkb_zbkc_zbkx_zkn_zknd_zkne_zknh_zks_zksed_zksh_zvfh_zvfhmin_svinval'

riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d -c "$src_dir/startup.s" -o "$out_dir/ccTiJ9W7.o"
riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d -c "$src_dir/xs_ppn_high_seq_g.s" -o "$out_dir/cc6bSRYH.o"
riscv64-unknown-elf-gcc -march="$march" -mabi=lp64d \
  -nostdlib -nostartfiles -static -Wl,--no-warn-rwx-segments \
  -T "$src_dir/link.ld" -o "$out_dir/xs_ppn_high_seq_g.elf" \
  "$out_dir/ccTiJ9W7.o" "$out_dir/cc6bSRYH.o"
riscv64-linux-gnu-objcopy -O binary "$out_dir/xs_ppn_high_seq_g.elf" "$out_dir/xs_ppn_high_seq_g.bin"

echo "compare ELF:"
cmp -s "$out_dir/xs_ppn_high_seq_g.elf" "$src_dir/../elf/xs_ppn_high_seq_g.elf"
echo "  byte-identical"
echo "compare BIN:"
cmp -s "$out_dir/xs_ppn_high_seq_g.bin" "$src_dir/../bin/xs_ppn_high_seq_g.bin"
echo "  byte-identical"
sha256sum "$out_dir/xs_ppn_high_seq_g.elf" "$src_dir/../elf/xs_ppn_high_seq_g.elf"
sha256sum "$out_dir/xs_ppn_high_seq_g.bin" "$src_dir/../bin/xs_ppn_high_seq_g.bin"
