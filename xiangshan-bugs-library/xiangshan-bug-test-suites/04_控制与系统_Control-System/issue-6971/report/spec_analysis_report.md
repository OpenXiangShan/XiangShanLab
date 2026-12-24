# #6971 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/cetrig_critical.bin-selfcheck/emu.log`；`case/programs/disasm/cetrig_critical.disasm`；`report/wave_analysis_report.md`；`report/wave_analysis.json`；RTL 引用 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1516-1521`、`src/main/scala/xiangshan/backend/rob/Rob.scala:769-785`（XiangShan RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）。

一句话结论：在 critical-error Debug Mode 中，`0x80002204` 的 `csrrc zero,dcsr,t0` 清除 `dcsr.CETRIG` 的 CSR 写被硬件接受并生效，但 `NewCSR.scala:1516` 将粘滞 `criticalErrorState` 与 `!dcsr.CETRIG` 组合且未排除 Debug Mode，使 `io.status.criticalErrorState` 在同一周期重新拉高，经 `Backend/CtrlBlock` 进入 `Rob.scala:769-785` 的 `blockCommit`，导致指令不能退休、后续回读/dpc 设置/`dret` 均不执行，违背 Debug Specification §4.1/§4.9.1 以及 Privileged Smdbltrp 的 critical-error/Debug Mode 语义。

## 规范依据

### 手册核验记录

- 手册版本（Privileged ISA）：RISC-V Privileged Architecture，`v20260120 Official Release`，经 `/xs-riscv-manual` 核验为 `latest_verified`；URL `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`。
- 手册版本（Debug）：RISC-V Debug Specification 1.0，Revised 2025-02-21 (Ratified)，官方 PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`（119 PDF pages）；`/xs-riscv-manual` 不覆盖 Debug 规范，因此直接从 docs.riscv.org 官方参考文档下载并逐页核对，`edition_status` 记为 `latest_verified`（官方发布页），来源说明见 `report/spec_analysis.json:manual.source_note`。
- 页码口径：同时标注手册印刷页（printed page）与 1-based PDF 查看器页（PDF page）。

### F1 — Debug Specification §4.1 Debug Mode

- 卷/章节：Debug Specification 1.0，§4.1 Debug Mode
- 页码：手册第 48 页 / PDF 第 53 页（item 1、item 4），手册第 49 页 / PDF 第 54 页（item 15）
- 规范原文：
  > All implemented instructions operate just as they do in M-mode, unless an exception is mentioned in this list.
  > Traps don’t take place. Instead, they end execution of the program buffer and the hart remains in Debug Mode. Because they do not trap to M-mode, they do not update registers such as ..., mepc, mcause, mtval, mtval2, and mtinst.
  > Forward progress is guaranteed.
- 规范要求：Debug Mode 中所有已实现指令按 M-mode 语义执行（除明确列出的例外）；不得因 trap 而阻塞；hart 在 Debug Mode 中必须有前向进展保证。`csrrc zero,dcsr,t0` 是标准 Zicsr 指令，应正常退休。

### F2 — Debug Specification §4.9.1 Debug Control and Status (dcsr, at 0x7b0), cetrig

- 卷/章节：Debug Specification 1.0，§4.9 Core Debug Registers，§4.9.1 Debug Control and Status (dcsr, at 0x7b0)，`cetrig` 字段
- 页码：§4.9 手册第 51 页 / PDF 第 56 页；§4.9.1 手册第 51 页 / PDF 第 56 页；`cetrig` 字段说明手册第 53 页 / PDF 第 58 页
- 规范原文：
  > This bit is part of Smdbltrp and only exists when that extension is implemented. 0 (disabled): A hart in a critical error state does not enter Debug Mode but instead asserts the critical-error signal to the platform. 1 (enabled): A hart in a critical error state enters Debug Mode instead of asserting the critical-error signal to the platform. Upon such entry into Debug Mode, the cause field is set to 7, and the extcause field is set to 0, indicating a critical error triggered the Debug Mode entry. This cause has the highest priority among all reasons for entering Debug Mode. Resuming from Debug Mode following an entry from the critical error state returns the hart to the critical error state. When cetrig is 1, resuming from Debug Mode following an entry due to a critical error will result in an immediate re-entry into Debug Mode due to the critical error. The debugger may resume with cetrig set to 0 to allow the platform defined actions on critical-error signal to occur. Other possible actions include initiating a hart or platform reset using the Debug Module reset control.
- 规范要求：`cetrig=1` 时 critical-error 进入 Debug Mode（cause=7）；调试器可以在 Debug Mode 中把 `cetrig` 置 0，然后继续执行/恢复 hart，从而避免 critical-error 再次触发 Debug Mode 重入或改为执行平台定义动作。规范明确允许“resume with cetrig set to 0”，这要求清除 `cetrig` 的 Debug-Mode 指令本身能执行完成并继续后续指令。

### F3 — Privileged Architecture §3.1.6.2 与 Chapter 10 Smdbltrp

- 卷/章节：Privileged Architecture，Volume II §3.1.6.2 Double Trap Control in mstatus Register；Chapter 10 Smdbltrp Double Trap Extension, Version 1.0
- 页码：§3.1.6.2 起始于手册第 33 页 / PDF 第 40 页，critical-error 段落位于手册第 34 页 / PDF 第 41 页；Chapter 10 位于手册第 97 页 / PDF 第 104 页（§8.3 RNMI CSRs 见手册第 92 页 / PDF 第 99 页）
- 规范原文：
  > When the Smrnmi extension is not implemented, or if the Smrnmi extension is implemented and mnstatus.NMIE is 0, the hart enters a critical-error state without updating any architectural state, including the pc. This state involves ceasing execution, disabling all interrupts (including NMIs), and asserting a critical-error signal to the platform. Whether performance counters and timers are updated in the critical-error state is UNSPECIFIED.
  > The extension introduces a mechanism to enter Debug Mode instead of asserting a critical-error signal to the platform when the hart is in a critical error state. See (The RISC-V Debug Specification, n.d.) for details.
- 规范要求：双陷阱在 `mnstatus.NMIE=0` 时进入 critical-error 状态；实现 Smdbltrp 后，在 `dcsr.cetrig=1` 时 hart 进入 Debug Mode（而不是停留在平台 critical-error 信号状态），后续行为按 Debug Specification 执行。进入 Debug Mode 是为了让调试器能够介入并恢复/控制 hart，而不是让 hart 在 Debug Mode 中永久失去退休能力。

### 手册版本与来源说明

- `edition_status`（Privileged）：`latest_verified`，由 `/xs-riscv-manual` 在线核验并选中 `v20260120`。
- `edition_status`（Debug）：`latest_verified`（官方 docs.riscv.org 发布的 1.0 Revised 2025-02-21 Ratified PDF），未通过 `/xs-riscv-manual`（该 skill 仅覆盖 ISA manuals）。
- 规范引用不跨版本复用页码；所有 quoted 文本均来自上述对应版本的对应 PDF 页面。

## 行为对比

- **Issue/架构期望**：
  1. 程序设置 `mstatus.MDT` 与 `mnstatus.NMIE=0` 后第二次 ECALL 触发 critical-error，`dcsr.CETRIG=1` 时进入 Debug Mode（`dcsr.cause=7`、`dpc` 指向恢复点）。
  2. 在 Debug Mode 中调试器已运行到 `0x80002204` 的 `csrrc zero,dcsr,t0`，该指令清除 `dcsr.CETRIG`。
  3. 按 Debug Spec §4.1，指令应退休并保证前向进展；按 §4.9.1，程序随后回读 `dcsr`（`0x80002208`）、设置 `dpc`（`0x8000222c`）、执行 `dret`（`0x8000223c`），以 `CETRIG=0` 状态恢复/退出 Debug Mode；UART 应看到 `AFTER_CLEAR`、`DRET_ATTEMPT`、`DRET_OK` 等标记。
  4. 程序的触发条件合取式（不含 `C_` 前缀）：`criticalErrorState entry + Debug Mode cause=7 + dcsr.CETRIG=1 + Debug Mode executes csrrc zero,dcsr,t0 (0x80002204) clearing CETRIG`。

- **实际 RTL 行为**：
  1. UART `RESULT`（与运行日志一致）：`dcsr=00000000400801C3 dpc=0000000080000060 mstatus=0000040A00000000 mnstatus=0000000000001800 mepc=0000000080007A00 mcause=0000000000000005 mtval=0000000000000055 state=OK`，随后打印 `CRIT_ENTRY`、`BEFORE_CLEAR`。其中 `dcsr.cause=7`、`CETRIG=1`，`mnstatus=0x1800`（NMIE=0），`mstatus` 的 MDT bit42=1；`mepc/mcause/mtval` 是进入 Debug Mode 之前 M-mode trap 的旧值，critical-error Debug 入口不更新 trap CSR。
  2. 波形 cycle 41700 `csrMod.io_in_bits_wen=1`、`addr=0x7b0`；41701 `dcsr.w_wen=1`、`dcsr.w_wdata=0x400001c3`（清除了原 `0x400801c3` 的 bit19）；41702 `dcsr.regOut_CETRIG` 由 1 变 0，证明 CSR 写已生效（`report/wave_analysis_report.md`）。
  3. 同一 cycle 41702，`NewCSR.scala:1516` 定义 `io.status.criticalErrorState := criticalErrorState && !dcsr.regOut.CETRIG.asBool`，因粘滞 `criticalErrorState`（`NewCSR.scala:297`）仍为 1 且 `CETRIG=0`，该信号立刻变 1；经 `wrapper/CSR.scala:185/402`、`Backend.scala:312/582`、`CtrlBlock.scala:801` 送到 `rob.io_csr_criticalErrorState`。
  4. `Rob.scala:769-785` 中 `blockCommit` 包含 `criticalErrorState` 项，`io.commits.isCommit := state === s_idle && !blockCommit`。41702 起 `rob.blockCommit=1`、`rob.io_commits_isCommit=0` 并持续到采样结束 50055；ROB 队头 PC 从 41699 到 50055 保持 `0x80002204`，`rob.state=0`（`s_idle`），`commitValid_0` 在 41703 后保持 1 但无法提交。
  5. 没有发生 redirect/flush（41400..42200 内 7 个相关信号均为 0），没有 DRET（`csrMod.io_in_bits_dret=0`），没有后续 `dcsr` 回读或 `dpc` 写；UART 停在 `BEFORE_CLEAR`，运行在 50,000 周期触发上限（`emu.log` 记录 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000b8`、`instrCnt=14,012`、`cycleCnt=50,000`）。

- **偏差与证据**：规范要求已接受且已生效的 CSR 清除能退休并继续 Debug Mode 执行；实际 RTL 在写生效的同一周期把 `criticalErrorState` 重新作为组合 `status.criticalErrorState` 送入 ROB 提交阻断，导致指令永久不能退休。这是明确的架构可见偏差点，证据链见 `run/runs/cetrig_critical.bin-selfcheck/emu.log`、`run/wave/text/cetrig_critical_events.txt`、`report/wave_analysis_report.md` 及 RTL 行号引用。

## 判定与推理

- **为什么构成规范违背**：
  - Debug §4.1 要求 Debug Mode 中已实现指令正常执行且 `Forward progress is guaranteed`。`csrrc zero,dcsr,t0` 是已实现的 Zicsr 指令，CSR 模块已经把写值写入 `dcsr`（`w_wen=1`、`w_wdata=0x400001c3`、CETRIG 1→0），但 ROB 在 `blockCommit` 下永远不发射 `isCommit`，指令停在队头无法退休，直接违反 §4.1。
  - Debug §4.9.1 的 `cetrig` 字段明确描述了调试器清除 `cetrig` 后继续/恢复 hart 的用法；这里清除动作虽写进寄存器，但下一条指令不能执行，规定的软件序列无法完成，直接违反 §4.9.1 的机制语义。
  - Privileged §3.1.6.2/Chapter 10 定义 critical-error 状态和 Smdbltrp 的 Debug Mode 替代路径；本实现的入口行为（cause=7 进入 Debug Mode）符合描述，但退出/继续路径被内部 `criticalErrorState` 粘滞信号与未加 Debug Mode 排除条件的组合逻辑（`NewCSR.scala:1516`）打断，使 hart 既没有处于平台 critical-error 信号行为，也不能正常执行 Debug Mode 程序，违背 Smdbltrp/Debug 的组合规范预期。
- **是否属于实现定义、未规定、扩展或 draft 行为**：
  - 不是实现定义或未指定：Debug Mode 指令可执行性、Forward progress、`dcsr.cetrig` 清除后恢复行为均为规范明确条文。
  - Smdbltrp 本身是已批准扩展，`dcsr.cetrig` 是 Debug Spec 1.0 中明确字段；RTL 内部 `criticalErrorStateInCSR`/`blockCommit` 的组织是实现细节，但不得违反架构可见的退休与 Debug Mode 语义。
  - 唯一明确 UNSPECIFIED 的是 critical-error 状态下性能计数器/定时器是否更新（§3.1.6.2）；本 bug 不依赖该点，且程序在进入 Debug Mode 后并未停留在平台 critical-error 信号路径上。
- **替代解释或反例**：
  - 可能是“程序主动停在 `0x80002204`”或“redirect/flush 清空流水线”？波形已补查 `inner_ctrlBlock.io_redirect_valid`、`rob.io_redirect_valid`、`rob.io_flushOut_valid`、`rob.redirectValidReg`、`rob.redirectAll`、`redirectGen.flushAfter_valid`、`csrMod.io_in_bits_redirectFlush` 在 41400..42200 全部为 0；`csrMod.io_in_bits_dret=0`，因此不是程序重定向或主动 DRET。
  - 可能是“CSR 写被拒绝/保持旧值”？波形显示 `dcsr.w_wen=1`、`w_wdata=0x400001c3`（bit19 清 0）且 `CETRIG` 在 41702 变为 0，写已生效，排除 CSR 拒绝写。
  - 可能是“`mepc` 未指向目标 PC 因此判据不成立”？`mepc` 是 critical-error 入口前 M-mode trap 的旧值（`0x80007a00`、`mcause=5`），critical-error Debug 入口按 §4.1 item 4 不更新 `mepc/mcause/mtval`；目标 PC 锚点由 `rob.io_commits_info_0_debug_pc=0x80002204` 与反汇编确认，C5 保持 unknown 不影响本规范判定。
  - 未做 fixed RTL 对照，但规范判定基于官方规范条文与同一 RTL 中已接受的写与失效的退休观测；该风险已列入 `not_verified`。

## 覆盖范围与未确认项

- 已核对章节：
  - Debug Specification 1.0（Revised 2025-02-21, Ratified）§4.1 Debug Mode（printed p48/PDF53、p49/PDF54）；§4.9 Core Debug Registers（printed p51/PDF56）；§4.9.1 dcsr（printed p51/PDF56）及 `cetrig` 字段（printed p53/PDF58）。
  - Privileged Architecture v20260120 §3.1.6.2 Double Trap Control in mstatus Register（printed p33-34/PDF40-41）；Chapter 10 Smdbltrp Double Trap Extension（printed p97/PDF104）；§8.3 RNMI CSRs / mnstatus 相关信息（printed p92/PDF99，mnstatus 0x744 §2.2 printed p21/PDF28）。
  - 程序与 RTL 证据：`case/programs/disasm/cetrig_critical.disasm`、`case/programs/src/cetrig_critical.s`、`run/runs/cetrig_critical.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、RTL `NewCSR.scala`、`Debug.scala`、`wrapper/CSR.scala`、`Backend.scala`、`CtrlBlock.scala`、`Rob.scala` 对应行号。
- 未核对 / 待确认：
  - 未与修复版 RTL/patch 对照，未实现及测试修复方案。
  - 无外部参考模型差分（本次 `--no-diff` 程序内自检），未使用 NEMU/Spike。
  - 运行仅到 50,000 周期上限、单配置单核；更长运行或其他 hart/配置未验证。
  - 未追踪 `critical-error` 输出到平台的顶层端口；规范允许平台在 CETRIG=0 时定义 critical-error 动作，但本案例的可观测违规是 Debug Mode 指令无法退休。
  - Debug Spec 不在 `/xs-riscv-manual` 范围内，核验方式已单独记录。

## 参考

- RISC-V Debug Specification 1.0（Revised 2025-02-21, Ratified）：`https://docs.riscv.org/reference/debug/v1.0/`；PDF：`https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`
- RISC-V Privileged Architecture v20260120 Official Release：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`
- 结构化结果：`report/spec_analysis.json`
- 运行证据：`run/runs/cetrig_critical.bin-selfcheck/emu.log`、`run/wave/text/cetrig_critical_events.txt`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- RTL 引用（XiangShan commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）：`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:297,302,1516-1521`、`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:75-77`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:185,402`、`src/main/scala/xiangshan/backend/Backend.scala:312,582`、`src/main/scala/xiangshan/backend/CtrlBlock.scala:801`、`src/main/scala/xiangshan/backend/rob/Rob.scala:298-300,769-785`
