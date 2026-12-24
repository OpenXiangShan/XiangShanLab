# #5846 NewStoreQueue: cross16BDeqReg 在两次 Sbuffer 写之间提前清零导致 deqPtr 多推进 · reproduced

核心bug: XiangShan kmhv3 的 StoreQueue（NewStoreQueue.scala）用全局单个寄存器 cross16BDeqReg 记录当前跨 16 字节存储的拆分状态，当 Sbuffer 背压使该存储的两个写请求跨周期完成、且第 1 个拆分写请求完成周期同时有后继普通存储经写端口 0 写入 Sbuffer 时，cross16BDeqReg 被提前清零，随后 sbufferFireNum 将两个半部分别计为一次出队信用，使 deqPtr 比 rdataPtr 多推进 1，最终触发 `Why deqPtr > rdataPtr? something error!`、`pointer update error!` 与 NewStoreQueue 指针断言并中止仿真。

- issue: #5846 `NewStoreQueue:  \`cross16BDeqReg\` can clear between the two sbuffer writes of one cross16B store and over-advance \`deqPtr\``（state=closed；labels: `module: memory`, `type: bug/fixed`；作者 DFPMTS；创建 2026-04-22T15:45:35Z，更新 2026-05-07T03:01:39Z）
- 分支/RTL commit: `kunminghu-v3` / `001f69e97d07b252e716dd4dda6091eb2345f2b1`（短 commit `001f69e97d`；归档 `source/bug-report.tar.gz` 内 repo git HEAD 与 stdout 内嵌标记一致）
- EMU: `artifacts/emulator/emu-001f69e97d07b252e716dd4dda6091eb2345f2b1`（SHA256 `997dcc1dd10f4fc87eda6f8c2e5fedda854522b4930d7a94fbc11fc558472b09`，322,271,840 字节；内嵌 `Core  0's Commit SHA is: 001f69e97d, dirty: 0`；静态 ELF x86-64）
- EMU 配置来源：共享 `artifacts/legacy-build` 精确匹配预构建只读复用；构建日志 `artifacts/emulator/build.log` 记录 `DefaultConfig`、`NUM_CORES=1`（`--num-cores 1`）、`EMU_TRACE=1(vcd)`、`EMU_THREADS=16`、`WITH_DIFFTEST=1`、`WITH_CHISELDB=1`，最终 `rc=0`；issue 未显式给 CONFIG/NUM_CORES，按归档与共享匹配记录推断为 DefaultConfig、1 核
- 参考模型: `nemu`，`artifacts/references/ready-nemu.so`（SHA256 `da4920bd2aef8d2f9b59b9c24885d2fdd12d3dd20d24b13244cee235d85b96a3`，567,464 字节；来自 issue 归档 ready-to-run 子模块，归档记录 commit `e745a730a26626ca2f3ab6ecb0d7ca8087b6f8b2`；`sha256_verified=true`、`commit_verified=false`、`commit_source=user_supplied_unverified`）
- 程序四件套: stem `test`，归档提供原始 BIN/ELF/disasm，`src/test.s` 由保留 ELF 反汇编重建，包内脚本可逐字节重建 BIN 与规范化 disasm
  - `case/programs/bin/test.bin`（6,772 字节，SHA256 `d47f5c8c8b82295316342ea2bd844fea128cdea3fdb75d806d217e4d23b56afd`）
  - `case/programs/elf/test.elf`（18,600 字节，SHA256 `31b4477a3f5f4a6073205f781515293d04903fe82b3f4de5429ebe4e953de1b7`）
  - `case/programs/disasm/test.disasm`（79,842 字节，SHA256 `016befefee1752c8b4b20ac26f096b405e6072805aa79758edc9d2fc08074eb8`）
  - `case/programs/src/test.s`（101,370 字节，SHA256 `b00f2ce4220cb6a8651c117285c39be4799e30953c3fab8eba8197952afd5dc6`）
- 运行: 1 次 EMU 运行，日志 `run/runs/test-nemu/emu.log`，outcome=`assertion`，exit_code=1，未超时；完整波形 `run/wave_full/test-nemu.vcd`（1,680,454,781 字节，SHA256 `744a4eb5d1d07213ac87b8655881ea2ff4881d1a4e1794b2e8f33d47e534a17f`，`complete=true`），分析完成后清理并保留元数据
- 程序说明: `test.bin` 在 M 模式初始化后运行于 `replay_probe_run` 等行为代码；波形显示最终触发缺陷的跨 16 字节存储为 PC `0x80000d66` 的 `sd a4,0(t4)`（有效地址 `0x8000a37f`，覆盖 `0x8000a37f..0x8000a386`，cross16B 项位于 rdata/deq 头部索引 17），其前后还有多个普通存储与跨 16 字节存储；仿真最终在 PC `0x80000d02`（`add a2,a2,a4`）报 ABORT。

## 触发条件合取式

(XiangShan kmhv3，DefaultConfig，NUM_CORES=1)
∧ (执行 8 字节存储指令 sd a4,0(t4)，其 PC=0x80000d66)
∧ (在该跨 16 字节存储项拆分出的第一个写请求完成周期，后继普通存储项同时在写端口 0 写入 Sbuffer)
∧ (该存储的有效地址为 0x8000a37f)
∧ (该存储跨越 16 字节边界并覆盖 0x8000a37f..0x8000a386)
∧ (执行前 Sbuffer 存在背压，使该跨 16 字节存储拆分出的两个写请求需跨不同周期完成)
∧ (执行前 StoreQueue 的 deqPtr 与 rdataPtr 均指向该跨 16 字节存储项)

完整规则：(XiangShan kmhv3，DefaultConfig，NUM_CORES=1) ∧ (执行 8 字节存储指令 sd a4,0(t4)，其 PC=0x80000d66) ∧ (在该跨 16 字节存储项拆分出的第一个写请求完成周期，后继普通存储项同时在写端口 0 写入 Sbuffer) ∧ (该存储的有效地址为 0x8000a37f) ∧ (该存储跨越 16 字节边界并覆盖 0x8000a37f..0x8000a386) ∧ (执行前 Sbuffer 存在背压，使该跨 16 字节存储拆分出的两个写请求需跨不同周期完成) ∧ (执行前 StoreQueue 的 deqPtr 与 rdataPtr 均指向该跨 16 字节存储项) ⇒ 该跨 16 字节存储只使 StoreQueue 的 deqPtr 推进 1，deqPtr、rdataPtr 与 cmtPtr 保持合法顺序，不触发 StoreQueue 指针断言且程序继续正常执行

## 运行结果

- 命令（包内相对路径，isolated rerun 以包副本执行同一命令）：
  `artifacts/emulator/emu-001f69e97d07b252e716dd4dda6091eb2345f2b1 -i case/programs/bin/test.bin --diff artifacts/references/ready-nemu.so -I 20000 -C 20000 --dump-wave-full --wave-path=run/wave_full/test-nemu.vcd -s 20260421 --force-dump-result`
- 退出码与结果: `exit_code=1`，`timed_out=false`，`outcome=assertion`、`base_outcome=assertion`，`startup_error=false`，运行耗时约 21.303 秒。
- 关键日志行（`run/runs/test-nemu/emu.log`）：
  - 第 2 行: 启动时提示 `constantin.txt` 缺失（仅警告，不影响模拟执行与确定性断言）。
  - 第 6 行: `Core  0's Commit SHA is: 001f69e97d, dirty: 0`
  - 第 11-12 行: `Assertion failed at .../NewStoreQueue.sv:36913.` 与 `.../NewStoreQueue.sv:37081.`（断言行号与归档日志一致；日志中的构建绝对路径不在交付文档中复制）。
  - 第 13 行: `The simulation stopped. There might be some assertion failed.`
  - 第 14 行: `Core 0: ABORT at pc = 0x80000d02`
  - 第 15 行: `Core-0 instrCnt = 498, cycleCnt = 9,080, IPC = 0.054846`
  - 第 16-17 行: `Seed=20260421 Guest cycle spent: 9,084`、`Host time spent: 17,424ms`
  - 第 18 行: `[ERROR][time= 9083] ...storeQueue: Why deqPtr > rdataPtr? something error!` 与 `[ERROR][time= 9083] ...storeQueue: pointer update error!`
  - 第 19-20 行: `Assertion failed at LogUtils.scala:132`（两次）
- 确定性判定: 断言行号 `NewStoreQueue.sv:36913/37081`、`ABORT at pc = 0x80000d02`、`instrCnt=498`、`cycleCnt=9080`、`IPC=0.054846`、`Seed=20260421`、`Guest cycle spent: 9084`、指针错误 `time=9083` 与原始 issue 归档日志一致；运行采用固定 seed 20260421。
- 运行记录: `run/runs/test-nemu/result.json`、`run/runs/test-nemu/command.json`；`run/result.json` 汇总 verdict=`reproduced`、reproduced=true、is_rtl_bug=true、deliver=true。

## AI 语义复核

- issue 预期: 跨 16 字节边界的未对齐存储拆分为两次 Sbuffer 写时，StoreQueue 的 dequeue 记账必须完整覆盖两次写操作且每个拆分存储只推进一次 deqPtr；split 存储的两个半部依次进入 SBuffer 并出队后，deqPtr、rdataPtr 与 cmtPtr 保持合法顺序，不触发 `pointer update error!`、`Why deqPtr > rdataPtr? something error!` 或 NewStoreQueue 断言，程序可继续正常执行并完成检查。
- 实际观察: RTL EMU 以 seed=20260421 运行 `test.bin`，在 cycleCnt=9080、instrCnt=498 触发 `NewStoreQueue.sv:36913` 与 `:37081` 断言并打印 `ABORT at pc = 0x80000d02`；stderr/emu.log 同时出现 time=9083 的 `storeQueue: pointer update error!` 与 `storeQueue: Why deqPtr > rdataPtr? something error!`，最终以 assertion 结束（exit_code=1）。完整波形进一步观测到 VCD cycles 9132/9133 `deqPtrExt_0=25 > rdataPtrExt_0=24`、`cmtPtrExt_0=24 < deqPtrExt_0=25`。
- 语义匹配结论: `semantic_verdict=matches_issue`、`issue_validity=valid`。运行日志的指针错误文本与 time=9083、断言行号、ABORT pc 及指令/周期计数与 issue 归档证据一致，且同一程序/EMU/配置/seed 可重复触发。
- 排除其他原因:
  - 程序：`case/programs/bin/test.bin` 与归档逐字节一致；`case/programs/src/build.sh` 重建的 BIN 与保留 BIN 逐字节一致，重建 disasm 与规范化保留 disasm 逐字节一致；重建 ELF 仅工具链元数据差异已在 `case/programs/programs.json` 逐项记录，可执行指令与数据未变。
  - 参考模型：采用 issue 命令指定的 NEMU 共享库，SHA256 与归档 `ready-to-run` 子模块文件一致；本次失败为 RTL 内部 StoreQueue 指针断言，非参考模型失配。
  - EMU：commit `001f69e97d`、DefaultConfig、NUM_CORES=1、trace=vcd、difftest=1、chiseldb=1 与 RTL 源码/归档一致；内嵌标记 `dirty: 0`，构建日志最终 `rc=0`。
  - 环境：归档日志 time=9083 指针错误、ABORT pc、断言行号与计数器与本包运行一致；本包无其他外部依赖或脚本改写。
- 结论: 程序在 RTL EMU 上实际运行并触发真实运行时 RTL 指针记账缺陷与内部断言，属于有效 issue 与运行时 RTL bug；并非程序、参考模型、配置或环境问题。

## RTL 分析与最小复现

- 最小复现程序为原始归档程序 `case/programs/bin/test.bin`（保留原始 ELF 与反汇编，并由 `case/programs/src/test.s` 从 ELF 重建可编译源）；无需构造额外程序，运行一次即确定性触发。
- 触发路径与地址（见 `case/programs/disasm/test.disasm`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`）：
  - 波形显示先有多次正常跨 16 字节存储（例如 cycles 9004..9007 的两个半部同周期写入，deqPtr 仅推进 1，记账正确）。
  - 最终触发缺陷的跨 16 字节存储为 PC `0x80000d66` 的 `sd a4,0(t4)`，有效地址 `0x8000a37f`，覆盖 `0x8000a37f..0x8000a386`，对应 dataQueue/rdata 索引 17（与 `rdataPtrExt_0=17`、`deqPtrExt_0=17` 状态一致）。
  - cycles 9086..9087 该 cross16B 项进入 rdata 头部并拆分两个写请求（`vaddr 0x8000a370` 与 `0x8000a380`）；cycles 9087..9113 Sbuffer 背压（`io_writeToSbuffer_req_0/1_valid=11`、`ready=00`）。
  - cycle 9114 端口 0 的 Sbuffer 写请求完成第 1 个半部；同周期后继普通存储（`vaddr 0x8000ab70`）经 `writeSbufferWire_0` 写入 Sbuffer，导致 `cross16BDeqReg` 在 cycle 9115 由 1→0。cycle 9115 `sbufferFireNum=2`、`io_sqDeqCnt=1`，cycle 9116 `deqPtr` 17→18。
  - cycle 9116 端口 0 完成第 2 个半部（`vaddr 0x8000a380`），此时 `cross16BDeqReg=0`；cycle 9117 `sbufferFireNum=2`、`io_sqDeqCnt=1`，cycle 9118 `deqPtr` 18→19。合计 8 次 Sbuffer 写完成使 deqPtr 17→25，而 7 次 `writeSbufferWire` 只使 rdataPtr 17→24，VCD cycles 9132/9133 出现指针越界并触发断言。
- RTL 缺陷机制（XiangShan 仓库 `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `001f69e97d07b252e716dd4dda6091eb2345f2b1`）：
  - L1088：`headCross16B = headCtrlEntry.cross16Byte`。
  - L1140：`cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`。该寄存器是全局单个，而不是按拆分请求/存储项跟踪；当 cross16B 存储的第 1 个 Sbuffer 写请求在 `io.writeToSbuffer` 侧完成、同时 `writeSbufferWire(0).fire` 被后继普通存储触发时，`cross16BDeqReg` 会在第 2 个半部完成前清零。
  - L1170-L1195：`toSbufferValid` / `unalignStall` 逻辑（其中端口 1 存在括号优先级错误，修复提交 #5855 一并修正）。
  - L1232-L1255：`sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{p => RegNext(p.fire)}))`，`deqCount = Cat(sbufferFireNum, deqPtrVectorInactiveMove, uncacheMove)`，`io.sqDeqCnt := PopCount(deqCount)`，`io.deqPtrExtNext := io.deqPtrExt.map(_ + io.sqDeqCnt)`。当 `cross16BDeqReg` 在两个半部之间被清零，第 1 个半部的完成在第 2 个半部前已按单请求计 1，第 2 个半部完成时又按普通请求再计 1，使一个 split 存储总计推进 deqPtr 2 次，超过 rdataPtr/cmtPtr 的推进。
  - L1257：`pipelineConnectFireNum = Mux(headCross16B, Cat(writeSbufferWire.head.fire, 0.U), Cat(writeSbufferWire.map(_.fire)))`。
- 缺陷定位旁证（仅 commit 历史读取，不用于本次运行）：XiangShan 修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（标题 `fix(StoreQueue): fix \`cross16B\` handle of \`storeQueue\` (#5855)`，issue 评论 weidingliu 指出已在 #5855 修复）移除 `cross16BDeqReg` 与 `sbufferFireNum` 相关单寄存器记账，在 `WriteToSbufferReqEntry` 增加按请求的 `deqPtrMove`，并用 `RegNext(dataQueue.io.deqPtrMove)` 驱动 `deqCount`，与上述机制一致。
- 结论: `is_rtl_bug=true`，根因在 StoreQueue 跨 16 字节存储的拆分出队记账，程序 `test.bin` 是触发该运行时内部指针断言的行为入口。

## 波形分析与规范分析

- 波形策略: `wave_policy_version=1`，运行使用 trace-enabled EMU 生成完整波形；派生窗口与事件文本由 `scripts/wave_analyze.py` 使用 wavekit 0.8.3 从完整波形生成，并按 `07-wavekit-instruction-trace` 人工复核。
- 完整波形: `run/wave_full/test-nemu.vcd`，1,680,454,781 字节，SHA256 `744a4eb5d1d07213ac87b8655881ea2ff4881d1a4e1794b2e8f33d47e534a17f`，`complete=true`、`truncated=false`，对应 EMU SHA256 `997dcc1dd10f4fc87eda6f8c2e5fedda854522b4930d7a94fbc11fc558472b09`；分析/报告完成后清理，记录保留 `purged`/`purged_at`/`purge_reason` 及字节/SHA256；不进入 deliver、manifest 或 SHA256SUMS。
- 派生关键窗口: `run/wave/test-nemu_window.vcd`（cycles `8712..9133`，time `17424..18266`，238,686 字节，SHA256 `b94f9cfe0eededfd1f8ebb9a06942151084f1e02bbc615ac6b93229079468f94`）与文本事件 `run/wave/text/test-nemu_events.txt`（10,198 字节，SHA256 `f2a249c469bbcd5289e83e7cd8eb7a803da533c348168e3a4e401c0eb2eb4d78`）；清单 `run/wave/wave_manifest.json`；分析 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形发现:
  - 目标 PC `0x80000d02` 在取指、rename、dispatch 与 ROB commit 阶段共 54 个事件出现（如 rename cycle 8864、dispatch cycle 8865、ROB commit cycle 8878）；反汇编 `0x80000d02: 963a add a2,a2,a4`。
  - 人工复核 W5/C8：完整波形 cycles 9114..9132 显示 `cross16BDeqReg` 在拆分第一个半部与后继普通存储同周期完成时被提前清零，两个半部各计一次出队信用，8 次 Sbuffer 完成推进 deqPtr 17→25，而 7 次 `writeSbufferWire` 仅推进 rdataPtr 17→24；cycles 9132/9133 出现 `deqPtr > rdataPtr`、`cmtPtr < deqPtr`，与日志 time=9083 指针断言一致。
  - 自动一致性检查 C1-C4 均为 `pass`（reproduced+rtl_bug、目标 PC 解析、反汇编包含目标 PC、波形观察到目标 PC）；C5-C7 因无 trap CSR 更新/无可映射 CSR 值/无 UART RESULT 为 `unknown`；人工补充 C8（StoreQueue 拆分记账完整因果链）为 `pass`，最终 `bug_consistency=consistent`、置信度 `high`、无矛盾项。
- 规范分析: 未进行 RISC-V 规范分析。本案例是内部 StoreQueue 指针记账断言缺陷，不宣称 ISA 规范违例，因此不生成规范分析报告；issue 预期行为已由架构/微架构层面（deqPtr/rdataPtr/cmtPtr 保持合法顺序）验证。

## 结论

- 复现判定: `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`。
- 缺陷性质: `is_rtl_bug=true`。真实运行时 RTL 缺陷：StoreQueue 跨 16 字节存储拆分期间 `cross16BDeqReg` 被提前清零导致 deqPtr 多推进 1，触发内部指针断言并终止仿真。
- 交付门禁: 精确匹配 EMU（commit/config/cores/trace）已复用，完整波形采集成功，波形一致性 `consistent`（high），触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致，四件套程序与重建 BIN 一致，故设置 `deliver=true`。`isolated_rerun.py` 的 `/dev/shm` 包副本复跑与严格校验由 `scripts/finalize_repro.py` 执行并记录于 `validation/reproduce.json` 等验证文件。
- 已知限制:
  - issue 未显式给 CONFIG/NUM_CORES，按归档与共享精确 EMU 记录推断 `DefaultConfig`、`NUM_CORES=1`。
  - 原始 issue 归档日志来自 `dirty: 1` 构建，本包复用 `dirty: 0` 共享预构建 EMU；断言行号、ABORT pc、指令/周期计数、Seed/Guest cycle 与指针错误 time 均与归档一致。
  - 归档 build 命令使用 FST trace（`EMU_TRACE=fst`），本包共享精确 EMU 使用 VCD trace（`trace=1`）；两者均为 trace-enabled 且在相同 commit/config/cores 下复现相同断言。
  - 参考 `ready-nemu.so` 文件 SHA256 已核对，但其内嵌 commit 未运行时验证，记录为 `commit_verified=false`、`commit_source=user_supplied_unverified`。
  - 归档仅提供 BIN/ELF/disasm 未提供原始 `.s`；包内 `src/test.s` 由保留 ELF 反汇编重建，重建 BIN 与规范化 disasm 逐字节一致，但重建 ELF 与保留 ELF 存在工具链元数据差异（详见 `case/programs/programs.json`）。
  - 仿真启动时打印 `constantin.txt` 缺失警告（`run/runs/test-nemu/emu.log:2`），不影响执行与确定性断言。
  - 未在修复后 EMU 上对照复跑；修复提交仅作旁证记录。
  - 完整波形在分析/报告完成后清理，仅保留元数据与派生关键窗口。

产物目录 . · [result.json](../run/result.json)
