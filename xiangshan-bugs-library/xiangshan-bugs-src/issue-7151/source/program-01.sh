# (use -march=rv64gc_zicsr on GCC >= 12)
python3 xp3gen.py eq7e > xp3_eq7e.S
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static \
  -T link.ld xp3_eq7e.S -o xp3_eq7e.elf
riscv64-unknown-elf-objcopy -O binary xp3_eq7e.elf xp3_eq7e.bin

python3 xpscan.py 0xffe > xpscan_0xffe.S
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static \
  -T link.ld xpscan_0xffe.S -o xpscan_0xffe.elf
riscv64-unknown-elf-objcopy -O binary xpscan_0xffe.elf xpscan_0xffe.bin
