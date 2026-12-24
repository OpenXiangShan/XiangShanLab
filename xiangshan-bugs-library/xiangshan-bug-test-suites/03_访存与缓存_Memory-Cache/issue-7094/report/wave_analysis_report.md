# #7094 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。综合分析自动派生的 PC/CSR/UART 检查与手工补充的 LoadQueueRAW/StoreQueue/ROB/FTQ 微架构探针后，判定为 `consistent`（置信度 `high`）。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`，无矛盾项）
- 目标 PC：`0x80000228`（`case/programs/disasm/raw-age-wrap.disasm`：`beqz t6,80000314 <loop+0x2c8>`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/raw-age-wrap_window.vcd`（cycles `4206..4648`，time `8412..9296`，83 个信号）
- 完整波形：`run/wave_full/raw-age-wrap.bin-nemu.vcd`（929,638,716 字节，SHA256 `d8f0bd7199ca36f314c88512244e3f114584dff62e8789fd055d576452628aff`，`complete=true`；分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- 事件文本摘录：`run/wave/text/raw-age-wrap_events.txt`

## 方法与覆盖范围

- 程序：`raw-age-wrap.bin`。使用精确匹配 RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`KunminghuV2Config`、1 核 trace-enabled EMU，`--diff artifacts/references/ready-nemu.so` 运行并采集完整 VCD。
- wavekit 从完整波形 `run/wave_full/raw-age-wrap.bin-nemu.vcd` 提取 cycles `4206..4648`（time `8412..9296`）派生窗口 `run/wave/raw-age-wrap_window.vcd`，包含 83 个信号（自动 PC/CSR/UART 信号以及 LoadQueueRAW、ROB、FTQ 与 LoadQueue 额外探针）。窗口为所选信号的派生 VCD，不是对完整文件直接二进制截断。
- 自动检查观察到目标 PC `0x80000228` 的 9 个 rob_commit 事件（cycles 4356/4357/4360/4361/4465/4561/4646/4647/4648），并确认其反汇编为 `beqz t6,80000314 <loop+0x2c8>`。
- 三条 Verilator 断言文本与日志位置：`Ftq.sv:5753`（`Ftq received a redirect after its commit, check backend or replay`）、`Ftq.sv:5801`（`commPtr is before ifuWbPtr!`）、`Rob.sv:90008`（`deqPtr is older than enqPtr!`）；`emu.log` 同时记录 `ABORT at pc = 0x80000228`、`instrCnt = 665`、`cycleCnt = 4,594`、`IPC = 0.144754` 与 `[ERROR][time=4598]` 的三条断言。

## 直接波形证据与时间线

VCD 采样记录的 cycle/time 中 `time = 2 × cycle`，窗口最后采样为 cycle 4648 / time 9296。以下指针比较采用 `CircularQueuePtr.scala` 语义：`>`/`<` 为 `differentFlag ^ 原始数值比较`，`isFull(enq,deq)` 要求 flag 不同且 value 相等。

| VCD cycle/time | 观察到的关键信号 | 数值与含义 |
| --- | --- | --- |
| 4643 / 9286 | LoadQueueRAW `io_stAddrReadySqPtr` / `io_stIssuePtr` | `{flag=1,value=0x20}` / `{flag=1,value=0x21}`；此前无 rollback |
| 4644 / 9288 | `loadQueueRAW.rollbaclValid_probe`、`allRedirect_1_valid`、`io_rollback_1_valid` | 同周期均为 `1`；产生 rollback 目标 `robIdx={flag=1,value=0x3d=61}`、`ftqIdx={flag=1,value=0xc=12}`、`ftqOffset=0xa=10` |
| 4644 / 9288 | ROB `deqPtrVec_0`、`enqPtrVec_0` 与上述目标 | deqPtr=`{flag=1,value=0x90=144}`；目标 `{1,61}` 与 deq 同 flag 且 `61 < 144`，`isBefore(target,deq)=true`，目标已位于 ROB 未提交头之前（已退休/提交） |
| 4644 / 9288 | LoadQueue `io_sq_stAddrReadySqPtr`、RAW `io_stAddrReadySqPtr`、RAW `io_stIssuePtr` | 均为 `{flag=1,value=0x20}` / `{1,0x20}` / `{1,0x21=33}`；RAW 在该周期仍存在可被选中的表项 |
| 4645 / 9290 | rollback 探针 | 回落为 `0`；ROB deqPtr=`{1,0x98=152}` |
| 4646 / 9292 | ROB `io_redirect_valid`、`io_redirect_bits_robIdx`、`level` | `1`，目标 `robIdx={flag=1,value=0x3d=61}`，`level=1` |
| 4646 / 9292 | backend `io_frontend_toFtq_redirect_valid` 与 FTQ `io_fromBackend_redirect_valid` | 均为 `1`；`ftqIdx={1,0xc=12}`、`ftqOffset=0xa`、`level=1`。FTQ `commPtr={flag=1,value=0x17=23}`；同 flag 且 `12 < 23`、非 full，满足 `Ftq received a redirect after its commit` 断言条件 |
| 4647 / 9294 | FTQ `ifuWbPtr`、ROB `enqPtrVec_0`、RAW `io_redirect_valid` / `io_redirect_bits_robIdx` | ifuWbPtr 从 `{1,0x29}` 跳变为 `{1,0xd=13}`；ROB enqPtr 重绕为 `{flag=1,value=0x3d=61}`；RAW 接收 redirect `robIdx={1,0x3d}`；RAW `io_stIssuePtr` 从 `{1,0x21}` 跳至 `{1,0x31}` |
| 4648 / 9296 | FTQ `commPtr`、`ifuWbPtr` | `{1,0x19=25}` 与 `{1,0xd=13}`；同 flag 且 `13 < 25`、非 full，满足 `commPtr is before ifuWbPtr!` 条件 |
| 4648 / 9296 | ROB `enqPtrVec_0`、`deqPtrVec_0` | `{flag=1,value=0x3d=61}` 与 `{flag=0,value=0x0}`；`differentFlag=1 XOR (61<0=false)=true`，值不等使 `!isFull=true`，满足 `deqPtr is older than enqPtr!` 条件 |

`cycle 4646` 的 `cfiUpdate_pc` 与 `cfiUpdate_target` 波形读数为 `0x80000300`，但 RTL `LoadQueueRAW` 输出 rollback redirect 时 `cfiUpdate.target := DontCare`，因此未将 `cfiUpdate` 字段用作语义证据；语义依据为 `robIdx`、`ftqIdx`、`ftqOffset`、`level` 与 ROB/FTQ 指针。

## RTL 源对应

- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:183-188`：`deqNotBlock = Mux(!allAddrCheck, !isBefore(io.stAddrReadySqPtr, uop(i).sqIdx), true.B)`，释放条件只有 `deqNotBlock || needCancel`；load 提交（commit）不会释放 RAW 表项。
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:297-299`：`entryNeedCheck = allocated(j) && storeIn(i).valid && isAfter(uop(j).robIdx, storeIn(i).bits.uop.robIdx) && datavalid(j) && !uop(j).robIdx.needFlush(io.redirect)`；未排除已到达 ROB 头/已提交的 load。
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:430-438`：`IssuePtrMoveStride=4`，`addrReadyPtrExt` 每周期最多推进 4 个 StoreQueue 表项。程序三条 `vsse8.v`（各 16 元素）占 48 个 StoreQueue 表项，至少需要 12 个周期越过，期间 load j 已提交但仍留在 LoadQueueRAW。
- `src/main/scala/xiangshan/backend/rob/Parameters.scala:178`：`RobSize: Int = 160`。store S 位于 load j 之后 160 条指令，`robIdx` 值与 j 相同但 flag 不同；`isAfter(j, S)` 的 wrap 比较为真，使已提交的 j 在 store S 地址就绪时被选中为 rollback 目标。
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala:239` 附近（上游修复）：连接 `loadQueueRAW.io.robHeadPtr := io.rob.pendingPtrNext`。
- 上游本地修复提交 `050bbe89bf8024dadd59061e0747428abedd56e4`（2026-12-10，`fix(LoadQueueRAW): drop a load from the RAW check once it reaches the ROB head (#7174)`，正文 `Fixes #7094`）新增 `robHeadPtr` 与 `olderCommittedVec`，将已到达 ROB 头的 load 从 RAW 检查/释放逻辑中排除；修复版 RTL 未在本包运行。
- 断言源位置：`Ftq.sv:5753`/`Ftq.sv:5801` 对应 `NewFtq.scala:1364` 与 `NewFtq.scala:813`；`Rob.sv:90008` 对应 `Rob.scala:1311`。`emu.log` 的三条断言文本与 cycle 4646-4648 波形中三个指针条件的成立一致。

## 一致性检查

### 自动检查（C1-C7）

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80000228` 来源：`cli:--target-pc`（issue/result 同时出现 `0x80000308` 作为对照 trap 目标） |
| C3 target_pc_in_disasm | `pass` | `case/programs/disasm/raw-age-wrap.disasm`：`80000228: 0e0f8663 beqz t6,80000314 <loop+0x2c8>` |
| C4 target_pc_in_waveform | `pass` | 在 9 个 `rob_commit` 事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 仿真在 Verilator 断言触发后中止（VCD 最后采样 cycle 4648/time 9296），未到达 trap CSR 更新 |
| C6 reported_actual_matches_waveform | `pass` | 人工按 07 文档复核：rollback 目标已提交、commit 后 redirect 与 FTQ/ROB 指针断言的直接波形证据完整 |
| C7 uart_matches_run_result | `unknown` | 断言中止早于程序自检/UART 输出，无自检 RESULT 行或有效 UART 文本 |

### 人工补充检查（M1-M8）

| 检查 | 状态 | 结论 |
| --- | --- | --- |
| M1 raw_rollback_target_observed | `pass` | cycle 4644 三个 rollback 相关探针为 1，目标 `robIdx={1,0x3d}`、`ftqIdx={1,0xc}`、`ftqOffset=0xa` |
| M2 rollback_target_already_committed | `pass` | cycle 4644 目标 `{1,61}` 早于 ROB deqPtr `{1,144}`，`isBefore` 为真 |
| M3 raw_release_pointer_state | `pass` | cycle 4644 RAW `stAddrReadySqPtr={1,0x20}`、`stIssuePtr={1,0x21}`，entry 仍在且被选中；源码释放不因 commit 触发 |
| M4 redirect_after_commit_condition | `pass` | cycle 4646 redirect 目标 ftqIdx `{1,12}` 早于 FTQ commPtr `{1,23}`，满足 redirect-after-commit 条件 |
| M5 ftq_pointer_assertion_condition | `pass` | cycle 4647-4648 ifuWbPtr `{1,13}` 早于 commPtr `{1,25}`，满足 `commPtr is before ifuWbPtr!` 条件 |
| M6 rob_pointer_assertion_condition | `pass` | cycle 4647-4648 enqPtr `{1,61}` 与 deqPtr `{0,0}` 满足 `deqPtr is older than enqPtr!` 条件 |
| M7 three_assertions_match_emu_log | `pass` | VCD 末拍三个条件同时成立，`emu.log` 输出对应三条断言、ABORT PC 与计数 |
| M8 redirect_propagation_and_rob_rewind | `pass` | cycle 4646 redirect 目标于 4647 传播到 ROB 重绕与 LoadQueueRAW redirect 接收，形成连续因果链 |

### 未验证项与限制

- C5 trap_mepc_matches_target：断言在 trap CSR 更新前中止，未验证 mcause/mepc/mtval/scause/sepc/stval。
- C7 uart_matches_run_result：断言中止早于 UART 自检输出，未观察到 RESULT/GOOD TRAP 文本。
- `raw-control.bin` 未在本包运行，未做对照程序波形与 `HIT GOOD TRAP` 对照。
- 窗口 VCD 仅包含 83 个选定/探针信号；未直接捕获 load j 的 sqIdx、StoreQueue 内部逐项条目或 store S 地址就绪事件，相关机制依据捕获的指针与 RTL 源码对应。
- `emu.log` 的 `[ERROR][time=4598]`、`cycleCnt=4,594` 与 VCD cycle 4648/time 9296 为不同计数口径；报告分别记录二者，未声称数值相等。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整 VCD 用于本次波形分析；分析/报告完成后清理完整波形，仅在各记录中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD（`raw-age-wrap_window.vcd`）与文本事件摘录（`text/raw-age-wrap_events.txt`）以及 `wave_manifest.json`，随交付包提供。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 备注

- 本案例为内部微架构/断言类缺陷，不需要 RISC-V ISA 规范判定；本包无 `spec_analysis.json`/`spec_analysis_report.md`。
- 自动派生报告脚本在 worker 模式下未转发额外探针参数；本报告与 JSON 基于使用 `--_single-worker` 直接查询完整波形得到并保留在 `run/wave/raw-age-wrap_window.vcd` 的 83 个信号结果手工复核完成。
