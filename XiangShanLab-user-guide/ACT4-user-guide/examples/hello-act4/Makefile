# SPDX-License-Identifier: Apache-2.0

CC = riscv64-unknown-elf-gcc
ELF := ../../build/hello-act4/hello-act4.elf

.PHONY: all
all: $(ELF)

$(ELF): hello-act4.S link.ld Makefile
	mkdir -p $(@D)
	$(CC) -march=rv64im_zicsr -mabi=lp64 \
		-nostdlib -nostartfiles -ffreestanding -Wl,--build-id=none \
		-T link.ld -o $@ $<
