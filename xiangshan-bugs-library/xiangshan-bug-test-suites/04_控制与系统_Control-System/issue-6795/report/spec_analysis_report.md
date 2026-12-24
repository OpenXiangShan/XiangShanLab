# #6795 RISC-V 规范分析

## 结论摘要

- 规范版本：RISC-V Privileged Architecture（Volume II），官方最新正式版 `v20260120`，经 `/xs-riscv-manual` 在线核验为 `latest_verified`（检查时间 2026-12-23，https://docs.riscv.org/reference/isa/ 报告 Official latest v20260120 / up to date）。
- 总体判定：`violation`（置信度 `high`）。
- 核心结论：当 `menvcfg.DTE=0` 时，实现虽然在架构可见层面把 `sstatus.SDT`、`vsstatus.SDT` 和 `henvcfg.DTE` 读为 0，但仍保留隐藏的原始 `reg_SDT=1`；随后执行 `csrsi sstatus,2` 请求 `sstatus.SIE=1` 时，隐藏 SDT 触发清 SIE 逻辑，导致 SIE 无法置 1。这违反 Ssdbltrp 在 `menvcfg.DTE=0` 时“ behaves as though Ssdbltrp is not implemented ”及 `sstatus.SDT`/`sstatus.SIE` 显式写入规则。

## 规范依据

### F1. Volume II §3.1 Machine-Level CSRs（menvcfg.DTE）

- 版本/章节：RISC-V Privileged Architecture v20260120，Volume II，§3.1 Machine-Level CSRs，印刷页 56，PDF 页 63。
- 规范原文：
  > The Ssdbltrp extension adds the double-trap-enable (DTE) field in menvcfg. When menvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is not implemented. When Ssdbltrp is not implemented sstatus.SDT, vsstatus.SDT, and henvcfg.DTE bits are read-only zero.
- 规范要求：`menvcfg.DTE=0` 时实现必须表现得如同未实现 Ssdbltrp，且 `sstatus.SDT`、`vsstatus.SDT`、`henvcfg.DTE` 为只读零；不得保留隐藏的 SDT 状态并影响其他架构状态。

### F2. Volume II §12.1.1.5 Double Trap Control in sstatus Register

- 版本/章节：RISC-V Privileged Architecture v20260120，Volume II，§12.1.1.5 Double Trap Control in sstatus Register，印刷页 115–116，PDF 页 122–123。
- 规范原文：
  > The S-mode-disable-trap (SDT) bit is a WARL field introduced by the Ssdbltrp extension to address double trap ...
  >
  > When the SDT bit is set to 1 by an explicit CSR write, the SIE (Supervisor Interrupt Enable) bit is cleared to 0. This clearing occurs regardless of the value written, if any, to the SIE bit by the same write. The SIE bit can only be set to 1 by an explicit CSR write if the SDT bit is being set to 0 by the same write or is already 0.
- 规范要求：只有显式 CSR 写把 SDT 置 1 时才清 SIE；如果同一次写没有把 SDT 置 1 且 SDT 已经为 0，则显式写可以把 SIE 置 1。

### F3. Volume II §2.4 CSR Field Modulation

- 版本/章节：RISC-V Privileged Architecture v20260120，Volume II，§2.4 CSR Field Modulation，印刷页 25，PDF 页 32。
- 规范原文：
  > If a write to one CSR changes the set of legal values allowed for a field of a second CSR, then unless specified otherwise, the second CSR’s field immediately gets an UNSPECIFIED value from among its new legal values. This is true even if the field’s value before the write remains legal after the write; the value of the field may be changed in consequence of the write to the controlling CSR.
  >
  > ... Let x be such a CSR field, and let y be the CSR field it aliases when writable. If a write to a controlling CSR causes field x to change from previously read-only to now writable, the new value of x is not UNSPECIFIED but instead immediately reflects the existing value of its alias y, as required.
- 规范要求：控制 CSR 改变另一 CSR 字段的合法值集合时，该字段应取新的合法值；只读/可写 alias 特例只规定可写时反映 alias 现有值，并未授权实现保留禁用后的隐藏状态并让其影响其他 CSR 写入副作用。

### F4. Volume II §15.2 Hypervisor and Virtual Supervisor CSRs（henvcfg.DTE / vsstatus）

- 版本/章节：RISC-V Privileged Architecture v20260120，Volume II，§15.2 Hypervisor and Virtual Supervisor CSRs，`henvcfg.DTE` 印刷页 160、PDF 页 167；`vsstatus` 位布局 Figure 99 印刷页 164、PDF 页 171。
- 规范原文：
  > The Ssdbltrp extension adds the double-trap-enable (DTE) field in henvcfg. When henvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is not implemented for VS-mode and the vsstatus.SDT bit is read-only zero.
- 补充：Figure 99（vsstatus when VSXLEN=64）中 bit 24 为 `SDT`、bit 1 为 `SIE`。
- 规范要求：`henvcfg.DTE=0` 时 `vsstatus.SDT` 只读零；本程序中可见 `vsstatus.SDT=0`、`henvcfg.DTE=0`，这一可见部分满足规范。

## 行为对比

- Issue/架构期望：先置 `menvcfg.DTE=1`、`henvcfg.DTE=1`，写入 `sstatus.SDT=1`、`vsstatus.SDT=1`，再关闭 `menvcfg.DTE=0`；确认可见 SDT/henvcfg.DTE 为 0 后执行 `csrsi sstatus,2` 请求 SIE，期望读回 `sstatus.SIE=1`，到达 `spec_passed`（PC `0x80000100`）。
- 实际 RTL 行为（本次 EMU 运行与波形）：
  - `run/runs/dte-sdt-sie-selfcheck/emu.log` 报告 `HIT GOOD TRAP at pc = 0x80000200`（`bug_triggered` marker），instrCnt=55，cycleCnt=4376。
  - 波形 `report/wave_analysis_report.md` 记录：cycle 4329 原始 `mstatus.reg_SDT=1`；cycle 4352 关闭 DTE 后 `menvcfg_DTE=0`、可见 `sstatus_SDT=0`，但原始 `mstatus.reg_SDT=1` 仍保持；cycle 4394 执行 `csrsi sstatus,2` 时 `wAliasSstatus_wen=1`、`wAliasSstatus_wdata=0x200000002`、`w_wen=0`，写后 cycle 4395 `mstatus.reg_SIE=0`、`mstatus.sstatus_SIE=0`、`sstatusRdata=0x200000000`；cycle 4425..4431 提交 PC `0x80000200`。
  - RTL 源码 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:578-593`（commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）显示 `writeSstatusSDT` 在 `DTE=0` 时回退为 `reg.SDT`，`writeSDT` 因隐藏 `reg.SDT=1` 被置位，随后 `reg.SIE := false.B`。
- 偏差与证据：可见 `sstatus.SDT=0` 与原始 `reg_SDT=1` 分离；隐藏状态被用于清除显式写入的 SIE，构成架构可见结果偏差。可见 `vsstatus.SDT`/`henvcfg.DTE=0` 则满足 F4 的只读零要求。

## 判定与推理

1. **F1（violation）**：`menvcfg.DTE=0` 的实现未做到“as though Ssdbltrp is not implemented”：保留隐藏的 `reg_SDT=1` 并使其参与后续写入副作用；虽然可见字段读为 0，但行为违反了该条的核心行为要求。
2. **F2（violation）**：`csrsi sstatus,2` 在可见 SDT 已经为 0、且本次写未将 SDT 置 1 的情况下，按 §12.1.1.5 应当可以设置 SIE=1；RTL 却因隐藏 SDT 清 SIE，使 SIE 保持 0。这是直接的规范违背。
3. **F3（violation）**：§2.4 说明字段调制与 alias 规则，不授权实现保留已禁用扩展的隐藏状态并将其用于其他 CSR 的写副作用；隐藏状态导致 F1/F2 的额外行为偏差。
4. **F4（compliant）**：本程序中可见 `vsstatus.SDT=0`、`henvcfg.DTE=0` 与规范一致；内部 `vsstatus.reg_SDT=1` 仅作为隐藏状态机制的旁证，不单独改变本程序可见 vsstatus 结果。
5. **替代解释与反例**：可考虑“实现保留隐藏状态但用 DTE 屏蔽可见读值”的解释；但规范明确要求 DTE=0 时表现为未实现 Ssdbltrp，且 §12.1.1.5 允许 SDT 为 0 时显式写 SIE=1，隐藏状态影响 SIE 无法由规范文本授权，因此不能解释为合法实现差异。

## 覆盖范围与未确认项

- 已核对章节：Volume II v20260120 §2.4（印刷页 25/PDF 32）、§3.1（印刷页 56/PDF 63）、§12.1.1.5（印刷页 115–116/PDF 122–123）、§15.2（印刷页 160/PDF 167，Figure 99 印刷页 164/PDF 171）、Chapter 17 Ssdbltrp 1.0（印刷页 194/PDF 201）。
- 未核对/未确认项：
  - Issue 未提供原始 ELF；复现程序由 `case/programs/src/dte-sdt-sie.s` 重建，ELF 标为 reconstructed，BIN 重建逐字节一致。
  - Issue 未给出精确 CONFIG；`KunminghuV2Config`/1 core 依据同 commit 的 issue-7229 运行证据推断，记录为 inferred。
  - 候选修复仅存在于 `case/attachments/issue-6795/source/program-03.txt`，本次未在修复版 RTL 上执行对照。
  - 本次运行使用 `--no-diff` 自检模式；NEMU 参考实现同样保留 SDT 状态，不能用来否定本规范违背；Issue 提及的 Spike #2374 补丁未在本次核验。
  - 未进行形式化模型检验；结论基于最新正式版规范文本、RTL 源码与本次运行波形。

## 参考

- RISC-V International 官方文档入口：https://docs.riscv.org/reference/isa/
- Privileged Architecture v20260120 PDF：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
  - §2.4 CSR Field Modulation：PDF 页 32，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=32
  - §3.1 Machine-Level CSRs：PDF 页 63，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=63
  - §12.1.1.5 Double Trap Control in sstatus Register：PDF 页 122，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=122
  - §15.2 henvcfg.DTE：PDF 页 167，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=167
  - §15.2 vsstatus Figure 99：PDF 页 171，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=171
  - Chapter 17 Ssdbltrp v1.0：PDF 页 201，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=201
- 相关包内证据：`report/wave_analysis.json`、`report/wave_analysis_report.md`、`case/issue.json`、`case/programs/programs.json`、`run/result.json`、`run/runs/dte-sdt-sie-selfcheck/emu.log`
- RTL 参考：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:578-593`（XiangShan commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）
