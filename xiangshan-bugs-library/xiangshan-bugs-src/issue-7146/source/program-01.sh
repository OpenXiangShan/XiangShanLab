riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
  -nostdlib -nostartfiles -static -T repro.ld repro_bug3.S -o repro_bug3.elf
riscv64-unknown-elf-objcopy -O binary repro_bug3.elf repro_bug3.bin
