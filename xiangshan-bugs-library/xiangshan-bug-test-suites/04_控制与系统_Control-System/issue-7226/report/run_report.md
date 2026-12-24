# #7226 A chained load trigger can raise a breakpoint when the execute trigger misses

核心bug:execute-only 的 mcontrol6 链首槽（chain=1）写入未驱动 `memTriggerUpdate`，MemBlock 本地 slot0 `chain` 保持 0，使 load 触发检查把 slot1 当作独立 `chain=0` trigger，在 execute 地址未命中同一指令时仍产生 `mcause=3` 断点异常。

## 结论

- Issue：`#7226`（https://github.com/OpenXiangShan/XiangShan/issues/7226），标题 `A chained load trigger can raise a breakpoint when the execute trigger misses`。
- 判定：`verdict = reproduced`，`reproduced = true`，`program_reproduced = true`，`is_rtl_bug = true`，`deliver = true`。
- 语义结论：在匹配 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 trace-enabled EMU 上，负向程序在 execute 链槽不匹配时仍错误触发断点，违反 RISC-V Debug Specification v1.0 §5.7.12 的链语义；正向对照在 slot0 地址匹配同一 `ld` 时按预期触发，排除配置或观测通路问题。
- 规范判定：`violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 波形判定：负向与正向 run 的 `bug_consistency.verdict` 均为 `consistent`（置信度 `high`），详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 输入与程序

- 输入附件只有 `case/attachments/issue-7226/description.md` 与 `metadata.json`（`case/attachments/issue-7226/`），没有原始 `.s`/`.elf`/`.bin`/压缩包；元数据 `has_comments=false`，无评论。
- 根据 issue 描述的触发器编程表构造两个最小自检 M 态程序，四件套位于 `case/programs/{bin,elf,disasm,src}/`，清单见 `case/programs/programs.json`：
  - 负向 `chain-spurious`：slot0 (`tselect=0`) mcontrol6 type=6、M=1、execute=1、chain=1、`tdata2=PC_other=0x80000408`、`tdata1=0x6000000000000844`；slot1 (`tselect=1`) type=6、M=1、load=1、chain=0、action=0、`tdata2=&cell=0x80001010`、`tdata1=0x6000000000000041`。程序回读校验后，在 `0x800000ec: ld t0,0(a0)` 读取 `cell`（值 `0x1122334455667788`）。规范期望该 `ld` 不触发链（slot0 execute 地址不匹配），正常执行到 `spec_passed=0x80000200`；若观察到 `mcause=3`、`mepc=0x800000ec` 则进入 `bug_triggered=0x80000300`；回读或结果异常进入 `unexpected_trap=0x80000400`。
  - 正向对照 `chain-positive`：与负向仅差 slot0 `tdata2=test_load=0x800000ec`，使同一条 `ld` 同时匹配 execute 与 load 两个链槽。期望并实际观察到断点后，trap handler 校验 `mcause=3`、`mepc=0x800000ec` 并到达 `spec_passed=0x80000200`。
- 两个程序的 BIN、reconstructed ELF、DISASM 均由 `case/programs/src/build.sh` 从 `case/programs/src/*.s`、`link.ld` 构建，ELF 在 `programs.json` 中明确标记 `elf_kind: reconstructed`；干净目录重建后 BIN/ELF/DISASM 均与包内文件逐字节一致（`cmp -s` 为真）。四件套 SHA256 见 `case/programs/programs.json` 和 `run/result.json:programs`。

## EMU 匹配与运行

- Issue 元数据 `rtl_commit` 为空、`Environment` 为 `-`，未提供 CONFIG/NUM_CORES；按输入路径 `global_issue/kmhv2/issue-7226` 对应的只读 kmhv2 静态计划选择 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（2026-12-10 17:06:02 +0800，`fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`），推断配置 `DefaultConfig`、1 core、16 threads，选择 trace-enabled EMU。
- 使用包内 `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig`（SHA256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`）：`artifacts/emulator/build.log` 记录 `make CONFIG=DefaultConfig emu ... NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=16 WITH_CHISELDB=1 ... USER_LDFLAGS=-static`、`--config DefaultConfig`、`--num-cores 1 --with-chiseldb --enable-difftest`、`CommitIDModule SHA=f2145ad6dd`、`dirty=0`、`build_exit=0`；运行日志内嵌 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`。
- 只使用当前 trace-enabled EMU，不使用 `--extra-arg` 传波形参数。两次运行均由 `tools/run_emu/run_emu.py` 执行并将完整波形写入 `run/wave_full/`：
  - 负向 `run/runs/chain-spurious-selfcheck/`：命令参数含 `-i case/programs/bin/chain-spurious.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/chain-spurious-selfcheck.vcd`；退出码 0，`HIT GOOD TRAP at pc = 0x80000300`，`instrCnt=107`、`cycleCnt=8649`、IPC `0.012371`；完整波形 1,708,968,586 字节，SHA256 `6c6f5b50585182112790d567294d001cd7cb73a795c056a2b6502f79d452b394`，`complete=true`。
  - 正向 `run/runs/chain-positive-selfcheck/`：命令使用 `-i case/programs/bin/chain-positive.bin` 与 `run/wave_full/chain-positive-selfcheck.vcd`；退出码 0，`HIT GOOD TRAP at pc = 0x80000200`，`instrCnt=107`、`cycleCnt=8655`、IPC `0.012363`；完整波形 1,710,513,363 字节，SHA256 `70ee87b3487c45b0d33e563cad6433a6f2737ef0bbcd5d670010c09a17a84aad`，`complete=true`。
- 两次运行均使用 `selfcheck` 预期匹配（无 difftest 参考模型；`--no-diff`），`run/runs/*/result.json` 均记录 `matches_expected=true`、无 diffs/assertions。完整波形已在分析完成后按策略清理，包内保留派生窗口 `run/wave/` 及清理元数据。

## RTL 分析与最小复现

- 缺陷路径（commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`，仓库相对路径）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:80-133`：`memTriggerUpdate` 仅在写入后的选择为内存访问 trigger，或旧选择为内存访问 trigger 时驱动；程序从 reset 直接写入 execute-only `slot0`（`execute=1`、`load=0`、`store=0`、`chain=1`），因此 `memTriggerUpdate` 保持低电平。
  - `src/main/scala/xiangshan/backend/debug/MemBlock.scala:832-842`（连接在 1056/1194/1284/2108 行）：本地 `tdata` register 初始化为 0，仅在 `mem_trigger.tUpdate.valid` 时更新；由于 slot0 未收到更新，本地 slot0 `chain` 保持 reset 值 0。
  - `src/main/scala/xiangshan/backend/debug/Trigger.scala:202-218`：`TriggerCheckCanFire` 使用本地 `chainVec(0)=0`，使 slot1 通过 `!chainVec(0)` 的链/时序检查，被当作独立的 load trigger 触发。
  - `src/main/scala/xiangshan/mem/ls/load/LoadUnit.scala:1155-1173`：LOAD 触发命中产生 `breakPointExp`，进而形成 `mcause=3` 断点异常。
  - 相关配置/异常使能参考：`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1183-1185`（M 态需 MIE 才能使 trigger 抛 breakpoint）、`1220-1247`（trigger CSR 写入/chainable 逻辑），`src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala:155-208`（mcontrol6 字段/type 定义）。
- 波形因果链（`report/wave_analysis_report.md`，窗口 cycle 8300..8704/8710，信号见 `report/wave_analysis.json`）：
  1. 负向与正向均在 cycle 8450 观察到 slot0 `tdata1RegVec_0.w_wdata=0x6000000000000844`（type=6、M=1、execute=1、chain=1），cycle 8429/相同周期写入 slot0 `tdata2`（负向 `0x80000408`，正向 `0x800000ec`）；cycle 8524 写入 slot1 `tdata1=0x6000000000000041`（type=6、M=1、load=1、chain=0）。
  2. `csr.csrMod.debugMod.io_out_memTrigger_tUpdate_valid` 只在 cycle 8526 对 slot1 更新出现一次有效脉冲（`addr=1`、`load=1`、`chain=0`、`tdata2=0x80001010`）；slot0 的 execute-only 写入没有产生 `memTrigger_tUpdate_valid`。
  3. `MemBlock.inner_tdata_0_chain` 与 `MemBlock.inner_LoadUnit_2.loadTrigger.tdataVec_io_fromCsrTrigger_tdataVec_0_chain` 在整个窗口恒为 0；`memBlock.inner_tdata_1_load` 在 cycle 8529 置 1。
  4. cycle 8570 LoadUnit_2 观察到 load 地址 `0x80001010`，`tiggerVaddrHit_1=1`、`triggerCanFireVec_1=1`、`triggerFireVec_1=1`、`fireBreakpointExpVec_1=1`、`breakPointExp=1`；cycle 8665 架构 CSR 更新为 `mcause=0x3`、`mepc=0x800000ec`、`mtval=0x80001010`。负向随后提交 `0x80000300`（`bug_triggered`），正向到达 `0x80000200`（`spec_passed`）。
- 最小复现构造要点：两程序均使用 `.option norvc`，清理 `mstatus=MIE(0x8)`、`mie=0`，配置 PMP 后通过 `tselect/tdata2/tdata1` 写 slot0、slot1 并回读确认，执行 16 次循环让触发更新流水稳定，再在 `0x800000ec` 执行 `ld t0,0(a0)`；通过 good trap 软件断点标记结束。负向和正向仅 slot0 `tdata2` 不同，构成单变量对照。

## AI 语义复核

- 与 issue 描述一致：`matches_issue = high`。Issue 标题/描述指出“execute trigger 未命中时链式 load trigger 仍可抛 breakpoint”，并给出 slot0 execute+chain、slot1 load+chain=0 的配置；运行结果精确重现：slot0 未命中该 `ld` 时仍记录 `mcause=3`、`mepc=0x800000ec`、`mtval=0x80001010` 并走 `bug_triggered`。
- 假阳性替代解释已排除：
  - 程序配置/回读错误：程序在运行前回读 slot0/slot1 `tdata1`/`tdata2`，不一致分支到 `unexpected_trap=0x80000400`；实际未走该分支，且正向对照在 slot0 改为 `0x800000ec` 后正确到达 `spec_passed`。
  - trap handler 或结束标记误报：负向 handler 只在 `mcause==3` 且 `mepc==0x800000ec` 时跳 `bug_triggered`；正向同一 handler 路径在 `mcause=3`、`mepc=0x800000ec` 下跳 `spec_passed`，运行日志显示对应 good trap PC。
  - 参考模型/行为预期差异：本案例不依赖 difftest 参考模型，判定基于官方 Debug Specification v1.0 的规范性链语义，且负向/正向用同一 EMU、同一配置、仅改变 slot0 地址的对照确认因果。
  - EMU 不匹配：`build.log` 与运行内嵌 marker 均验证 commit `f2145ad6dd`、dirty=0、`DefaultConfig`、1 core、trace-enabled；共享 EMU/索引与 issue 输入目录未被修改。
  - 波形一致性：两个 run 的 `bug_consistency.verdict=consistent`（C1–C6 全部 pass，C7 UART 因程序走 good trap 无 RESULT 文本而为 unknown，不构成矛盾），确认运行实际行为、目标 `ld` PC、trap CSR 与程序/issue 记录一致。
- `is_rtl_bug=true` 理由：程序在匹配 RTL commit 的 EMU 上实际运行并触发运行时 RTL 逻辑缺陷，导致架构可见的虚假断点异常；不是构建、elaboration、配置、预期行为或无效案例。
- 规范复核：官方 Debug Specification v1.0 §5.7.12（手册第 78 页 / PDF 第 83 页）要求链中每个 trigger 由同一指令匹配，§5.7.12 chain 字段（手册第 82 页 / PDF 第 87 页）要求未匹配的 chain=1 槽阻止下一索引槽匹配，§5.2 action=0（手册第 60 页 / PDF 第 65 页）定义断点异常语义；实际行为违反上述规范（`overall_verdict=violation`，high）。

## 运行命令（包内相对路径）

负向（由 `tools/run_emu/run_emu.py` 记录为 `run/runs/chain-spurious-selfcheck/command.json`）：

```text
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig -i case/programs/bin/chain-spurious.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/chain-spurious-selfcheck.vcd
```

正向（`run/runs/chain-positive-selfcheck/command.json`）：

```text
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig -i case/programs/bin/chain-positive.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/chain-positive-selfcheck.vcd
```

程序可从源码重建：

```text
case/programs/src/build.sh <output-dir>
```

## 证据索引

- 运行结果与日志：`run/result.json`、`run/version.json`、`run/runs/chain-spurious-selfcheck/{result.json,emu.log,command.json}`、`run/runs/chain-positive-selfcheck/{result.json,emu.log,command.json}`。
- 程序与源码：`case/programs/bin/`、`case/programs/elf/`、`case/programs/disasm/`、`case/programs/src/`、`case/programs/programs.json`。
- EMU 证据：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig`、`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`、`artifacts/emulator/emu.sha256`、`artifacts/emulator/metadata.json`、`artifacts/emulator/submodules.txt`。
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`。
- 波形分析与派生窗口：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/wave/chain-spurious-selfcheck_window.vcd`、`run/wave/chain-positive-selfcheck_window.vcd`、`run/wave/text/`；完整波形路径、字节数、SHA256 与清理元数据保留在 `run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中，`run/wave_full/**` 不进入交付包。

## 限制与未验证项

- Issue 无原始程序/ELF/附件，两个程序为按 issue 触发条件构造的最小复现；ELF 是从源码新构建的 reconstructed 产物，未与不存在的原始 ELF 比对。
- Issue `Environment` 为空，`CONFIG`/`NUM_CORES` 由只读 kmhv2 静态计划推断为 `DefaultConfig`/1 core/16 threads，已通过 EMU `build.log`、内嵌 commit marker 与两次运行验证，但 issue 本身未显式给出该配置。
- 元数据 `branch` 字段为 `kunminghu-v3`，而输入路径为 `global_issue/kmhv2/issue-7226`，且存在相同 issue 的 kmhv3 副本映射到另一 commit `6053167b3e76004d7ebf69cdce7eca906e0e73e0`（与所选 `f2145ad6...` 不同 lineage）；本审计按用户指定的 kmhv2 路径及 kmhv2 静态计划执行，未运行 kmhv3 commit。
- 未运行修复版 RTL 做双向验证；未运行官方 Sail/Spike 触发器参考模型；未覆盖其他 chain 长度、timing 组合、虚拟化模式或数据匹配类型。
- 波形成功采集且完成分析后已清理完整文件，仅保留派生窗口和完整元数据；完整波形未进入交付包。
