# #6182 RISC-V 规范分析

## 结论摘要

总体判定：**violation**（违反规范），置信度：high。

问题 #6182 报告：清除 `mstatus.MIE` / `sstatus.SIE` / `vsstatus.SIE` 后仍会接收过期中断。构造的最小自检程序在精确匹配的 RTL EMU 上复现：8/8 次尝试在 `csrci mstatus,8` 清除 `mstatus.MIE` 之后仍进入 M-mode supervisor timer interrupt trap，trap 入口 `mstatus.MPIE=0` 且 `mepc=0x8000006c` 紧随 `csrci` 指令，违反 RISC-V 特权架构“xIE=0 时全局禁用该特权级中断”的要求。

## 规范依据

引用手册：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture，**v20260120 Official Release**（经 `/xs-riscv-manual` 校验为最新正式版），官方地址 https://docs.riscv.org/reference/isa/v20260120/ ，PDF https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf 。

### F1：M-mode 中断仅在 mstatus.MIE=1 时全局使能

- 卷：privileged
- 章节：§3.1.6.1 Privilege and Global Interrupt-Enable Stack in mstatus register
- 页码：手册第 32 页 / PDF 第 39 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=39）
- 规范原文：
  > When a hart is executing in privilege mode x, interrupts are globally enabled when xIE=1 and globally disabled when xIE=0. Interrupts for lower-privilege modes, w<x, are always globally disabled regardless of the setting of any global wIE bit for the lower-privilege mode.
- 规范要求：在 M-mode 下，只有 `mstatus.MIE=1` 时 M-mode 中断才全局使能；`mstatus.MIE=0` 时不得接收 M-mode 中断。
- 行为对比：期望在 `0x80000068` 的 `csrci mstatus,8` 清除 MIE 后，即使 `mip.STIP=1`、`mie.STIE=1`、`mideleg=0`，也不得进入 trap（`TRAPS=0`、`STALE=0`、`RESULT: CLEAN_NO_STALE_INTERRUPT`）；实际 EMU 8/8 次进入 supervisor timer interrupt trap，输出 `ATTEMPTS=0000000000000008 TRAPS=0000000000000008 STALE=0000000000000008 MCAUSE=8000000000000005 MSTATUS=0000040A00001800 MEPC=000000008000006C` 与 `RESULT: STALE_INTERRUPT_TAKEN`。
- 判定与推理：**violation**。`mstatus.MIE=0` 时 M-mode 中断被架构全局禁用，而实现仍然接收中断，直接违反上述规范。
- 证据引用：`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log` 第 8-9 行；`run/result.json` 的 `deterministic_evidence`；`case/programs/disasm/repro_stale_intr_mie_clear.disasm` 的 `0x80000064-0x8000006c`。

### F2：trap 入口将 trap 前 MIE 写入 MPIE 并清零 MIE

- 卷：privileged
- 章节：§3.1.6.1 Privilege and Global Interrupt-Enable Stack in mstatus register
- 页码：手册第 32 页 / PDF 第 39 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=39）
- 规范原文：
  > When a trap is taken from privilege mode y into privilege mode x, xPIE is set to the value of xIE; xIE is set to 0; and xPP is set to y.
- 规范要求：trap 入口硬件把 trap 前的 xIE 复制到 xPIE，并将 xIE 清零；因此 trap 入口快照中 `MPIE=0` 证明 trap 发生前 `mstatus.MIE` 已经是 0。
- 行为对比：trap 入口 `mstatus=0x0000040A00001800`，其中 MIE（bit 3）=0、MPIE（bit 7）=0、MPP（bits 12:11）=3（M-mode）；`mepc=0x8000006c` 正是 `0x80000068` 处 `csrci mstatus,8` 之后的第一条 `addi x0,x0,0`。自检程序将所有“中断且 MPIE=0”的 trap 计为过期中断，8 次尝试全部命中（`STALE=0000000000000008`）。
- 判定与推理：**violation**。合法使能的 M-mode 中断在 trap 前必有 MIE=1，入口应观察到 MPIE=1；实际 MPIE=0 证明 trap 在 MIE=0 时被接收，且 `mepc` 指向清除 MIE 指令的下一条指令，排除中断发生在 MIE=1 合法窗口的可能。
- 证据引用：`case/programs/disasm/repro_stale_intr_mie_clear.disasm` 的 `0x80000064-0x8000006c` 与 `mtrap`（`0x800001c0`）；`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log` 第 8 行；`report/wave_analysis_report.md`。

### F3：M-mode trap 入口对 MPIE/MIE 与 mepc/mcause 的硬件写入

- 卷：privileged
- 章节：§15.6.2 Trap Entry
- 页码：手册第 181 页 / PDF 第 188 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=188）
- 规范原文：
  > When a trap is taken into M-mode, virtualization mode V gets set to 0, and fields MPV and MPP in mstatus (or mstatush) are set according to Table 52. A trap into M-mode also writes fields GVA, MPIE, and MIE in mstatus/mstatush and writes CSRs mepc, mcause, mtval, mtval2, and mtinst.
- 规范要求：进入 M-mode trap 时硬件写入 mstatus 的 MPIE/MIE 以及 mepc、mcause 等 CSR。
- 行为对比：trap handler 读到的 `mcause=0x8000000000000005`（最高位为 1 表示中断，异常码 5 为 supervisor timer interrupt；`mideleg=0` 路由至 M-mode）、`mstatus=0x0000040A00001800`、`mepc=0x8000006c` 为硬件 trap 入口写入值，其中 MPIE=0 反映 trap 前的 MIE 状态。
- 判定与推理：**violation**。该条确认 CSR 快照来源于架构 trap 入口状态而非软件人为构造，因此 MPIE=0 可作为 trap 前 MIE=0 的可靠证据。
- 证据引用：`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log` 第 8 行；`case/programs/src/repro_stale_intr_mie_clear.s` 的 `mtrap` handler。

## 覆盖范围与未确认项

- 未运行完整 RISC-V 架构合规套件；验证范围限于单一精确匹配 RTL EMU 配置（DefaultConfig、1 core）上的构造自检程序。
- 仅实际触发 issue 标题中的 M-mode `mstatus.MIE` 场景；静态分析提及的 `sstatus.SIE` / `vsstatus.SIE` 对应路径未分别构造复现。
- 复现使用 `--no-diff` selfcheck 模式，无外部 NEMU/Spike 参考轨迹；规范判定基于上述正式版手册条文及程序自检结果。

## 参考

- The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release: https://docs.riscv.org/reference/isa/v20260120/
- PDF: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
- §3.1.6.1（手册第 32 页 / PDF 第 39 页）
- §15.6.2（手册第 181 页 / PDF 第 188 页）
