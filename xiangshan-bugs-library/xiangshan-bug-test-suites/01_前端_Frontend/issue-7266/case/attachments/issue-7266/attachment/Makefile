PREFIX ?= riscv64-unknown-elf-
CC      := $(PREFIX)gcc
OBJCOPY := $(PREFIX)objcopy

ARCH    := -march=rv64gc_zifencei_zicsr -mabi=lp64d -mcmodel=medany
CFLAGS  := $(ARCH) -nostdlib -nostartfiles -ffreestanding -O2

.PHONY: all clean

all: repro.bin

repro.elf: repro.S link.ld
	$(CC) $(CFLAGS) -T link.ld repro.S -o $@

repro.bin: repro.elf
	$(OBJCOPY) -O binary $< $@

clean:
	rm -f repro.elf repro.bin
