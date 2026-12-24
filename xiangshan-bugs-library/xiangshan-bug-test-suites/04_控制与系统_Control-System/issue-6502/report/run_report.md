# #6502 NMIE=0 时 delegated S-mode 异常触发 critical error · reproduced

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=2acbf327cf7fb514593acc00d4c41117ec499e08)
∧ (medeleg[9]=1)
∧ (stvec=0x80000170)
∧ (mnstatus.NMIE=0)
∧ (mnstatus.NMIE 由 M-mode 执行 csrc 0x744,8 清零)
∧ (执行 ecall 时特权级=S)
∧ (执行 PC 0x800000e4 的 ecall)
∧ (ecall 产生 exception cause=9)
∧ (trap 委托目标为 HS-mode)
∧ (TrapHandleModule 判定 handleTrapUnderHS=1)
∧ (TrapHandleModule 判定 trapToHS=1)
∧ (trapEntryHSEvent.isModeHS=1)
∧ (NewCSR 以 mnstatus.regOut.NMIE=0 门控 trapEntryHSEvent.valid)
∧ (trapEntryHSEvent.valid=0)
∧ (criticalErrors 条件 csr_dbltrp_inMN 因 !NMIE 且 hasTrap 成立)
∧ (criticalErrorState=1)
∧ (Rob blockCommit=1)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=2acbf327cf7fb514593acc00d4c41117ec499e08) ∧ (medeleg[9]=1) ∧ (stvec=0x80000170) ∧ (mnstatus.NMIE=0) ∧ (mnstatus.NMIE 由 M-mode 执行 csrc 0x744,8 清零) ∧ (执行 ecall 时特权级=S) ∧ (执行 PC 0x800000e4 的 ecall) ∧ (ecall 产生 exception cause=9) ∧ (trap 委托目标为 HS-mode) ∧ (TrapHandleModule 判定 handleTrapUnderHS=1) ∧ (TrapHandleModule 判定 trapToHS=1) ∧ (trapEntryHSEvent.isModeHS=1) ∧ (NewCSR 以 mnstatus.regOut.NMIE=0 门控 trapEntryHSEvent.valid) ∧ (trapEntryHSEvent.valid=0) ∧ (criticalErrors 条件 csr_dbltrp_inMN 因 !NMIE 且 hasTrap 成立) ∧ (criticalErrorState=1) ∧ (Rob blockCommit=1) ⇒ 应陷入 stvec=0x80000170 并更新 scause=0x9、sepc=0x800000e4，sret 后继续执行 S-mode 代码并输出 RESULT: OK

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式给出，按 verified EMU 索引、`build.log --num-cores 1` 与单 Core 0 运行日志推断）
- EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`（SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`，284,704,056 bytes）
- 参考模型：`selfcheck`（`--no-diff`）。issue 明确说明 NEMU 对该 NMIE 门控具有相同偏差，difftest 无法可靠区分；因此使用带阶段签名 `P1:OK`、`P2:NMIE=0`、缺失 `RESULT: OK` 与 `outcome=limit` 的构造型最小自检程序，并以 RISC-V v20260120 规范作为判定依据。
- 结论摘要：在匹配 RTL `2acbf327cf` 的 DefaultConfig 1-core EMU 上，phase1（`NMIE=1`）的 delegated S-mode `ecall` 正常进入 `stvec` 并输出 `P1:OK`；清除 `mnstatus.NMIE` 后，phase2 在 PC `0x800000e4` 执行相同的 delegated `ecall`，`TrapHandleModule` 已分类 `trapToHS=1`/`handleTrapUnderHS=1`，但 `trapEntryHSEvent.valid` 仍为 0，`criticalErrorState` 随后锁存为 1 并阻塞 ROB 提交。运行到达 12,000 周期上限（`instrCnt=220`），始终未输出 `RESULT: OK`，与 issue 描述的 hart 冻结一致。

## 运行环境与配置

- RTL：`2acbf327cf7fb514593acc00d4c41117ec499e08`；`case/attachments/issue-6502/description.md` 给出 `commit 2acbf327c`，`case/original_logs/nmie0-deleg-poc_nodiff.log:5` 与本次 `run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log:5` 均记录 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`。
- CONFIG / NUM_CORES：issue 明确 `DefaultConfig (--issue E.b)`；NUM_CORES 未显式指定，按 verified DefaultConfig/1-core EMU 索引、`artifacts/emulator/build.log` 中 `--num-cores 1` 与单 `Core 0` 运行日志采用 `1 core`，在 `run/version.json` 中标注为推断。
- EMU 构建证据：`artifacts/emulator/build.log` 记录 `make config=DefaultConfig trace=1 difftest=1`、`--num-cores 1`、`[CommitIDModule] SHA=2acbf327cf`、`dirty=0`、`rc=0`。
- 程序：`case/programs/bin/nmie0_deleg_minimal.bin`（SHA256 `fe37585ee5dc3f382e4faa1cad9aa3df18bc2b4316262b9b92c2e4974eb03f30`）；源码 `case/programs/src/nmie0_deleg_minimal.s`、`link.ld`、`build.sh`；重建 ELF 与 BIN 和保留版本逐字节一致（`programs.json:rebuild`）。
- 运行命令（可移植形式见 `README.md`）：EMU 启用完整波形，`--no-diff -I 100000 -C 12000 --dump-wave-full --wave-path=run/wave_full/nmie0_deleg_minimal.bin-selfcheck.vcd`；实际耗时 181.693 秒。

## 候选程序与运行记录

- 原始附件 `case/attachments/issue-6502/source/nmie0-deleg-poc-results.zip` 包含原始 `nmie0-deleg-poc-riscv64-xs.bin`、源码与日志；原始日志采用 300,000 周期上限，直接抓取完整 VCD 会超出本地磁盘容量。原始附件、ZIP、源码与日志均完整保留在 `case/attachments/issue-6502/source/`。
- 为控制波形体积并保持触发路径一致，构造了最小程序 `nmie0_deleg_minimal`：PMP allow-all、`medeleg[9]=1`、`stvec=s_trap`；phase1 在 `NMIE=1` 下执行 delegated S-mode `ecall` 并验证 `sret` 返回，输出 `P1:OK`；随后清 `mnstatus.NMIE`，phase2 在 `NMIE=0` 下于 PC `0x800000e4` 执行同一 delegated `ecall`。
- 实际运行次数：1 次（`--no-diff` selfcheck）；通过 `tools/run_emu.py` 执行并采集完整波形。
- 运行 1：`run/runs/nmie0_deleg_minimal.bin-selfcheck/`，`outcome=limit`，`exit_code=0`，`instrCnt=220`，`cycleCnt=12000`，`duration_seconds=181.693`。
  - `emu.log:5`：`Core  0's Commit SHA is: 2acbf327cf, dirty: 0`
  - `emu.log:8`：`P1:OK`
  - `emu.log:9`：`P2:NMIE=0`
  - `emu.log:29831`：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800001d4`
  - `emu.log:29832`：`Core-0 instrCnt = 220, cycleCnt = 12,000, IPC = 0.018333`
  - 自检判定：匹配 `P2:NMIE=0`，未出现禁用串 `RESULT: OK`，`outcome=limit`，`matches_expected=true`。
- 说明：terminal PC `0x800001d4` 是 ROB 被 `criticalErrorState` 阻塞后前端在 UART 轮询循环中的推测 PC；目标与 ROB 队头冻结指令仍为 PC `0x800000e4` 的 `ecall`，由波形确认。

## RTL 分析

触发版本 `2acbf327cf7fb514593acc00d4c41117ec499e08` 的相关 RTL：

- `src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala:70`：
  ```scala
  private val handleTrapUnderHS = !privState.isModeM && hsHasTrap
  ```
  以及 `:86-90`：
  ```scala
  private val dbltrpToMN = m_EX_DT && mnstatus.NMIE.asBool
  private val trapToHS = handleTrapUnderHS && !s_EX_DT && !vs_EX_DT
  ```
  说明 delegation 分类本身正确：phase2 在 S-mode 的 delegated `ecall` 得到 `handleTrapUnderHS=1`、`trapToHS=1`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:804`：
  ```scala
  trapEntryHSEvent.valid := hasTrap && entryPrivState.isModeHS && !entryDebugMode && !debugMode && mnstatus.regOut.NMIE
  ```
  `trapEntryHSEvent.valid` 被全局 `mnstatus.regOut.NMIE` 门控，因此 `NMIE=0` 时即便 `trapToHS=1` 也丢弃该 trap entry。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1519-1522`：
  ```scala
  val criticalErrors = Seq(
    ("csr_dbltrp_inMN", !mnstatus.regOut.NMIE && hasTrap && !entryDebugMode),
  )
  criticalErrorStateInCSR := criticalErrors.map(criticalError => criticalError._2).reduce(_ || _).asBool
  ```
  该 critical error 谓词没有限定 trap 必须发生在 M-mode 或进入 M-mode，导致任何 `NMIE=0 && hasTrap` 都锁存 `criticalErrorState`。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:769-770`：
  ```scala
  val blockCommit = ... || criticalErrorState || traceBlock
  io.commits.isCommit := state === s_idle && !blockCommit
  ```
  `criticalErrorState` 置位后 `blockCommit` 持续为 1，实际提交冻结。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:429-433,605-606`：该版本将 `NMIE` 复位为 1，并保留软件清零能力；测试程序通过 `csrc 0x744, 8` 进入目标 `NMIE=0` 状态。

## AI 语义复核

- 现象与 issue 等价性：issue 描述 `NMIE=0`、`medeleg[9]=1` 时 S-mode `ecall` 不进入 `stvec`，而是触发 `csr_dbltrp_inMN`、`criticalErrorState` 并使 ROB 停止提交；本次最小程序精确触发该路径：phase1 对照通过，phase2 在 PC `0x800000e4` 的 `ecall` 上出现 `trapToHS=1`/`handleTrapUnderHS=1` 但 `trapEntryHSEvent.valid=0`，随后 `criticalErrorState=1` 并冻结提交至周期上限，且缺少 `RESULT: OK`。
- 真实 RTL bug 判定：是。`TrapHandleModule` 已正确完成委托分类；缺陷位于 `NewCSR` 用 `NMIE` 无条件门控 HS/VS trap entry，并用不含特权级限定的 `hasTrap` 触发 critical error，随后经 `Rob` 导致提交冻结。该行为由实际程序在匹配 RTL EMU 上触发，属于运行期 RTL 缺陷。
- 规范复核：RISC-V Privileged Architecture v20260120 §3.1.6.2（第 33 页 / PDF 40）将 NMIE=0 的 unexpected trap 限定为 executing in M-mode；§3.1.8（第 42 页 / PDF 49）要求 `medeleg` 位将 S/U-mode trap 委托给 S-mode handler 并更新 `scause`/`sepc`；§8.3（第 92 页 / PDF 99）说明 NMIE=0 关闭中断；§8.5（第 93 页 / PDF 100）再次将 NMIE=0 的异常特殊处理限定于 M-mode。因此 phase2 的 S-mode delegated `ecall` 不应触发 critical error。
- 反例与限制：NEMU 对该门控存在相同偏差，因此使用 `--no-diff` 自检而非 NEMU difftest；未在 Spike 上重跑本最小程序。规范结论直接依据手册原文与波形/日志证据。

## 规范结论

规范判定为 `violation`（置信度 `high`）。详细引用见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：

- `Volume II §3.1.6.2`（手册第 33 页 / PDF 第 40 页）：`However, a trap that occurs when executing in M-mode with mnstatus.NMIE set to 0 is an unexpected trap.`
- `Volume II §3.1.8`（手册第 42 页 / PDF 第 49 页）：`medeleg` 位将 S/U-mode trap 委托给 S-mode handler，并写 `scause`/`sepc`。
- `Volume II §8.3`（手册第 92 页 / PDF 第 99 页）：`When NMIE=0, all interrupts are disabled.`
- `Volume II §8.5`（手册第 93 页 / PDF 第 100 页）：M-mode 且 NMIE=0 时异常重定向至 RNMI handler；不适用于 S-mode delegated 异常。

## 波形分析

使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/nmie0_deleg_minimal_window.vcd`（cycles `10238..10717`，time `20476..21434`）、`run/wave/text/nmie0_deleg_minimal_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C7 均为 `pass`，无矛盾项。
- 完整波形 `run/wave_full/nmie0_deleg_minimal.bin-selfcheck.vcd`（2,399,491,842 bytes，SHA256 `ba4e7a246971d9268029f60e43c57e32f214dc6782f54ff71a5c73ad8d770e94`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为选定信号的派生 VCD，不声称是完整波形的二进制截断。
- 人工复核摘要：cycle `8478`（phase1，NMIE=1）`trapToHS=1`、`handleTrapUnderHS=1`、`trapEntryHSEvent.valid=1`、`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x80000058`；cycle `8480` endpoint `scause=0x9`、`sepc=0x80000058`。cycle `10419`（phase2，NMIE=0）`trapToHS=1`、`handleTrapUnderHS=1`、`trapEntryHSEvent_valid_isModeHS=1`、`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x800000e4`，但 `trapEntryHSEvent.valid=0`、`out_scause_valid=0`、`out_sepc_valid=0`；cycle `10420` `criticalErrorState=1`、`rob.io_csr_criticalErrorState=1`、`rob.blockCommit=1`，cycles `10420..12000` 的 `rob.io_commits_isCommit` 与 `rob.io_commits_commitValid_0` 恒为 0；endpoint `scause/sepc` 在 cycles `10424..12004` 仍为 `0x9/0x8000005c`；完整 UART 仅输出 `P1:OK\nP2:NMIE=0\n`，无 `RESULT: OK`。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 verified DefaultConfig/1-core EMU 索引、`artifacts/emulator/build.log --num-cores 1` 与单 Core 0 运行日志采用 1 core。
- 原始附件提供的是 nexus-am 编译的 `nmie0-deleg-poc-riscv64-xs.bin`，其日志使用 300,000 周期上限；直接抓取完整波形会超出本地磁盘容量。本次保留原始附件与日志，并运行等效的最小自检程序 `nmie0_deleg_minimal`（12,000 周期上限）。
- 未在 Spike 上重跑本最小程序；Spike 参考来自 issue 描述，规范结论直接依据本地 v20260120 手册原文。
- 未覆盖 M-mode 中 NMIE=0 的预期 critical error 路径、非委托 S/U→M 异常、U-mode 与 VS-mode 路径。
- 完整波形约 2.40 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。

## 文件来源

- 原始材料：`case/issue.json`、`case/attachments/issue-6502/`（`metadata.json`、`description.md`、原始 ZIP/源码/日志）、`case/original_logs/nmie0-deleg-poc_nodiff.log`。
- 程序与源码：`case/programs/programs.json`；`case/programs/bin/nmie0_deleg_minimal.bin`、`case/programs/elf/nmie0_deleg_minimal.elf`、`case/programs/disasm/nmie0_deleg_minimal.disasm` 与 `case/programs/src/nmie0_deleg_minimal.s`、`link.ld`、`build.sh` 由本次构造并经回编译逐字节校验。
- 运行产物、EMU 与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`TrapHandleModule.scala`、`MachineLevel.scala` 与 `src/main/scala/xiangshan/backend/rob/Rob.scala`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
