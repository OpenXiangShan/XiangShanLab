# #6501 `csrw minstret, X` followed by `csrr` reads X+1 · reproduced

**结论摘要**

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（推断，见下）
- 参考模型：`selfcheck`（带明确 `RESULT: BUG minstret=X+1` 期望签名；NEMU 存在相同 X+1 偏差且 difftest 不比较 `minstret`，规范参考为 RISC-V Privileged v20260120 与 issue 引用的 Spike 行为）；EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`（SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`）
- 结论摘要：在匹配 RTL `2acbf327cf` 的 DefaultConfig 1-core EMU 上执行最小程序，先设置 `mcountinhibit=0`，再执行 `csrw minstret, 0x1000` 与 `csrr t1, minstret`。完整波形显示显式写于 cycle 8324 落地为 `0x1000`，同一 `csrw` 的退休增量于 cycle 8327 到达 CSR 并把计数器加至 `0x1001`，目标 `csrr` 于 cycle 8330 读到 `0x1001`；程序输出 `RESULT: BUG minstret=X+1`，随后在 PC `0x8000002c` 触发预期的 `HIT BAD TRAP`，`instrCnt=226, cycleCnt=10,715`。

## 触发条件合取式

(RTL 提交 2acbf327cf7fb514593acc00d4c41117ec499e08)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (mcountinhibit.IR=0)
∧ (执行指令 csrw minstret,t0)
∧ (指令 PC=0x80000008)
∧ (写入值 t0=0x1000)
∧ (紧随其后执行指令 csrr t1,minstret)
∧ (指令 PC=0x8000000c)
∧ (写指令的退休计数经 robCommit.instNum=1 在显式写之后累加到 minstret)

完整规则：
(RTL 提交 2acbf327cf7fb514593acc00d4c41117ec499e08) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (mcountinhibit.IR=0) ∧ (执行指令 csrw minstret,t0) ∧ (指令 PC=0x80000008) ∧ (写入值 t0=0x1000) ∧ (紧随其后执行指令 csrr t1,minstret) ∧ (指令 PC=0x8000000c) ∧ (写指令的退休计数经 robCommit.instNum=1 在显式写之后累加到 minstret) ⇒ 紧随其后的 csrr t1,minstret 读取 minstret=0x1000 且 t1=0x1000，写指令自身退休数不叠加到写入值

## 运行环境与配置

- RTL：`2acbf327cf7fb514593acc00d4c41117ec499e08`（`2026-06-24 fix(MemBlock): vSegmentUnit needs to connect ready to IQ (#6123)`）；`description.md` Environment 给出 `commit 2acbf327c`，原始 `case/original_logs/minstret-write_emu_nodiff_trimmed.log` L5 与本次运行 `run/runs/minstret_write_minimal.bin-selfcheck/emu.log` L5 均为 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`。
- CONFIG / NUM_CORES：issue 明确 `DefaultConfig (--issue E.b)`；NUM_CORES 未显式给出，按 verified DefaultConfig/1-core EMU index 行、`artifacts/emulator/build.log` 中 `--num-cores 1` 与单 Core 0 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 参考模型/自检：NEMU 存在与 XiangShan 相同的 X+1 偏差且 difftest 不比较 `minstret`，因此采用 `--no-diff` selfcheck；程序在检测到 `t1=0x1001` 时输出 `RESULT: BUG minstret=X+1` 并在 `0x8000002c` 执行 `0x0005006b` 触发 EMU 的预期 bad trap；若读到 `0x1000` 则输出 `RESULT: OK minstret=X`。本次禁止 `RESULT: OK` 并期望 `RESULT: BUG minstret=X+1` + `bad_trap`。
- 程序：`case/programs/bin/minstret_write_minimal.bin`（201 字节，SHA256 `caad3bdbcfc9cc8563b19476b4c514496a48955492fdeff3b97a18e14ecf8022`）与对应 ELF（SHA256 `6a19aaf487fbfb82eb67164e16befb4316ddac71fc13d2441372b08147c4693b`）。由 `case/programs/src/minstret_write_minimal.s`、`link.ld`、`build.sh` 重建后，ELF 与 BIN 均与原文件逐字节一致。
- 运行命令（可移植形式见 `README.md`）：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 -i case/programs/bin/minstret_write_minimal.bin --no-diff -I 100000 -C 12000 --dump-wave-full --wave-path=run/wave_full/minstret_write_minimal.bin-selfcheck.vcd`；实际耗时 148.051 秒。

## 候选程序与运行记录

- 候选程序：1 个保留并运行（`minstret_write_minimal.bin`，`constructed/issue-6501` 最小 M-mode 自检程序）。issue 原始附件 `source/minstret-write-poc-results.zip` 含 nexus-am 编译的 `minstret-write-poc-riscv64-xs.bin`；其原日志运行 157,672 cycles、会生成远超存储预算的完整波形，原二进制仍保存在 `case/attachments/issue-6501/source/extracted_minstret-write-poc-riscv64-xs.bin`。
- 实际运行次数：1 次（selfcheck，通过 `tools/run_emu.py` 执行并采集完整波形）。
- 运行 1：`run/runs/minstret_write_minimal.bin-selfcheck/`，`outcome=bad_trap`，`exit_code=1`，`instrCnt=226`，`cycleCnt=10715`，`duration_seconds=148.051`。
  - `emu.log` L5：`Core  0's Commit SHA is: 2acbf327cf, dirty: 0`
  - `emu.log` L8：`RESULT: BUG minstret=X+1`
  - `emu.log` L29830：`Core 0: HIT BAD TRAP at pc = 0x8000002c`
  - `emu.log` L29831：`Core-0 instrCnt = 226, cycleCnt = 10,715, IPC = 0.021092`
  - `run/runs/minstret_write_minimal.bin-selfcheck/result.json`：`selfcheck.matches_expected=true`，`observed.matched_regexes=[RESULT: BUG minstret=X+1]`，`forbidden_hits=[]`，`outcome=bad_trap`。

## 与原始日志的对照

- 原始日志 `case/original_logs/minstret-write_emu_nodiff_trimmed.log` 在 RTL `2acbf327cf` 上记录 `csrw minstret,X ; csrr -> X+1 (spec: X+0) <-- MISMATCH`，并以 `IR=1` 控制行 `X+0` 排除固定偏移；本次最小程序在相同 RTL 上产生同一 X+1 偏差签名。
- 原始程序在相同提交上运行 `instrCnt=54,693, cycleCnt=157,672`；本次最小程序在 `10,715 cycles` 内复现同一 `RESULT: BUG minstret=X+1`，降低了波形体积与运行时间，但保留了相同的触发序列 `csrw minstret, 0x1000; csrr t1, minstret` 和相同的 `mcountinhibit=0` 条件。

## RTL 分析

- 触发条件：M-mode、`mcountinhibit.IR=0`、`csrw minstret, 0x1000` 后紧接下一条 `csrr minstret`。
- RTL 逻辑（`2acbf327cf7fb514593acc00d4c41117ec499e08`）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361`：`when(w.wen) { reg := w.wdata }.elsewhen(!this.mcountinhibit.IR && robCommit.instNum.valid) { reg := reg.ALL.asUInt + robCommit.instNum.bits }`。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:1248-1254`：从提交批次的 `commitValid`/`instrSize` 生成 `trueCommitCnt`，并输出 `io.csr.perfinfo.retiredInstr := retireCounter`。
  - `src/main/scala/xiangshan/backend/CtrlBlock.scala:768`：`io.robio.csr.perfinfo.retiredInstr <> RegNext(rob.io.csr.perfinfo.retiredInstr)`。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:613`：`m.robCommit.instNum := io.fromRob.commit.instNum`。
- 根因：`csrw minstret` 在 CSR 执行周期通过 `w.wen` 立即写入 `0x1000`，但其自身提交产生的 `retiredInstr=1` 在两拍后到达 CSR，并经由独立的 `robCommit.instNum.valid` 分支累加到刚写入的值，变成 `0x1001`。后续 `csrr` 因此读到 `X+1`，违反显式 CSR 写在写指令完成之后方生效的语义。
- 上游修复：`b2a4d86d0661460275b2ec41592c03b493361426`（`fix(csr): prevent minstret from counting its own writing instruction (#6501)`）增加 `written` 状态并在显式写后抑制首个非零退休批次，提交说明明确 `Fixes #6501`。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）。
- 是否为真实 RTL bug：`true`。在精确匹配的 RTL `2acbf327cf` DefaultConfig 1-core EMU 上，最小程序稳定触发 `RESULT: BUG minstret=X+1`；完整波形直接显示写后自己 +1 的因果链；RISC-V Privileged v20260120 §3.1.10 明确要求写生效晚于写指令自身完成；上游修复提交明确 `Fixes #6501`。
- Issue 期望：`csrw minstret, 0x1000; csrr` 读出 `0x1000`。
- 实际观察：目标 `csrr`（PC `0x8000000c`）在波形 cycle 8330 读取 `minstret.rdata=0x1001`，UART 输出 `RESULT: BUG minstret=X+1`。
- 替代解释：NEMU 存在相同 X+1 偏差，但 NEMU 不是本 issue 的规范参考；手册原文、issue 引用的 Spike 行为以及上游 `Fixes #6501` 修复均一致指向 RTL 缺陷。`IR=1` 控制实验读到 X 说明偏差确实来自同一写指令的退休计数而非固定偏移。
- 规范复核：`report/spec_analysis_report.md` 判定 `violation`（置信度 `high`），依据 Volume II §3.1.10（手册第 46 页 / PDF 第 53 页）。

## RISC-V 规范依据

- 已进行规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §3.1.10 Hardware Performance Monitor（手册第 46 页 / PDF 第 53 页）：`Any CSR write takes effect after the writing instruction has otherwise completed.` 因此 `csrw minstret, X` 后下一条 `csrr` 必须观察到 `X`，而不是 `X+1`。

## 波形分析

- 使用 wavekit 0.8.3 对完整波形 `run/wave_full/minstret_write_minimal.bin-selfcheck.vcd`（2,119,883,468 bytes，SHA256 `387ad8b6d3b29da090f557e7f3e9861cc72bbe230e4b9a6eb4f240142d489b2a`）执行分析，生成 `run/wave/minstret_write_minimal_window.vcd`（cycles `8180..8636`，time `16360..17272`，派生 40 个选定信号）、`run/wave/text/minstret_write_minimal_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4、C6、C7 为 `pass`；C5 `trap_mepc_matches_target` 为 `unknown`（`HIT BAD TRAP` 为测试终止机制，不产生 trap CSR 更新），不构成矛盾。
- 自动与人工关键证据：
  - `W1/C3/C4`：目标 PC `0x8000000c` 对应反汇编 `csrr t1,minstret`（编码 `b0202373`），并在 ROB commit 波形中于 cycle 8330-8336 被观察到。
  - `W5/C6`：完整波形人工补读 `minstret` CSR 单元：cycle 8323 `w_wen=1, w_wdata=0x1000`；cycle 8324 `reg_ALL=0x1000`；cycle 8326 ROB 提交 `0x80000008`（`csrw minstret`）；cycle 8327 `robCommit_instNum_bits=1`；cycle 8328 `reg_ALL=0x1001`；cycle 8330 目标 `csrr` 读取 `rdata=0x1001`。
  - `W3/C7`：波形 UART 输出包含 `RESULT: BUG minstret=X+1`，与运行日志一致。
- 完整波形仅保留在 workplace 的 `run/wave_full/`，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/minstret_write_minimal_window.vcd`、事件摘录与 `run/wave/wave_manifest.json`。

## 结论

在 RTL commit `2acbf327cf7fb514593acc00d4c41117ec499e08`、DefaultConfig 1-core EMU 上，本 issue 精确复现：显式写 `minstret=0x1000` 后，下一条 `csrr` 读到 `0x1001`，程序输出 `RESULT: BUG minstret=X+1`，`instrCnt=226, cycleCnt=10,715`；波形分析 `bug_consistency=consistent`（high）并在完整波形中直接证明写指令自身 +1 的因果链；规范分析判定 `violation`；上游修复 `b2a4d86d06` 明确 `Fixes #6501`。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
