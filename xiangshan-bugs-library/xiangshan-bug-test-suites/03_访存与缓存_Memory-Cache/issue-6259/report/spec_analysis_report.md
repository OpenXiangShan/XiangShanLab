# #6259 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu/emu.log:5,10-19,29841-29844`、`case/programs/disasm/bug-6126-hlv-spvp-pmp-riscv64-xs.disasm:186,226`、`report/wave_analysis_report.md`

本 issue 报告 `HLV.WU` 在 M-mode 且 `hstatus.SPVP=0` 时未按 VU 有效权限执行最终 PMP 检查。RISC-V 特权手册明确规定 `HLV/HLVX/HSV` 的显式内存访问使用由 `hstatus.SPVP` 决定的 VS/VU 有效权限，且不受 MPRV 影响；PMP 检查适用于有效权限为 S/U 的访问，违规必须精确触发 trap。实测 `HLV.WU` 在未锁定 PMP deny 页 `0x80100000` 上返回受保护数据 `0x5ec3e7` 且 `trap_count=0`，仅在锁定 entry0 后才 trap，构成明确的 ISA 规范违背。

## 规范依据

- 手册版本：RISC-V Unprivileged and Privileged Architecture, v20260120 Official Release
- URL：`https://docs.riscv.org/reference/isa/v20260120/`

### Volume II §15.3.1 Hypervisor Virtual-Machine Load and Store Instructions

- 卷/章节：Volume II §15.3.1 Hypervisor Virtual-Machine Load and Store Instructions
- 页码：手册第 168 页 / PDF 第 175 页
- 规范原文：
  > Each instruction performs an explicit memory access with an effective privilege mode of VS or VU. The effective privilege mode of the explicit memory access is VU when hstatus.SPVP=0, and VS when hstatus.SPVP=1.
- 规范要求：`hstatus.SPVP=0` 时，HLV.WU 的显式内存访问必须使用 VU 有效权限。

### Volume II §15.2 Hypervisor and Virtual Supervisor CSRs

- 卷/章节：Volume II §15.2 Hypervisor and Virtual Supervisor CSRs
- 页码：手册第 153 页 / PDF 第 160 页
- 规范原文：
  > SPVP controls the effective privilege of explicit memory accesses made by the virtual-machine load/store instructions, HLV, HLVX, and HSV.
- 规范要求：`hstatus.SPVP` 控制 HLV/HLVX/HSV 显式访存的有效权限。

### Volume II §15.4 Machine-Level CSRs

- 卷/章节：Volume II §15.4 Machine-Level CSRs
- 页码：手册第 172 页 / PDF 第 179 页
- 规范原文：
  > MPRV does not affect the virtual-machine load/store instructions, HLV, HLVX, and HSV. The explicit loads and stores of these instructions always act as though V=1 and the nominal privilege mode were hstatus.SPVP, overriding MPRV.
- 规范要求：HLV 系列指令不受 MPRV 影响，始终按 `V=1` 且名义权限为 `hstatus.SPVP` 的方式访问。

### Volume II §3.7 Physical Memory Protection

- 卷/章节：Volume II §3.7 Physical Memory Protection
- 页码：手册第 70 页 / PDF 第 77 页
- 规范原文：
  > PMP checks are applied to all accesses whose effective privilege mode is S or U, including instruction fetches and data accesses in S and U mode, and data accesses in M-mode when the MPRV bit in mstatus is set and the MPP field in mstatus contains S or U.
  >
  > PMP violations are always trapped precisely at the processor.
- 规范要求：有效权限为 VU（U）的访问必须经过 PMP 检查；命中拒绝规则时必须在处理器上精确触发异常。

## 行为对比

- Issue/架构期望：M-mode 下 `hstatus.SPVP=0`、`vsatp=0`、`hgatp=0`，PMP entry0 为覆盖 `0x80100000` 的未锁定 NAPOT deny、entry1 为 allow-all 时，`HLV.WU` 必须按 VU 权限命中 entry0 并触发 load access fault（`mcause=5`，`mtval=0x80100000`），不得返回受保护数据。
- 实际 RTL 行为：
  - `HLV.WU` 测试：`val=0x5ec3e7, trap_count=0, mcause=0, mtval=0x0`，未 trap 且返回受保护数据（`emu.log:16`）。
  - 随后打印 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`（`emu.log:19`）。
  - 将 `pmpcfg0` 置为 `0x1f98` 锁定 entry0 后，控制组 `HLV.WU` 才出现 `trap_count=1, mcause=5`（`emu.log:17-18`），说明只在 M-mode 未锁定条目被忽略时出错。
  - 程序随后在 `pc=0x800003c2` 主动触发 `HIT BAD TRAP`，`instrCnt=22664`、`cycleCnt=82384`（`emu.log:29841-29842`）。
- 波形证据：目标 PC `0x8000029a` 在 ROB commit 观察到 2 次（`cycle=52667`、`53228`）；后续控制组 `0x80000320` 的 trap 记录为 `mcause=0x5, mepc=0x80000320, mtval=0x80100000`；波形 UART 输出包含 `BUG REPRODUCED` 自检行（`report/wave_analysis_report.md`、`report/wave_analysis.json:W1,W2,W4`）。
- RTL 根因：`TLB.scala` 已按 `hstatus.SPVP` 计算出有效 mode，但下游 `MemBlock.scala` 仍把 M-mode 的 `tlbcsr.priv.dmode=3` 传给 `PMPChecker`。`PMP.scala` 在 M-mode 下忽略未锁定 deny 条目并由 entry1 放行，导致 `HLV.WU` 返回受保护数据。后续修复提交 `04c0d157ef640ae8a1dad564953c846d7551e7d5`（PR #6250）在 `TlbIO` 增加 `pmpMode` 并传入 `PMPChecker`，直接证实该缺陷。

## 判定与推理

- 为什么构成规范违背：`HLV.WU` 的有效权限由 `hstatus.SPVP` 决定，与实际处于 M-mode 无关；SPVP=0 时该访问是 VU 访问，必须命中未锁定 PMP deny 规则并产生精确 load access fault。实际返回 `0x5ec3e7` 且不 trap，违反了 §15.3.1、§15.2、§15.4 和 §3.7。
- 是否属于实现定义或未规定行为：不属于。SPVP 对 HLV 家族有效权限的控制、MPRV 不覆盖该规则以及 PMP 对 S/U 有效权限访问的检查均为规范性要求，没有实现选择空间。
- 替代解释与反例：NEMU reference 同样存在最终 PMP 检查忽略 SPVP 的缺陷，因此 difftest 静默不能说明 RTL 正确；程序自身对 trap/mcause/mtval 的检查、锁定 PMP entry0 后的控制组行为以及上游修复提交相互印证，排除了配置或模型差异。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.3.1（第 168/175 页）、§15.2（第 153/160 页）、§15.4（第 172/179 页）、§3.7（第 70/77 页）。
- 已核对证据：`run/runs/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu/emu.log`、`run/result.json`、`case/programs/disasm/bug-6126-hlv-spvp-pmp-riscv64-xs.disasm`、`case/programs/src/bug-6126-hlv-spvp-pmp-riscv64-xs.s`、`report/wave_analysis.json`、`case/issue.json`。
- 未核对 / 待确认：未运行完整架构合规测试套件；未穷举两阶段地址翻译组合；自动波形分析读取有限 PC/CSR/UART 信号，未逐周期重建完整流水线因果链，根因另由 RTL 源码和修复提交佐证。

## 参考

- Volume II v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=175`、`#page=160`、`#page=179`、`#page=77`
- Issue：`https://github.com/OpenXiangShan/XiangShan/issues/6259`
- RTL commit：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`
- Fix commit：`04c0d157ef640ae8a1dad564953c846d7551e7d5`
