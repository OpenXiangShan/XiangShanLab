# #6381 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log`、`case/programs/disasm/sstatus_dte0_sdt1.disasm`、`run/wave/text/sstatus_dte0_sdt1.bin-selfcheck_events.txt`、RTL `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:576-597 @ e12436c7c`

本 issue 在 `menvcfg.DTE=0` 时将 `mstatus.SDT` 置 1，然后显式写 `sstatus.SIE=1`。RTL 实际清除了 `mstatus.SIE`（以及 `sstatus.SIE`），使显式写 `sstatus.SIE=1` 静默失效；而清 `mstatus.SDT=0` 后的对照组写 `sstatus.SIE=1` 正常生效。该行为不符合 RISC-V 特权架构对 `Ssdbltrp`、`menvcfg.DTE` 与 `sstatus.SDT/SIE` 的规定。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §3.1.18 Machine Environment Configuration (menvcfg) Register
- 页码：手册第 56 页 / PDF 第 63 页
- 规范原文：
  > The Ssdbltrp extension adds the double-trap-enable (DTE) field in menvcfg. When menvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is not implemented. When Ssdbltrp is not implemented sstatus.SDT, vsstatus.SDT, and henvcfg.DTE bits are read-only zero.
- 规范要求：`menvcfg.DTE=0` 时，实现应表现得如同未实现 `Ssdbltrp`；`sstatus.SDT` 为只读 0，S-mode 的 `sstatus` 写不应产生 `Ssdbltrp` 的 SDT=1 副作用。

- 卷/章节：Volume II §12.1.1.5 Double Trap Control in sstatus Register
- 页码：手册第 115 页 / PDF 第 122 页
- 规范原文：
  > When the SDT bit is set to 1 by an explicit CSR write, the SIE (Supervisor Interrupt Enable) bit is cleared to 0. This clearing occurs regardless of the value written, if any, to the SIE bit by the same write. The SIE bit can only be set to 1 by an explicit CSR write if the SDT bit is being set to 0 by the same write or is already 0.
- 规范要求：只有当显式 CSR 写把 SDT 置 1 时，SIE 才必须清零；当 SDT 已为 0（或同一写将其清零）时，显式写 SIE=1 应能置位 SIE。`menvcfg.DTE=0` 下 `sstatus.SDT` 是只读 0，因而写 `sstatus.SIE=1` 不满足“把 SDT 置 1”的前提。

- 卷/章节：Volume II Chapter 17 "Ssdbltrp" Double Trap Extension, Version 1.0
- 页码：手册第 194 页 / PDF 第 201 页
- 规范原文：
  > The Ssdbltrp extension adds the menvcfg.DTE (See Machine Environment Configuration (menvcfg) Register) and the sstatus.SDT fields (See Supervisor Status (sstatus) Register). If the hypervisor extension is additionally implemented, then the extension adds the henvcfg.DTE (See Hypervisor Environment Configuration Register (henvcfg)) and the vsstatus.SDT fields (See Virtual Supervisor Status (vsstatus) Register).
  >
  > See Double Trap Control in sstatus Register for the operational details.
- 规范要求：`Ssdbltrp` 的 S-mode 双陷阱控制由 `menvcfg.DTE` 与 `sstatus.SDT` 共同定义；DTE 关闭时，不应通过 `sstatus` 写入路径触发 S-mode 的 SDT=1 副作用。M-mode 对 `mstatus.SDT` 的直接写仍需按 M-mode 语义处理，但 `sstatus` 别名写在 `menvcfg.DTE=0` 时应看作 `sstatus.SDT` 只读 0。

## 行为对比

- Issue/架构期望：在 `menvcfg.DTE=0` 且 `mstatus.SDT=1` 时，写 `sstatus.SIE=1` 不应清除 `mstatus.SIE`；随后 `sstatus.SIE=1`、`mstatus.SIE=1`、`mstatus.SDT=1`，而 `sstatus.SDT` 仍读为 0。清 `mstatus.SDT=0` 后的对照组写 `sstatus.SIE=1` 同样应成功。
- 实际 RTL 行为：`RESULT: 00 00 00 01 00 01 01 ...`。`menvcfg.DTE=0`（byte 0），case 1 写 `sstatus.SIE=1` 后 `sstatus.SIE=0`（byte 1）、`mstatus.SIE=0`（byte 2）、`mstatus.SDT=1`（byte 3）、`sstatus.SDT=0`（byte 4）；case 2 清 `mstatus.SDT` 后写 `sstatus.SIE=1`，`sstatus.SIE=1`（byte 5）、`mstatus.SIE=1`（byte 6）。
- 偏差与证据：波形 cycle 8343 显示 `mstatus=0xa01000000`（SDT=1、SIE=0）；cycle 8356..8368 在目标 PC `0x80000022`（`csrs sstatus,t0`）提交窗口内 `mstatus` 未置 SIE=1；cycle 8392 对照组清 SDT/SIE 后为 `0xa00000000`，cycle 8409 写 `sstatus.SIE=1` 后变为 `mstatus=0xa00000002`、`sstatus=0x200000002`。这与 `run/wave/text/sstatus_dte0_sdt1.bin-selfcheck_events.txt` 和运行日志完全一致。

## 判定与推理

- 为什么构成规范违背：`menvcfg.DTE=0` 时规范明确规定实现表现得如同未实现 `Ssdbltrp`，`sstatus.SDT` 为只读 0；因此显式写 `sstatus.SIE=1` 时，`SDT` 并未由 `sstatus` 写置 1，规范不要求也不允许再触发 SDT=1 带来的 SIE 清零副作用。实际 RTL 却清除了 `mstatus.SIE` 与 `sstatus.SIE`，使显式写 `sstatus.SIE=1` 失效，违反了 §3.1.18 与 §12.1.1.5 的规范组合要求。
- RTL 直接原因：`MachineLevel.scala:576-597 @ e12436c7c` 中
  `writeSstatusSDT := Mux(this.menvcfg.DTE.asBool, wAliasSstatus.wdataFields.SDT.asBool, reg.SDT.asBool)`，
  随后 `writeSDT := Mux(w.wen, writeMstatusSDT, wAliasSstatus.wen && writeSstatusSDT)`，并在 `when (writeSDT)` 中执行 `reg.SIE := false.B`。当 `menvcfg.DTE=0`、`mstatus.SDT=1` 时，`writeSstatusSDT` 取 `reg.SDT=1`，导致 `sstatus` 写路径误触发 `writeSDT` 并清 `reg.SIE`。正确行为应在 `menvcfg.DTE=0` 时让 `sstatus` 别名写不产生 SDT=1 的副作用。
- 是否属于实现定义、未规定、扩展或 draft 行为：`Ssdbltrp` 在 v20260120 手册中为 ratified 扩展（Preface 列出 `Ssdbltrp Extension 1.0 Ratified`）；`menvcfg.DTE=0` 时的只读语义和 `sstatus.SDT/SIE` 的副作用规则均由规范明确规定，不属于实现定义或未规定行为。
- 替代解释或反例：不能以“写 `sstatus` 时 `mstatus.SDT` 已为 1”为由认为应清 SIE，因为规范约束的是 `sstatus.SDT` 是否由该显式写置 1，而 `menvcfg.DTE=0` 下 `sstatus.SDT` 只读 0。程序中 `sstatus.SDT` 实际读回 0 也验证了这一点；对照组 SDT=0 时同一个 `sstatus.SIE=1` 写成功，排除了普通 CSR 写故障。

## 覆盖范围与未确认项

- 已核对章节：§3.1.18、§12.1.1.5、Chapter 17、Preface 中 `Ssdbltrp` 版本与 ratify 状态。
- 已核对行为：`menvcfg.DTE=0`、`mstatus.SDT` 直接写、`sstatus.SIE` 写副作用、`sstatus.SDT` 只读 0、SDT=0 对照组。
- 未核对 / 待确认：未在独立 Spike/NEMU 环境比较参考行为（issue 指出参考模型也可能有同类缺陷）；未覆盖 M-mode 双陷阱、`vsstatus`/`henvcfg.DTE`、中断投递路径等其他 `Ssdbltrp` 场景。

## 参考

- RISC-V Privileged Architecture v20260120, §3.1.18, printed page 56: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=63
- RISC-V Privileged Architecture v20260120, §12.1.1.5, printed page 115: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=122
- RISC-V Privileged Architecture v20260120, Chapter 17, printed page 194: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=201
- RTL：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:576-597 @ e12436c7cba86b195deec24981976d78bc263661`
- 运行与波形：`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`run/wave/text/sstatus_dte0_sdt1.bin-selfcheck_events.txt`
