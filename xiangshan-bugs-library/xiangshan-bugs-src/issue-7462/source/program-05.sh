riscv64-unknown-elf-gcc -march=rv64gch_zicbom -mabi=lp64d -c -o gstage_pbmt_walk.o gstage_pbmt_walk.S
riscv64-unknown-elf-gcc -march=rv64gch_zicbom -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none,--no-relax -T gstage_pbmt_walk.ld -o gstage_pbmt_walk.elf gstage_pbmt_walk.o
