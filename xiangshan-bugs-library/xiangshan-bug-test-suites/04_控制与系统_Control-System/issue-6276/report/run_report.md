# #6276 带程序复现 · reproduced

核心bug:IMSIC 的 VS-mode claim（`vstopei` 写）仅由 `vstopei.w.wen` 驱动而未按 `hstatus.VGEIN` 选通，且 ChiselAIA 将所有 guest interrupt file 的权限索引 `pi` 设为 2、共享同一个 `fromCSR.claims(2)`，使一次 `vstopei` claim 触发 G1..G7 全部 guest file 各自按自身 `topei` 清除 `eips` 中的 pending bit，造成未选中 guest 的 MSI 静默丢失。

原始 difftest 判定：`reproduced`（`good_trap`）

RTL 提交 `03a882923215fff16c35e1b2faaf67af9561ee3b` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-03a882923215fff16c35e1b2faaf67af9561ee3b`
参考模型：`selfcheck`（无外部 Spike/NEMU 参考库，使用 `--no-diff` 与 UART 自检 + 平台 good trap）

候选程序 1 个 · 实际运行 1 次
- `repro_imsic_vstopei_claim_broadcast` 反汇编：`case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm`

## 触发条件合取式

(RTL 提交 03a882923215fff16c35e1b2faaf67af9561ee3b)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (IMSIC 参数 geilen=7)
∧ (hstatus.VGEIN 初始为 0)
∧ (guest interrupt file G1 的 eidelivery=1)
∧ (guest interrupt file G1 的 eies(0) bit5=1)
∧ (guest interrupt file G1 的 eip0 bit5 通过 vsiselect/vsireg 写入置 1)
∧ (guest interrupt file G2 的 eidelivery=1)
∧ (guest interrupt file G2 的 eies(0) bit6=1)
∧ (guest interrupt file G2 的 eip0 bit6 通过 vsiselect/vsireg 写入置 1)
∧ (hgeip 读回 0000000000000006)
∧ (hstatus.VGEIN=1 时读取 vstopei 返回 0000000000050005)
∧ (hstatus.VGEIN=2 时读取 vstopei 返回 0000000000060006)
∧ (在 hstatus.VGEIN=1 时执行 csrrw x0,vstopei,x0)
∧ (toAIA.vsClaim 仅由 vstopei.w.wen 驱动且未按 vgein 选通)
∧ (ChiselAIA 将所有 guest interrupt file 的 pi 设为 2 并共享 fromCSR.claims(2))
∧ (IntFile 在 fromCSR.claim 为真时按自身 toCSR.topei 清除 eips)

完整规则：
(RTL 提交 03a882923215fff16c35e1b2faaf67af9561ee3b) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (IMSIC 参数 geilen=7) ∧ (hstatus.VGEIN 初始为 0) ∧ (guest interrupt file G1 的 eidelivery=1) ∧ (guest interrupt file G1 的 eies(0) bit5=1) ∧ (guest interrupt file G1 的 eip0 bit5 通过 vsiselect/vsireg 写入置 1) ∧ (guest interrupt file G2 的 eidelivery=1) ∧ (guest interrupt file G2 的 eies(0) bit6=1) ∧ (guest interrupt file G2 的 eip0 bit6 通过 vsiselect/vsireg 写入置 1) ∧ (hgeip 读回 0000000000000006) ∧ (hstatus.VGEIN=1 时读取 vstopei 返回 0000000000050005) ∧ (hstatus.VGEIN=2 时读取 vstopei 返回 0000000000060006) ∧ (在 hstatus.VGEIN=1 时执行 csrrw x0,vstopei,x0) ∧ (toAIA.vsClaim 仅由 vstopei.w.wen 驱动且未按 vgein 选通) ∧ (ChiselAIA 将所有 guest interrupt file 的 pi 设为 2 并共享 fromCSR.claims(2)) ∧ (IntFile 在 fromCSR.claim 为真时按自身 toCSR.topei 清除 eips) ⇒ vstopei 写仅清除 hstatus.VGEIN=1 所选 G1 的待处理 bit5，G2 的待处理 bit6 保持，因此 hgeip 读回 0000000000000004 且 hstatus.VGEIN=2 时读取 vstopei 返回 0000000000060006

## 输入与程序审查

- issue #6276（OpenXiangShan/XiangShan）为 static analysis 自动检测并已 closed；`description.md` 给出静态检查清单及 `NewCSR.scala`/`CSR.scala`/ChiselAIA `IMSIC.scala` 代码片段，与精确匹配 RTL commit 源码一致。`metadata.json` 中 `rtl_commit` 为空，`has_comments=false`，无原始程序或日志附件。
- 本次按 issue 描述构造最小裸机自检程序 `case/programs/src/repro_imsic_vstopei_claim_broadcast.s`（同 stem 四件套 `bin/elf/disasm/src`，ELF 为 `reconstructed`，由同一源码与 `case/programs/src/link.ld` 使用 xPack GNU RISC-V Embedded GCC 15.2.0 重建，重建 BIN 与原 BIN 逐字节一致）。程序在 M 模式通过 `vsiselect(0x250)/vsireg(0x251)` 配置 G1（VGEIN=1）与 G2（VGEIN=2）的 `eidelivery=1`、`eies(0)` bit5/bit6、`eip0` bit5/bit6 pending；AIA §3.8.3 / §6.1.2 允许经间接 CSR 写 `eip` 数组，故触发不依赖平台 MMIO IMSIC 写路径。程序自检前置状态 `hgeip=0x6`、VGEIN=1/2 的 `vstopei` 读回 `0x00050005`/`0x00060006`，随后在 VGEIN=1 执行 `csrrw x0,vstopei,x0` 并读取 claim 后的 `hgeip` 与 VGEIN=2 的 `vstopei`，打印单行 `RESULT:` 后以平台 good trap（`li a0,0; .word 0x0005006b`）结束。
- 反汇编关键地址：入口 `0x80000000`，目标 claim 写 `0x80000100: 25c01073 csrrw x0,vstopei,x0`，good trap `0x8000025c`；见 `case/programs/disasm/repro_imsic_vstopei_claim_broadcast.disasm`。

## RTL 分析与最小复现

- RTL 提交 `03a882923215fff16c35e1b2faaf67af9561ee3b`（2026-07-23 01:02:55 +0800，`fix(difftest): avoid new SRAM for DiffRatStateBuffer (#6270)`，位于 `origin/kunminghu-v2`），系由 issue 创建日期及共享 verified EMU 内嵌 marker `03a8829232, dirty: 0` 推断并核对；`DefaultConfig`、`NUM_CORES=1` 同样为推断配置，EMU 构建日志记录 `config DefaultConfig`、`cores 1`、`trace=vcd`、`ChiselAIA 6c758a7db9665964407e731fc0283a184619f00e`、`build_exit=0`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1431-1434 @ 03a8829232`：`toAIA.vgein := hstatus.regOut.VGEIN.asUInt` 正确生成，但 `toAIA.vsClaim := vstopei.w.wen` 缺少 `vgein` 选通项（对比 `mClaim`/`sClaim` 分别来自 `mtopei.w.wen`/`stopei.w.wen`）。
- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:221,227-229 @ 03a8829232`：`imsic.fromCSR.vgein := csrMod.toAIA.vgein`；`fromCSR.claims(0/1/2)` 分别接 `toAIA.mClaim/sClaim/vsClaim`，因 `vsClaim` 未按 vgein 限定，单个 `claims(2)` 进入 IMSIC。
- ChiselAIA `6c758a7db9665964407e731fc0283a184619f00e` `src/main/scala/IMSIC.scala:389-435`：每个 `IntFile` 由 `val flati = i + j` 与 `val pi = if (flati > 2) 2 else flati`（line 394）计算权限索引，`intFile.fromCSR.claim := fromCSR.claims(pi)`（line 427），因此 G1..G7（flati=2..8）全部接到 `claims(2)`；同一文件 `address/data` 路径由 `intFilesSelOH_r/w(flati)` 选通（lines 405-416）。`IMSIC.scala:299-334` 中每个 `IntFile` 独立计算 `toCSR.topei`，并在 `when(fromCSR.claim)` 时按自身 `toCSR.topei` 的 index/offset 清除自身 `eips`（lines 329-334）。
- 结果：`hstatus.VGEIN=1` 的 `csrrw x0,vstopei,x0` 在 `toAIA_vgein=1` 时仍产生 `toAIA_vsClaim=1` → `fromCSR_claims_2=1` → `intFile_2..intFile_8` 的 `fromCSR_claim` 全为 1，导致 G1（`eips_0=0x20`）与 G2（`eips_0=0x40`）同时被清除为 0，而两者的 `eies_0` 与 `eidelivery` 保持不变。读路径 `toCSR.topeis(2)` 通过 `ParallelMux(UIntToOH(fromCSR.vgein - 1.U, geilen))` 正确单选（`IMSIC.scala:452-456`），与 claim 路径缺陷形成直接对照。

## 运行结果

- `case/programs/bin/repro_imsic_vstopei_claim_broadcast.bin`（constructed minimal selfcheck，reconstructed ELF）× `selfcheck` → `good_trap`（退出码 0，`timed_out=false`，`startup_error=false`，耗时 42.603 s）
  - 命令：`artifacts/emulator/emu-03a882923215fff16c35e1b2faaf67af9561ee3b -i case/programs/bin/repro_imsic_vstopei_claim_broadcast.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2.vcd`
  - 日志首行：`RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED`
  - `Core  0's Commit SHA is: 03a8829232, dirty: 0`；`Core 0: HIT GOOD TRAP at pc = 0x8000025c`；`Core-0 instrCnt = 2,533, cycleCnt = 18,894, IPC = 0.134064`
  - 期望前置状态全部匹配：`hgeip=0x6`、VGEIN=1 的 `vstopei=0x00050005`（G1 ID5）、VGEIN=2 的 `vstopei=0x00060006`（G2 ID6）；claim 后观察到 buggy 结果 `HGEIP_AFTER=0`、`VSTOPEI_G2_AFTER=0`，而正确行为应为 `hgeip=0x4` 且 VGEIN=2 的 `vstopei=0x00060006`；`TRAPS=0`。自检正则与禁用正则（`CHECK_FAILED|TIMEOUT|NO_BROADCAST`）均通过，`outcome=good_trap`，无 difftest 差异/断言。
  - 运行记录：`run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log`、`result.json`、`command.json`、`environment.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）；`issue_validity=valid`；`semantic_verdict=valid_issue_confirmed`；`reproduction_level=constructed_minimal_selfcheck`。
- 是否为真实 RTL bug：`true`（程序在精确匹配 RTL EMU 上实际运行，观察到 `vstopei` claim 同时清除 G1 与 G2 的 pending bit，且与精确 commit 的 RTL 缺陷链一致，非程序配置错误、异常陷入或环境/参考不匹配）。
- Issue 期望：`hstatus.VGEIN` 应选通 guest claim，与已正确按 vgein one-hot 选通的 `vstopei` 读路径及间接 CSR 读写路径一致；按 AIA §3.9，VGEIN=1 的 claim 只清除所选 G1 的 pending bit5，G2 的 bit6 与 VGEIN=2 的 `topei` 必须保持不变（`hgeip=0x4`，VGEIN=2 时 `vstopei=0x00060006`），不得广播清除其它 guest interrupt file 的 pending MSI。
- 实际观察：G1/G2 各配置 pending-and-enabled MSI 后 `hgeip=0x6`、VGEIN=1/2 的 `vstopei` 为 `0x00050005`/`0x00060006`；VGEIN=1 执行 `csrrw x0,vstopei,x0` 后 `hgeip=0`、VGEIN=2 时 `vstopei=0`、`TRAPS=0`、`STATUS=BROADCAST_REPRODUCED`，程序在 `pc=0x8000025c` 以 good trap 正常结束（instrCnt=2533、cycleCnt=18894）。
- 理由：`NewCSR.scala:1434` 的 `toAIA.vsClaim := vstopei.w.wen` 缺少 `vgein` 限定；`wrapper/CSR.scala:229` 将单一 `toAIA.vsClaim` 接到 `fromCSR.claims(2)`；ChiselAIA `IMSIC.scala:394,427` 对全部 guest file（`flati>2`）设 `pi=2` 并连接 `fromCSR.claims(pi)`；各 `IntFile` 在 claim 时按自身 `toCSR.topei` 清除自身 `eips`（`IMSIC.scala:329-334`），于是 VGEIN=1 claim 同时清除 G2 pending bit6，与 issue 静态分析描述完全一致。
- 替代解释：已排除程序错误：程序正确配置 G1/G2 的 `eidelivery/eie/eip` 并通过 `hgeip=0x6`、VGEIN=1 时 `vstopei=0x00050005`、VGEIN=2 时 `vstopei=0x00060006` 自检前置状态；claim 后 `hgeip=0` 且 VGEIN=2 时 `vstopei=0`，`TRAPS=0`，说明 claim 确实清除了 G2 的 pending bit6，与 `claims(2)` 广播到所有 guest file 完全对应，而非程序配置错误、异常陷入或 IMSIC 写路径未生效。
  - 证据：`run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log` L1（RESULT 行）、L29892（Commit SHA marker）、L29895（HIT GOOD TRAP pc=0x8000025c）、L29896（instrCnt/cycleCnt）；波形内部信号见 `report/wave_analysis_report.md` W5-W7 与 C8-C10。

## RISC-V 规范分析

- 依据：*The RISC-V Advanced Interrupt Architecture*（AIA），Version 1.0, Revised 20250312，官方最新核验版本（`edition_status=latest_verified`），经 `/xs-riscv-manual` 验证并读取官方 PDF。
- 判定：`violation`，置信度 `high`（`report/spec_analysis.json`、`report/spec_analysis_report.md`）。
- 关键规范：
  - §3.9 Top external interrupt CSRs (mtopei, stopei, vstopei)，印刷页 28–29 / PDF 页 29–30：`vstopei interacts with the chosen guest interrupt file`（由 `hstatus.VGEIN` 选择）；写 `*topei` 清除“the interrupt file”中当前读出最高优先级 pending-and-enabled 中断对应的 pending bit，写入值被忽略，值为 0 时无效果。→ 本 RTL 将 claim 广播到全部 guest file，违反 §3.9（F1/F2）。
  - §3.10 Interrupt delivery and handling，印刷页 30 / PDF 页 31：guest interrupt files 的 pending-and-enabled 中断通过 `hgeip` 可见；`eidelivery=1` 时中断信号由 pending-and-enabled 且高于 `eithreshold` 决定。claim 后 G2 `eies_0=0x40` 与 `eidelivery=1` 仍保持但 `eips_0` 被清 0，`hgeip` 由 `0x6` 变 `0`，造成静默 MSI 丢失（F3）。
  - §3.9 读格式与选择（印刷页 29 / PDF 页 30）：实测读回 `0x00050005`/`0x00060006` 与内部 `toCSR_topeis_2` 一致，读路径 compliant（F4）。
  - §6.1.2 Migrating a virtual hart to a different guest interrupt file step 5，印刷页 69 / PDF 页 70（并见 §8.3.3 step 3，印刷页 84 / PDF 页 85）：`using instruction CSRS to write to the eip array`；程序经 `vsiselect/vsireg` 写 `eip0` 置 pending 属规范允许机制（F5）。

## 波形分析

- 完整波形采集（强制 trace-enabled，禁止伪造）：`run/wave_full/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2.vcd`，逻辑大小 3,782,507,736 bytes，SHA256 `4b5105a7663b4646de895b3561fdaee5b461730d4d03c6cdd2e3b96a332bf5ce`，`complete=true`，`truncated=false`。分析使用 wavekit 0.8.3 `VcdReader`（`TOP.clock` 上升沿），覆盖 116 个层次化信号（含 `toAIA`/`fromAIA`、wrapper `imsic`、`intFile*`、ROB 提交门控等），未使用 `TOP.**` 全量加载。报告完成后由 `purge_full_waves.py` 清理完整波形并保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- 交付关键窗口（派生选定信号，非二进制截断）：`run/wave/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_window.vcd`（cycle 8661..9127，38,116 bytes，SHA256 `40c544a66174b5101b27fbdfdf8090bf8b8b96f0872152a14cd8d4f1aff31011`）；事件文本 `run/wave/text/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_events.txt`（6,859 bytes，SHA256 `66c81751e7c26adb278110515f31699478a9ab0bd1440b2ce30347caa093c331`）；清单 `run/wave/wave_manifest.json`。
- 关键证据：
  - W5 门控提交：raw ROB `debug_pc` 在 cycles 8811..8822 出现 12 次（含未提交槽位脏值），以 `isCommit && commitValid_0` 门控后目标 `csrrw x0,vstopei,x0` 仅在 cycle 8815 (time 17630) lane 0 提交一次（`debug_pc=0x80000100`、`debug_instr=0x25c01073`、`needFlush=0`）；关键提交链：8678 读 `hgeip`、8719 读 VGEIN=1 `vstopei`、8767 读 VGEIN=2 `vstopei`、8798 写 `hstatus.VGEIN=1`、8815 目标 claim、8827 读 claim 后 `hgeip`、8868 读 claim 后 VGEIN=2 `vstopei`。
  - W6 读选择 vs claim 扇出：cycle 8509 (time 17018) `toAIA_vgein=1`、`fromCSR_vgein=1`、`toCSR_topeis_2=0x00050005`，`intFile_2`(G1) `eips_0=0x20`/`eies_0=0x20`/`eidelivery=1`/`toCSR_topei=0x5`/`toCSR_pending=1`；cycle 8645 (time 17290) `toAIA_vgein=2`、`toCSR_topeis_2=0x00060006`，`intFile_3`(G2) `eips_0=0x40`/`eies_0=0x40`/`eidelivery=1`/`toCSR_topei=0x6`/`toCSR_pending=1`；cycle 8813 (time 17626) `toAIA_vgein=1`、`toAIA_vsClaim=1`、`fromCSR_claims_0/1/2 = 0/0/1`，且 `intFile_2..intFile_8` 全部 `fromCSR_claim=1`（M/S `intFile`/`intFile_1` claim 为 0）。
  - W7 eips 被广播清除：cycle 8813 G1 `eips_0=0x20`、G2 `eips_0=0x40`，`fromAIA_vseip=0x3`；下一 cycle 8814 (time 17628) `vsClaim=0`、`claims_2=0`，G1 与 G2 的 `eips_0` 同时变 `0x0`、`topei=0`、`pending=0`，而 `eies_0` 仍为 `0x20`/`0x40`、`eidelivery=1`，`fromAIA_vseip=0x0`、`toCSR_topeis_2=0x0`；cycle 8852 (time 17704) VGEIN=2 时 `toCSR_topeis_2=0`。
  - W3 UART 在 cycle 18949 输出与 RESULT 行完全一致的文本。
- 一致性判定：`bug_consistency.verdict=consistent`，`confidence=high`，无矛盾（`contradictions=[]`）；C1–C10 中 C8 `gated_commit_target_observed`、C9 `imsic_claim_fanout_matches_rtl`、C10 `guest_eips_cleared_by_broadcast_claim` 均 pass；C5/C6 因 issue 静态分析无原始运行时值且程序 `TRAPS=0`，保持 unknown，不构成矛盾。详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

判定 `reproduced`：程序在精确匹配 RTL commit `03a882923215fff16c35e1b2faaf67af9561ee3b`、`DefaultConfig`、`NUM_CORES=1` 的 trace-enabled EMU 上实际运行，以 good trap 正常结束并输出 `STATUS=BROADCAST_REPRODUCED`；`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`。RTL 缺陷、运行日志、波形内部信号与 AIA §3.9/§3.10 规范判定一致，AI 语义复核 `matches_issue`（置信度 0.99），波形一致性 `consistent`（高置信度），RISC-V 规范分析 `violation`（高置信度）。所有交付门禁满足，可按流程隔离复跑、打包并交付。

产物目录 `.` · [result.json](run/result.json)
