# #7094 LoadQueueRAW: rollback selects a committed load when robIdx wraps · reproduced
核心bug:LoadQueueRAW 仅在 stAddrReadySqPtr 越过表项 sqIdx 或 cancel 时释放 entry，load 提交不释放（LoadQueueRAW.scala:183-188），且 entryNeedCheck 的 `isAfter(uop(j).robIdx, storeIn(i).bits.uop.robIdx)` 未排除已到达 ROB 头的 load（LoadQueueRAW.scala:297-299）；RobSize=160（Parameters.scala:178）使 load j 与其后 160 条指令的 store S 具有同索引不同 flag 的 robIdx，wrap 比较误判已提交 j 比 S 年轻，在 S 地址就绪时把已提交 j 选为 rollback 目标，生成 commit 后 redirect，触发 FTQ/Rob 断言并中止仿真。

原始 issue 判定：`reproduced`（issue 报告 `raw-age-wrap.bin` 在 time 4598 触发 Ftq.sv:5753 / Ftq.sv:5801 / Rob.sv:90008 三条断言，ABORT at pc = 0x80000228，cycle 4594，665 条指令）

RTL 提交 `3624cdcaa6e8db6f969120fb983d800a2d9005d7` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`
参考模型：`nemu`（`--diff artifacts/references/ready-nemu.so`，1 核 trace-enabled EMU）

候选程序 2 个 · 实际运行 1 次
- `case/programs/bin/raw-age-wrap.bin` 反汇编：`case/programs/disasm/raw-age-wrap.disasm`
- `case/programs/bin/raw-control.bin` 反汇编：`case/programs/disasm/raw-control.disasm`（保留完整四件套，本包未实际运行）

## 运行结果

- `raw-age-wrap.bin`（raw，reconstructed ELF，issue 附件原始 BIN + 验证过的 `.s` 重建）× nemu → `assertion`（退出码 1）
  - 命令行（包内相对路径）：`artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 -i case/programs/bin/raw-age-wrap.bin --diff artifacts/references/ready-nemu.so -C 300000 --dump-wave-full --wave-path=run/wave_full/raw-age-wrap.bin-nemu.vcd`
  - 日志 `run/runs/raw-age-wrap.bin-nemu/emu.log`：L10-L12 断言 `Ftq.sv:5753`、`Ftq.sv:5801`、`Rob.sv:90008`；L14 `Core 0: ABORT at pc = 0x80000228`；L15 `Core-0 instrCnt = 665, cycleCnt = 4,594, IPC = 0.144754`；L24-L27 `[ERROR][time=4598]` 打印三条断言文本（`Ftq received a redirect after its commit, check backend or replay`、`deqPtr is older than enqPtr!`、`commPtr is before ifuWbPtr!`）。
  - duration 277.216 s；完整 VCD `run/wave_full/raw-age-wrap.bin-nemu.vcd` 929,638,716 字节，SHA256 `d8f0bd7199ca36f314c88512244e3f114584dff62e8789fd055d576452628aff`，`complete=true`。
  - `run/runs/raw-age-wrap.bin-nemu/result.json` 记录 `outcome=assertion`、`exit_code=1`、`timed_out=false`、`startup_error=false`，断言位置归一化为 `<file>.sv:<line>`。
- `raw-control.bin`（raw，reconstructed ELF）× nemu → **未运行**（issue 仅报告其 `--no-diff` 预期 `HIT GOOD TRAP at pc = 0x80000308`；本包按主程序运行结果作结论，未做 control 对照）。

EMU 证据：`artifacts/emulator/build.log` 记录 `make config=KunminghuV2Config threads=0 trace=1 difftest=1 chisel=1`、`[CommitIDModule] SHA=3624cdcaa6 dirty=0`、`-DNUM_CORES=1`、`rc=0`；`artifacts/emulator/local_index.json` 记录 commit/config/cores 匹配；运行时 `emu.log` L5 为 `Core  0's Commit SHA is: 3624cdcaa6, dirty: 0`。EMU 二进制 SHA256 `87cef6a82b9c2fd27c0783272c51960ce2c8a5491a0150e0ed07b6f757c864b0`，大小 296,436,240 字节。`run/version.json` 保留完整 commit 解析、构建日志证据与匹配记录。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：在精确匹配的 RTL EMU 上实际运行原始 BIN，复现 issue 报告的精确断言位置、断言文本、ABORT PC、instrCnt 665 与 cycleCnt 4,594；波形直接观察到 LoadQueueRAW 于 cycle 4644 选择已提交 robIdx `{1,0x3d}` 为 rollback 目标，随后 cycle 4646 传播为 ROB/FTQ redirect，cycle 4647-4648 触发三条指针断言；RTL 源码与上游修复 `050bbe89bf8024dadd59061e0747428abedd56e4` `Fixes #7094` 给出相同缺陷机制。）
- Issue 期望：已提交的 load 不应被 LoadQueueRAW 选为 rollback 目标；`raw-age-wrap.bin` 不应触发 FTQ/Rob 断言；`raw-control.bin`（NVS=2 两条 vsse8.v）预期以 `HIT GOOD TRAP at pc = 0x80000308` 结束（issue 报告 cycle 29254，本包未运行 control）。
- 实际观察：`raw-age-wrap.bin` 触发 `Ftq received a redirect after its commit, check backend or replay`、`commPtr is before ifuWbPtr!`、`deqPtr is older than enqPtr!` 三条断言，`ABORT at pc = 0x80000228`，与 issue 描述逐项匹配。
- 替代解释：
  - 程序/工具链错误：排除。运行的是 issue 附件原始 BIN（SHA256 `0b84f18dcd63c8c0557027ad8bd01c955917b8683a7e1d3431d7ea7b081b1ded`），包内从验证过的 `.s` 重建 BIN 与原始附件逐字节一致；同一 commit/config/cores EMU 与一致日志签名。
  - 参考模型差异：排除主因。`--diff artifacts/references/ready-nemu.so` 启用 NEMU difftest 仍出现相同 RTL 断言，且 issue 说明 `--no-diff` 亦复现同一签名；NEMU 参考库内无独立可读 commit 字符串，`commit_verified=false`，但包内 `ready-nemu.so` 的 SHA256 与 `3624cdcaa6` 对应 ready-to-run 子模块 `c5a45bc861b64db88e7048a62f6ed350c75639cf` 中 `riscv64-nemu-interpreter-so` 的 git blob SHA256 一致（`provenance_verified=true`）。
  - 环境/配置不匹配：排除。EMU commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`KunminghuV2Config`、`NUM_CORES=1`、`EMU_THREADS=0`、`EMU_TRACE=1`、difftest=1 均由构建日志、索引与运行时 marker 核对；共享索引与构建目录未修改。
  - 断言误报或程序自身触发：排除。波形中 rollback 目标 `robIdx={1,61}` 位于 ROB deqPtr `{1,144}` 之前，确属已退休位置；其 redirect 目标 `ftqIdx={1,12}` 早于 FTQ commPtr `{1,17}`，与日志三条断言和 ROB/FTQ 指针条件逐拍对应。

## RTL 分析与最小复现

- RTL 源码（commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`）：
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:183-188`：`deqNotBlock = Mux(!allAddrCheck, !isBefore(io.stAddrReadySqPtr, uop(i).sqIdx), true.B)`；`entry` 仅在 `deqNotBlock || needCancel` 时释放，load 提交不释放。
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:297-299`：`entryNeedCheck = allocated(j) && storeIn(i).valid && isAfter(uop(j).robIdx, storeIn(i).bits.uop.robIdx) && datavalid(j) && !uop(j).robIdx.needFlush(io.redirect)`；未排除已到达 ROB 头/已提交的 load。
  - `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:430-438`：`IssuePtrMoveStride=4`，`addrReadyPtrExt` 每周期最多推进 4 个 StoreQueue 表项；三条 `vsse8.v`（各 16 元素）共 48 个 StoreQueue 表项，至少需要 12 周期越过，期间 load j 已提交但仍在 LoadQueueRAW 中等待 `stAddrReadySqPtr`。
  - `src/main/scala/xiangshan/backend/rob/Parameters.scala:178`：`RobSize: Int = 160`。store S 位于 load j 之后 160 条指令（j 在 `0x80000080`，S 在 `0x80000300`），两者 robIdx 索引相同但 flag 不同，使 `isAfter(uop(j).robIdx, S.robIdx)` 为真，已提交的 j 被误判为比 S 年轻并选作 rollback 目标。
  - `LoadQueueRAW` 输出 rollback 时 `redirect.bits.robIdx := rollbackLqWb(i).bits.robIdx`、`ftqIdx/ftqOffset := rollbackLqWb(i).bits.ftqPtr/ftqOffset`、`level := RedirectLevel.flush`；`redirect.bits.cfiUpdate.target := DontCare`，故波形 `cfiUpdate_pc/target` 的读数不作为语义证据。
  - 上游修复：本地 git 检查 commit `050bbe89bf8024dadd59061e0747428abedd56e4`（2026-12-10 `fix(LoadQueueRAW): drop a load from the RAW check once it reaches the ROB head (#7174)`，正文 `Fixes #7094`）为 `LoadQueueRAW` 增加 `robHeadPtr` 输入与 `olderCommittedVec`（`isNotAfter(u.robIdx, robHeadPtr)`），释放条件加入 `|| olderCommittedVec(i)`，`entryNeedCheck` 加入 `!olderCommittedVec(j)`，并在 `LoadQueue.scala` 连接 `loadQueueRAW.io.robHeadPtr := io.rob.pendingPtrNext`；修复版 RTL 未在本包运行。
- 触发条件合取式：
  1. kunminghu-v2 commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`KunminghuV2Config`、`NUM_CORES=1`、trace-enabled EMU；
  2. 裸机 M 态程序在 `0x80000000` 设置 `mnstatus.NMIE` 与 `mstatus.VS/FS`，300 次循环每轮含四条相关 div + mul、一次晚就绪的最早 store，以及三条 `vsse8.v`（16 元素/48 StoreQueue 表项）；
  3. Load j（`0x80000080`）在最早 store 地址就绪前执行并进入 LoadQueueRAW；j 在 >=12 周期窗口内提交，但 LoadQueueRAW 仅在 `stAddrReadySqPtr` 越过其 sqIdx 时释放，已提交 j 仍留在表中；
  4. 159 条永不加分支后的 store S（`0x80000300`）占第 160 条指令，RobSize=160 使 `robIdx(j)` 与 `robIdx(S)` 同索引不同 flag，`isAfter(j,S)=true`；
  5. S 地址就绪时，`entryNeedCheck` 选中已提交 j 为 rollback 目标，commit 后 redirect 触发 FTQ/Rob 断言并中止于 pc `0x80000228`。
- 程序：issue 原始附件仅提供 `.s` 与两个 raw BIN（`raw-age-wrap.zip`），没有原始 ELF；包内两个 ELF 均由原样复制的 `.s`/`build.sh`/`link.ld` 重建并标为 `elf_kind=reconstructed`，重建 BIN 与原始附件逐字节一致（`cmp_s_bin=true`、SHA256 相同）。`raw-age-wrap.s` 与 `raw-control.s` 源码相同，control 由 `-DCONTROL` 将 `NVS=3` 改为 2。详见 `case/programs/programs.json` 与 `case/programs/src/`。

## 波形分析

波形分析为强制项，结果见 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`：`bug_consistency.verdict=consistent`（置信度 `high`，15 项检查：C1-C7 + M1-M8；C5/C7 因断言中止早于 trap CSR/UART 输出标为 unknown；无矛盾项）。使用 wavekit 0.8.3 分析完整波形 `run/wave_full/raw-age-wrap.bin-nemu.vcd`（cycles 4206..4648 / time 8412..9296 窗口，83 个信号），直接观察到：
- cycle 4644/time 9288：LoadQueueRAW `rollbaclValid_probe=1`、`allRedirect_1_valid=1`、`io_rollback_1_valid=1`，目标 `robIdx={1,0x3d=61}`、`ftqIdx={1,0xc=12}`、`ftqOffset=0xa`；ROB `deqPtr={1,0x90=144}`，`isBefore(target,deq)=true`，目标已退休。
- cycle 4646/time 9292：ROB `io_redirect_valid=1`、目标 `robIdx={1,0x3d}`、`level=1`；backend→FTQ `ftqIdx={1,0xc}`、`offset=0xa`；FTQ `commPtr={1,0x17=23}`，满足 `Ftq received a redirect after its commit` 条件。
- cycle 4647/time 9294：FTQ `ifuWbPtr` 跳变为 `{1,0xd=13}`；ROB `enqPtr` 重绕为 `{1,0x3d}`；LoadQueueRAW 接收 redirect `robIdx={1,0x3d}`，`stIssuePtr` 从 `{1,0x21}` 跳至 `{1,0x31}`。
- cycle 4648/time 9296：FTQ `commPtr={1,0x19=25}`、`ifuWbPtr={1,0xd=13}` 满足 `commPtr is before ifuWbPtr!`；ROB `enqPtr={1,0x3d}`、`deqPtr={0,0}` 满足 `deqPtr is older than enqPtr!`。`emu.log` 在 `[ERROR][time=4598]` 输出三条相同断言文本；日志 time/cycleCnt 与 VCD cycle/time 为不同计数口径，分别如实记录。

完整波形在分析/报告完成后清理，元数据保留于 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`；交付包只包含 `run/wave/` 下的关键窗口、事件文本与 `wave_manifest.json`，不包含 `run/wave_full/`。

## RISC-V 规范分析

本案例根因为内部 LoadQueueRAW 微架构/断言缺陷，不涉及 ISA 可见语义判定需求，故未进行 RISC-V 规范分析，包内无 `spec_analysis.json` / `spec_analysis_report.md`；README 中保留本章节说明不适用原因。

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。精确匹配的 RTL EMU 上实际运行 issue 主程序复现了由 LoadQueueRAW 未排除已提交 load 导致的 robIdx wrap 误选 rollback 目标、commit 后 redirect 与 FTQ/Rob 断言；波形分析 `consistent`/`high`。`raw-control.bin` 未运行、ELF 为重建、NEMU `commit_verified=false` 等限制已在上文与 `README.md` 列出。

产物目录 `.` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis_report.md](wave_analysis_report.md) · [wave_analysis.json](wave_analysis.json)
