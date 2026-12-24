# Verified rebuild recipe for the issue-7059 raw-BIN reproductions.
# The upstream attachment Makefile used clang + ld.lld-17; this host has
# no ld.lld, so the same sources are assembled/linked with the xPack
# riscv64-unknown-elf-gcc toolchain (15.2.0) and GNU ld. The resulting
# BIN images are byte-for-byte identical to the attached BINs.
RISCV_PREFIX := riscv64-unknown-elf
CC := $(RISCV_PREFIX)-gcc
OBJCOPY := llvm-objcopy
OBJDUMP := llvm-objdump
MARCH ?= rv64imafdcv_zicsr
MABI ?= lp64d
CFLAGS := -march=$(MARCH) -mabi=$(MABI) -nostdlib -static -Wl,--no-relax -T link.ld
PROGRAMS := store_misalign_trigger vector_misalign_trigger
BINS := $(PROGRAMS:%=build/%.bin)
DISASM := $(PROGRAMS:%=build/%.disasm)

.PHONY: all clean
.SECONDARY: $(addprefix build/,$(addsuffix .elf,$(PROGRAMS)))
all: $(BINS) $(DISASM)

build:
	mkdir -p $@

build/%.elf: %.s link.ld | build
	$(CC) $(CFLAGS) $< -o $@

build/%.bin: build/%.elf
	$(OBJCOPY) -O binary $< $@

build/%.disasm: build/%.elf
	$(OBJDUMP) -d $< > $@

clean:
	rm -rf build
