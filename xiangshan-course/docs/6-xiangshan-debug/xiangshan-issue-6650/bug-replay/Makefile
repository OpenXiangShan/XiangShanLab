CROSS_COMPILE ?= $(shell command -v riscv64-unknown-elf-gcc >/dev/null 2>&1 && echo riscv64-unknown-elf- || echo riscv64-linux-gnu-)
OUT ?= out
CASES := vmacc-gap64 vmadd-gap64 vnmsac-gap64 vnmsub-gap64 \
         vmacc-gap0 vmacc-ta-vl1 vmacc-tu-vl1 vmacc-tu-full vmacc-late-vl vmul-gap64
GAPS := 1 2 4 8 12 16 20 24 28 32 36 40 41 42 43 44 45 46 47 48 56

.PHONY: all sweep
all: $(addprefix $(OUT)/,$(addsuffix .elf,$(CASES)))
sweep: $(addprefix $(OUT)/,$(addsuffix .elf,$(addprefix vmacc-gap,$(GAPS)))) $(OUT)/vmacc-gap0.elf $(OUT)/vmacc-gap64.elf

define workload
$(OUT)/$(1).elf: vmacc.S link.ld Makefile
	mkdir -p "$(OUT)"
	$(CROSS_COMPILE)gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -static \
		-Wl,--build-id=none -T link.ld -DTEST_OP=$(2) -DNOPS=$(3) \
		-DAVL=$(4) -DTAIL_POLICY=$(5) -DEXPECTED_FACTOR=$(6) $(7) -o "$$@" vmacc.S

endef

$(eval $(call workload,vmacc-gap64,vmacc.vv,64,16,ta,3))
$(eval $(call workload,vmadd-gap64,vmadd.vv,64,16,ta,3))
$(eval $(call workload,vnmsac-gap64,vnmsac.vv,64,16,ta,-1))
$(eval $(call workload,vnmsub-gap64,vnmsub.vv,64,16,ta,-1))
$(eval $(call workload,vmacc-gap0,vmacc.vv,0,16,ta,3))
$(eval $(call workload,vmacc-ta-vl1,vmacc.vv,64,1,ta,3))
$(eval $(call workload,vmacc-tu-vl1,vmacc.vv,64,1,tu,3))
$(eval $(call workload,vmacc-tu-full,vmacc.vv,64,16,tu,3,-DSET_VLMAX))
$(eval $(call workload,vmacc-late-vl,vmacc.vv,0,16,ta,3,-DLATE_VL))
$(eval $(call workload,vmul-gap64,vmul.vv,64,16,ta,2))
$(foreach gap,$(GAPS),$(eval $(call workload,vmacc-gap$(gap),vmacc.vv,$(gap),16,ta,3)))
