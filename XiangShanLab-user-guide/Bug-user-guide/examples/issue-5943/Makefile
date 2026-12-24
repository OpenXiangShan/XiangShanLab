# SPDX-License-Identifier: Apache-2.0
CROSS_COMPILE ?= riscv64-unknown-elf-
OUT ?= ../../build/issue-5943
TARGET := $(OUT)/vsse16-mtval

.PHONY: all
all: $(TARGET).elf $(TARGET).disasm

$(TARGET).elf: vsse16-mtval.S link.ld Makefile
	mkdir -p $(@D)
	$(CROSS_COMPILE)gcc $(CPPFLAGS) -march=rv64gcv_zicsr -mabi=lp64d \
		-nostdlib -static -no-pie -mno-relax -Wl,--build-id=none \
		-T link.ld -o $@ $<

$(TARGET).disasm: $(TARGET).elf
	$(CROSS_COMPILE)objdump -d $< > $@
