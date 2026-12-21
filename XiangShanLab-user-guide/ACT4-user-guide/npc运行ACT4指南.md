# 在自己的 ysyx NPC 上运行 ACT4 RV32I

> **在阅读本篇教程前，请先确保自己的处理器核能跑通 ysyx-workbench 自带的 CPU-tests（`am-kernels/tests/cpu-tests`）。

## 1. 从 ACT4 搬到 ysyx-workbench

以 RV32I 为例，先把 ACT4 的 4 个配置文件复制到 `cpu-tests` 旁边的 `act4-tests/config/`。测试源码仍从 ACT4 仓库读取。

```bash
# 从 ysyx_workbench 根目录开始，后续命令在同一个终端执行
export ACT_ROOT="PATH/TO/ACT4"  # 替换为 ACT4 仓库的绝对路径
export SIM="$PWD/npc/build/npc" # 填入跑 CPU-tests 时使用的 NPC 可执行文件路径

cd am-kernels/tests
mkdir -p act4-tests/config
cd act4-tests

TEMPLATE="$ACT_ROOT/config/cores/cvw/cvw-rv32i"
cp "$TEMPLATE"/{test_config.yaml,link.ld,sail.json} config/
cp "$TEMPLATE/cvw-rv32i.yaml" config/npc-rv32i.yaml
```

为了让ACT4适配我们当前的环境，在刚刚复制好的 `act4-tests` 目录直接粘贴执行下面的补丁。它会修改一下内容：

- `test_config.yaml` 将测试目标从 `cvw-rv32i` 改为 `npc-rv32i`，让 ACT4 读取刚才重命名的 `npc-rv32i.yaml`。
- `npc-rv32i.yaml` 告诉 ACT4，示例核支持非对齐读写，在机器态执行 `ecall` 时会触发异常。
- `sail.json` 让参考模型 Sail 也支持非对齐读写，并将模拟的 RAM 从 8 MiB 扩大到 128 MiB，与 `link.ld` 一致。

```bash
patch -d config -p1 --forward --fuzz=0 <<'PATCH'
--- a/test_config.yaml
+++ b/test_config.yaml
@@ -1,2 +1,2 @@
-name: cvw-rv32i
+name: npc-rv32i
 compiler_exe: riscv64-unknown-elf-gcc # executable name on $PATH or full path to executable
@@ -4,3 +4,3 @@
 ref_model_exe: sail_riscv_sim # executable name on $PATH or full path to executable
-udb_config: cvw-rv32i.yaml
+udb_config: npc-rv32i.yaml
 linker_script: link.ld
--- a/npc-rv32i.yaml
+++ b/npc-rv32i.yaml
@@ -5,4 +5,4 @@
 type: fully configured
-name: cvw-rv32i
-description: The rv32i configuration of Core-V Wally; base integer ISA only
+name: npc-rv32i
+description: ysyx NPC RV32I unprivileged instruction tests
 implemented_extensions:
@@ -20,3 +20,3 @@
   PRECISE_SYNCHRONOUS_EXCEPTIONS: false
-  TRAP_ON_ECALL_FROM_M: false
+  TRAP_ON_ECALL_FROM_M: true
   TRAP_ON_EBREAK: false
@@ -26,4 +26,6 @@
   VENDOR_ID_OFFSET: 0x0
-  MISALIGNED_LDST: false
-  MISALIGNED_LDST_EXCEPTION_PRIORITY: high
+  MISALIGNED_LDST: true
+  MISALIGNED_MAX_ATOMICITY_GRANULE_SIZE: 0
+  MISALIGNED_SPLIT_STRATEGY: custom
+  MISALIGNED_LDST_EXCEPTION_PRIORITY: low
   TRAP_ON_ILLEGAL_WLRL: false
--- a/sail.json
+++ b/sail.json
@@ -319,3 +319,3 @@
         "load_store": {
-          "Some": "AlignmentException"
+          "None": null
         },
@@ -451,5 +451,5 @@
         "size": {
           "len": 64,
-          "value": "0x00800000"
+          "value": "0x08000000"
         },
         "attributes": {
PATCH
```

## 2. 在 ysyx-workbench 中接入自己的 NPC

### 2.1 让 ACT4 用 CPU-tests 的方式输出和退出

在 `act4-tests` 目录创建 `config/rvmodel_macros.h`。示例向串口地址 `0xa00003f8` 写入字符，用来输出我们需要看到的调试信息。

```bash
cat > config/rvmodel_macros.h <<'HEADER'
// SPDX-License-Identifier: Apache-2.0
#ifndef NPC_RVMODEL_MACROS_H
#define NPC_RVMODEL_MACROS_H

#define RVMODEL_DATA_SECTION
#define RVMODEL_HALT_PASS li a0, 0; ebreak; 1: j 1b
#define RVMODEL_HALT_FAIL li a0, 1; ebreak; 1: j 1b
#define RVMODEL_IO_WRITE_STR(r1, r2, r3, ptr) \
  li r2, 0xa00003f8; \
  1: lbu r1, 0(ptr); \
  beqz r1, 2f; \
  sb r1, 0(r2); \
  addi ptr, ptr, 1; \
  j 1b; \
  2:
#endif
HEADER
```

### 2.2 在 `act4-tests` 中创建 Makefile


```bash
cat > Makefile <<'MAKE'
SHELL := /bin/bash
.ONESHELL:
.RECIPEPREFIX := >
NPC_HOME ?= $(abspath ../../../npc)
NPC_ARGS ?= -b -e "$$elf"
GOOD_TRAP ?= HIT GOOD TRAP
BUILD := $(CURDIR)/build
ELFS := $(BUILD)/npc-rv32i/elfs/rv32i/I
SOURCES := $(wildcard $(ACT_ROOT)/tests/rv32i/I/I-*-00.S)
ALL ?= $(patsubst I-%-00.S,%,$(notdir $(SOURCES)))

.PHONY: all run
all:
>@exts="$(addprefix I-,$(ALL))"
>"$(ACT_ROOT)/.venv/bin/act" "$(CURDIR)/config/test_config.yaml" \
>  --test-dir "$(ACT_ROOT)/tests" --coverpoint-dir "$(ACT_ROOT)/coverpoints" \
>  --workdir "$(BUILD)" --extensions "$${exts// /,}" --jobs 4

run: all
>@set -eu
>pass=0
>fail=0
>for test in $(ALL); do
>  name="I-$$test-00"
>  elf="$(ELFS)/$$name.elf"
>  bin="$(BUILD)/$$name.bin"
>  log="$(BUILD)/$$name.log"
>  riscv64-unknown-elf-objcopy -O binary "$$elf" "$$bin"
>  if (cd "$(NPC_HOME)" && timeout 30s "$(SIM)" $(NPC_ARGS) "$$bin") >"$$log" 2>&1 &&
>     result=$$(<"$$log") &&
>     [[ $$result == *"RVCP-SUMMARY: TEST PASSED - Test File \"$$name.S\""* &&
>        $$result == *"$(GOOD_TRAP)"* ]]; then
>    echo "PASS  $$test"
>    pass=$$((pass + 1))
>  else
>    echo "FAIL  $$test  $$log"
>    fail=$$((fail + 1))
>  fi
>done
>echo "$$pass passed, $$fail failed"
>test "$$fail" -eq 0
MAKE
```

运行以下命令来完成测试：
```bash
make run ALL=add             
make run ALL="add sub lw sw" 
make run                     
```


