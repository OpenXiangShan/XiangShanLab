# #6276 波形分析 · PASS

本分析使用 wavekit 0.8.3 的 `VcdReader` 解析完整波形，按 `TOP.clock` 上升沿采样；波形分析状态为 `pass`，bug 一致性判定为 `consistent`（置信度 `high`）。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000100`（`csrrw x0,vstopei,x0`，指令字 `0x25c01073`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 运行：`repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2`，EMU commit `03a882923215fff16c35e1b2faaf67af9561ee3b`，`DefaultConfig`，1 core，`--no-diff`，trace-enabled vcd
- 关键窗口波形：`run/wave/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_window.vcd`（cycles `8661..9127`，time `17322..18254`，38116 bytes，SHA256 `40c544a66174b5101b27fbdfdf8090bf8b8b96f0872152a14cd8d4f1aff31011`）
- 完整波形：`run/wave_full/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2.vcd`（3782507736 bytes，SHA256 `4b5105a7663b4646de895b3561fdaee5b461730d4d03c6cdd2e3b96a332bf5ce`，18950 个采样周期；仅用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- 反汇编：`case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm`，`80000100: 25c01073 csrrw x0,vstopei,x0`

## 方法与范围

- 采用两阶段读取：先加载关键窗口覆盖的 ROB PC/UART/endpoint CSR 信号（40 个），再按波形层级发现后端 CSR 与 `imsic`/`intFile*` 子范围，显式加载有界内部信号名（见 `report/wave_analysis.json:covered.signals`，共 116 个），未使用 `TOP.**` 模式匹配。
- 程序：`repro_imsic_vstopei_claim_broadcast.bin`。
- 关键窗口覆盖：cycles `8661..9127`，time `17322..18254`。
- 深度时间线重点：cycles `8380..8900`（配置 G1/G2、读取 hgeip/vstopei、VGEIN=1 claim、claim 后 hgeip/vstopei 读取），UART 结果在 cycle 18949。
- 层次与信号命名来自波形层级和 Chisel 生成名：`...backend.inner_ctrlBlock.rob`、`...backend.inner_intExuBlock.exus_7.csr.csrMod`、`...csr.imsic`（IMSIC wrapper 端口）与 `...csr.imsic.imsic`（内部 IntFile 阵列）。IntFile 映射：`intFile`=flati 0（M）、`intFile_1`=flati 1（S）、`intFile_2..intFile_8`=flati 2..8（G1..G7）；映射依据为程序经 `VGEIN=1/2` 配置 `vsiselect/vsireg` 后观测的 `eips_0=0x20/0x40` 与 `toCSR_topeis_2` 选择结果。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序 `repro_imsic_vstopei_claim_broadcast.bin`。
- 未逐周期追踪完整流水线每级 valid/ready；已通过 ROB 门控提交、CSR 到 IMSIC 的 `toAIA`/`claims` 信号及 IntFile `eips_0` 信号直接验证目标指令执行与缺陷因果链。
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付。
- C5 `trap_mepc_matches_target` 与 C6 `reported_actual_matches_waveform` 保持 `unknown`：本程序预期无异常陷阱（`TRAPS=0`），issue 为静态分析报告且无原始运行日志的 CSR 实际值；这两项不作为矛盾，也不以 `reproduced=true` 代替证据。

## 关键事件

### W1 目标 PC 出现在 ROB 原始 debug_pc 观察中（12 个周期）

自动分析在 cycles `8811..8822` 的原始 ROB commit `debug_pc` 信号观察到 `0x80000100`：cycles 8811–8815 来自 `io_commits_info_0_debug_pc[49:0]`，cycles 8816–8822 来自 `io_commits_info_7_debug_pc[49:0]`。这些是未按提交有效位门控的原始槽位值；真实提交由 W5 的 `io.commits.isCommit && commitValid` 门控确认（仅 cycle 8815 一次）。

### W3 波形 UART 输出与运行日志结果行一致

- cycle `18949`：`TOP.SimTop.difftest_uart_out` 输出
  `RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED`
  与 `run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log` 第 1 行逐字一致。

### W4 目标 PC 与反汇编指令对应

- `case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm` 的 `80000100` 行为 `25c01073 csrrw x0,vstopei,x0`，与波形中目标 PC 处的 `debug_instr=0x25c01073` 一致。

### W5 门控提交确认真实执行目标指令

按 `ChiselAIA` 之外 XiangShan `Rob.scala`（commit `03a882923215`，`Rob.scala:784/793/800`）的语义，只有 `io.commits.isCommit=1` 且 `commitValid` 为 1 时槽位才真正提交。人工读取 ROB 门控信号得到：

- cycle `8815` (time `17630`) lane 0：`io_commits_isCommit=1`、`commitValid_0=1`，`debug_pc=0x80000100`，`debug_instr=0x25c01073`，`needFlush=0`、`rfWen=0`，即 `csrrw x0,vstopei,x0` 仅真正提交一次。
- cycles `8811..8814`：`io_commits_isCommit=1` 但 lane0 `commitValid_0=0`，原始 `debug_pc=0x80000100` 为未提交槽位陈旧值；cycles `8816..8822` 的 lane7 原始值同样未提交。
- 关键门控提交时间线（lane 0，除注明外）：
  - cycle `8678` time `17356`：`0x800000dc` `0xe1202973` `csrrs hgeip`（claim 前）
  - cycle `8719` time `17438`：`0x800000e8` `0x25c029f3` `csrrs vstopei`（VGEIN=1）
  - cycle `8767` time `17534`：`0x800000f4` `0x25c02a73` `csrrs vstopei`（VGEIN=2）
  - cycle `8798` time `17596`：`0x8000027c` `0x600e9073` `csrw hstatus`（设置 VGEIN=1）
  - cycle `8815` time `17630`：`0x80000100` `0x25c01073` `csrrw x0,vstopei,x0`（目标 claim 指令）
  - cycle `8827` time `17654`：`0x80000114` `0xe1202af3` `csrrs hgeip`（claim 后）
  - cycle `8868` time `17736`：`0x80000120` `0x25c02b73` `csrrs vstopei`（VGEIN=2，claim 后）
- CSR 写脉冲在该指令于 cycle `8813` (time `17626`) 执行时已到达 IMSIC，ROB 提交记录在 cycle `8815`；二者指向同一动态指令。

### W6 读路径按 VGEIN 单选，claim 路径广播到全部 guest interrupt file

波形内部 IMSIC 信号直接显示：

- 读选择正确：
  - cycle `8509` time `17018`：`toAIA_vgein=0x1`、`fromCSR_vgein=0x1`，`toCSR_topeis_2=0x00050005`；`intFile_2`(G1) `eips_0=0x20`、`eies_0=0x20`、`eidelivery=1`、`toCSR_topei=0x5`、`toCSR_pending=1`；`fromAIA_vseip=0x1`。
  - cycle `8645` time `17290`：`toAIA_vgein=0x2`，`toCSR_topeis_2=0x00060006`；`intFile_3`(G2) `eips_0=0x40`、`eies_0=0x40`、`eidelivery=1`、`toCSR_topei=0x6`、`toCSR_pending=1`；`fromAIA_vseip=0x3`。
  - 读路径由 `intFilesSelOH_r` 与 `toCSR.topeis(2)` 的 `ParallelMux` 按 `fromCSR.vgein` 单选，与 issue 期望一致。
- claim 广播错误：
  - cycle `8813` time `17626`：`toAIA_vgein=0x1`，`toAIA_vsClaim=1`，`fromCSR_claims_0=0`、`fromCSR_claims_1=0`、`fromCSR_claims_2=1`（M/S claim 为 0，guest claim 为 1）。
  - 同一周期 `intFile_2.fromCSR_claim=1`（G1）、`intFile_3.fromCSR_claim=1`（G2），且 `intFile_4..intFile_8.fromCSR_claim=1`（G3..G7 全部）；`intFile`/`intFile_1`（M/S）claim 为 0。
  - 这正对应 RTL：`NewCSR.scala:1434` 的 `toAIA.vsClaim := vstopei.w.wen` 未按 `vgein` 选通，`wrapper/CSR.scala:229` 将 `fromCSR.claims(2)` 接入 IMSIC，ChiselAIA `IMSIC.scala:394/427` 对所有 guest file 取 `pi=2` 并共享 `fromCSR.claims(2)`。

### W7 广播 claim 在同一拍清除 G1 和未选中的 G2 的 pending bit

- claim 前（cycle `8813` time `17626`）：
  - `intFile_2`(G1) `eips_0=0x20`（bit5）、`eies_0=0x20`、`eidelivery=1`、`toCSR_topei=0x5`、`toCSR_pending=1`；
  - `intFile_3`(G2) `eips_0=0x40`（bit6）、`eies_0=0x40`、`eidelivery=1`、`toCSR_topei=0x6`、`toCSR_pending=1`；
  - `fromAIA_vseip=0x3`、`toCSR_topeis_2=0x00050005`。
- claim 后下一拍（cycle `8814` time `17628`）：
  - `toAIA_vsClaim=0`、`fromCSR_claims_2=0`，`intFile_2` 与 `intFile_3` 的 `fromCSR_claim` 回到 0；
  - `intFile_2.eips_0=0x0`、`intFile_3.eips_0=0x0`；两文件 `eies_0` 仍为 `0x20`/`0x40`，`eidelivery` 仍为 `1`，但 `toCSR_topei=0x0`、`toCSR_pending=0`；
  - `fromAIA_vseip=0x0`、`toCSR_topeis_2=0x00000000`。
- claim 后读取（cycle `8852` time `17704`）：`fromCSR_vgein=0x2`，`toCSR_topeis_2=0x00000000`；G2 的 `eies_0=0x40` 与 `eidelivery=1` 仍在但 pending bit 已被未选中文件的广播 claim 清除。由此直接证明静默 MSI 丢失，而不是读路径选择或 eie/eidelivery 配置问题。

## Chisel 源码出处

- XiangShan `03a882923215fff16c35e1b2faaf67af9561ee3b`：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1431-1434`：`toAIA.vgein := hstatus.regOut.VGEIN.asUInt`；`toAIA.mClaim/sClaim/vsClaim` 分别直接等于 `mtopei/stopei/vstopei.w.wen`，`vsClaim` 无 `vgein` 限定项。
  - `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:221,227-229`：`imsic.fromCSR.vgein := csrMod.toAIA.vgein`，`imsic.fromCSR.claims(2) := csrMod.toAIA.vsClaim`。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/HypervisorLevel.scala:165-168`：`hgeip.regOut.ip := aiaToCSR.vseip`。
- ChiselAIA `6c758a7db9665964407e731fc0283a184619f00e`：
  - `src/main/scala/IMSIC.scala:393-394,427`：`val flati = i + j`；`val pi = if (flati > 2) 2 else flati`；`intFile.fromCSR.claim := fromCSR.claims(pi)`，因此 `flati=2..8`（G1..G7）全部使用 `claims(2)`。
  - `src/main/scala/IMSIC.scala:299-334`：每个 `IntFile` 用自身 `toCSR.topei` 的 index/offset 在 `when(fromCSR.claim)` 时清除自己的 `eips`。
  - `src/main/scala/IMSIC.scala:341-380,438-457`：读/写地址/数据路径用 `intFilesSelOH_r/w(flati)` 按 `flati` 选通以避免广播，而 `toCSR.topeis(2)` 用 `fromCSR.vgein` 的 one-hot 经 `ParallelMux` 从 `topeis_forEachIntFiles.drop(2)` 选择单个 guest file；只有 claim 路径漏掉 `vgein` 选通。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000100 来源：cli:--target-pc；issue/程序文本中另见 good trap PC 0x8000025c |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm` 含 `80000100: 25c01073 csrrw x0,vstopei,x0` |
| C4 target_pc_in_waveform | `pass` | 自动分析记录 12 个周期原始 ROB debug_pc 事件（cycles 8811..8822）；按 `Rob.scala` `isCommit && commitValid` 门控后在 cycle 8815 (time 17630) lane 0 真正提交一次，指令 0x25c01073 与反汇编一致 |
| C5 trap_mepc_matches_target | `unknown` | 程序预期无异常陷阱（TRAPS=0，good trap 正常结束）；波形 CSR 快照仅见 mtvec/hstatus 更新，未观察到 trap CSR 写入，因此保持 unknown 而非矛盾 |
| C6 reported_actual_matches_waveform | `unknown` | issue 为静态分析报告且无原始运行日志实际值；人工波形深追已直接核对 IMSIC 内部 claim 广播与 G1/G2 eips 清除，但无 issue 报告 CSR 实际值可逐字段比对，故保持 unknown |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED` |
| C8 gated_commit_target_observed | `pass` | cycle 8815 time 17630 lane0 `io_commits_isCommit=1`、`commitValid_0=1`，PC `0x80000100`、instr `0x25c01073`、`needFlush=0` |
| C9 imsic_claim_fanout_matches_rtl | `pass` | cycle 8813 time 17626 `toAIA_vgein=1`、`toAIA_vsClaim=1`、`fromCSR_claims_2=1`，`intFile_2..intFile_8` (G1..G7) 全部 `fromCSR_claim=1`，M/S claim=0 |
| C10 guest_eips_cleared_by_broadcast_claim | `pass` | cycle 8813→8814 time 17626→17628，G1 `eips_0` 0x20→0、G2 `eips_0` 0x40→0，eie/eidelivery 不变，`fromAIA_vseip` 0x3→0 |

### 未验证项

- C5 `trap_mepc_matches_target`：本程序无预期异常陷阱（TRAPS=0），波形未观察到 trap CSR 更新；不作为矛盾。
- C6 `reported_actual_matches_waveform`：issue 为静态分析报告，无原始运行日志的实际值；实际行为由程序 `RESULT` 与波形内部信号直接核对。
- 未逐周期追踪完整流水线每级 valid/ready；目标指令门控提交、IMSIC claim 广播、eips 清除和 UART 结果均有直接波形信号证据。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录（`run/wave/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_window.vcd`、`run/wave/text/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_events.txt`），随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整波形直接裁剪。
- 波形文本摘录 `run/wave/text/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_events.txt` 含目标 PC 事件、hstatus 快照（VGEIN=1/2 切换）与 UART 结果；内部 IMSIC 深追证据记录于本报告与 `report/wave_analysis.json` 的 W5–W7/C8–C10。

## 备注

- 深度波形分析使用 wavekit 0.8.3 的 `VcdReader`，时钟 `TOP.clock` 上升沿；内部 IMSIC 层次与信号由波形层级发现后按有界显式名单加载，未使用 `TOP.**` 匹配。
- ChiselAIA 文件映射：`intFile`=flati0(M)、`intFile_1`=flati1(S)、`intFile_2..intFile_8`=flati2..8(G1..G7)；映射依据为程序经 VGEIN=1/2 配置 `vsiselect/vsireg` 后观测到的 `eips_0` 值 0x20/0x40 及 `toCSR_topeis_2` 选择结果。
