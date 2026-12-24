# #7134 RISC-V 规范分析

## 来源与版本

- 规范：The RISC-V Instruction Set Manual
- 版本：`v20260120 Official Release`（经 `/xs-riscv-manual` 在线核验为最新正式版；核验时间 `2026-12-23T11:24:12+08:00`）
- 卷：Volume II: Privileged Architecture — PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`
- 官方文档入口：`https://docs.riscv.org/reference/isa/`
- 页面编号说明：以下同时给出规范印刷页（printed page）与 1-based PDF 页（pdf_page）。

## 总体结论

- 总体判定：`violation`（置信度 `high`）
- 在 `menvcfg.DTE==0` 或 `henvcfg.DTE==0` 时，`vsstatus.SDT`（bit 24）规范要求为 read-only zero，对它的写入必须被忽略；但 DUT 在禁用窗口执行 `csrw vsstatus, (SDT|SIE)` 后仍将底层存储的 SDT 置 1，并在两个 DTE 都使能后读回 `0x01000002`（SDT=1 且 SIE=1 同时成立）。该状态既违反只读位写忽略要求，也违反 SDT/SIE 互斥要求，并且在 live VS-mode（`V=1`）通过 `csrr sstatus` 可见。
- 运行证据：`run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log` UART `RESULT` 行输出 `r0=0000000001000002 r1=0000000001000002 r2=0000000001000002 ... BUG_REPRODUCED`（三子测试均读到 SDT|SIE 同时为 1）；RTL 缺陷位置为 `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50` @ `3c75c53c90`。

## 规范条款与逐项分析

### F1 读写 CSR 中的只读位写入必须被忽略

- 文献：Privileged Architecture，Volume II，`v20260120`，§2.1 CSR Address Mapping Conventions，印刷页 13，PDF 页 20
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=20`
- 规范原文：
  > A read/write register might also contain some bits that are read-only, in which case writes to the read-only bits are ignored.
- 要求：`vsstatus` 是读写 CSR；当 DTE 组合禁用时，其中 `SDT` 位是只读 0，写该位的值必须被忽略。
- 观测：R0（`menvcfg.DTE=1, henvcfg.DTE=0`）在 `0x80000074` 执行 `csrw vsstatus, 0x01000002`，随后使能 `henvcfg.DTE=1`，在 `0x8000007c` 读回掩码值为 `0x01000002`；R2（两个 DTE 均为 0 时写）同样读回 `0x01000002`。写入的 SDT 位没有被忽略。
- 判定：`violation`。

### F2 menvcfg.DTE=0 时 vsstatus.SDT 为只读零

- 文献：Privileged Architecture，Volume II，`v20260120`，§3.1.18 Machine Environment Configuration (menvcfg) Register，印刷页 56，PDF 页 63
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=63`
- 规范原文：
  > When menvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is not implemented. When Ssdbltrp is not implemented sstatus.SDT, vsstatus.SDT, and henvcfg.DTE bits are read-only zero.
- 要求：`menvcfg.DTE=0` 时，实现行为等同于未实现 Ssdbltrp，`vsstatus.SDT` 必须只读 0，不得保留写入值。
- 观测：子测试 R2 在 `menvcfg.DTE=0, henvcfg.DTE=0` 状态下向 `vsstatus` 写入 `SDT|SIE`，随后使能 `menvcfg.DTE=1` 和 `henvcfg.DTE=1`，读取掩码结果为 `0x01000002`，表明 SDT 在 `menvcfg.DTE=0` 窗口被写入并保留。
- 判定：`violation`。

### F3 henvcfg.DTE=0 时 vsstatus.SDT 为只读零

- 文献：Privileged Architecture，Volume II，`v20260120`，§15.2.5 Hypervisor Environment Configuration Register (henvcfg)，印刷页 160，PDF 页 167
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=167`
- 规范原文：
  > When henvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is not implemented for VS-mode and the vsstatus.SDT bit is read-only zero.
- 要求：`henvcfg.DTE=0` 时，`vsstatus.SDT` 对 VS-mode 表现为只读 0，写入必须被忽略。
- 观测：子测试 R0 在 `henvcfg.DTE=0` 下向 `vsstatus` 写入 `SDT|SIE`，使能 `henvcfg.DTE=1` 后读取掩码结果为 `0x01000002`；SDT 写入被保留。
- 判定：`violation`。

### F4 V=1 时 sstatus 访问等价于访问 vsstatus

- 文献：Privileged Architecture，Volume II，`v20260120`，§15.2.11 Virtual Supervisor Status (vsstatus) Register，印刷页 163，PDF 页 170
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=170`
- 规范原文：
  > When V=1, vsstatus substitutes for the usual sstatus, so instructions that normally read or modify sstatus actually access vsstatus instead.
- 要求：在 VS-mode（`V=1`）执行 `csrr sstatus` 实际读取 `vsstatus`；其合法架构值受同一只读零约束。
- 观测：子测试 R1 在重建 R0 状态后通过 `mret` 到 HS、再以 `sret` 进入 VS-mode，在 `0x8000012c`（`csrrs x5,sstatus,x0`）读回 `0x01000002`，证明非法 SDT/SIE 状态对 guest 可见。
- 判定：`violation`。

### F5 SDT=1 与 SIE=1 不得同时保留

- 文献：Privileged Architecture，Volume II，`v20260120`，§12.1.1.5 Double Trap Control in sstatus Register，印刷页 115，PDF 页 122
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=122`
- 规范原文：
  > When the SDT bit is set to 1 by an explicit CSR write, the SIE (Supervisor Interrupt Enable) bit is cleared to 0. This clearing occurs regardless of the value written, if any, to the SIE bit by the same write. The SIE bit can only be set to 1 by an explicit CSR write if the SDT bit is being set to 0 by the same write or is already 0.
- 要求：一次显式 CSR 写后，SDT 与 SIE 不能同时为 1；若 SDT 被写 1，同一次写中的 SIE 必须清零。在 DTE=0 的合法语义下，SDT 写被忽略（保持 0），SIE=1 得到允许，结果应为 `0x2`。
- 观测：R0/R1/R2 均读到 `0x01000002`（bit24 SDT=1、bit1 SIE=1 同时为 1），直接呈现规范禁止的互斥状态。
- 判定：`violation`。

## 与 RTL 行为的对应

- RTL `3c75c53c90` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50` 中，`writeSDT := Mux(menvcfg.DTE && henvcfg.DTE, w.wdataFields.SDT, 0.U)` 只在 DTE 组合使能时允许 SDT 写；但 `when (!(menvcfg.DTE && henvcfg.DTE)) { regOut.SDT := false.B }` 仅掩盖组合读输出 `regOut.SDT`，底层 `CSRModule` 存储寄存器 `reg.SDT` 仍由 `w.wen` 写入。`when (writeSDT && w.wen)` 也因 `writeSDT=0` 未触发，`reg.SIE` 仍按写入值锁存 1。结果：`SDT=1` 和 `SIE=1` 同时进入 backing register；待 `menvcfg.DTE=1 && henvcfg.DTE=1` 后 `regOut.SDT` 不再为 0，非法状态暴露。
- 这解释了全部三个子测试的结果：R0 暴露 `henvcfg.DTE=0` 窗口的 latch，R2 暴露 `menvcfg.DTE=0` 窗口的 latch，R1 证明 VS-mode 经 `sstatus` 别名同样观测到该非法状态。

## 未确认项

- issue 表格中的子测试 R3（M/HS 直接 CSR 写行为）未单独实现；本包 R0/R1/R2 已覆盖核心 read-only-zero 与 VS 别名语义。
- 包内未运行外部 Spike 参考模型；期望值基于规范条款与 issue 声明的 Spike 结果。
- 未触发 double-trap 异常投递路径（`mcause=16`、`mtval2`、嵌套 trap 处理），本复现只读取非法 SDT/SIE 状态。
- 未验证 `vsstatus` 其他字段（WPRI、FS、VS、XS、SD）的实现定义行为。

## 证据引用

- 程序与反汇编：`case/programs/src/repro_vsstatus_sdt.s`、`case/programs/disasm/repro_vsstatus_sdt.disasm`（`80000074: csrrw x0,vsstatus,x9`、`8000007c: csrrs x5,vsstatus,x0`、`80000094: csrrw x0,vsstatus,x9`、`800000c0: csrrw x0,vsstatus,x9`、`8000012c: csrrs x5,sstatus,x0`）
- 自检日志：`run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log`（UART RESULT 行 R0/R1/R2 均为 `0000000001000002`，`BUG_REPRODUCED`）
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`
- RTL 源码（精确 commit `3c75c53c90d86bcff671db46bfe981d3d2845c6f`）：`src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50`
- 交付件：`case/issue.json`、`case/programs/programs.json`
