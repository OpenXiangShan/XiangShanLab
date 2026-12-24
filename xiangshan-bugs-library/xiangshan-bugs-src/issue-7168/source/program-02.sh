riscv64-unknown-elf-gcc -march=rv64imac_zicsr_zifencei -mabi=lp64 -nostdlib -static -T link.ld repro.S -o repro.elf
riscv64-unknown-elf-objcopy -O binary repro.elf repro.bin
./yanqihu-simulator -i repro.bin --no-diff
