# #6419 dcsr.stopcount=1 只冻结 cycle/instret 读值，mcycle/minstret 在 Debug Mode 下继续递增 · reproduced

原始运行判定：`reproduced`（`selfcheck_bad_trap`）

RTL 提交 `e12436c7cba86b195deec24981976d78bc263661` · Config `DefaultConfig` · `NUM_CORES=1` · EMU `matched` · `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`
参考模型：`selfcheck`（未使用 difftest reference；通过 JTAG 进入 Debug Mode 并运行纯汇编自检程序）

候选程序 1 个 · 实际运行 1 次
- `dcsr_stopcount.bin` 反汇编：`case/programs/disasm/dcsr_stopcount.disasm`
- 可回编译汇编：`case/programs/src/dcsr_stopcount.s`
- JTAG 驱动：`case/programs/src/jtag_driver.py`

配置说明：issue 仅给出 branch `kunminghu-v2` 与 RTL commit `e12436c7c`，未显式指定 `CONFIG`/`NUM_CORES`。`e12436c7c` 的 Makefile 默认 `CONFIG ?= DefaultConfig`、`NUM_CORES ?= 1`；匹配该提交的 EMU 构建日志记录 `--config DefaultConfig`、`--num-cores 1`、`rc=0`，且运行时打印 `Core  0's Commit SHA is: e12436c7cb, dirty: 0`。该缺陷依赖 Debug Mode，因此使用 `--enable-jtag --remote-jtag-port 23334` 启动 EMU，并由 `jtag_driver.py` 通过 remote bitbang 写入 PROGBUF 跳转指令、执行 `debug_routine`。

## 触发条件合取式

(RTL 提交 e12436c7cba86b195deec24981976d78bc263661)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (核经 JTAG haltreq 进入 Debug Mode)
∧ (Debug Mode 中执行 csrw dcsr,t0 将 dcsr.stopcount 置 1)
∧ (dcsr.stopcount 读回 1)
∧ (debugModeStopCount=1)
∧ (mcountinhibit.CY=0)
∧ (mcountinhibit.IR=0)
∧ (Debug Mode 下时钟持续走拍)
∧ (Debug Mode 下 ROB 持续退休指令)
∧ (Debug Mode 内先后两次读取 mcycle、minstret、cycle、instret)

完整规则：
(RTL 提交 e12436c7cba86b195deec24981976d78bc263661) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (核经 JTAG haltreq 进入 Debug Mode) ∧ (Debug Mode 中执行 csrw dcsr,t0 将 dcsr.stopcount 置 1) ∧ (dcsr.stopcount 读回 1) ∧ (debugModeStopCount=1) ∧ (mcountinhibit.CY=0) ∧ (mcountinhibit.IR=0) ∧ (Debug Mode 下时钟持续走拍) ∧ (Debug Mode 下 ROB 持续退休指令) ∧ (Debug Mode 内先后两次读取 mcycle、minstret、cycle、instret) ⇒ mcycle 与 minstret 在 Debug Mode 内停止递增，cycle 与 instret 保持冻结快照值不变且与 mcycle/minstret 一致，dret 返回后 cycle/instret 不发生追赶跳变

## AI 语义复核

- 复核结论：`matches_issue`；置信度 `0.99`；语义复核状态 `ok`。
- Issue 期望：`dcsr.stopcount=1` 时，Debug Mode 下 `mcycle`、`minstret` 与只读影子 `cycle`、`instret` 都不应递增；`cycle`/`instret` 应与冻结的计数器保持一致，`dret` 返回后不应发生影子追赶跳变。
- 实际观察：程序设置并回读 `dcsr=0x400004C3`（bit 10 `STOPCOUNT=1`）后，在 Debug Mode 中读取到的 `mcycle` 为 `0x5E4F → 0x5F26`，`minstret` 为 `0x59D1 → 0x5AE2`；同一 Debug Mode 区间内 `cycle` 保持 `0x5E46`、`instret` 保持 `0x59D0`。`dret` 返回后读到的 `post_instret=0x5B34`，落在 Debug Mode 退出时已推进到的 `minstret=0x5B30` 附近，而不是冻结的 `instret=0x59D0` 附近。
- 复核理由：实际 `RESULT` 与 issue 描述逐项对应：`dcsr.stopcount` 已置 1，机器计数器继续增长，只有读值影子冻结并在 `dret` 后跳变。RTL 中 `debugModeStopCount` 只送到 `Unprivileged.scala` 的 `cycle`/`instret` 影子读 mux，`MachineLevel.scala` 的 `mcycle`/`minstret` 更新路径没有该冻结项，形成直接因果链。
- 替代解释排除：程序内同时读取 `mcycle`/`minstret`/`cycle`/`instret`，并执行 128 次循环；`mcycle` 增加 215 个周期、`minstret` 增加 273 条指令，而 `cycle`/`instret` 完全不动。`mcountinhibit` 未抑制这两个计数器（运行中二者均增长），因此不能用计数器被 inhibit 或单次 CSR 读时序解释。`dret` 后 `cycle`/`instret` 跳变进一步排除了“影子本来就是独立计数器”的解释。

## 运行结果

运行命令（包内可移植形式，EMU 与 JTAG 驱动需并发运行）：

```bash
# 终端 1：启动带 JTAG Remote Bitbang 的 EMU，并保存日志
mkdir -p /tmp/issue6419-run
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 \
  -i case/programs/bin/dcsr_stopcount.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --enable-jtag --remote-jtag-port 23334 \
  > /tmp/issue6419-run/emu.log 2>&1

# 终端 2：驱动 JTAG 进入 Debug Mode 并等待程序结束
python3 case/programs/src/jtag_driver.py \
  --port 23334 \
  --emu-log /tmp/issue6419-run/emu.log
```

- 运行记录：`run/runs/dcsr_stopcount.bin-selfcheck/`（`emu.log`、`result.json`、`command.json`、`environment.json`）。
- 结果判定：`outcome=bad_trap`，退出码 1，`selfcheck.matches_expected=true`，`diffs=[]`，未启用 difftest。
- 关键日志（`run/runs/dcsr_stopcount.bin-selfcheck/emu.log`）：
  - `L6: RESULT: dcsr=00000000400004C3 mcycle=0000000000005E4F-0000000000005F26 minstret=00000000000059D1-0000000000005AE2 cycle=0000000000005E46-0000000000005E46 instret=00000000000059D0-00000000000059D0 post_instret=0000000000005B34 BUG_REPRODUCED`
  - `L29897: Core  0's Commit SHA is: e12436c7cb, dirty: 0`
  - `L29900: Core 0: HIT BAD TRAP at pc = 0x80000174`
  - `L29901: Core-0 instrCnt = 26,162, cycleCnt = 38,077, IPC = 0.687081`
- 自检条件：程序在 `0x80002058` 读取第二次 `mcycle`，在 `0x8000205C` 读取第二次 `minstret`，随后在 `0x80002060`/`0x80002064` 读取 `cycle`/`instret`；主程序恢复后检查 `dcsr.stopcount==1`、`mcycle1>mcycle0`、`minstret1>minstret0`、`cycle1==cycle0`、`instret1==instret0`、`minstret1!=instret1` 与 `post_instret>instret0`。条件全部满足时输出 `BUG_REPRODUCED`，并在 `0x80000174` 执行 `.word 0x0005006b` 触发 `HIT BAD TRAP`；这正是自检预期的 buggy RTL 终止信号。
- 运行规模与时间：`instrCnt=26,162`、`cycleCnt=38,077`，历史耗时 `485.853 s`；完整波形 `run/wave_full/dcsr_stopcount.bin-selfcheck.vcd` 为 `8,411,685,551 bytes`（SHA256 `0b6713df9f41819ca759855c24436f569f961392f74417868178e999a5ad741f`），仅保留在 workplace，不进入 deliver。

## RTL 分析

### RTL 源码证据（commit `e12436c7cba86b195deec24981976d78bc263661`）

- `src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala:319` 定义 `dcsr.STOPCOUNT = RW(10)`，即 `dcsr` bit 10。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:290-294`：
  - `debugModeStopCountNext := debugMode && dcsr.regOut.STOPCOUNT`
  - `debugModeStopCount := RegNext(debugModeStopCountNext)`
  - `unprivCountUpdate := !debugModeStopCount && debugModeStopCountNext`
- `src/main/scala/xiangshan/backend/fu/NewCSR/Unprivileged.scala:132-142,170-180`：`cycle` 与 `instret` 模块分别在 `unprivCountUpdate` 时把 `reg` 锁存为 `mHPM.cycle`/`mHPM.instret`，并在读值处使用 `regOut := Mux(debugModeStopCount, reg.asUInt, mHPM.cycle/instret)`。也就是说，`debugModeStopCount` 只控制影子 CSRs 的读值和快照切换。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:342-361`：
  - `mcycle` 在 `w.wen` 时写入，否则在 `!mcountinhibit.CY` 时每周期 `reg + 1`，没有 `debugModeStopCount` 项。
  - `minstret` 在 `w.wen` 时写入，否则在 `!mcountinhibit.IR && robCommit.instNum.valid` 时累加 `robCommit.instNum.bits`，同样没有 `debugModeStopCount` 项。
- 相关提交路径：`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:161-162` 将 `csrMod.io.fromRob.commit.instNum.valid` 接为 `true.B`，并将 `instNum.bits` 接为 `csrIn.perf.retiredInstr`，因此 Debug Mode 下 ROB 退休仍会驱动 `minstret` 增长。

### 根因与触发条件

根因是 `dcsr.stopcount` 的冻结信号只作用于 `cycle`/`instret` 的读值/快照路径，没有作用于 `mcycle`/`minstret` 的计数器更新路径。触发条件为：进入 Debug Mode，令 `dcsr.stopcount=1`，且 `mcountinhibit.CY/IR` 未抑制计数器（本次运行中二者均未抑制）。此时 Debug Mode 内执行 128 次循环，`mcycle` 每周期递增、`minstret` 随 ROB 退休递增，而 `cycle`/`instret` 影子停留在 `unprivCountUpdate` 锁存的快照值；`dret` 清除 `debugModeStopCount` 后，`cycle`/`instret` 读 mux 切回实时计数器，立即跳到已经推进的 `mcycle`/`minstret`。

### 波形与运行日志对应

- `dcsr.reg_STOPCOUNT=1` 于 cycle 24186 生效，`debugModeStopCount=1` 于 cycle 24187 生效（`run/wave/text/dcsr_stopcount_events.txt`）。
- 首次计数器快照（cycle 24195）：`mcycle=0x5e4f`、`minstret=0x59d1`、`cycle=0x5e46`、`instret=0x59d0`。
- Debug Mode 循环之后的快照（cycle 24410 附近）：`mcycle=0x5f26`、`minstret=0x5ae2`，而 `cycle`/`instret` 仍为 `0x5e46`/`0x59d0`。
- 退出 Debug Mode（cycle 27167）：`mcycle=0x69eb`、`minstret=0x5b30`、`cycle=0x5e46`、`instret=0x59d0`；下一 cycle 27168 `cycle`/`instret` 切换为 `0x69ec`/`0x5b30`。
- 关键地址：`set_dcsr_stopcount=0x80002008`、首次读取 `mcycle/minstret/cycle/instret=0x80002024..0x80002030`、第二次读取 `0x80002058..0x80002064`、写入 `done_flag=0x80002084`、`debug_routine` 结束 `ebreak=0x800020a0`、自检 halt `0x80000174`。

### 构造程序与重建验证

- 原始输入只有 `case/attachments/issue-description.md`、`issue-metadata.json`、`DebugSpecStopcountTest.scala.zip` 与两个源码片段，没有可直接运行的 `.bin`/`.elf`；已依据 issue 描述和上述 RTL 根因构造纯汇编最小自检程序 `case/programs/src/dcsr_stopcount.s`，配套 `link.ld`、`build.sh` 与 `jtag_driver.py`。
- 程序流程：`_start` 打印 `BOOT`/`READY` 后在 `0x80000024` 等待 `done_flag`；JTAG 驱动写入 `PROGBUF` 跳转到 `0x80002000` 的 `debug_routine`；`debug_routine` 置 `dcsr.stopcount=1`，记录四个计数器，执行 128 次循环，再次记录四个计数器，写 `done_flag=1` 并通过 UART 输出 `D`，随后 `ebreak` 返回 Debug ROM；JTAG 驱动清除 `haltreq` 并 `resumereq`，主程序恢复后检查条件、输出 `RESULT` 并执行 `_halt(1)`。
- 重建验证：在隔离临时目录执行 `case/programs/src/build.sh`，重建的 `dcsr_stopcount.bin` 与保留产物逐字节一致（SHA256 相同）；ELF 的指令/数据内容与 `dcsr_stopcount.disasm` 的指令文本一致。ELF `.symtab` 含 GCC 临时对象文件名、disasm 首行含 ELF 输出路径，因此 ELF/disasm 文件哈希会随临时名或输出目录变化。
- 程序产物 SHA256：BIN `08bc234f62235d240ae6bace2015ab7506a2861a5c4c1504aa7c9a9177525e1f`；ELF `5d1ed53ef05bcdf5d59c547ae677ad6fff36a963bb780e0d51ea04b1d927296b`；disasm `229bdcc500743b9f42456401bd5af5c99864f470e88de794ece1ad845f45124d`。

## RISC-V 规范分析

已完成规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：

- RISC-V Debug Specification 1.0，`dcsr.stopcount`（bit 10）：`stopcount=1` 时 Debug Mode 下不得递增任何 hart-local 计数器，包括 `instret`；单 hart 场景下 `cycle` 也应停止。
- RISC-V Privileged Architecture v20260120 §3.1.10（手册第 46 页 / PDF 第 53 页）：`mcycle` 统计核心时钟周期，`minstret` 统计退休指令数。
- RISC-V Privileged Architecture v20260120 §3.1.11（手册第 47 页 / PDF 第 54 页）：`cycle`、`instret` 分别是 `mcycle`、`minstret` 的只读影子。
- RISC-V Privileged Architecture v20260120 §1.3（手册第 12 页 / PDF 第 19 页）与 §12.1.4（手册第 118 页 / PDF 第 125 页）：Debug Mode 操作由独立 debug 规范规定，`cycle`/`instret` 使用同一套硬件性能监控设施。

规范要求计数器本体停止，RTL 却只冻结影子读值，构成明确的规范违背。

## 波形分析

已使用 wavekit 0.8.3 完成波形分析，`report/wave_analysis.json` 与 `report/wave_analysis_report.md` 记录：

- 波形一致性判定：`consistent`，置信度 `high`；C1/C2/C3/C4/C6/C7 为 `pass`，C5（trap `mepc` 与目标 PC 对应）为 `unknown`，因为当前窗口未读取 trap CSR 更新，且自检 bad trap 位于 `0x80000174` 而非触发 PC。
- 完整波形：`run/wave_full/dcsr_stopcount.bin-selfcheck.vcd`（仅 workplace 保留，`8,411,685,551 bytes`，SHA256 `0b6713df9f41819ca759855c24436f569f961392f74417868178e999a5ad741f`）。
- 交付窗口：`run/wave/dcsr_stopcount_window.vcd`（cycles `23900..27250`，`440,129 bytes`，SHA256 `6600d1c13301cc923146ed1f0e57e8d72feed3dfed39689d170c21432ce8132e`）。
- 事件文本：`run/wave/text/dcsr_stopcount_events.txt`（`29,164 bytes`，SHA256 `5bf5c8935446ef1aae7291e294f7208bf326f31f859d80b318b4a85974476832`），记录了 `dcsr.reg_STOPCOUNT`、`debugModeStopCount`、四个计数器快照、目标 PC 与 UART `RESULT` 行。
- 波形 UART 输出与 `run/runs/dcsr_stopcount.bin-selfcheck/emu.log:L6` 的 `RESULT:` 行逐字一致。

## 判定与推理

- 复现判定：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；`run/result.json` 记录 `verdict=reproduced`、`deterministic_evidence=selfcheck_bad_trap`、`semantic_verdict=matches_issue`。
- 为什么属于真实运行时 RTL bug：程序在匹配 commit 与 `DefaultConfig`/1-core 的 EMU 上经 JTAG 进入 Debug Mode，运行时直接观测到 `dcsr.stopcount=1` 时 `mcycle`/`minstret` 递增而 `cycle`/`instret` 不变，且 RTL 源码显示冻结信号未接入 `mcycle`/`minstret` 更新逻辑；运行日志、波形计数器信号、反汇编和规范文本相互印证。
- 为什么不是程序自身判据假象：`mcycle` 与 `minstret` 在循环前后的增量分别为 `0xD7` 和 `0x111`，而 `cycle`/`instret` 在所有快照中保持不变；`dret` 后 `post_instret=0x5B34` 与 Debug Mode 退出时的实时 `minstret=0x5B30` 对齐，而不是与冻结的 `instret=0x59D0` 对齐。该行为只能由计数器本体持续推进、读值影子被冻结解释。
- 结论：issue 描述的缺陷在指定 RTL commit 上被端到端复现，属于可由程序触发并观察到的真实 RTL 行为缺陷，满足交付门槛。

## 覆盖范围与未确认项

- 独立环境复跑尚未执行；`validation/reproduce.json` 状态为 `not_run`，当前证据来自本次 workplace 运行。
- 未使用 Spike/NEMU `--diff` 参考模型；本次采用 `--no-diff` 程序内自检，期望行为依据 issue 描述与 Debug Spec 1.0/Privileged ISA v20260120 核对。
- 完整波形约 8.4 GB，只保留在 `workplace/issue-6419/run/wave_full/`；交付包只包含派生关键窗口 `run/wave/dcsr_stopcount_window.vcd`。
- 波形自动分析只读取有限的 PC/CSR/UART 信号，未逐拍追踪完整流水线；C5 trap 与目标 PC 的对应关系保持 `unknown`，但不影响基于计数器本体与影子信号直接对比的 bug 一致性判定。
- `metadata.json` 标明 `has_comments=false`；issue 输入目录没有评论文件，未抓取 GitHub 评论。
- 当前仅验证 `DefaultConfig`、`NUM_CORES=1`；未覆盖多 hart 共享 `mcycle`、`mcountinhibit` 预置位或其他进入/退出 Debug Mode 的路径。

## 参考

- RISC-V Privileged Architecture v20260120，§1.3、§3.1.10、§3.1.11、§12.1.4：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf>
- RISC-V Debug Specification：<https://github.com/riscv/riscv-debug-spec>
- RTL：`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:290-294`、`Unprivileged.scala:132-142,170-180`、`MachineLevel.scala:342-361`、`DebugLevel.scala:319` @ `e12436c7cba86b195deec24981976d78bc263661`
- 运行与波形：`run/runs/dcsr_stopcount.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`run/wave/text/dcsr_stopcount_events.txt`
