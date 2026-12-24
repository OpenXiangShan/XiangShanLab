# #6276 RISC-V 规范分析

## 结论摘要

- 规范文档：*The RISC-V Advanced Interrupt Architecture*（AIA），Version 1.0, Revised 20250312，RISC-V International 正式批准版本；按 `/xs-riscv-manual` 要求核验最新官方发布并读取官方 PDF 原文（edition_status=`latest_verified`）。
- 总体判定：`violation`，置信度 `high`。
- 核心结论：AIA §3.9 规定 `vstopei` 与 `hstatus.VGEIN` 所选中的单个 guest interrupt file 交互，写 `*topei` 只清除该 interrupt file 中当前读出的最高优先级 pending-and-enabled 中断对应的 pending bit。XiangShan RTL commit `03a882923215fff16c35e1b2faaf67af9561ee3b` 的 `toAIA.vsClaim := vstopei.w.wen` 缺少 `vgein` 选通，且 ChiselAIA 在所有 guest interrupt file 上共享 `fromCSR.claims(2)`，导致 VGEIN=1 的 claim 同时清除 G1 与 G2 等全部 guest 文件的 pending bit，违反 §3.9 并造成 G2 的静默 MSI 丢失（§3.10 可观测后果）。
- 程序通过 `vsiselect/vsireg` 写 `eip0` 建立 pending 状态的做法，与 AIA §6.1.2 step 5（及 §8.3.3 step 3）中“using instruction CSRS to write to the eip array”一致，不构成本次缺陷来源。

## 规范依据

| Finding | 卷/版本 | 章节与标题 | 印刷页 | PDF 页 | 判定 |
| --- | --- | --- | --- | --- | --- |
| F1 | AIA v1.0 (Revised 20250312) | §3.9 Top external interrupt CSRs (mtopei, stopei, vstopei) | 29（句子起于 28 末） | 30（起于 29 末） | violation |
| F2 | AIA v1.0 (Revised 20250312) | §3.9 Top external interrupt CSRs (mtopei, stopei, vstopei) | 29 | 30 | violation |
| F3 | AIA v1.0 (Revised 20250312) | §3.10 Interrupt delivery and handling | 30 | 31 | violation |
| F4 | AIA v1.0 (Revised 20250312) | §3.9 Top external interrupt CSRs (mtopei, stopei, vstopei) | 29 | 30 | compliant |
| F5 | AIA v1.0 (Revised 20250312) | §6.1.2 Migrating a virtual hart to a different guest interrupt file | 69 | 70 | compliant |

官方 PDF 页链接：

- §3.9 / §3.10：`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf#page=29`、`#page=30`、`#page=31`
- §6.1.2：`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf#page=70`
- §8.3.3 step 3（补充）：`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf#page=85`

## 行为对比

### F1（violation）vstopei 必须按 hstatus.VGEIN 选择单个 guest interrupt file

规范引文（§3.9，印刷页 28–29 / PDF 页 29–30）：

> And if the H extension is implemented and field VGEIN of hstatus is the number of an implemented guest interrupt file, vstopei interacts with the chosen guest interrupt file.

- **期望**：`hstatus.VGEIN=1` 时执行 `csrrw x0,vstopei,x0` 只作用于 VGEIN=1 选中的 G1；VGEIN=2 对应的 G2 不受影响。
- **观察**：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1431-1434 @ 03a8829232` 正确生成 `toAIA.vgein := hstatus.regOut.VGEIN.asUInt`，但 `toAIA.vsClaim := vstopei.w.wen` 没有 `vgein` 限定项。
  - `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:221,227-229 @ 03a8829232` 将 `toAIA.vgien` 正确接入 `fromCSR.vgein`，同时把 `toAIA.vsClaim` 接入单一 `fromCSR.claims(2)`。
  - `ChiselAIA@6c758a7db9665964407e731fc0283a184619f00e src/main/scala/IMSIC.scala:394,427` 对所有 guest file (`flati>2`) 取 `val pi = if (flati > 2) 2 else flati`，并设 `intFile.fromCSR.claim := fromCSR.claims(pi)`，因此 `fromCSR.claims(2)` 同时连接到 G1..G7 全部 7 个 guest interrupt file。
  - 波形 cycle `8813` (time `17626`)：`toAIA_vgein=1`、`toAIA_vsClaim=1`、`fromCSR_claims_2=1`，同时 `intFile_2..intFile_8` 的 `fromCSR_claim` 均为 `1`（M/S 的 `claims_0/claims_1` 为 0，`intFile`/`intFile_1` claim 为 0）；而同一时段读路径按 `fromCSR.vgein` 通过 `toCSR.topeis(2)` 的 `ParallelMux` 正确单选，VGEIN=1 返回 `0x00050005`，VGEIN=2 返回 `0x00060006`。
- **结论**：claim 路径未按 spec 的 `VGEIN` 选择单个 guest interrupt file，直接违反 §3.9。

### F2（violation）claim 只能清除所交互 interrupt file 中报告 identity 的 pending bit

规范引文（§3.9，印刷页 29 / PDF 页 30）：

> A write to a *topei CSR claims the reported interrupt identity by clearing its pending bit in the interrupt file. The value written is ignored; rather, the current readable value of the register determines which interrupt-pending bit is cleared. Specifically, when a *topei CSR is written, if the register value has interrupt identity in bits 26:16, then the interrupt file’s pending bit for interrupt is cleared. When a *topei CSR’s value is zero, a write to the register has no effect.

- **期望**：VGEIN=1 写 `vstopei`（读出值 `0x00050005`，identity=5）只清除 G1 `eip0` bit5（`0x20`），G2 `eip0` bit6（`0x40`）保持 pending；随后 `hgeip` 应为 `0x0000000000000004`，VGEIN=2 读 `vstopei` 应返回 `0x00060006`。
- **观察**：
  - `run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log` 首行：`RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED`。
  - 波形 cycle `8813` (time `17626`)：`intFile_2`(G1) `eips_0=0x20`、`eies_0=0x20`、`eidelivery=1`、`toCSR_topei=0x5`、`toCSR_pending=1`；`intFile_3`(G2) `eips_0=0x40`、`eies_0=0x40`、`eidelivery=1`、`toCSR_topei=0x6`、`toCSR_pending=1`；`fromAIA_vseip=0x3`。
  - 波形 cycle `8814` (time `17628`)：G1 与 G2 的 `eips_0` 同时变为 `0x0`，两者 `toCSR_topei=0x0`、`toCSR_pending=0`；`eies_0` 仍为 `0x20`/`0x40`，`eidelivery` 仍为 `1`；`fromAIA_vseip=0x0`，`toCSR_topeis_2=0x00000000`。
- **机理**：`ChiselAIA IMSIC.scala:299-334` 中每个 `IntFile` 的 `when(fromCSR.claim)` 使用该文件自己的 `toCSR.topei` 的 identity/offset 清除自己的 `eips`。当 `claims(2)` 广播后，G2 依据自己仍为 `0x6` 的 `topei` 清除 `eips(0)` bit6，导致未选中 G2 的 pending MSI 被静默清除。直接违反 §3.9 只清除该 interrupt file 内所报告 identity pending bit 的要求。

### F3（violation）G2 的 pending-and-enabled 中断不应因 VGEIN=1 claim 丢失

规范引文（§3.10，印刷页 30 / PDF 页 31）：

> Interrupt signals from any guest interrupt files appear as the active bits in hypervisor CSR hgeip. ... When interrupt delivery from an interrupt file is enabled (eidelivery = 1), its interrupt signal is asserted if and only if the interrupt file has a pending-and-enabled interrupt that also exceeds the priority threshold specified by eithreshold, if not zero.

- **期望**：claim 前 G1、G2 均 pending-and-enabled 且 `eidelivery=1`，`hgeip` 读回 `0x6`；VGEIN=1 claim 后仅 G1 被清除，G2 仍 pending-and-enabled，`hgeip` 应读回 `0x4`，G2 `vstopei` 应保持 `0x00060006`。
- **观察**：`HGEIP_AFTER=0`、`VSTOPEI_G2_AFTER=0`；波形显示 G2 `eies_0=0x40` 与 `eidelivery=1` 在 claim 后保持不变，但 `eips_0` 被广播 claim 清除为 0，故 `fromAIA_vseip=0x0`，`VGEIN=2` 时 `toCSR_topeis_2=0x00000000`。
- **结论**：虽然 `hgeip` 逻辑本身正确反映内部 pending 状态，内部状态被未选中文件的 claim 错误清除，造成架构可观测的静默 MSI 丢失，违反 §3.10 的中断投递语义。

### F4（compliant）vstopei 读路径按 VGEIN 选择并返回正确格式

规范引文（§3.9，印刷页 29 / PDF 页 30）：

> The value of a *topei CSR (mtopei, stopei, or vstopei) indicates the interrupt file’s current highest-priority pending-and-enabled interrupt that also exceeds the priority threshold specified by its eithreshold register if eithreshold is not zero. ... bits 26:16 Interrupt identity; bits 10:0 Interrupt priority (same as identity). All other bit positions are zeros.

- **期望**：claim 前 VGEIN=1 读 `vstopei` 得 G1 ID5 → `0x00050005`；VGEIN=2 读得 G2 ID6 → `0x00060006`。
- **观察**：程序读回 `VSTOPEI_G1_BEFORE=0000000000050005`、`VSTOPEI_G2_BEFORE=0000000000060006`；波形内部 `toCSR_topeis_2` 随 `fromCSR_vgein=1/2` 正确切换为 `0x00050005`/`0x00060006`。claim 后变为 0 是 F2/F3 的 eip 被错误清除所导致，并非读格式或选择错误。
- **结论**：读路径符合 §3.9，与 claim 写路径的广播缺陷形成对照。

### F5（compliant）通过间接 CSR 写 eip array 的触发设置

规范引文（§6.1.2 step 5，印刷页 69 / PDF 页 70）：

> At the new interrupt file, logically OR the interrupt-pending bits that were saved in step 4 into the new interrupt file, using instruction CSRS to write to the eip array. Also, load the interrupt-enable bits that were saved in step 4 into the eie array.

- **观察**：程序 `case/programs/src/repro_imsic_vstopei_claim_broadcast.s` 与反汇编 `case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm` 在 M 模式经 `vsiselect=0x80`/`vsireg` 写 G1/G2 的 `eip0`（以及 `vsiselect=0x70/0xC0` 配置 `eidelivery`/`eies`），无 trap（`TRAPS=0`）；波形确认 `intFile_2/3` 的 `eips_0=0x20/0x40`、`eies_0=0x20/0x40`、`eidelivery=1`。AIA §8.3.3 step 3（印刷页 84 / PDF 页 85）也使用 instruction CSRS 写 IMSIC `eip array`。
- **结论**：程序用间接 CSR 写 eip pending 位是规范明确允许的软件机制，不依赖平台 memory-mapped IMSIC 写路径，也不构成缺陷；它仅用于把触发条件集中在 `vstopei` claim 广播。

## 判定与推理

1. **规范要求**：AIA §3.9 对 `vstopei` 的读、写都限定于 `hstatus.VGEIN` 选中的单个 guest interrupt file；`*topei` 写 claim 只清除该文件当前读出 identity 的 pending bit。§3.10 要求 guest interrupt files 的 pending-and-enabled 中断通过 `hgeip` 可见。
2. **RTL 缺陷链**：
   - `NewCSR.scala:1431` 正确驱动 `toAIA.vgein`，但 `NewCSR.scala:1434` 的 `toAIA.vsClaim := vstopei.w.wen` 缺少 `vgein` 项；
   - `wrapper/CSR.scala:229` 将单一 `toAIA.vsClaim` 作为 `fromCSR.claims(2)` 接入 ChiselAIA；
   - `ChiselAIA IMSIC.scala:394,427` 将 `flati=2..8`（G1..G7）全部设为 `pi=2`，因此全部共享 `claims(2)`；
   - 每个 `IntFile` 在 `when(fromCSR.claim)` 中按自身 `toCSR.topei` 清除自身 `eips`（`IMSIC.scala:329-334`），导致 G1 与 G2 等未选中文件的 pending bits 被同时清除。
3. **运行与波形证据**：
   - 精确匹配 EMU：commit `03a882923215fff16c35e1b2faaf67af9561ee3b`，`DefaultConfig`，`NUM_CORES=1`，trace-enabled vcd，内嵌 marker `03a8829232, dirty: 0`。
   - 程序输出 `HGEIP_BEFORE=0x6`、G1/G2 `vstopei` 读回正确值、claim 后 `HGEIP_AFTER=0`、`VSTOPEI_G2_AFTER=0`、`TRAPS=0`、`STATUS=BROADCAST_REPRODUCED`；以 `HIT GOOD TRAP at pc=0x8000025c` 结束。
   - 波形门控提交确认 `csrrw x0,vstopei,x0` 在 cycle `8815` (time `17630`) lane 0 仅提交一次（指令字 `0x25c01073`）；内部 IMSIC 信号在 cycle `8813` 显示 `toAIA_vgein=1`、`toAIA_vsClaim=1`、`fromCSR_claims_2=1`、`intFile_2..intFile_8` 全部 `fromCSR_claim=1`，并在 cycle `8814` 同时把 G1 `eips_0=0x20`、G2 `eips_0=0x40` 清为 0。
4. **非缺陷排除**：程序配置与 `vsiselect/vsireg` 写 `eip0` 符合 AIA（F5）；读路径按 VGEIN 正确返回（F4）；`mstateen0.IMSIC` 仅约束非 M 模式访问，M 模式下 `vstopei`/`vsiselect`/`vsireg` 合法（`CSRPermitModule.scala:266-273,438,520-569 @ 03a8829232`）；没有 trap（`TRAPS=0`），因此不是异常/非法指令或平台 MMIO 路径问题。
5. **结论**：规范语义明确无歧义，RTL、运行日志与波形内部信号一致证明 `vstopei` claim 被广播到所有 guest interrupt files，判定为 AIA §3.9 违规，并在 §3.10 表现为静默 MSI 丢失；overall verdict = `violation`，confidence = `high`。

## 覆盖范围与未确认项

- 覆盖：仅当前复现程序与 `03a882923215... / DefaultConfig / NUM_CORES=1` 的精确匹配 EMU；覆盖 guest interrupt files G1/G2 的 `eidelivery`、`eies(0)`、`eip0`、`vstopei` 读/claim 写、`hgeip` 与内部 IntFile claim/eips 信号。
- 未确认/未覆盖：
  - 未在本次运行中逐字段核对 Privileged ISA 手册对 `hgeip` bit 编号的正式定义；G1/G2 对应 `hgeip` bits `[2:1]` 由程序与实测值 `0x6` 确认。
  - 未覆盖 PLIC/APLIC 或 MRIF 场景，仅裁决 IMSIC guest interrupt files 的 `vstopei` claim 语义。
  - issue metadata 的 `rtl_commit` 为空；本次使用按日期推断并通过共享 verified EMU marker 验证的 commit `03a882923215fff16c35e1b2faaf67af9561ee3b`（`DefaultConfig`, 1 core）。
  - 未运行其它 CONFIG、核数或 vgein 组合的额外实验。

## 参考

- 官方 AIA 文档入口：`https://docs.riscv.org/reference/aia/`
- AIA v1.0 在线版：`https://docs.riscv.org/reference/aia/v1.0/index.html`
- 官方 PDF：`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf`
- 证据文件（包内相对路径）：
  - `run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log`
  - `run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/result.json`
  - `case/programs/src/repro_imsic_vstopei_claim_broadcast.s`
  - `case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm`
  - `report/wave_analysis.json`、`report/wave_analysis_report.md`
  - `run/wave/text/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_events.txt`
- RTL 出处（commit 限定）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1431-1434 @ 03a882923215fff16c35e1b2faaf67af9561ee3b`
  - `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:221,227-229 @ 03a882923215fff16c35e1b2faaf67af9561ee3b`
  - `src/main/scala/xiangshan/backend/fu/NewCSR/HypervisorLevel.scala:165-168 @ 03a882923215fff16c35e1b2faaf67af9561ee3b`
  - `ChiselAIA/src/main/scala/IMSIC.scala:299-334,341-380,389-457 @ 6c758a7db9665964407e731fc0283a184619f00e`
