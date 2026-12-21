# #6001 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/aia-sei-riscv64-xs-selfcheck/emu.log`、`run/wave/aia-sei-riscv64-xs_window.vcd`（cycles 8566..9110）、`run/wave/text/aia-sei-riscv64-xs_events.txt`、`case/programs/disasm/aia-sei-riscv64-xs.disasm`
- 关键 RTL 依据：`abd0f867a86b66a92d4fc5d3c6d62944725c747f` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala:97-101,173-179`
- 核心判断：M-mode 通过 `mvip.SEIP` 注入、且无 APLIC/IMSIC 来源的 SEI 必须被赋予优先级 256；RTL 将其编码为 `prioNum=0`，导致它与优先级 5 的 SSI 竞争时错误胜出，`stopi` 返回 `IID=9/IPRIO=0`（读回 `0x90000`），违反 AIA §5.4.1、Table 12 与 §5.4.2。

## 规范依据

### F1 注入 SEI 的优先级编号（AIA 1.0 §5.4.1）

- 手册版本：The RISC-V Advanced Interrupt Architecture, Version 1.0, Revised 20250312。
- 卷/章节：§5.4.1 Configuring priorities of major interrupts at supervisor level。
- 页码：手册第 65 页 / PDF 第 66 页（该段从手册第 64 页 / PDF 第 65 页续至第 65 页 / PDF 第 66 页）。
- 规范原文：
  > If bit 9 for a supervisor external interrupt (SEI) is one in mideleg or mvien and in mvip, causing sip.SEIP to be one, but there is no supervisor-level interrupt from the hart’s external interrupt controller (APLIC or IMSIC), then a priority number for the SEI is not supplied by the external interrupt controller as usual. In that case, the SEI is assigned a priority number of 256.
- 规范要求：当 `sip.SEIP=1` 由 `mvip.SEIP` 注入产生、且没有 APLIC/IMSIC 提供的外部 SEI 时，SEI 的优先级编号必须是 256，而不是默认或 0。

### F2 `stopi` 的最高优先级中断报告（AIA 1.0 §5.4.2）

- 手册版本：同 F1。
- 卷/章节：§5.4.2 Supervisor top interrupt CSR (stopi)。
- 页码：手册第 65 页 / PDF 第 66 页。
- 规范原文：
  > When there is a pending-and-enabled major interrupt for supervisor level, field IID is the major identity number of the highest-priority interrupt, and field IPRIO indicates its priority.
- 补充规则：优先级编号大于 255 时 `IPRIO` 报告为 255（最低可表示优先级）；优先级编号在 1..255 时 `IPRIO` 输出原值。
- 规范要求：当 SSI（优先级 5）与注入 SEI（优先级 256）同时在挂起且使能时，最高优先级中断为 SSI，`stopi` 应报告 `IID=1, IPRIO=5`，不得报告 `IID=9, IPRIO=0`。

### F3 优先级编号比较与默认顺序（AIA 1.0 §5.4.1 Table 12）

- 手册版本：同 F1。
- 卷/章节：§5.4.1 Table 12 Effect of the supervisor-level iprio array on the priorities of interrupts taken in S-mode。
- 页码：手册第 64 页 / PDF 第 65 页。
- 规范原文：
  > When an interrupt’s priority number in the array is zero (either read-only zero or set to zero), its priority is the default order from Section 5.1. ... Table 12. Effect of the supervisor-level iprio array on the priorities of interrupts taken in S-mode. For interrupts with the same priority number, the default order of Section 5.1 prevails.
- 规范要求：优先级编号 256 及以上的中断排在 255 之后（更低优先级）；只有在优先级编号确实为 0 时才按 §5.1 默认顺序排序。注入 SEI 按 §5.4.1 被赋予 256，不能当作数值 0 与优先级 5 比较。
- 补充：AIA §5.1 Table 8（手册第 54 页 / PDF 第 55 页）给出的默认顺序 `9, 1, 5` 仅适用于“优先级编号为 0”的情形，且原文明示默认顺序仅在同特权级中断竞争时适用；本问题中 SEI 的优先级编号是 256，因此不能借默认顺序或 0 值覆盖 Table 12 比较规则。

### F4 M-mode 注入 `SEIP` 的合法性（Privileged v20260120 §3.1.9）

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release。
- 卷/章节：Volume II §3.1.9 Machine Interrupt (mip and mie) Registers。
- 页码：手册第 45 页 / PDF 第 52 页。
- 规范原文：
  > SEIP is writable in mip, and may be written by M-mode software to indicate to S-mode that an external interrupt is pending.
- 规范要求：M-mode 软件写 `mip.SEIP`（本问题经 `mvip.SEIP` 别名）使 S-mode 看到挂起的 SEI 是合法机制，因此本复现场景成立。

## 行为对比

- Issue/架构期望：M-mode 注入 `mvip.SEIP=1` 且无外部 EIC 时，SEI 优先级编号为 256；与优先级 5 的 SSI 竞争时 SSI 胜出，`stopi` 为 `IID=1/IPRIO=5`，自检输出 `=== PASS ===`。
- 实际 RTL 行为：
  - `run/runs/aia-sei-riscv64-xs-selfcheck/emu.log` 输出：
    - `[*] observed sip=0x202 sie=0x202`
    - `[*] observed stopi=0x90000 iid=9 iprio=0`
    - `[*] spec expects iid=1 iprio=5 when SSI(prio=5) competes with software-only SEI(prio=256)`
    - `=== BUG CONFIRMED? ===`
  - 完整波形（`run/wave_full/aia-sei-riscv64-xs-selfcheck-2.vcd`）在 cycles `8566..9110` 内显示：
    - `cycle=8589`：`siregRData=0x500`，`io_in_sie_SSIE=1`、`io_in_sie_SEIE=1`；
    - `cycle=8606`：`io_in_sip_SSIP=1`，SSI 候选 `hsipriosSort_28_prioNum=5`；
    - `cycle=8623`：`io_in_sip_SEIP=1`、`mip.mvip_SEIP=1`，SEI 候选同时输出 `hsipriosSort_27_greaterThan255=0`、`hsipriosSort_27_isZero=0`、`hsipriosSort_27_prioNum=0`；
    - `cycle=8607 -> 8624`：`hsipriosReg_3_idx` 由 `0x1c`（SSI）变为 `0x1b`（SEI），`hsipriosReg_3_prioNum` 由 `5` 变为 `0`，`stopi_IID` 由 `1` 变为 `9`，`stopi_IPRIO` 由 `5` 变为 `0`；
    - 目标 PC `0x80000180`（`csrr a0,stopi`，`0xdb002573`）在 cycles `8716..8738` 提交；`stopi` 的读回值为 `0x90000`。
  - 关键窗口 `run/wave/aia-sei-riscv64-xs_window.vcd` 与文本事件 `run/wave/text/aia-sei-riscv64-xs_events.txt` 保存了上述证据。
- 偏差与证据：
  - `InterruptFilter.scala:97-101` 在缺陷提交 `abd0f867a8` 中仅从 `stopei.IPRIO[10:8]` 推导 `greaterThan255`，没有处理 `mvip.SEIP` 注入且无外部 EIC 的分支；
  - `InterruptFilter.scala:173-179` 的 `minSelect` 直接比较 `prioNum` 最小值，导致注入 SEI 的 `prioNum=0` 被当作最高优先级，压过 SSI 的 `5`；
  - 修复提交 `4bece77adfda491d393e697ce8d5734492b0a359` 新增 `injectSEI` / `SEIfromEIC`，并将注入且非 EIC 来源的 SEI 标记为 `greaterThan255=1`，与 AIA §5.4.1 的 256 优先级要求一致。

## 判定与推理

- 为什么构成规范违背：规范对“无 EIC 来源的注入 SEI”给出了明确且唯一的优先级编号 256；RTL 将其实现为 `prioNum=0` 且 `greaterThan255=0`，造成与 SSI 比较时顺序颠倒，并使 `stopi` 报告了错误的中断身份和优先级。这是规范定义行为与 RTL 实际行为的直接冲突，不是实现定义差异。
- 是否属于实现定义、未规定、扩展或 draft 行为：AIA 1.0 §5.4.1/§5.4.2 与 Table 12 对注入 SEI 优先级及 `stopi` 报告均有明确规范要求，并非实现定义或未规定；Privileged §3.1.9 也明确允许软件写 `SEIP` 注入。
- 替代解释或反例：程序不是通过外部 APLIC/IMSIC 产生 SEI，而是通过 `mvip.SEIP` 注入，这正是 §5.4.1 明确覆盖的情形；波形显示 `mvip.SEIP=1` 且 `greaterThan255=0, prioNum=0`，因此不存在“由 EIC 提供更低优先级”或其他配置原因可解释 `stopi=0x90000`。后续 traps（cycles 8772/8810）是目标指令之后的 `ecall`，与本规范违背无关。

## 覆盖范围与未确认项

- 已核对章节：AIA 1.0 §5.1 Table 8、§5.4.1（含 Table 12）、§5.4.2；Privileged v20260120 §3.1.9。
- 已核对证据：附件自检程序运行日志、完整波形关键窗口、反汇编、RTL 源码相关路径与修复提交。
- 未核对 / 待确认：未使用 Spike/NEMU 独立参考模型复核；未覆盖真实 APLIC/IMSIC 外部中断来源的 SEI 场景；触发 commit 由时间线推断并经 EMU marker/源码交叉确认。

## 参考

- RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
  - §3.1.9 Machine Interrupt (mip and mie) Registers：手册第 45 页 / PDF 第 52 页
- The RISC-V Advanced Interrupt Architecture, Version 1.0, Revised 20250312
  - §5.1 Table 8：手册第 54 页 / PDF 第 55 页
  - §5.4.1 Table 12：手册第 64 页 / PDF 第 65 页
  - §5.4.1 Configuring priorities of major interrupts at supervisor level：手册第 64-65 页 / PDF 第 65-66 页
  - §5.4.2 Supervisor top interrupt CSR (stopi)：手册第 65 页 / PDF 第 66 页
- XiangShan issue #6001：https://github.com/OpenXiangShan/XiangShan/issues/6001
- XiangShan RTL `abd0f867a86b66a92d4fc5d3c6d62944725c747f`：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala:97-101,173-179`
- XiangShan 修复提交 `4bece77adfda491d393e697ce8d5734492b0a359`（PR #6010）
