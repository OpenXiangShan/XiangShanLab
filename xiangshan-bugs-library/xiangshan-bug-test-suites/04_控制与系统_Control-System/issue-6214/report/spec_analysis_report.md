# #6214 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`（置信度 `high`）
- 对应运行证据：`run/runs/pm-load-trigger-len16-selfcheck/emu.log`、`run/runs/pm-load-trigger-len16-selfcheck/result.json`、`run/runs/trigger-control-untagged-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- RTL 证据：提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1137`（原始 `s1_vaddr` 送入 `loadTrigger`）与 `src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249`（`TriggerCmp` 低 `VAddrBits=50` 比较）；上游修复 `130149fc5f9547e735e8f1b647790d9409ff7e88`（PR #6311）改为 `s1_out.fullva`/`s1_fullva`。

## 规范依据

- 手册版本：RISC-V Privileged Architecture，v20260120 Official Release，`edition_status=latest_verified`，来源 https://docs.riscv.org/reference/isa/v20260120/ （经 `/xs-riscv-manual` 核验）
- 卷/章节：Volume II §18.2.6 Memory Accesses Subject to Pointer Masking
- 页码：手册第 200 页 / PDF 第 207 页
- 规范原文：
  > Pointer masking is also applied, when applicable, to the memory access address when matching address triggers in debug.
- 规范要求：当指针掩码适用于某次显式访存时，用于调试地址触发器匹配的访存地址也必须应用指针掩码（即使用掩码后的有效地址而不是原始带标签虚拟地址）。

补充规范依据：

- Volume II §18.2.6（手册第 198 页 / PDF 第 205 页）：
  > Pointer masking applies to all explicit memory accesses.
- Volume II §18.2.2 The “Ignore” Transformation（手册第 196 页 / PDF 第 203 页）：
  > When applied to a physical address, including guest-physical addresses (i.e., all cases except when the active satp register’s MODE field != Bare), the ignore transformation replaces the upper PMLEN bits with 0. This includes both the case of running in M-mode and running in other privilege modes with Bare address translation mode.
  >
  > `transformed_effective_address = {{PMLEN{0}}, effective_address[XLEN-PMLEN-1:0]}`
- Volume II §3.1.19 Machine Security Configuration (mseccfg) Register（手册第 58 页 / PDF 第 65 页）：
  > If the Smmpm extension is implemented, the PMM field enables or disables pointer masking (see ZPM) for M-mode according to the values in Table 21.
  PMM=0b11 对应 PMLEN=XLEN-48（RV64 上 PMLEN=16）。

## 行为对比

- Issue/架构期望：`mseccfg.PMM=PMLEN16`（`0b11`，写入 `0x300000000`）在 M-mode 生效，`mcontrol6` slot 0 配置 `M=1, load=1, match=EQ, tdata2=&cell=0x80001030`，目标 load `0x800000c8 ld t0,0(a0)` 的原始 `a0=0x0003000080001030` 经 PMLEN16 变换后有效地址为 `0x80001030`。比较必须使用 `0x80001030`，因此应命中触发器并在 `0x800000c8` 产生 M-mode breakpoint 异常（`mcause=3`、`mepc=0x800000c8`）。
- 实际 RTL 行为：数据访存路径正确使用掩码后的有效地址（TLB `fullva=0x80001030`，load 返回 `0x1122334455667788`），但 `LoadUnit.scala:1137` 将原始带标签 `s1_vaddr=0x0003000080001030` 送入 `loadTrigger.io.fromLoadStore.vaddr`；`TriggerCmp` 对 `VAddrBits=50` 位做 EQ 比较，tag bits 49:48=0b11 使 `0x0003000080001030[49:0] != 0x80001030`，结果 `tiggerVaddrHit_0=0`、`breakPointExp=0`，未触发异常，程序正常完成 load 后到达 `bug_triggered=0x80000300`（`run/runs/pm-load-trigger-len16-selfcheck/emu.log`：`HIT GOOD TRAP at pc = 0x80000300`）。
- 对照与偏差证据：PMM=0 且 `a0=0x80001030` 的对照组 `trigger-control-untagged` 在相同触发器配置下正常命中并在 cycle 8557 产生异常（`mcause=0x3`、`mepc=0x80000098`、`mtval=0x80001030`，`run/runs/trigger-control-untagged-selfcheck/emu.log`：`HIT GOOD TRAP at pc = 0x80000100`）。这排除触发器编程或断点使能问题，证明偏差仅在于带标签访问的触发器比较未应用指针掩码。波形逐周期证据见 `report/wave_analysis_report.md`。

## 判定与推理

- 为什么构成规范违背：§18.2.6 第 200 页明确要求调试地址触发器匹配时对访存地址应用指针掩码；实现中 `TriggerCmp` 接收的是未做 PMM 变换的原始 `vaddr`，与 `tdata2` 比较时保留了已被掩码的 tag bits，导致本应匹配的地址触发器漏触发，直接违背该规范性要求。该行为已在 `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 RTL 源码、主/对照程序运行日志与完整波形中相互印证，且上游 PR #6311 / `130149fc5f9547e735e8f1b647790d9409ff7e88` 正是将这处比较地址改为 PMM 归一化后的 `fullva`。
- 是否属于实现定义、未规定、扩展或 draft 行为：不是。§18.2.6 的触发地址匹配要求属于 v20260120 正式版 Ratified 文本；PMLEN16 值由 §3.1.19 表 19/表 21 明确定义。触发比较结果影响架构可见的断点异常是否产生，属于可观测架构行为。
- 替代解释或反例：已由对照组和波形排除触发器未编程、M-mode 断点使能缺失（`mstatus.MIE=1`、`mie=0`、`triggerCanRaiseBpExp=1`）、PMP 拒绝访存或地址翻译错误（无 page fault、load 数据正确）；主运行失败点已定位到 `loadTrigger` 比较输入为原始 `0x0003000080001030` 而非 `0x80001030`。StoreUnit `StoreUnit.scala:347` 存在对称的原始 `s1_in.vaddr` 传入路径，与上游修复一致，但本包未执行 store 触发程序。

## 覆盖范围与未确认项

- 已核对章节：Privileged v20260120 §18.2.6（printed 198/200，PDF 205/207）、§18.2.2（printed 196，PDF 203）、§3.1.19（printed 58，PDF 65）、§18.2.7（printed 199-200，PDF 206-207，Smmpm/mseccfg 说明）及 §18.1 effective address/transformed address 定义。
- 未核对 / 待确认：
  - Debug Spec v1.0 Sdtrig §5.5.4 关于窄 `tdata2` 地址比较宽度与符号扩展的独立问题（issue 评论 oChunCai 提到，PR #6311 后仍存在）未在本次 Privileged 卷分析中核验，本复现程序也不覆盖该场景。
  - StoreUnit store 触发器对称路径仅由 RTL 源码与上游 diff 确认，未运行 store 触发程序。
  - 未测试 hypervisor/VS-mode 指针掩码配置（henvcfg/hstatus），本复现使用 M-mode Smmpm `mseccfg.PMM`。

## 参考

- RISC-V Privileged Architecture v20260120 Official Release（latest_verified）：https://docs.riscv.org/reference/isa/v20260120/
- §18.2.6：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=207
- §18.2.6（显式访存列表）：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=205
- §18.2.2：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=203
- §3.1.19：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=65
- 包内证据：`case/issue.json`、`case/comments.md`、`case/programs/src/pm-load-trigger-len16.s`、`case/programs/src/trigger-control-untagged.s`、`run/runs/pm-load-trigger-len16-selfcheck/emu.log`、`run/runs/trigger-control-untagged-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 结构化 companion：`report/spec_analysis.json`
