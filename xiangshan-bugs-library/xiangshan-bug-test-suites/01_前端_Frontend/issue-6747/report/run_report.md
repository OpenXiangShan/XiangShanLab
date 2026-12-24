# #6747 Execute breakpoints misfire after MIE/SIE updates — 复现报告

核心bug:前端 PreDecode/F3 用组合信号 triggerCanRaiseBpExp 按当前 mstatus.MIE/sstatus.SIE 生成 action=0 execute trigger 标记，但只更新 MIE/SIE 的 csrs/csrc mstatus/sstatus 写入不在 NewCSR.flushPipe 中，已预取的目标指令保留旧 trigger 标记，导致 0→1 漏触发、1→0 误触发。

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (commit=2acbf327cf)
∧ (RTL 未实现 tcontrol.mte/mpte，采用 Debug Spec §5.4 方案 1)
∧ (tselect=0)
∧ (tdata1=0x6000000000000044，action=0 execute trigger，mode=m)
∧ (tdata2=0x80000030)
∧ (执行前 mstatus.MIE=0)
∧ (执行 csrsi mstatus, 8 使 mstatus.MIE 由 0 变为 1)
∧ (紧邻其后的 bp_target=0x80000030 为 addi x5,x5,1)
∧ (bp_target 已在待执行前端流水线中预取且携带按旧 MIE=0 生成的 trigger 标记)
∧ (csrsi mstatus, 8 未产生 triggerFrontendChange 或 flushPipe)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (commit=2acbf327cf) ∧ (RTL 未实现 tcontrol.mte/mpte，采用 Debug Spec §5.4 方案 1) ∧ (tselect=0) ∧ (tdata1=0x6000000000000044，action=0 execute trigger，mode=m) ∧ (tdata2=0x80000030) ∧ (执行前 mstatus.MIE=0) ∧ (执行 csrsi mstatus, 8 使 mstatus.MIE 由 0 变为 1) ∧ (紧邻其后的 bp_target=0x80000030 为 addi x5,x5,1) ∧ (bp_target 已在待执行前端流水线中预取且携带按旧 MIE=0 生成的 trigger 标记) ∧ (csrsi mstatus, 8 未产生 triggerFrontendChange 或 flushPipe) ⇒ action=0 execute trigger 在 mstatus.MIE=1 下命中，目标指令不提交，发生 breakpoint 异常，mcause=3、mepc=0x80000030、mtval=0x80000030，mstatus.MPIE=1、MIE=0

- 以上为 A-n0 主路径（MIE 0→1 漏触发）的合取式；其余主案例为互斥的对称路径，仅在报告中说明而不并入同一合取式：B-n0 为 M 态 `csrci mstatus, 8`（MIE 1→0）后目标 `0x80000034` 不应触发 breakpoint；SA-n0/SB-n0 为 `medeleg[3]=1` 且 S 态 `csrs/csrci sstatus, 2` 更新 SIE 后目标 `0x80000084` 的委托 breakpoint 对应规则。

## 基本信息

- Issue：`#6747`（`[Bug][kunminghu-v2] Execute breakpoints misfire after MIE/SIE updates`）
- 判定 verdict：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`program_reproduced=true`
- 原始 difftest 判定：`reproduced`（9 个 run 中 4 个主案例在目标指令处出现成对反向的 breakpoint 触发差异，5 个控制实验触发结果与参考一致）
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`（短 SHA `2acbf327cf`，`kunminghu-v2` 分支，issue Environment/附件 `environment.json` 的 `dut_head`）
- 配置：`DefaultConfig` / `NUM_CORES=1`（issue 未显式写明，由单核日志与精确提交构建配置证据确定；`config_verified=true`、`config_match=true`）
- 选定 EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic`
  - SHA256：`40142976e40d5071cf55bc31d2eb5c9818d2fee3b7e32a49658148af1a662775`，大小 `279862496` 字节
  - 构建证据：`artifacts/emulator/build-dynamic.log`，`make CONFIG=DefaultConfig NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=0 WITH_CHISELDB=1 ... emu -j12`，干净 checkout，`[CommitIDModule] SHA=2acbf327cf`、`dirty=0`、rc=0；构建于隔离环境，因共享静态精确提交 EMU 加载动态 Spike 参考库时因静态/动态 libstdc++ TLS 符号不匹配 SIGSEGV（静态构建保留在 `artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08` 及 `artifacts/emulator/build.log` 作为来源记录）
- 参考模型：Spike，包内 `artifacts/references/ready-spike.so`，SHA256 `45329fdec4c8ae8cfd3f931cdd2636745d0575c6179cc4cc0f90576c340442eb`，大小 `9960808` 字节；issue 原始 `reference_sha256=4ef822...` 本地不可得，`commit_verified=false` 已在记录中如实标记
- 候选程序：issue 附件 `sdtrig-reproducer.zip` 的 9 个 case（A-n0、B-n0、SA-n0、SB-n0、C0、HS0、LDA、LDB、STA），四件套位于 `case/programs/{bin,elf,disasm,src}/`，运行 BIN 来自 `case/programs/bin/`
- 运行次数：9 次，全部使用 trace-enabled 精确提交动态 EMU 与 Spike difftest，并在 `run/wave_full/` 生成完整 VCD；单次运行超时 300 秒，`--ram-size=2GB -I 2000 -C 200000`，未使用 `-b`/`-e`

## 运行结果

| 程序 / run | outcome | exit_code | 终结日志 | instrCnt | cycleCnt | 关键 diffs | 结论 |
|---|---|---:|---|---:|---:|---|---|
| `A-n0` (`run/runs/A-n0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0x86551ea5958e` | 19 | 8354 | t0/t1/t2/mstatus/mepc/mtval/mcause；RTL `mcause=0, mepc=0`，参考 `mcause=3, mepc=0x80000030` | MIE 0→1 后目标 0x80000030 漏 breakpoint，目标指令提交 |
| `B-n0` (`run/runs/B-n0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0xfffe53914f29e917` | 16 | 8364 | t0/mstatus/mepc/mtval/mcause；RTL `mcause=3, mepc=0x80000034`，参考无 trap | MIE 1→0 后目标 0x80000034 误 breakpoint，`MPIE=0` |
| `SA-n0` (`run/runs/SA-n0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0xb7a66eb58e74` | 38 | 8498 | t0/t1/s0/mstatus/sstatus/sepc/stval/scause；RTL `scause=0, sepc=0`，参考 `scause=3, sepc=0x80000084` | SIE 0→1 且 `medeleg[3]=1` 后目标 0x80000084 漏 delegated breakpoint |
| `SB-n0` (`run/runs/SB-n0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0xffffb253096e5c24` | 35 | 8508 | t0/mstatus/sstatus/sepc/stval/scause；RTL `scause=3, sepc=0x80000084`，参考无 trap | SIE 1→0 且 `medeleg[3]=1` 后目标 0x80000084 误 delegated breakpoint，`SPIE=0` |
| `C0` (`run/runs/C0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0xfffe76553f30dfee` | 15 | 8355 | 仅 t2（right=1, wrong=0）；commit trace `[13] exception pc 0x80000030 cause 3` | 常量 MIE=1 控制：触发结果与参考一致，仅 handler-step 偏移 |
| `HS0` (`run/runs/HS0-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0xfffef8f5e3baa6f6` | 34 | 8496 | 仅 t2（right=1, wrong=0）；commit trace `[30] exception pc 0x80000084 cause 3` | 非委托 HS 控制：触发结果与参考一致，仅 handler-step 偏移 |
| `LDA` (`run/runs/LDA-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0x8000005c` | 23 | 8349 | 仅 t2（right=1, wrong=0）；commit trace `[17] exception pc 0x80000050 cause 3` | load 数据触发控制：触发结果与参考一致，仅 handler-step 偏移 |
| `LDB` (`run/runs/LDB-spike/emu.log`) | `limit` | 0 | `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000060` | 2000 | 10381 | 无 difftest diff；MIE=0 下 load 未触发 | 常量 MIE=0 控制：未触发，命中指令上限 |
| `STA` (`run/runs/STA-spike/emu.log`) | `diff_mismatch` | 1 | `ABORT at pc = 0x8000005c` | 23 | 8350 | 仅 t2（right=1, wrong=0）；commit trace `[17] exception pc 0x80000050 cause 3` | store 数据触发控制：触发结果与参考一致，仅 handler-step 偏移 |

- 运行命令模板（各 run 的 `command.json`/`result.json:command` 与下述一致）：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic -i case/programs/bin/<stem>.bin --diff artifacts/references/ready-spike.so --ram-size=2GB -I 2000 -C 200000 --dump-wave-full --wave-path=run/wave_full/<stem>-spike.vcd`。
- 主案例证据细节：
  - `A-n0`：`run/runs/A-n0-spike/emu.log:43` 提交 `[14] commit pc 0000000080000030 ... data 6000000000000045`，目标指令未被 breakpoint 拦截；`emu.log:79-87` diffs 显示 RTL `mcause=0`、`mepc=0`、`mtval=0`、`mstatus=0x0000000a00000008`，参考 `mcause=3`、`mepc=0x80000030`、`mtval=0x80000030`、`mstatus=0x0000040a00001880`。
  - `B-n0`：`run/runs/B-n0-spike/emu.log:42` `[14] exception pc 0000000080000034 ... cause 0000000000000003`，在 MIE=0 下误触发 breakpoint；`emu.log:77-83` 显示 RTL `mcause=3`、`mepc=0x80000034`、`mstatus=0x0000040a00001800`（MPIE=0），参考无 trap。
  - `SA-n0`：`run/runs/SA-n0-spike/emu.log:60` 提交 `[30] commit pc 0000000080000084 ... data 0000000080000081`，目标指令提交而未触发 delegated breakpoint；`emu.log:96-105` 显示 RTL `scause=0`、`sepc=0`、`sstatus=0x0000000200000002`，参考 `scause=3`、`sepc=0x80000084`、`sstatus=0x0000000200000120`（SPIE=1）。
  - `SB-n0`：`run/runs/SB-n0-spike/emu.log:61` `[31] exception pc 0000000080000084 ... cause 0000000000000003`，在 SIE=0 下误触发 delegated breakpoint；`emu.log:96-103` 显示 RTL `scause=3`、`sepc=0x80000084`、`sstatus=0x0000000200000100`（SPIE=0），参考无 trap。
- 控制实验说明：`C0`/`HS0`/`LDA`/`STA` 的 commit trace 均明确显示在正确目标 PC/指令处以 cause 3 触发异常，与参考的触发结论一致；剩余 diffs 仅为 handler-step 的 `t2` 偏移（right=1, wrong=0），属于 issue README 记录的 handler-step 比较偏移，不改写触发是否发生的架构结论。`LDB` 在 MIE=0 时未触发、全程无 difftest diff，因程序循环运行至 `-I 2000` 上限，`pc=0x80000060`、`diffs=[]`。
- 与 issue 原始 dirty:1 构建日志对照：issue 附件日志来自 `dut_build_dirty_flag=1` 且带未归档补丁的构建，日志中 B-n0/SB-n0 含更多寄存器/pc 差异且 commit trace 带汇编助记符；本次 clean 精确提交动态构建复现了完全相同的核心模式（A/SA 漏触发，B/SB 误触发，控制实验一致），但具体 log 行号、首次分叉时的附加寄存器差异及早停时间与 dirty 日志不完全相同；该差异已如实记录，不宣称逐行一致。
- 程序四件套：9 个程序均具备 `case/programs/{bin,elf,disasm,src}/<stem>.*`，SHA256 记录在 `case/programs/programs.json` 与 `run/result.json:programs`。用本地 `riscv64-unknown-elf-as/ld/objcopy` 回编译的 9 个 BIN 均与保留 BIN 逐字节一致；完整 ELF 因 `.riscv.attributes` 架构字符串不同（原始 `$xrv64i2p1_m2p0_a2p1_f2p2_d2p2_zicsr2p0_zifencei2p0_zmmul1p0`，本地多 `_zaamo1p0_zalrsc1p0`）不逐字节一致，但 `.text`/`.data` 载荷一致，已在 `programs.json` 的 `rebuild.elf_mismatch` 中明确记录。

## AI 语义复核

- 状态：`ok`；语义结论：`matches_issue`（置信度 `high`，`run/result.json:ai_triage`）
- Issue 期望：action=0 execute trigger 必须遵循紧邻 CSR 更新后的 `mstatus.MIE`/`sstatus.SIE`：A-n0（MIE 0→1）/SA-n0（SIE 0→1 且 `medeleg[3]=1`）目标指令应触发 breakpoint（`mcause`/`scause=3`，`mepc`/`sepc=bp_target`）；B-n0（MIE 1→0）/SB-n0（SIE 1→0）目标指令不应触发。
- 实际观察：A-n0/SA-n0 目标指令正常提交且 `mcause`/`scause` 为 0，漏掉 breakpoint；B-n0/SB-n0 在目标指令处误触发 breakpoint（`mcause`/`scause=3`，`mepc`/`sepc` 为目标 PC，`MPIE`/`SPIE=0`）。四个控制实验触发结果与参考一致（`C0`/`HS0`/`LDA`/`STA` 仅在 handler-step `t2` 与参考有偏移，`LDB` 无触发并停在 `-I` 上限）。
- 复核理由：主案例的差异集中在目标指令是否发生 breakpoint 以及对应 trap CSR，随 MIE/SIE 写入方向成对反转；同一程序在 Spike 参考上行为符合规范。没有无关架构状态漂移，也不是单纯 handler 步进偏移，足以支持 issue 的核心结论。
- 替代解释排查：
  - 参考/环境不匹配：已使用干净精确提交 `2acbf327cf` 动态 EMU（`dirty=0`）、`DefaultConfig`/1 core、Spike 参考；四个主案例稳定复现。
  - 触发配置或程序错误：程序来自 issue 附件，反汇编确认 `tselect`/`tdata2`/`tdata1` action=0 配置正确，`csrs/csrc` 紧邻 `bp_target`；相同 BIN 在 Spike 上行为符合规范。
  - 仅 handler-step 差异：主案例是 breakpoint 事件发生/不发生（`mcause`/`scause` 0 与 3、`mepc`/`sepc` 0 与目标地址）的架构差异，不是 handler 内比较偏移。
- 关键证据行：`run/runs/A-n0-spike/emu.log:43,79-87`；`run/runs/B-n0-spike/emu.log:42,77-83`；`run/runs/SA-n0-spike/emu.log:60,96-105`；`run/runs/SB-n0-spike/emu.log:61,96-103`；控制对照见 `run/runs/C0-spike/emu.log`、`HS0-spike/emu.log`、`LDA-spike/emu.log`、`STA-spike/emu.log` 的 exception 行及仅 `t2` diff、`LDB-spike/emu.log` 的 `EXCEEDING CYCLE/INSTR LIMIT` 行。

## RTL 分析

- 以下源码均按精确提交 `2acbf327cf7fb514593acc00d4c41117ec499e08` 读取（`git show`/`git grep` 该提交对象），不以当前工作树文件作证。
- 关键机制：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1181-1183` 定义组合信号 `triggerCanRaiseBpExp`：当处于 M 态且 `mstatus.MIE=0`、或 `medeleg.EX_BP=1` 且 S 态 `sstatus.SIE=0`、或 `medeleg.EX_BP=1 && hedeleg.EX_BP=1` 且 VS 态 `vsstatus.SIE=0` 时抑制 action=0 breakpoint 触发；实现采用 Debug Spec §5.4 方案 1（未实现 `tcontrol.mte/mpte`）。
  - `NewCSR.scala:997-999` 的 `flushPipe` 仅包含 `resetSatp || triggerFrontendChange || floatStatusOnOff || vectorStatusOnOff || vstartChange || frmChange`；仅更新 `mstatus.MIE`/`sstatus.SIE` 的 CSR 写入不会产生 `triggerFrontendChange` 或 `flushPipe`，前端不会因此重取指。
  - `NewCSR.scala:1203` 将 `triggerCanRaiseBpExp` 送入 `debugMod.io.in.triggerCanRaiseBpExp`；`NewCSR/Debug.scala:94-96,118-122,132` 中 `frontendTriggerUpdate` 仅来自 `tdata1/tdata2` 更新，并向预译码广播 `triggerCanRaiseBpExp`；`triggerFrontendChange := frontendTriggerUpdate` 不覆盖 MIE/SIE-only 写入。
  - `src/main/scala/xiangshan/backend/decode/PreDecode.scala:449-501` 的 `FrontendTrigger` 在取指/预译码阶段用组合 `io.frontendTrigger.triggerCanRaiseBpExp` 与 PC 比较并生成 `TriggerUtil.triggerActionGen(...)` 结果，`io.triggered(i) := triggerAction`，该标记随后沿流水线传递；`src/main/scala/xiangshan/backend/decode/Debug.scala`、`DebugLevel.scala:406-417`、`frontend/IFU.scala:946-983`、`frontend/Frontend.scala:121,125`（`DelayN(io.csrCtrl, 2)`）及 `DecodeUnit.scala:936`（`exceptionVec(breakPoint) := TriggerAction.isExp(ctrl_flow.trigger)`）完成传播与异常生成。
  - 由于目标指令在 `csrs/csrc mstatus/sstatus` 之后已预取，其前端 trigger tag 使用写入前的旧 MIE/SIE 值：0→1 时旧值 0 导致误抑制（A-n0/SA-n0 漏触发），1→0 时旧值 1 导致误放行（B-n0/SB-n0 误触发）。这与 4 个主案例的成对反向架构差异及波形中目标 PC 处的提交/CSR trap 状态完全一致。
- 结论：运行时 RTL 缺陷，非参考模型/环境/程序问题，也非构建期或配置类问题。

## RISC-V 规范分析

- 已按约束先调用 `/xs-riscv-manual` 核验，但该 skill 覆盖 RISC-V ISA 手册（非特权/特权卷），不覆盖 Debug Specification；因此控制性规范直接查阅并核验官方 RISC-V 文档站发布的 **The RISC-V Debug Specification, Version 1.0, Revised 2025-02-21: Ratified**（2026-12-23 核对官方页面），来源与版本如实记录。
- 详细报告：`report/spec_analysis_report.md`，结构化结果：`report/spec_analysis.json`，总体判定 `violation`（置信度 `high`）。
- 主要依据：
  - Debug Specification §5.4 **Native Triggers**，手册第 61–62 页 / PDF 第 66–67 页（方案 1 在第 62 页 / PDF 第 67 页）：支持 action=0 trigger 的 hart 必须采用方案 1 或方案 2；方案 1 规定 M 态 `mstatus.MIE=0` 时阻止 action=0 trigger 匹配/触发；若 `medeleg[3]=1`，S 态 `sstatus.SIE=0` 时同样阻止；若 `medeleg[3]=1 && hedeleg[3]=1`，VS 态 `vsstatus.SIE=0` 时同样阻止。
  - §5.2 Actions（action=0 raise breakpoint exception）与 §5.3 Priority（PDF 第 65–68 页 / 印刷页 60–63）确认 action=0 触发对应 breakpoint exception 及触发优先级。
  - 官方 PDF：<https://docs.riscv.org/reference/debug/_attachments/riscv-debug-specification.pdf#page=67>（PDF SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`, 119 页）。
- 结论：本实现选择方案 1 且 `medeleg` 可配置；A/B/SA/SB 的行为违反 §5.4 方案 1 对 M/S 态的强制门控要求，判定 `violation`。VS 态 + `hedeleg[3]=1` 条件因 issue 附件未提供对应程序而未单独运行验证，记录为 `not_verified`。

## 波形分析

- 强制门禁已满足：`reproduced=true && is_rtl_bug=true`，全部 9 个 run 均用 trace-enabled EMU 通过 `--dump-wave-full` 捕获完整 VCD 于 `run/wave_full/`，随后由 `scripts/wave_analyze.py`（wavekit 0.8.3，`TOP.clock` 上升沿）分析并生成派生关键窗口 `run/wave/<run>_window.vcd`、`run/wave/text/<run>_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.{json,md}`。
- 一致性判定：`bug_consistency.verdict=consistent`，置信度 `high`，`status=pass`。9 个 run 均解析出正确目标 PC 与反汇编指令（A-n0 0x80000030 `addi`、B-n0 0x80000034 `addi`、SA-n0/SB-n0 0x80000084 `addi`、C0 0x80000030、HS0 0x80000084、LDA/STA 0x80000050 load/store、LDB 0x80000054 `ld`），在波形 PC/ROB 信号中观察到目标 PC，trap 快照/CSR diffs 与运行日志一致：
  - B-n0 在 cycle 8414 观察到 `mcause=0x3, mepc=0x80000034, mstatus=0x40a00001800`，对应误触发；
  - SB-n0 在 cycle 8558 观察到 `scause=0x3, sepc=0x80000084, sstatus=0x200000100`，对应误触发；
  - C0 cycle 8405、HS0 cycle 8546、LDA/STA cycle 8399/8400 均观察到目标 PC 对应的 cause=3 trap，与 commit trace 一致；
  - A-n0 波形确认目标 PC 0x80000030 被提交且 CSR 保持 `mcause=0, mepc=0, mstatus=0x0a00000008`；SA-n0 确认目标 PC 0x80000084 被提交且 `scause=0, sepc=0, sstatus=0x200000002`；LDB 无 trap，与 limit run 一致。
- 覆盖与限制：自动脚本读取了有限的 PC/CSR/UART 信号（40 个信号），完成确定性核对；完整流水线因果链未由自动脚本证明，需结合 RTL 静态分析（见“RTL 分析”）。LDB 自动一致性为 `partially_consistent`（无 trap/CSR 期望可核对），其余 8 个 run 为 `consistent`，聚合无矛盾项为 `consistent`（high）。
- 完整波形清理：9 个 VCD 共 `15,245,796,474` 字节，已在报告完成后经 `scripts/purge_full_waves.py` 清理；`run/result.json:wave.full_waveforms`、各 `run/runs/*/result.json:wave.full`、`run/wave/wave_manifest.json:full_waveforms`、`report/wave_analysis.json:full_waveforms` 均保留 `path`、`bytes`、`sha256`、`complete=true`、`purged=true`、`purged_at`、`purge_reason` 元数据；`deliver/` 不包含 `run/wave_full/**`。

## 结论

- 判定：`reproduced`；`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。
- 理由：四个 issue 主案例在干净精确提交 `2acbf327cf`、`DefaultConfig`/1 core 的 trace+difftest EMU 与 Spike 参考上全部复现 issue 所述动作（MIE/SIE 0→1 漏 breakpoint、1→0 误 breakpoint；M/S 两态与委托场景均覆盖），控制实验触发结果与参考一致；RISC-V Debug Spec 1.0 §5.4 判定构成 violation；波形一致性为 `consistent`（high）。
- 限制：原始 issue 构建 dirty:1 且补丁未归档，本次使用 clean 精确提交重建，日志细节（附加寄存器差异/终止时机）与 dirty 日志不完全一致；issue 原始 Spike 参考 SHA256 不可得，使用本地 `ready-spike.so` 并如实标记 `commit_verified=false`；`DefaultConfig`/1 core 由日志与构建证据推断；ELF 重建仅 `.riscv.attributes` 字符串不同，BIN 逐字节一致；VS 态 `hedeleg[3]=1` 未单独运行；自动波形脚本只核对了有限信号，完整因果解释结合 RTL 源码分析；完整波形已按策略清理并保留元数据。
