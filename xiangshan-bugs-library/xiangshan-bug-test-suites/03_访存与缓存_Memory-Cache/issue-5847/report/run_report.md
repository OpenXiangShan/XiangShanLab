# #5847 StoreQueue: cross16BDeqReg 被后继普通存储提前清零导致跨 16 字节存储 deqPtr 多推进 · reproduced

核心bug: XiangShan kmhv3 的 StoreQueue（NewStoreQueue.scala）用全局单个寄存器 cross16BDeqReg 记录跨 16 字节存储的拆分出队状态；当该跨 16 字节存储拆分出的两个 Sbuffer 写请求在同一周期完成、且同周期有后继普通存储经写端口 0 写入 Sbuffer 时，cross16BDeqReg 在下一周期被提前清零，sbufferFireNum 随即走普通两端口路径（`sbufferFireNum=3`）并经 `io_sqDeqCnt=PopCount(...)` 将两个半部分别计为一次出队信用（`io_sqDeqCnt=2`），使 deqPtr 比 rdataPtr 多推进 1，最终触发 `Why deqPtr > rdataPtr? something error!` 与 NewStoreQueue 指针断言并中止仿真。

- issue: #5847 `[BUG] StoreQueue "deqPtr > rdataPtr" assertion triggered by cross-16B misaligned store under sbuffer pressure`（state=closed；labels: `module: memory`, `type: bug/fixed`；作者 mmxsrup；创建 2026-04-22T15:58:39Z，更新 2026-05-07T03:01:40Z）
- 分支/RTL commit: `kunminghu-v3` / `7a3e976da3c3a13fa612cea352b4a18750a50ce8`（短 commit `7a3e976da3`；description.md 明确给出分支与 commit id，共享精确匹配 EMU 内嵌标记与本地只读 commit 信息一致）
- EMU: `artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-MinimalConfig`（SHA256 `0d4cdfcf84d45bac981a6532d5d7b9960e0a44e2df60dd7553c7172683c3a829`，194,012,528 字节；内嵌 `Core  0's Commit SHA is: 7a3e976da3, dirty: 0`；静态 ELF x86-64）
- EMU 配置来源：共享 `artifacts/legacy-build` 精确匹配预构建只读复用（未修改共享目录与索引）；构建日志 `artifacts/emulator/build.log` 记录 `MinimalConfig`、`NUM_CORES=1`（`--num-cores 1`）、`EMU_TRACE=1(vcd)`、`EMU_THREADS=16`、`WITH_DIFFTEST=1`、`WITH_CHISELDB=1`，最终 `rc=0`；issue 显式给 `MinimalConfig`，未显式给 `NUM_CORES`，按 XiangShan emu 默认与共享匹配记录推断为 1 核
- 参考模型: `selfcheck`。issue 运行命令为 `./build/emu -i cross16b_off44.bin --max-cycles=50000 --no-diff`，显式禁用 difftest 且未使用 NEMU/Spike 共享库；复现依赖程序在 trace-enabled RTL EMU 上确定性触发内部 StoreQueue 指针断言
- 程序四件套（原始附件仅提供 raw BIN，无 ELF/汇编源；包内 ELF/disasm/src 由 BIN 逐字节重建并标注 `elf_kind=reconstructed`）:
  - `case/programs/bin/cross16b_off44.bin`（4,242 字节，SHA256 `56b70d4ecc58c510d630451c07f51099bc657ece5c228cc3e0ae0adab83f6db5`）
  - `case/programs/elf/cross16b_off44.elf`（9,064 字节，SHA256 `7354360b64744e3821ca5c2a905125d240e9f1fafff8f8e74deef466670bf5a7`）
  - `case/programs/disasm/cross16b_off44.disasm`（4,314 字节，SHA256 `477ba77d011fc1aeaf3c1b12832eea91c9a27472a593a2dc83caab11cb60c0c1`）
  - `case/programs/src/cross16b_off44.s`（4,783 字节，SHA256 `947768eb7e724bee47a7d7086b0e3da289d92d3161f6f5821747f4a7665b87ae`）
  - `case/programs/bin/cross16b_off60.bin`（4,302 字节，SHA256 `c4c1d27a7c2c5dc2d1ad943c9c31ef531a652d40a0751a5daaa47e573369a2b9`）
  - `case/programs/elf/cross16b_off60.elf`（9,120 字节，SHA256 `0c6c82eef91af2f4d80592b927711a14c59d2632a2006e2718d8475228882ffe`）
  - `case/programs/disasm/cross16b_off60.disasm`（5,109 字节，SHA256 `498e50deb9ca4d262c33ad891f41af582be080ed4cdaa00f2d209bc5d1568d83`）
  - `case/programs/src/cross16b_off60.s`（5,558 字节，SHA256 `c8c572daab94f19d7dcbd84bb3a596dec3fa288199f9a492aa542632b0fe1f0b`）
  - `case/programs/src/build.sh`（SHA256 `e0302c8dff6a37679328f35fa1ee617f0d3411c25334d7ec4f20530113b16c8e`）、`case/programs/src/link.ld`（SHA256 `cd0a3073e6e5c5b405b9e3b39681943ad0a8cc3200a7120d7993cd4bca7798df`）；隔离重建验证两个 stem 的重建 BIN/ELF/disasm 与保留文件逐字节一致（见 `case/programs/programs.json`）
- 运行: 2 次 EMU 运行（`cross16b_off44-selfcheck`、`cross16b_off60-selfcheck`），日志 `run/runs/<run>/emu.log`，outcome 均为 `assertion`，exit_code=1，未超时；完整波形 `run/wave_full/cross16b_off44-selfcheck.vcd`（301,742,340 字节，SHA256 `2d35e63483cb7c4244a6a79d2bd23028db90daae13dc33cefb47796476628395`）与 `run/wave_full/cross16b_off60-selfcheck.vcd`（337,696,645 字节，SHA256 `ef7fa17d8bdfdc3b06bbee51f50e3f223774fe01fda3d2dfbf57781838baa90b`），均 `complete=true`，分析完成后清理并保留元数据
- 程序说明: `cross16b_off44.bin` 初始化 `s0=0x80030000`、循环 10 次，循环体在 `0x80001032/0x80001036/0x8000103a` 依次执行 `sd t0,12(s0)`、`sd t0,28(s0)`、`sd t0,44(s0)`（均为跨 16 字节存储），随后执行 16 条普通存储 `sd zero,0..960(t1)`；`cross16b_off60.bin` 初始化 `s1=0x80022000`、循环 5 次，循环体在 `0x80001076` 执行 `sd t0,60(s1)`（跨 16 字节且跨 64B cache line），随后执行 16 条普通存储 `sd t2,192..1152(s1)` 并回读 `ld t1,60(s1)`。issue 提到的 within-16B offset 56 对照程序未包含在附件 zip 中，本包未构造/运行该对照。

## 触发条件合取式

(XiangShan kmhv3，RTL commit 7a3e976da3c3a13fa612cea352b4a18750a50ce8)
∧ (MinimalConfig，NUM_CORES=1)
∧ (M 模式直接访存，未启用地址翻译)
∧ (执行 8 字节存储指令 sd t0,44(s0)，其 PC=0x8000103a)
∧ (该跨 16 字节存储拆分出的两个写请求在同一周期完成)
∧ (在该跨 16 字节存储项第一个拆分写请求完成的同一周期，后继普通存储项经写端口 0 写入 Sbuffer)
∧ (s0=0x80030000)
∧ (该存储有效地址为 0x8003002c)
∧ (该存储覆盖 0x8003002c..0x80030033，跨越 16 字节边界)
∧ (执行前该跨 16 字节存储项已到达 StoreQueue 出队头部并拆分出两个待完成的 Sbuffer 写请求)
∧ (执行前 Sbuffer 写端口存在背压)
∧ (执行前 StoreQueue 中该跨 16 字节存储项之后存在已提交的后继普通存储项)

完整规则：
(XiangShan kmhv3，RTL commit 7a3e976da3c3a13fa612cea352b4a18750a50ce8) ∧ (MinimalConfig，NUM_CORES=1) ∧ (M 模式直接访存，未启用地址翻译) ∧ (执行 8 字节存储指令 sd t0,44(s0)，其 PC=0x8000103a) ∧ (该跨 16 字节存储拆分出的两个写请求在同一周期完成) ∧ (在该跨 16 字节存储项第一个拆分写请求完成的同一周期，后继普通存储项经写端口 0 写入 Sbuffer) ∧ (s0=0x80030000) ∧ (该存储有效地址为 0x8003002c) ∧ (该存储覆盖 0x8003002c..0x80030033，跨越 16 字节边界) ∧ (执行前该跨 16 字节存储项已到达 StoreQueue 出队头部并拆分出两个待完成的 Sbuffer 写请求) ∧ (执行前 Sbuffer 写端口存在背压) ∧ (执行前 StoreQueue 中该跨 16 字节存储项之后存在已提交的后继普通存储项) ⇒ 该跨 16 字节存储只使 StoreQueue 的 deqPtr 推进 1，deqPtr、rdataPtr 与 cmtPtr 保持合法顺序，不触发 StoreQueue 指针断言，程序继续正常执行并完成检查

## 运行结果

- 命令（包内相对路径，isolated rerun 以包副本执行同一命令）:
  - `artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-MinimalConfig -i case/programs/bin/cross16b_off44.bin --no-diff -C 50000 --dump-wave-full --wave-path=run/wave_full/cross16b_off44-selfcheck.vcd`
  - `artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-MinimalConfig -i case/programs/bin/cross16b_off60.bin --no-diff -C 50000 --dump-wave-full --wave-path=run/wave_full/cross16b_off60-selfcheck.vcd`
- 退出码与结果: 两次运行均 `exit_code=1`、`timed_out=false`、`outcome=assertion`、`base_outcome=assertion`、`startup_error=false`，耗时约 3.138 秒与 3.431 秒。
- 关键日志行（`run/runs/cross16b_off44-selfcheck/emu.log`）:
  - 第 2 行: 启动时提示 `constantin.txt` 缺失（仅警告，不影响模拟执行与确定性断言）。
  - 第 5 行: `Core  0's Commit SHA is: 7a3e976da3, dirty: 0`
  - 第 8 行: `Assertion failed at .../NewStoreQueue.sv:14958.`（日志中的构建绝对路径不在交付文档中复制）
  - 第 9 行: `The simulation stopped. There might be some assertion failed.`
  - 第 10 行: `Core 0: ABORT at pc = 0x80001032`
  - 第 11 行: `Core-0 instrCnt = 127, cycleCnt = 1,520, IPC = 0.083553`
  - 第 12 行: `Seed=0 Guest cycle spent: 1,524`
  - 第 14 行: `[ERROR][time=                1523] ...storeQueue: Why deqPtr > rdataPtr? something error!` 与 `Assertion failed at LogUtils.scala:132`
- 关键日志行（`run/runs/cross16b_off60-selfcheck/emu.log`）:
  - 第 2 行同样为 `constantin.txt` 缺失警告；第 5 行 commit 标记相同；第 8 行同为 `NewStoreQueue.sv:14958` 断言；第 9 行仿真停止。
  - 第 10 行: `Core 0: ABORT at pc = 0x8000107a`
  - 第 11 行: `Core-0 instrCnt = 285, cycleCnt = 1,685, IPC = 0.169139`
  - 第 12 行: `Seed=0 Guest cycle spent: 1,689`
  - 第 14 行: `[ERROR][time=                1688] ...storeQueue: Why deqPtr > rdataPtr? something error!` 与 `Assertion failed at LogUtils.scala:132`
- 确定性判定: 两次运行均以固定 `Seed=0` 触发 issue 描述的断言签名 `Why deqPtr > rdataPtr? something error!`、`NewStoreQueue.sv:14958` 断言与 `ABORT at pc`，Guest cycle spent 分别为 1524 与 1689，与 description.md 给出的 1524/1689 guest cycles 一致。
- 运行记录: `run/runs/cross16b_off44-selfcheck/result.json`、`command.json`、`execution.json`（以及 off60 对应目录）；`run/result.json` 汇总 verdict=`reproduced`、reproduced=true、is_rtl_bug=true、deliver=true。

## AI 语义复核

- issue 预期: 跨 16 字节边界（包括同时跨 64B cache line）的未对齐存储拆分为两个 Sbuffer 写请求时，StoreQueue 的 dequeue 记账必须正确覆盖拆分写操作且每个存储只推进一次 deqPtr；deqPtr、rdataPtr 与 cmtPtr 保持合法顺序，不触发 `Why deqPtr > rdataPtr? something error!` 或 NewStoreQueue 断言，程序可继续正常执行。
- 实际观察: RTL EMU 以 `--no-diff` 运行两个附件 BIN，分别在 Guest cycle spent=1524（cycleCnt=1520、instrCnt=127、ABORT pc=0x80001032、time=1523）与 Guest cycle spent=1689（cycleCnt=1685、instrCnt=285、ABORT pc=0x8000107a、time=1688）触发 `NewStoreQueue.sv:14958` 断言并打印 `storeQueue: Why deqPtr > rdataPtr? something error!`，最终以 assertion 结束（exit_code=1）。完整波形进一步观测到 off44 VCD cycles 1572/1573 `deqPtrExt_0=1(flag=0) > rdataPtrExt_0=0(flag=0)`、off60 VCD cycle 1737 `deqPtrExt_0=16(flag=1) > rdataPtrExt_0=15(flag=1)`。
- 语义匹配结论: `semantic_verdict=matches_issue`、`issue_validity=valid`。运行日志的指针断言文本与 time=1523/1688、断言行号、ABORT pc 及指令/周期计数与 issue 描述的证据一致，且同一程序/EMU/配置可重复触发。
- 排除其他原因:
  - 程序：原始 BIN 与附件逐字节一致；`case/programs/src/build.sh` 重建 BIN/ELF/disasm 与保留文件逐字节一致；重建 ELF 标为 reconstructed。
  - 参考模型：issue 命令显式 `--no-diff`，未使用 NEMU/Spike 参考模型；本次失败为 RTL 内部 StoreQueue 指针断言，非参考模型失配。
  - EMU：commit `7a3e976da3`、MinimalConfig、NUM_CORES=1、trace=vcd、difftest=1、chiseldb=1 与 issue 及 RTL 源码一致；内嵌标记 `dirty: 0`，构建日志最终 `rc=0`。
  - 环境：issue 附件日志的断言文本、Guest cycles 1524/1689 与本包运行一致；启动 `constantin.txt` 缺失警告不影响执行；本包无其他外部依赖或脚本改写。
- 结论: 两个附件程序在 RTL EMU 上实际运行并触发真实运行时 RTL 指针记账缺陷与内部断言，属于有效 issue 与运行时 RTL bug；并非程序、配置、参考模型或环境问题。

## RTL 分析与最小复现

- 最小复现程序为原始归档程序 `case/programs/bin/cross16b_off44.bin`（主复现路径）与 `case/programs/bin/cross16b_off60.bin`（补充路径）；`case/programs/src/<stem>.s` 由 BIN 反汇编逐指令重建，无需修改程序即可确定性触发。
- 触发路径与地址（见 `case/programs/disasm/cross16b_off44.disasm`、`case/programs/disasm/cross16b_off60.disasm`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`）:
  - off44: 循环 `0x8000102c..0x80001086` 每次执行 3 条跨 16 字节存储（`sd t0,12(s0)` 于 `0x80001032`、`sd t0,28(s0)` 于 `0x80001036`、`sd t0,44(s0)` 于 `0x8000103a`）与 16 条普通存储。完整波形显示 cycle 1521 将 `sd t0,44(s0)`（有效地址 `0x8003002c`）的两个拆分块 `vaddr 0x80030020/0x80030030` 写入 dataQueue；cycle 1522 Sbuffer 背压（`io_writeToSbuffer_req_0/1_valid=11`、`ready=00`）；cycle 1523 两个拆分写请求同周期完成，同时后继普通存储对 `vaddr 0x80040000/0x80040040` 经 `writeSbufferWire_0/1` 写入 dataQueue；cycle 1524 `cross16BDeqReg` 由 1→0，`sbufferFireNum=3`、`io_sqDeqCnt=2`，使 `deqPtr` 于 cycle 1525 由 3→5（多推进 1）；排水阶段 cycle 1572 出现 `deqPtrExt_0=1(flag=0) > rdataPtrExt_0=0(flag=0)`，对应日志 time=1523 断言与 ABORT pc `0x80001032`。
  - off60: 循环 `0x8000105a..0x800010c4` 每次执行 `sd t0,60(s1)`（PC `0x80001076`，有效地址 `0x8002203c`，跨 16 字节且跨 64B cache line）与 16 条普通存储。完整波形显示 cycle 1628 两个拆分块 `vaddr 0x80022030/0x80022040` 写入 dataQueue；cycle 1629 两个拆分写请求同周期完成，同时后继普通存储对 `vaddr 0x800220c0/0x80022100` 经 `writeSbufferWire_0/1` 写入 dataQueue；cycle 1630 `cross16BDeqReg` 由 1→0，`sbufferFireNum=3`、`io_sqDeqCnt=2`，使 `deqPtr` 于 cycle 1631 由 3→5（多推进 1）；排水阶段 cycle 1737 出现 `deqPtrExt_0=16(flag=1) > rdataPtrExt_0=15(flag=1)`，对应日志 time=1688 断言与 ABORT pc `0x8000107a`。
- RTL 缺陷机制（XiangShan 仓库 `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`）:
  - L1088：`private val headCross16B = headCtrlEntry.cross16Byte`。
  - L1140：`private val cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`。该寄存器是全局单个而不是按拆分请求/存储项跟踪；当跨 16 字节存储的两个拆分写请求在 `io.writeToSbuffer` 侧同周期完成的同一周期，`writeSbufferWire(0).fire` 被后继普通存储对触发（其 `headCross16B=0`），使 `cross16BDeqReg` 下一周期提前清零。
  - L1170-L1195：`toSbufferValid` / `unalignStall` 逻辑。
  - L1232-L1255：`private val sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{case p => RegNext(p.fire)}))`；`deqCount`/`io.sqDeqCnt := PopCount(...)`/`io.deqPtrExtNext := io.deqPtrExt.map(_ + io.sqDeqCnt)`。当 `cross16BDeqReg` 在两个拆分写请求完成的下一周期已被清零，`sbufferFireNum` 走普通路径，把同时完成的两个半部计为 2 次出队信用（`sbufferFireNum=3`、`io_sqDeqCnt=2`），超过该存储应推进的 1 次。
  - L1257-L1278：`pipelineConnectFireNum = Mux(headCross16B, Cat(writeSbufferWire.head.fire, 0.U), Cat(writeSbufferWire.map(_.fire)))` 与 `rdataMoveCnt`；L1915-L1918 `deqPtrExt` 更新与 `XSError(deqPtrExt(0) > rdataPtrExt(0), "Why deqPtr > rdataPtr? something error!")`。
- 缺陷定位旁证（仅 commit 历史读取，不用于本次运行）：XiangShan 修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（标题 `fix(StoreQueue): fix cross16B handle of storeQueue (#5855)`，issue 评论 weidingliu 确认 `cross16b_off44.bin` 与 `cross16b_off60.bin` 已在 #5855 测试中修复）移除 `cross16BDeqReg` 与 `sbufferFireNum` 单寄存器记账，在 `WriteToSbufferReqEntry` 增加按请求的 `deqPtrMove` 并用 `RegNext(dataQueue.io.deqPtrMove)` 驱动 `deqCount`，与上述机制一致。
- 结论: `is_rtl_bug=true`，根因在 StoreQueue 跨 16 字节存储的拆分出队记账，两个附件程序均为触发该运行时内部指针断言的有效行为入口。

## 波形分析与规范分析

- 波形策略: `wave_policy_version=1`，运行使用 trace-enabled EMU 生成完整波形；派生窗口与事件文本由 `scripts/wave_analyze.py` 使用 wavekit 0.8.3 从完整波形生成，并按 `07-wavekit-instruction-trace` 人工复核 StoreQueue 指针记账因果链。
- 完整波形: `run/wave_full/cross16b_off44-selfcheck.vcd`（301,742,340 字节，SHA256 `2d35e63483cb7c4244a6a79d2bd23028db90daae13dc33cefb47796476628395`，`complete=true`）与 `run/wave_full/cross16b_off60-selfcheck.vcd`（337,696,645 字节，SHA256 `ef7fa17d8bdfdc3b06bbee51f50e3f223774fe01fda3d2dfbf57781838baa90b`，`complete=true`），对应 EMU SHA256 `0d4cdfcf84d45bac981a6532d5d7b9960e0a44e2df60dd7553c7172683c3a829`；分析/报告完成后清理，记录保留 `purged`/`purged_at`/`purge_reason` 及字节/SHA256；不进入 deliver、manifest 或 SHA256SUMS。
- 派生关键窗口: `run/wave/cross16b_off44-selfcheck_window.vcd`（cycles `1067..1573`，time `2134..3146`，81,487 字节，SHA256 `7cf02b4292b4abae1af7c607117219f0487825cce42916991d90e2830f17bcc6`）、`run/wave/cross16b_off60-selfcheck_window.vcd`（cycles `1068..1738`，time `2136..3476`，166,392 字节，SHA256 `8f526496246918db0fbe253f183d702a6c6b7ea10c7e04e1c5101a04b1184047`）、文本事件 `run/wave/text/cross16b_off44-selfcheck_events.txt`（12,012 字节，SHA256 `dfbda82077ed90b199a2aa28f8bd649835f0821aca10e43d3b4caf785c62151a`）与 `run/wave/text/cross16b_off60-selfcheck_events.txt`（11,948 字节，SHA256 `5de7d9023e7c50c9cfa52038ac46ad3661566d58c7a66c9b3d52ddcb3618cc87`）；清单 `run/wave/wave_manifest.json`；分析 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形发现:
  - off44 目标 PC `0x80001032`（`sd t0,12(s0)`）在 rename、dispatch 与 ROB commit 阶段共 60 个事件出现；off60 目标 PC `0x8000107a`（`lui t2,0xf`）在 ibuffer 以 2 字节粒度编码 `0x4000083d` 共 60 个事件出现。
  - 人工复核 W5/C8：off44 完整波形 cycles 1521..1525 与 off60 cycles 1628..1632 显示跨 16 字节存储的两个拆分写请求同周期完成且同周期后继普通存储经写端口 0 写入 Sbuffer，使全局 `cross16BDeqReg` 下一周期提前清零；`sbufferFireNum=3`、`io_sqDeqCnt=2` 将两个半部各计一次出队信用，`deqPtr` 比 `rdataPtr` 多推进 1；最终 off44 cycles 1572/1573 与 off60 cycle 1737 出现 `deqPtr > rdataPtr`，分别与日志 time=1523/1688 指针断言（VCD cycle 与 guest log time 偏移 49）一致。
  - 自动一致性检查 R1.C1-C4、R2.C1-C4 均为 `pass`（reproduced+rtl_bug、目标 PC 解析、反汇编包含目标 PC、波形观察到目标 PC）；C5-C7 因无 trap CSR 更新/无可映射 CSR 值/无 UART RESULT 为 `unknown`；人工补充 R1.C8/R2.C8（StoreQueue 拆分记账完整因果链）为 `pass`，最终 `bug_consistency=consistent`、置信度 `high`、无矛盾项。
- 规范分析: 未进行 RISC-V 规范分析。本案例是内部 StoreQueue 指针记账断言缺陷，不宣称 ISA 规范违例，因此不生成规范分析报告；issue 预期行为已由架构/微架构层面（deqPtr/rdataPtr/cmtPtr 保持合法顺序）验证。

## 结论

- 复现判定: `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`。
- 缺陷性质: `is_rtl_bug=true`。真实运行时 RTL 缺陷：StoreQueue 跨 16 字节存储拆分期间 `cross16BDeqReg` 被后继普通存储提前清零导致 `sbufferFireNum` 走普通两端口路径（=3）并被 `io_sqDeqCnt=PopCount(...)` 计为 2 次出队信用，deqPtr 比应推进值多 1，触发内部指针断言并终止仿真。
- 交付门禁: 精确匹配 EMU（commit/config/cores/trace）已复用，两次运行均成功采集完整波形，波形一致性 `consistent`（high），触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致，四件套程序与重建 BIN 一致，故设置 `deliver=true`。`isolated_rerun.py` 的 `/dev/shm` 包副本复跑与严格校验由 `scripts/finalize_repro.py` 执行并记录于 `validation/reproduce.json` 等验证文件。
- 已知限制:
  - issue 未显式给 NUM_CORES，按 XiangShan emu 默认与共享精确匹配 EMU 构建日志推断 `NUM_CORES=1`，已记录 `required_cores_source=inferred_default`。
  - 共享精确匹配 EMU 以 `EMU_THREADS=16` 构建，issue 构建命令为 `EMU_THREADS=2`；两者均为相同 commit/config/cores 的 trace-enabled VCD EMU，复现结果与 issue 的 1524/1689 guest cycles 断言一致。
  - issue 附件仅提供 raw BIN，无原始 ELF/汇编源；包内 ELF/disasm/src 由 BIN 反汇编逐字节重建，重建 BIN/ELF/disasm 与保留文件逐字节一致，`elf_kind=reconstructed`。
  - issue 提到的 within-16B offset 56 对照程序未包含在附件 zip 中，本包未构造/运行该对照。
  - issue 运行命令显式 `--no-diff`，本包未使用 NEMU/Spike 参考模型；复现依赖 RTL 内部 StoreQueue 指针断言作为显式失败签名，`reference.model=selfcheck`。
  - 仿真启动时打印 `constantin.txt` 缺失警告（`run/runs/cross16b_off44-selfcheck/emu.log:2`、`run/runs/cross16b_off60-selfcheck/emu.log:2`），不影响模拟执行与确定性断言。
  - 未在修复后 EMU 上对照复跑；修复提交 #5855 仅作 commit 历史旁证记录。
  - 本案例为内部 StoreQueue 指针记账断言缺陷，未进行 RISC-V 规范分析，不宣称 ISA 违例。
  - 完整波形在分析/报告完成后清理，仅保留元数据与派生关键窗口。

产物目录 . · [result.json](../run/result.json)
