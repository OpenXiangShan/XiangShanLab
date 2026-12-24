# #7123 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log`、`case/programs/src/repro_plic_eidelivery.s`、`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302`（RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`）

## 规范依据

- 手册版本：The RISC-V Advanced Interrupt Architecture（RISC-V AIA），v1.0 正式版（docs.riscv.org 官方参考库 `https://docs.riscv.org/reference/aia/` 重定向到 `/reference/aia/v1.0/`；官方 PDF `https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf`），edition_status：`latest_verified`
- 卷/章节：AIA v1.0 §3.8.1 External interrupt delivery enable register (eidelivery)，以及 §3.10 Interrupt delivery and handling
- 页码：§3.8.1 手册第 27 页 / PDF 第 28 页；§3.10 手册第 30 页 / PDF 第 31 页
- 规范原文：
  > eidelivery is a WARL register that controls whether interrupts from this interrupt file are delivered from the IMSIC to the attached hart so they appear as a pending external interrupt in the hart’s mip or hgeip CSR. Register eidelivery may optionally also support the direct delivery of interrupts from a PLIC (Platform-Level Interrupt Controller) or APLIC (Advanced PLIC) to the attached hart. Three possible values are currently defined for eidelivery:
  >
  > 0 = Interrupt delivery is disabled
  >
  > 1 = Interrupt delivery from the interrupt file is enabled
  >
  > 0x40000000 = Interrupt delivery from a PLIC or APLIC is enabled (optional)
  >
  > If eidelivery supports value 0x40000000, then a specific PLIC or APLIC in the system may act as an alternate external interrupt controller for the attached hart at the same privilege level as this interrupt file. When eidelivery is 0x40000000, the interrupt file functions the same as though eidelivery is 0, and the PLIC or APLIC replaces the interrupt file in supplying pending external interrupts at this privilege level at the hart.
  >
  > The eidelivery register affects only whether an external interrupt appears in a hart’s *ip register (MEI or SEI in mip or sip, or a bit in hgeip) and what the source of such an interrupt may be (either the interrupt file or a separate external interrupt controller such as an APLIC).
  >
  > （§3.10）When interrupt delivery is disabled by an interrupt file’s eidelivery register (eidelivery = 0), the interrupt signal from the interrupt file is held de-asserted (false).
- 规范要求：machine-level `eidelivery=0` 表示禁止外部中断投递；此时外部中断（MEI/SEI 等）不得在 hart 的 `*ip`（如 `mip.MEIP`）中出现，包括来自 PLIC 的外部中断源。只有当实现可选支持 `eidelivery=0x40000000` 时，PLIC 才能作为该特权级的外部中断源替代 IMSIC 投递；且规范明确 `eidelivery=0` 时的投递是禁用的。

## 行为对比

- Issue/架构期望：写入 machine-level IMSIC `eidelivery`（`miselect=0x70`，`mireg`）为 0 后，即使 PLIC 源 1 处于 pending 并已使能给 context 0，`mip.MEIP`（bit 11）必须保持 0；程序自检输出 `PASS`。
- 实际 RTL 行为：在 `3624cdcaa` / `XSNoCTopConfig` / 1-core 隔离构建的 trace-enabled EMU 上运行 `case/programs/bin/repro_plic_eidelivery.bin`，UART RESULT 行为 `RESULT:  eidelivery=0000000000000000 pending=0000000000000002 mip=0000000000000800 mie=0000000000000000 BUG_REPRODUCED`（`run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log`），即程序将 `eidelivery` 写 0 并读回 `0`、PLIC source 1 pending 位（bit 1）为 1、`mie=0`，但 `mip=0x800` 表明 `mip.MEIP`（bit 11）为 1，程序按 `BUG_REPRODUCED` 分支结束于 `HIT GOOD TRAP at pc = 0x800001a0`。
- 偏差与证据：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302` 在 `3624cdcaa` 上为 `regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip`，其中 `platformIRP.MEIP` 来自 `csrIn.externalInterrupt.meip`（PLIC，`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:170`），`aiaToCSR.meip` 来自 `imsic.toCSR.pendings(0)`（`CSR.scala:234`）。`ChiselAIA/src/main/scala/IMSIC.scala:258,262` 将 `eidelivery` 写值掩码为 `x & 1.U`，且 `IMSIC.scala:324` 仅在 `eidelivery(0)` 与 `eidelivery(...,1)===0` 时拉高 IMSIC pending；然而 `MachineLevel` 对 `platformIRP.MEIP`（PLIC）与 `aiaToCSR.meip`（IMSIC pending）直接做逻辑或，未用 `eidelivery` 门控 PLIC 路径，导致 `eidelivery=0` 时 PLIC 请求仍置位 `mip.MEIP`，并可能触发 M-mode 外部中断。

## 判定与推理

- 为什么构成规范违背：AIA §3.8.1 规定 `eidelivery=0` 时外部中断投递被禁用，且 eidelivery 影响外部中断是否出现在 hart 的 `*ip` 寄存器中；§3.10 进一步说明中断信号保持 de-asserted。当前 RTL 将可选 PLIC 直连路径无条件与 IMSIC pending 相或，使 `eidelivery=0` 不能屏蔽 PLIC 来源的 MEIP，违反禁用语义。
- 是否属于实现定义、未规定、扩展或 draft 行为：`0x40000000` 的 PLIC/APLIC 直连支持是规范明确标注的 optional 实现能力；本设计未实现该选项（`fixEIDelivery(x) = x & 1.U` 只接受 0/1），因此不能以“支持 PLIC 直连”为由在 `eidelivery=0` 时仍让 PLIC 驱动 `mip.MEIP`。规范为 ratified 正式版，非 draft。
- 替代解释或反例：若实现支持 `eidelivery=0x40000000`，软件写入 `0x40000000` 后 PLIC 驱动 MEIP 才符合预期；但本测试写入并读回 `eidelivery=0`，不属于该可选模式。此外 `eidelivery` 仅影响 `*ip` 与来源，不改变 `*topei`（§3.8.1），本用例并未依赖 `mtopei`。参考手册核验说明：已先调用 `/xs-riscv-manual` 检查 RISC-V 特权架构手册最新正式版 `v20260120`（checked_at `2026-12-23T14:58:38+08:00`，`latest_verified`），该卷仅在 CSR listing 提及 `eidelivery`，不包含 AIA §3.8.1 规范正文；因此规范正文直接核验自官方 AIA v1.0 文档与 PDF（`https://docs.riscv.org/reference/aia/v1.0/`、`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf`）。

## 覆盖范围与未确认项

- 已核对章节：AIA v1.0 §3.8.1（printed page 27 / PDF page 28）、§3.10（printed page 30 / PDF page 31）；RISC-V Privileged ISA Manual v20260120 中 `eidelivery` 相关 CSR listing 仅确认该 CSR 存在，不含 AIA 规范条款。
- 未核对 / 待确认：未核对 PLIC 规范（RISC-V PLIC v1.0.0）与 AIA 中 supervisor/VS 级 eidelivery 对本缺陷的扩展影响；本 issue 聚焦 machine-level `eidelivery=0` 与 `mip.MEIP`，运行证据仅覆盖 M-mode PLIC context 0。

## 参考

- https://docs.riscv.org/reference/aia/v1.0/index.html
- https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf
- https://docs.riscv.org/reference/isa/v20260120/index.html
- `case/programs/src/repro_plic_eidelivery.s`、`case/programs/disasm/repro_plic_eidelivery.disasm`
- RTL @ `3624cdcaa6e8db6f969120fb983d800a2d9005d7`：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:170,234`、`ChiselAIA/src/main/scala/IMSIC.scala:258,262,324`
