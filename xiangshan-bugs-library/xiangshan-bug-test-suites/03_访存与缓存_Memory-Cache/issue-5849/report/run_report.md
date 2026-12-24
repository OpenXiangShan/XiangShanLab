# #5849 StoreQueue "double deq!" assertion triggered by cross-16B stores interleaved with loads · reproduced

核心bug: XiangShan kmhv3 的 StoreQueue（NewStoreQueue.scala）用全局单个寄存器 cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire) 记录跨 16 字节存储的拆分出队状态；当该跨 16 字节存储拆分出的两个 Sbuffer 写请求在同一周期完成，且同周期后继普通存储经写端口 0 写入 Sbuffer 时，cross16BDeqReg 在下一周期被提前清零，sbufferFireNum 随即走普通两端口路径（sbufferFireNum=3）并经 io_sqDeqCnt=PopCount(...) 将两个拆分半部各计为一次出队信用（io_sqDeqCnt=2），使 deqPtr 多推进 1，逐次 deqCancel 释放已分配表项并最终把 deqPtrExt 推到未分配的 entry12，触发 XSError `double deq! index: 12`（NewStoreQueue.scala:1781 / NewStoreQueue.sv:14106）并中止仿真。

- issue: #5849 `[BUG] StoreQueue "double deq!" assertion triggered by cross-16B stores interleaved with loads`（state=closed；labels: `module: memory`, `type: bug/fixed`；作者 mmxsrup；创建 2026-04-23T00:26:38Z，更新 2026-05-07T03:01:41Z）
- 分支/RTL commit: `kunminghu-v3` / `7a3e976da3c3a13fa612cea352b4a18750a50ce8`（短 commit `7a3e976da3`；description.md 明确给出分支与 commit id，共享精确匹配 EMU 内嵌标记与本地只读 commit 信息一致）
- EMU: `artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-tlmin`（SHA256 `9b61db827a16fca227fc7f388805ed4b4b1f488b42d3c22db929103103290fbf`，189,367,512 字节；内嵌 `Core  0's Commit SHA is: 7a3e976da3, dirty: 0`；静态 ELF x86-64）
- EMU 配置来源：共享 `artifacts/legacy-build` 精确匹配预构建只读复用（未修改共享目录与索引）；构建日志 `artifacts/emulator/build.log` 记录 `TLMinimalConfig`、`NUM_CORES=1`（`--num-cores 1`）、`EMU_TRACE=1(vcd)`、`EMU_THREADS=0`、`WITH_DIFFTEST=0`、`WITH_CHISELDB=0`，最终 `rc=0`；issue 显式给 `TLMinimalConfig` 与 `NO_DIFF=1`/`WITH_CHISELDB=0`，未显式给 `NUM_CORES`，按 XiangShan emu 默认与共享匹配记录推断为 1 核
- 参考模型: `selfcheck`。issue 运行命令为 `./build/emu -i cross16b_double_deq.bin --max-cycles=1500 --no-diff`，显式禁用 difftest 且未使用 NEMU/Spike 共享库；复现依赖程序在 trace-enabled RTL EMU 上确定性触发内部 StoreQueue `double deq!` 断言
- 程序四件套（原始附件仅提供 raw BIN，无 ELF/汇编源；包内 ELF/disasm/src 由 BIN 逐字节重建并标注 `elf_kind=reconstructed`）:
  - `case/programs/bin/cross16b_double_deq.bin`（4,610 字节，SHA256 `5b3697f0dde61285c07cbaaa08d06081672652cba5e8500234b3b25346ed30cf`）
  - `case/programs/elf/cross16b_double_deq.elf`（9,440 字节，SHA256 `822fb8281124ebd5676e1aacc156a35f5320d3710d3a2bf3dcedaf62ac4ed26d`）
  - `case/programs/disasm/cross16b_double_deq.disasm`（9,427 字节，SHA256 `353ae976f8e53de2b89b8ef828b48075296b149b545ca5a9af88e927bb002d6f`）
  - `case/programs/src/cross16b_double_deq.s`（10,086 字节，SHA256 `cac4c6212261eea0da28ca76bc0ba08717cbfdf3c53e1f4cebb7638171be256f`）
  - `case/programs/src/build.sh`（SHA256 `a7b60f74b9d5a8f3ced617691d50d6b67616f81dc33ec9b06f3d95b5d8bc6edc`）、`case/programs/src/link.ld`（SHA256 `cd0a3073e6e5c5b405b9e3b39681943ad0a8cc3200a7120d7993cd4bca7798df`）；隔离重建验证重建 BIN/ELF/disasm 与保留文件逐字节一致（见 `case/programs/programs.json`）
- 运行: 1 次 EMU 运行（`cross16b_double_deq-selfcheck`），日志 `run/runs/cross16b_double_deq-selfcheck/emu.log`，outcome=`assertion`，exit_code=1，未超时；完整波形 `run/wave_full/cross16b_double_deq-selfcheck.vcd`（259,917,132 字节，SHA256 `3962c101cb982e9d28e72ca1531686a142aae6c4f595a69926d549da603a92f0`，`complete=true`，truncated=false），分析完成后清理并保留元数据
- 程序说明: `cross16b_double_deq.bin` 加载地址 `0x80000000`，main 位于 `0x80001022`，初始化 `s0=0x80020000`；phase1 执行 5 条 `sd zero,0..32(s0)` 清零、`fence` 后在 `0x8000105e` 执行跨 16 字节存储 `sd t0,12(s0)`（有效地址 `0x8002000c`，覆盖 `0x8002000c..0x80020013`），再执行 `lw t1,20(s0)` 检查并分支到 `0x800011e0` 失败标记（写 `0xdead0004`）；程序还包含 phase2..phase7 多组跨 16 字节存储与不同宽度/对齐回读检查，全部通过后停在 `0x800011fe` 的 pass 自循环。本次运行在 phase1 后 phase2 的 StoreQueue 排水中触发断言，未到达 pass 循环。

## 触发条件合取式

(XiangShan kmhv3，RTL commit 7a3e976da3c3a13fa612cea352b4a18750a50ce8)
∧ (TLMinimalConfig，NUM_CORES=1)
∧ (M 模式直接访存，未启用地址翻译)
∧ (执行 8 字节存储指令 sd t0,12(s0)，其 PC=0x8000105e)
∧ (该跨 16 字节存储拆分出的两个写请求在同一周期完成)
∧ (在该跨 16 字节存储的两个拆分写请求完成的同一周期，后继普通存储项经写端口 0 写入 Sbuffer)
∧ (s0=0x80020000)
∧ (该存储有效地址为 0x8002000c)
∧ (该存储覆盖 0x8002000c..0x80020013，跨越 16 字节边界)
∧ (执行前该跨 16 字节存储项已到达 StoreQueue 出队头部并拆分出两个待完成的 Sbuffer 写请求)
∧ (执行前 StoreQueue 中该跨 16 字节存储项之后存在已分配且已提交的后继普通存储项)
∧ (执行前 dataQueue 为空)
∧ (执行前 Sbuffer 写端口不存在背压)

完整规则：
(XiangShan kmhv3，RTL commit 7a3e976da3c3a13fa612cea352b4a18750a50ce8) ∧ (TLMinimalConfig，NUM_CORES=1) ∧ (M 模式直接访存，未启用地址翻译) ∧ (执行 8 字节存储指令 sd t0,12(s0)，其 PC=0x8000105e) ∧ (该跨 16 字节存储拆分出的两个写请求在同一周期完成) ∧ (在该跨 16 字节存储的两个拆分写请求完成的同一周期，后继普通存储项经写端口 0 写入 Sbuffer) ∧ (s0=0x80020000) ∧ (该存储有效地址为 0x8002000c) ∧ (该存储覆盖 0x8002000c..0x80020013，跨越 16 字节边界) ∧ (执行前该跨 16 字节存储项已到达 StoreQueue 出队头部并拆分出两个待完成的 Sbuffer 写请求) ∧ (执行前 StoreQueue 中该跨 16 字节存储项之后存在已分配且已提交的后继普通存储项) ∧ (执行前 dataQueue 为空) ∧ (执行前 Sbuffer 写端口不存在背压) ⇒ 该跨 16 字节存储只使 StoreQueue 的 deqPtr 推进 1，deqPtr、rdataPtr 与 cmtPtr 保持合法顺序，不触发 StoreQueue double deq 断言，程序继续正常执行并完成检查

## 运行结果

- 命令（包内相对路径，isolated rerun 以包副本执行同一命令）:
  - `artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-tlmin -i case/programs/bin/cross16b_double_deq.bin --no-diff -C 1500 --dump-wave-full --wave-path=run/wave_full/cross16b_double_deq-selfcheck.vcd`
- 退出码与结果: `exit_code=1`、`timed_out=false`、`outcome=assertion`、`base_outcome=assertion`、`startup_error=false`，耗时约 17.393 秒（timeout_seconds=1800）。
- 关键日志行（`run/runs/cross16b_double_deq-selfcheck/emu.log`）:
  - 第 1 行: `emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-tlmin compiled at Dec 18 2026, 17:43:14`
  - 第 2 行: 启动时提示 `constantin.txt` 缺失（仅警告，不影响模拟执行与确定性断言）。
  - 第 4 行: `dump wave to run/wave_full/cross16b_double_deq-selfcheck.vcd...`
  - 第 5 行: `Core  0's Commit SHA is: 7a3e976da3, dirty: 0`
  - 第 7 行: `The image is case/programs/bin/cross16b_double_deq.bin`
  - 第 8 行: `Assertion failed at .../NewStoreQueue.sv:14106.`（日志中的构建绝对路径不在交付文档中复制）
  - 第 9 行: `The simulation stopped. There might be some assertion failed.`
  - 第 10 行: `Seed=0 Guest cycle spent: 1,346 (this will be different from cycleCnt if emu loads a snapshot)`
  - 第 11 行: `Host time spent: 16,539ms`
  - 第 12 行: `Assertion failed at LogUtils.scala:132`
  - 第 13 行: `[ERROR][time=                1345] ...storeQueue: double deq! index: 12`
- 确定性判定: 运行以固定 `Seed=0` 触发 issue 描述的断言签名 `double deq! index: 12`、`NewStoreQueue.sv:14106` 断言与 `The simulation stopped`，Guest cycle spent=1,346，与 issue 附件描述及 phase1/phase2 程序触发路径一致；issue 运行日志没有 ABORT/instrCnt/cycleCnt 行，因此 per-run `metrics` 为空，`failing_pc=0x8000105e` 来自反汇编与波形逐周期追踪（该 PC 为 entry6 跨 16 字节存储 `sd t0,12(s0)` 的指令地址），并非日志 ABORT pc。
- 运行记录: `run/runs/cross16b_double_deq-selfcheck/result.json`、`command.json`、`environment.json`、`emu.log`；`run/result.json` 汇总 verdict=`reproduced`、reproduced=true、is_rtl_bug=true、deliver=true。

## AI 语义复核

- issue 预期: 跨 16 字节边界的未对齐存储与 load 交错执行时，StoreQueue 应正确拆分写请求并按每条存储只推进一次 deqPtr；即使拆分写请求与后继普通存储同周期完成，也应保持 deqPtr/rdataPtr/cmtPtr 合法顺序，不触发 `double deq!` 或 `NewStoreQueue.sv:14106` 断言，程序应继续执行并通过全部自检。
- 实际观察: RTL EMU 以 `--no-diff` 运行附件 BIN，在 Guest cycle spent=1,346（日志 time=1345）触发 `NewStoreQueue.sv:14106` 断言并打印 `storeQueue: double deq! index: 12`，随后 `LogUtils.scala:132` 断言并以 assertion 结束（exit_code=1）。完整波形显示 VCD cycle 1394 对应 time=1345，`deqPtrExt_1.value=12`、`io_sqDeqCnt=2>1` 使 `deqCancel_12=1`，而 `ctrlEntries_12_allocated=0`，严格对应 `double deq! index: 12`。
- 语义匹配结论: `semantic_verdict=matches_issue`、`issue_validity=valid`。运行日志的断言文本 `double deq! index: 12`、断言行号 `NewStoreQueue.sv:14106`、`LogUtils.scala:132`、Guest cycle spent=1,346 与波形逐周期因果链一致，且同一程序/EMU/配置可重复触发。issue 评论 weidingliu（2026-04-23T09:41:15Z）说明团队在 #5855 中已包含 `cross16b_double_deq.bin` 测试并认为问题已修复；本包在 issue 给定的未修复 commit `7a3e976da3` 上仍能复现，与 issue 关闭原因（修复提交 #5855）一致，修复提交仅作旁证，不用于本次运行或判决。
- 排除其他原因:
  - 程序：原始 BIN 与附件逐字节一致；`case/programs/src/build.sh` 重建 BIN/ELF/disasm 与保留文件逐字节一致；重建 ELF 标为 reconstructed。
  - 参考模型：issue 命令显式 `--no-diff`，未使用 NEMU/Spike 参考模型；本次失败为 RTL 内部 StoreQueue 出队记账断言，非参考模型失配。
  - EMU：commit `7a3e976da3`、TLMinimalConfig、NUM_CORES=1、trace=vcd、difftest=0、chiseldb=0 与 issue `NO_DIFF=1`/`WITH_CHISELDB=0` 及 RTL 源码一致；内嵌标记 `dirty: 0`，构建日志最终 `rc=0`。
  - 环境：启动 `constantin.txt` 缺失警告不影响执行；本包无其他外部依赖或脚本改写。
- 结论: 附件程序在 RTL EMU 上实际运行并触发真实运行时 RTL 出队记账缺陷与内部断言，属于有效 issue 与运行时 RTL bug；并非程序、配置、参考模型或环境问题。

## RTL 分析与最小复现

- 最小复现程序为原始归档程序 `case/programs/bin/cross16b_double_deq.bin`；`case/programs/src/cross16b_double_deq.s` 由 BIN 反汇编逐指令重建，无需修改程序即可确定性触发。
- 触发路径与地址（见 `case/programs/disasm/cross16b_double_deq.disasm`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`）:
  - phase1：`0x8000102c..0x8000103c` 执行 5 条 `sd zero,0..32(s0)` 清零，`0x80001040` 执行 `fence`，随后在 `0x8000105e` 执行 `sd t0,12(s0)`（s0=0x80020000，有效地址 0x8002000c，跨 16 字节边界，拆分为 0x80020000 与 0x80020010 两个 16B 块），随后 `0x80001062 lw t1,20(s0)` 与 `0x80001066 bnez` 检查。
  - phase2：`0x8000106c..0x8000107c` 执行 5 条普通清零存储（entry7..entry11，PC 0x8000106c..0x8000107c，均为 8 字节对齐普通存储），`0x80001080 fence`，之后 `0x8000109e sd t0,12(s0)` 再次跨 16 字节存储并 `0x800010a2 ld t1,24(s0)` 检查。本次断言发生在 phase2 开始前的 StoreQueue 出队排水中：entry6 跨 16 字节存储与 entry7 普通存储同周期相关操作触发记账错误。
  - 完整波形显示 cycle 1376..1378 entry6..11 入队（entry6 PC 0x8000105e sq6 cross16Byte=1）；cycle 1389 entry6 拆分出的两个写请求经 `writeSbufferWire_0/1`（vaddr 0x80020000/0x80020010）写入 dataQueue，cycle 1390 两个拆分写请求经 `io_writeToSbuffer_req_0/1` 同周期完成，同时后继普通存储 entry7（PC 0x8000106c，sq7，headCross16B=0）经 `writeSbufferWire_0` fire，使全局 `cross16BDeqReg` 在 cycle 1391 由 1→0 提前清零；cycle 1391 `sbufferFireNum=3`、`io_sqDeqCnt=2`，使 `deqPtr` 于 cycle 1392 由 6/7 推进到 8/9（多推进 1）；`deqCancel` 依次释放 [6,7]（c1391）、[8]（c1392）、[9,10]（c1393）；cycle 1394 `deqPtrExt_0/1=11/12`、`io_sqDeqCnt=2>1` 使 `deqCancel_12=1` 而 `ctrlEntries_12_allocated=0`，触发 `double deq! index: 12`，对应日志 time=1345（VCD cycle 与 guest log time 偏移 49）与 `NewStoreQueue.sv:14106` 断言。
- RTL 缺陷机制（XiangShan 仓库 `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`）:
  - L1088：`private val headCross16B = headCtrlEntry.cross16Byte`。
  - L1140：`private val cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`。该寄存器是全局单个而不是按拆分请求/存储项跟踪；当跨 16 字节存储的两个拆分写请求在 `io.writeToSbuffer` 侧同周期完成的同一周期，`writeSbufferWire(0).fire` 被后继普通存储对触发（其 `headCross16B=0`），使 `cross16BDeqReg` 下一周期提前清零。
  - L1170-L1195：`toSbufferValid` / `unalignStall` 逻辑，产生拆分后写入 dataQueue 的 Sbuffer 写请求并控制背压。
  - L1232-L1255：`private val sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{case p => RegNext(p.fire)}))`；`deqCount`、`io.sqDeqCnt := PopCount(VecInit(deqCount).asUInt)`、`io.deqPtrExtNext := io.deqPtrExt.map(_ + io.sqDeqCnt)`。当 `cross16BDeqReg` 在两个拆分写请求完成的下一周期已被清零，`sbufferFireNum` 走普通路径，把 entry6 两个拆分半部同时 fire 的位模式计为 `3`（二进制 11）、`io_sqDeqCnt=2`，超过该存储应推进的 1 次。
  - L1257：`pipelineConnectFireNum = Mux(headCross16B, Cat(writeSbufferWire.head.fire, 0.U), Cat(writeSbufferWire.map(_.fire)))`，控制前端拆分块写入与 rdata 指针推进。
  - L1574-L1577：`deqCancel = deqPtrExt(j).value === i.U && sqDeqCnt > j.U`，按多计后的 deqPtrExt/sqDeqCnt 逐项取消 ctrlEntries。
  - L1781：`XSError(!ctrlEntries(i).allocated && deqCancel, s"double deq! index: ${i}\n")`（编译后 `NewStoreQueue.sv:14106`），在 cycle 1394 对 i=12 成立（entry12 从未分配）。
  - L1915：`deqPtrExt := deqPtrExtNext`，每周期按 `io.sqDeqCnt` 累加，形成多推进的传播。
- 缺陷定位旁证（仅 commit 历史读取，不用于本次运行）：XiangShan 修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（标题 `fix(StoreQueue): fix cross16B handle of storeQueue (#5855)`）移除全局 `cross16BDeqReg` 与单寄存器 `sbufferFireNum` 记账，改为按每个请求的 `deqPtrMove` 记账并用 `RegNext(dataQueue.io.deqPtrMove)` 驱动 `deqCount`，与上述机制一致；issue 评论也确认 #5855 包含 `cross16b_double_deq.bin` 测试。
- 结论: `is_rtl_bug=true`，根因在 StoreQueue 跨 16 字节存储的拆分出队记账，附件程序为触发该运行时内部 `double deq!` 断言的有效行为入口。

## 波形分析与规范分析

- 波形策略: `wave_policy_version=1`，运行使用 trace-enabled EMU 生成完整波形；派生窗口与事件文本由 `scripts/wave_analyze.py` 使用 wavekit 0.8.3 从完整波形生成，并按 `07-wavekit-instruction-trace` 人工复核 StoreQueue 记账因果链。
- 完整波形: `run/wave_full/cross16b_double_deq-selfcheck.vcd`（259,917,132 字节，SHA256 `3962c101cb982e9d28e72ca1531686a142aae6c4f595a69926d549da603a92f0`，`complete=true`、truncated=false），对应 EMU SHA256 `9b61db827a16fca227fc7f388805ed4b4b1f488b42d3c22db929103103290fbf`；分析/报告完成后清理，记录保留 `purged`/`purged_at`/`purge_reason` 及字节/SHA256；不进入 deliver、manifest 或 SHA256SUMS。
- 派生关键窗口: `run/wave/cross16b_double_deq_window.vcd`（cycles `1270..1395`，time `2540..2790`，43,511 字节，SHA256 `f41851a90dce7d9a06c510a0740abbc05ea732187893d111b4d1c7f817f25643`）、文本事件 `run/wave/text/cross16b_double_deq_events.txt`（65,108 字节，SHA256 `5c5dfcf72715655d115381651a3543cff42305a2162cd73bcd8929133fdbe011`）；清单 `run/wave/wave_manifest.json`；分析 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形发现:
  - 目标 PC `0x8000105e`（反汇编 `8000105e: 00543623 sd t0,12(s0)`）在 rename（cycle 1374）、dispatch（cycle 1375/1376）与 ROB commit（cycles 1382..1386）阶段均观察到完整 PC 命中；ibuffer 以 2 字节粒度编码的半字伪命中 `0x4000082f` 对应 `0x4000082f << 1 = 0x8000105e`，非完整 PC 命中。
  - 人工复核 W5/C8：完整波形 cycles 1389..1394 显示 entry6 跨 16 字节存储拆分出的两个写请求与后继普通存储 entry7 经写端口 0 写入 Sbuffer 同周期发生，使全局 `cross16BDeqReg` 于 cycle 1391 提前清零；`sbufferFireNum=3`、`io_sqDeqCnt=2` 将两个拆分半部各计一次出队信用，`deqPtr` 于 cycle 1392 多推进 1；`deqCancel` 依次释放 [6,7]、[8]、[9,10]，cycle 1394 `deqPtrExt_1.value=12` 且 `io_sqDeqCnt=2>1` 触发 `deqCancel_12=1`，而 entry12 未分配，与日志 time=1345 `double deq! index: 12` 一致（VCD cycle 与 guest log time 偏移 49）。
  - 自动一致性检查 C1-C4 均为 `pass`（reproduced+rtl_bug、目标 PC 解析、反汇编包含目标 PC、波形观察到目标 PC）；C5-C7 因无 trap CSR 更新/无可映射 CSR 值/无 UART RESULT 为 `unknown`；人工补充 C8（StoreQueue 拆分记账完整因果链）为 `pass`，最终 `bug_consistency=consistent`、置信度 `high`、无矛盾项。
- 规范分析: 未进行 RISC-V 规范分析。本案例是内部 StoreQueue 出队记账断言缺陷，不宣称 ISA 规范违例，因此不生成规范分析报告；issue 预期行为已由架构/微架构层面（deqPtr/rdataPtr/cmtPtr 保持合法顺序、每个跨 16 字节存储只推进一次出队）验证。

## 结论

- 复现判定: `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`。
- 缺陷性质: `is_rtl_bug=true`。真实运行时 RTL 缺陷：StoreQueue 跨 16 字节存储拆分期间 `cross16BDeqReg` 被后继普通存储提前清零导致 `sbufferFireNum` 走普通两端口路径（=3）并被 `io_sqDeqCnt=PopCount(...)` 计为 2 次出队信用，deqPtr 多推进 1，逐次 `deqCancel` 释放已分配表项并最终在未分配 entry12 触发 `double deq! index: 12` 内部断言，终止仿真。
- 交付门禁: 精确匹配 EMU（commit/config/cores/trace）已复用，运行成功采集完整波形，波形一致性 `consistent`（high），触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致，四件套程序与重建 BIN 一致，故设置 `deliver=true`。`isolated_rerun.py` 的 `/dev/shm` 包副本复跑与严格校验由 `scripts/finalize_repro.py` 执行并记录于 `validation/reproduce.json` 等验证文件。
- 已知限制:
  - issue 未显式给 NUM_CORES，按 XiangShan emu 默认与共享精确匹配 EMU 构建日志推断 `NUM_CORES=1`，已记录 `required_cores_source=inferred_default`。
  - 共享精确匹配 EMU 以 `EMU_THREADS=0` 构建，issue 构建命令为 `EMU_THREADS=2`；两者均为相同 commit/config/cores 的 trace-enabled VCD EMU，复现结果与 issue 的 1345/1346 guest cycles 断言一致。
  - issue 附件仅提供 raw BIN，无原始 ELF/汇编源；包内 ELF/disasm/src 由 BIN 反汇编逐字节重建，重建 BIN/ELF/disasm 与保留文件逐字节一致，`elf_kind=reconstructed`。
  - issue 运行日志没有 ABORT/instrCnt/cycleCnt 行，per-run `metrics` 为空；`failing_pc=0x8000105e` 来自反汇编与波形追踪（entry6 跨 16 字节存储指令地址），并非日志 ABORT pc。
  - issue 运行命令显式 `--no-diff`，本包未使用 NEMU/Spike 参考模型；复现依赖 RTL 内部 StoreQueue `double deq!` 断言作为显式失败签名，`reference.model=selfcheck`。
  - 仿真启动时打印 `constantin.txt` 缺失警告（`run/runs/cross16b_double_deq-selfcheck/emu.log:2`），不影响模拟执行与确定性断言。
  - 未在修复后 EMU 上对照复跑；修复提交 #5855 仅作 commit 历史旁证记录。
  - 本案例为内部 StoreQueue 出队记账断言缺陷，未进行 RISC-V 规范分析，不宣称 ISA 违例。
  - 完整波形在分析/报告完成后清理，仅保留元数据与派生关键窗口。

产物目录 . · [result.json](../run/result.json)
