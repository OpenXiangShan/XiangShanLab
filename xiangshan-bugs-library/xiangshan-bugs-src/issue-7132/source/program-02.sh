riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
  -nostdlib -nostartfiles -static -T link.ld -DVAR=1 f1.S -o f1_v1.elf
riscv64-unknown-elf-objcopy -O binary f1_v1.elf f1_v1.bin
