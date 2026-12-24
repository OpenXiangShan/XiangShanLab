# #6168 [Bug] debug watchpoint trigger lost on FOF non-first element · reproduced

核心bug:VMergeBuffer 在 fault-only-first 加载的非首元素异常/触发写回分支中只执行 entry.vl := Mux(entry.vl < vstart, entry.vl, vstart)，未保存 entry.uop.trigger 与 entry.exceptionVec，使 action=1 的 debug load watchpoint 的 Debug Mode trap 被静默丢弃且 vl 被错误缩减。

原始运行判定：`reproduced`（`selfcheck_good_trap`）

RTL 提交 `45eeffeb8061530134449f3c44480f19ba7d2f78` · Config `DefaultConfig` · `NUM_CORES=1` · EMU `matched` · `artifacts/emulator/emu-45eeffeb8061530134449f3c44480f19ba7d2f78`
参考模型：`selfcheck`（未使用 difftest reference；通过 JTAG 进入 Debug Mode 并运行纯汇编自检程序）

候选程序 1 个 · 实际运行 1 次
- `fof_debug_trigger.bin` 反汇编：`case/programs/disasm/fof_debug_trigger.disasm`
- 可回编译汇编：`case/programs/src/fof_debug_trigger.s`
- JTAG 驱动：`case/programs/src/jtag_driver.py`

配置说明：issue 仅给出 branch `kunminghu-v2` 与 RTL commit `45eeffe`，未显式指定 `CONFIG`/`NUM_CORES`。`45eeffe` 的 Makefile 默认 `CONFIG ?= DefaultConfig`、`NUM_CORES ?= 1`；匹配该提交的 EMU 构建日志记录 `make config=DefaultConfig threads=16 trace=1 difftest=1 chisel=1 jobs=10`、`--target-dir build/rtl --config DefaultConfig ...`、`--num-cores 1 ... --enable-difftest --full-stacktrace` 与 `unshare/make rc=0 timeout=False`，且运行时打印 `Core  0's Commit SHA is: 45eeffeb80, dirty: 0`。该缺陷依赖 Debug Mode 中写入 `dmode=1` 的触发器，因此使用 `--enable-jtag --remote-jtag-port 23334` 启动 EMU，并由 `jtag_driver.py` 通过 remote bitbang 写入 PROGBUF 跳转指令、执行 `debug_routine`。

## 触发条件合取式

(RTL 提交 45eeffeb8061530134449f3c44480f19ba7d2f78)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (核经 JTAG haltreq 进入 Debug Mode)
∧ (Debug Mode 中执行 csrw tselect,t0 选择 trigger[0])
∧ (Debug Mode 中写 trigger[0] tdata2=fof_buf+1)
∧ (Debug Mode 中写 trigger[0] tdata1=0x6800000000001041)
∧ (trigger[0] 的 type 字段为 Mcontrol6)
∧ (trigger[0] 的 dmode 位为 1)
∧ (trigger[0] 的 action 字段为 1)
∧ (trigger[0] 的 m 位为 1)
∧ (trigger[0] 的 load 位为 1)
∧ (trigger[0] 的 match 字段为 0)
∧ (退出 Debug Mode 后 M-mode 执行 csrs mstatus 启用 FS 与 VS)
∧ (M-mode 执行 vsetvli e8,m1)
∧ (执行 vsetvli e8,m1 后 vl=4)
∧ (M-mode 执行 vle8ff.v v1,(fof_buf))
∧ (fof_buf 为 16 字节对齐)
∧ (vle8ff.v 的第 1 个元素有效地址为 fof_buf+1)

完整规则：
(RTL 提交 45eeffeb8061530134449f3c44480f19ba7d2f78) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (核经 JTAG haltreq 进入 Debug Mode) ∧ (Debug Mode 中执行 csrw tselect,t0 选择 trigger[0]) ∧ (Debug Mode 中写 trigger[0] tdata2=fof_buf+1) ∧ (Debug Mode 中写 trigger[0] tdata1=0x6800000000001041) ∧ (trigger[0] 的 type 字段为 Mcontrol6) ∧ (trigger[0] 的 dmode 位为 1) ∧ (trigger[0] 的 action 字段为 1) ∧ (trigger[0] 的 m 位为 1) ∧ (trigger[0] 的 load 位为 1) ∧ (trigger[0] 的 match 字段为 0) ∧ (退出 Debug Mode 后 M-mode 执行 csrs mstatus 启用 FS 与 VS) ∧ (M-mode 执行 vsetvli e8,m1) ∧ (执行 vsetvli e8,m1 后 vl=4) ∧ (M-mode 执行 vle8ff.v v1,(fof_buf)) ∧ (fof_buf 为 16 字节对齐) ∧ (vle8ff.v 的第 1 个元素有效地址为 fof_buf+1) ⇒ vle8ff.v 不缩减 vl（vl 保持 4）且在第 1 个元素命中 debug load watchpoint 时进入 Debug Mode trap，Debug watchpoint 事件不丢失

## AI 语义复核

- 复核结论：`matches_issue`；置信度 `0.99`；语义复核状态 `ok`。
- Issue 期望：当 fault-only-first 指令在首元素之后的元素上会触发 debug data-watchpoint trap 时，实现不应缩减 vl，而应触发 debug trap，否则事件可能丢失（issue 描述所引 RISC-V Unprivileged ISA §31.7.7）。
- 实际观察：JTAG 进入 Debug Mode 并在 `debug_routine` 中写入 `tdata1=0x6800000000001041`、`tdata2=fof_buf+1`、选择 `tselect=0`，随后主程序读回 `tdata1=6800000000001041 tdata2=0000000080003081`，以 `vl_before=4`、e8/m1 执行 16 字节对齐基址的 `vle8ff.v v1,(fof_buf)`，返回 `vl_after=1` 并输出 `BUG_REPRODUCED`，最终在 `0x80000104` 执行 HIT GOOD TRAP，全程未进入 Debug Mode trap。
- 复核理由：实际 `RESULT` 与 issue 描述逐项对应：触发器配置经 CSR 读回确认为 `type=Mcontrol6、dmode=1、action=1、m=1、load=1、match=0`，`tdata2=0x80003081` 恰好是 `fof_buf=0x80003080` 的第 1 个字节元素地址；执行后 `vl` 被从 4 缩减为 1 且没有 Debug Mode trap。RTL 中 `VMergeBuffer.scala:294-305` 的 FOF 非首元素 `.otherwise` 分支只更新 `entry.vl`，未保存 `entry.uop.trigger` 与 `entry.exceptionVec`，形成直接因果链。
- 替代解释排除：主程序先回读 tdata1/tdata2 并打印，排除触发器未写入或 WARL 清零；`fof_buf` 位于 `.data` 且 16 字节对齐，排除地址未对齐或非法访存引发普通 trap；程序持续执行到结果输出并自检终止，排除 Debug Mode trap 被捕获后静默恢复；`vle8ff.v` 的 `vl_before=4` 与 `vl_after=1` 直接记录同一指令前后变化。

## 运行结果

运行命令（包内可移植形式，EMU 与 JTAG 驱动需并发运行）：

```bash
# 终端 1：启动带 JTAG Remote Bitbang 的 EMU，并采集完整波形与日志
mkdir -p /tmp/issue6168-run
artifacts/emulator/emu-45eeffeb8061530134449f3c44480f19ba7d2f78 \
  -i case/programs/bin/fof_debug_trigger.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/fof_debug_trigger.bin-selfcheck.vcd \
  --enable-jtag --remote-jtag-port 23334 \
  > /tmp/issue6168-run/emu.log 2>&1

# 终端 2：驱动 JTAG 进入 Debug Mode 并等待程序结束
python3 case/programs/src/jtag_driver.py \
  --port 23334 \
  --emu-log /tmp/issue6168-run/emu.log
```

- 运行记录：`run/runs/fof_debug_trigger.bin-selfcheck/`（`emu.log`、`result.json`、`command.json`、`environment.json`）。
- 结果判定：`outcome=good_trap`，退出码 0，`selfcheck.matches_expected=true`，`diffs=[]`，未启用 difftest。
- 关键日志（`run/runs/fof_debug_trigger.bin-selfcheck/emu.log`）：
  - `L5: Core  0's Commit SHA is: 45eeffeb80, dirty: 0`
  - `L11: RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`
  - `L29901: ...HIT GOOD TRAP at pc = 0x80000104`
  - `L29902: Core-0 instrCnt = 24,496, cycleCnt = 32,956, IPC = 0.743294`
- 自检条件：`debug_routine` 在 Debug Mode 中配置 trigger[0] 并回读 `tdata1=0x6800000000001041`、`tdata2=0x80003081`；主程序在 M-mode 执行 `vsetvli e8,m1` 与 `vle8ff.v v1,(fof_buf)`，检查 `vl_after==1` 时输出 `BUG_REPRODUCED`，并在 `0x80000104` 执行 `.word 0x0005006b` 触发 `HIT GOOD TRAP`。该 `good_trap` 是构造程序用于表达 buggy RTL 行为的预期自检终止信号。
- 运行规模与时间：`instrCnt=24,496`、`cycleCnt=32,956`，历史耗时 `91.931 s`；完整波形 `run/wave_full/fof_debug_trigger.bin-selfcheck.vcd` 为 `7,110,976,110 bytes`（SHA256 `9421cc2e076f6f10cfc450cb3f38a24ff0af3f67439e68fdb4bbdefe551b8c8f`），分析完成后已清理，仅保留清理元数据，不进入 deliver。

## RTL 分析与最小复现

### RTL 源码证据（commit `45eeffeb8061530134449f3c44480f19ba7d2f78`）

- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:292-305`：
  - 第 292 行在合并写回有效且本端口存在异常/触发项时进入合并逻辑。
  - 第 294 行 `when(!entry.fof || vstart === 0.U)`：非 FOF 或 FOF 首元素（vstart=0）分支保存 `entry.vstart`、`entry.exceptionVec`、`entry.uop.trigger := selPort(0).trigger`（第 296-298 行）以及地址字段。
  - 第 303-305 行 `.otherwise`：FOF 非首元素分支仅执行 `entry.vl := Mux(entry.vl < vstart, entry.vl, vstart)`，完全跳过 `entry.uop.trigger` 与 `entry.exceptionVec` 的赋值。
- 缺陷链路：`vle8ff.v`（VlduType.vleff / unit-stride fault-only-first）的第 1 个元素有效地址 `fof_buf+1=0x80003081` 命中 `MemTrigger` 地址匹配（`tdata2` 低位匹配、高 16 字节块与基址相同），产生 `action=1`（Debug Mode）的 trigger 事件；该事件随向量访存写回进入 `VMergeBuffer` 的 FOF 非首元素合并分支，因 `.otherwise` 分支不保存 `entry.uop.trigger` 与 `entry.exceptionVec`，Debug Mode trap 被丢弃，同时 `vl` 被缩减为 `vstart=1`。
- 相关模块：`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala`；向量地址偏移与 `fof`/`vstart` 计算来自向量访存拆分与 `VSegmentUnit` 路径，`MemTrigger` 负责 load 地址匹配并输出 trigger/action。

### 构造程序与重建验证

- 原始输入只有 `case/attachments/issue-description.md`、`issue-metadata.json` 与 RTL 片段 `program-01.txt`，没有可直接运行的 `.bin`/`.elf`；已依据 issue 描述、RTL 根因与 RISC-V 规范构造纯汇编最小自检程序 `case/programs/src/fof_debug_trigger.s`，配套 `link.ld`、`build.sh` 与 `jtag_driver.py`。
- 程序流程：`_start` 打印 `BOOT`/`READY` 后在 `0x80000024` 等待 `done_flag`；JTAG 驱动通过 remote bitbang 使核心 halt，写入 PROGBUF 跳转到 `0x80002000` 的 `debug_routine` 并 postexec；`debug_routine` 选择 `tselect=0`，写 `tdata2=fof_buf+1`、`tdata1=0x6800000000001041`，等待 16 个 nop 后回读 `tdata1/tdata2` 存入 `vals`，写 `done_flag=1` 并通过 UART 输出 `D`，随后执行 `ebreak` 返回 Debug ROM；JTAG 驱动清除 `haltreq` 并 `resumereq`，主程序恢复后使能 `mstatus.FS/VS`，读回 trigger CSR，执行 `vsetvli e8,m1` 与 `vle8ff.v v1,(fof_buf)`，检查 `vl_after==1`，输出 `RESULT: tdata1=... tdata2=... vl_before=... vl_after=... BUG_REPRODUCED`，并在 `0x80000104` 执行 `.word 0x0005006b`。
- 编译/链接命令：`riscv64-unknown-elf-gcc -march=rv64gcv_zicsr_zifencei -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none -Wl,--no-relax -Wl,-T,link.ld -o <out>/fof_debug_trigger.elf fof_debug_trigger.s`，随后 `objcopy -O binary` 生成 BIN、`objdump -d -M no-aliases` 生成 disasm；封装脚本为 `case/programs/src/build.sh`。
- 重建验证：在隔离临时目录执行 `case/programs/src/build.sh`，重建的 `fof_debug_trigger.bin` 与保留产物逐字节一致（SHA256 相同）；ELF 的指令/数据内容与 `fof_debug_trigger.disasm` 的指令文本一致。ELF `.symtab` 含 GCC 临时对象文件名、disasm 首行含 ELF 输出路径，因此 ELF/disasm 文件哈希会随临时名或输出目录变化。
- 程序产物 SHA256：BIN `489dd51c886e63768ee0b302446b37a7c11d1c8990d51a5f7cef449fee3a367c`；ELF `e3cac645ab669586d7b9aedc5e38f08f2cec7031b1d851e27083fb102a005cdc`；disasm `1293c11add89bdb0d886179c06d804c8a59069e80bd202f7c06a2ce977f9b4a4`；source `cf2d3d8385ebf6ba75c59ffb78e1d3a82a8ebac5823dce06a38eef0b99073a3f`。

## RISC-V 规范分析

已完成规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：

- RISC-V Unprivileged ISA v20260120 §31.7.7（手册第 309 页 / PDF 第 328 页）：当 fault-only-first 指令在首元素之后的元素上会触发 debug data-watchpoint trap 时，实现不应缩减 vl，而应触发 debug trap，否则事件可能丢失。
- RISC-V Debug Specification 1.0 §5.2 Actions（手册第 60 页 / PDF 第 65 页）：action=1 表示进入 Debug Mode，dpc 指向保持程序流的下一条指令，且仅当 dmode=1 时合法。
- RISC-V Debug Specification 1.0 §5.5.2 Combined Accesses（手册第 63 页 / PDF 第 68 页）：向量加载应按多个大小为 SEW 的独立访存匹配 Trigger Module。
- RISC-V Debug Specification 1.0 §5.7.12 mcontrol6（手册第 78–83 页 / PDF 第 83–88 页）：load=1、action、match=0 (equal)、m=1 字段定义确认本测试的 trigger 配置合法且应触发 Debug Mode action。

DUT 在非首元素命中后将 vl 从 4 缩减为 1 且未进入 Debug Mode，构成明确的规范违背。

## 波形分析

已使用 wavekit 0.8.3 完成波形分析，`report/wave_analysis.json` 与 `report/wave_analysis_report.md` 记录：

- 波形一致性判定：`consistent`，置信度 `high`；C1（强制分析触发）、C2（目标 PC 解析）、C3（目标 PC 在反汇编中）、C4（目标 PC 在波形中观察到 17 次 ROB 提交事件）、C7（波形 UART 输出与运行日志 RESULT 行一致）为 `pass`；C5（trap mepc 对应目标 PC）与 C6（报告值与 CSR 映射）为 `unknown`，因为本缺陷本身不会发生 trap，且当前窗口未读取 trigger/VMergeBuffer 内部信号。
- 目标 PC：`0x80000068`（`vle8ff.v v1,(s4)`，反汇编 `80000068: 030a0087 vle8ff.v v1,(s4)`）；关键窗口 cycles `27218..27963`，窗口波形 `run/wave/fof_debug_trigger.bin-selfcheck_window.vcd`，事件文本 `run/wave/text/fof_debug_trigger.bin-selfcheck_events.txt`。
- 关键事件：W1 在 cycles 27368..27402 与 27663 观察到目标 PC `0x80000068` 退休提交；W3 在 cycle 33011 的 `TOP.SimTop.difftest_uart_out` 输出 `RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`，与日志一致；W4 目标 PC 对应反汇编指令 `vle8ff.v v1,(s4)`。
- 完整波形：`run/wave_full/fof_debug_trigger.bin-selfcheck.vcd`，`7,110,976,110 bytes`，SHA256 `9421cc2e076f6f10cfc450cb3f38a24ff0af3f67439e68fdb4bbdefe551b8c8f`，`complete=true`；分析完成后由 `wave_analyze.py` 自动调用清理流程删除，保留 `purged=true`、`purged_at` 与 `purge_reason` 元数据，不进入 deliver。交付关键窗口与清单见 `run/wave/` 与 `run/wave/wave_manifest.json`。

## 判定与推理

- 判定：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。
- 依据：在精确匹配的 RTL commit 45eeffeb8061530134449f3c44480f19ba7d2f78、DefaultConfig、NUM_CORES=1、trace VCD EMU 上，自检程序直接观测到 `vl_before=4 → vl_after=1` 且未进入 Debug Mode；触发器配置和地址匹配条件均已验证，RTL `VMergeBuffer` 非首元素分支丢弃 trigger 动作与异常信息，规范分析判定 violation，波形一致性判定 consistent。
- 交付目录：`2026_issue/2026_issue_deliver/kmhv2/issue-6168`（不包含 `run/wave_full/**`；完整波形仅在 workplace 暂存后清理并保留元数据）。
- 产物目录 `.`（workplace）· [result.json](../run/result.json)
