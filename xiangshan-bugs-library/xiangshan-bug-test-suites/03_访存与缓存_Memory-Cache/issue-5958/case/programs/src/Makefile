NAME := kmh-v2-vector-replay-min-poc
BUILD_DIR := build
TOOLCHAIN_PREFIX ?= /nfs/home/share/riscv/bin/riscv64-unknown-linux-gnu

CC := $(TOOLCHAIN_PREFIX)-gcc
OBJCOPY := $(TOOLCHAIN_PREFIX)-objcopy
OBJDUMP := $(TOOLCHAIN_PREFIX)-objdump

CFLAGS := -O2 -march=rv64gc -mabi=lp64d -mcmodel=medany
CFLAGS += -ffreestanding -fno-asynchronous-unwind-tables
CFLAGS += -fno-builtin -fno-stack-protector
CFLAGS += -fno-tree-vectorize -fno-tree-slp-vectorize
CFLAGS += -Wall -Wextra

LDFLAGS := -nostdlib -nostartfiles -static
LDFLAGS += -Wl,--build-id=none
LDFLAGS += -Wl,-Tlinker.ld

OBJS := $(BUILD_DIR)/start.o $(BUILD_DIR)/main.o
ELF := $(BUILD_DIR)/$(NAME).elf
BIN := $(BUILD_DIR)/$(NAME).bin
DISASM := $(BUILD_DIR)/$(NAME).disasm

.PHONY: all clean

all: $(BIN) $(DISASM)

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/%.o: %.S | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: %.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(ELF): $(OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $(OBJS)

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

$(DISASM): $(ELF)
	$(OBJDUMP) -d $< > $@

clean:
	rm -rf $(BUILD_DIR)
