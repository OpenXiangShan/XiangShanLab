set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for src in *.s; do
  stem=${src%.s}
  obj=$(readelf -s "../elf/$stem.elf" | awk '/ FILE / {print $NF;exit}')
  riscv64-unknown-elf-gcc -march=rv64gcv_zicbom_zacas -mabi=lp64d -c -x assembler-with-cpp "$src" -o "$tmp/$obj"
  riscv64-unknown-elf-gcc -march=rv64gcv_zicbom_zacas -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o "$tmp/$stem.elf" "$tmp/$obj"
  riscv64-linux-gnu-objcopy -O binary "$tmp/$stem.elf" "$tmp/$stem.bin"
  for ext in bin elf; do
    sha256sum "../$ext/$stem.$ext" "$tmp/$stem.$ext"
    cmp -s "../$ext/$stem.$ext" "$tmp/$stem.$ext"
  done
done
