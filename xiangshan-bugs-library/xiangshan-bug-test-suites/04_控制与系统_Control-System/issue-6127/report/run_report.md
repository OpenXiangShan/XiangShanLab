# #6127 带程序复现 · reproduced

核心bug:MhpmeventBundle 的 EVENT0..3 是无 WARL/范围约束的 10-bit 可写字段，HPerfCounter 直接用其动态索引 68 项 L2 性能事件 Vec 且无越界保护，CIRCT 将动态索引截断为低 7 位并对越界槽补零，使越界 selector 142 静默别名到槽 14（l2_cache_access_rd）、100/196 等价 noEvent，导致 mhpmcounter 统计到非预期事件。

原始 difftest 判定：`reproduced`（`good_trap`；参考模型为 `selfcheck`，未启用 NEMU/difftest）

RTL 提交 `2acbf327cf7fb514593acc00d4c41117ec499e08` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`
参考模型：selfcheck（无外部参考模型）

候选程序 1 个 · 实际运行 1 次
- `repro_hperf_oob_selector.bin` 反汇编：`case/programs/disasm/repro_hperf_oob_selector.disasm`

## 触发条件合取式

(RTL 提交 2acbf327cf7fb514593acc00d4c41117ec499e08)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (numPCntHc=17)
∧ (L2NBanks=4)
∧ (HPerfMonitor 的 hcEvents 事件表长度=68)
∧ (MhpmeventBundle 的 EVENT0 字段为无 WARL 约束的 10-bit RW 字段)
∧ (HPerfCounter 以 10-bit EVENT0 字段直接动态索引 68 项 PerfEvent Vec)
∧ (mcountinhibit=0)
∧ (执行 csrw mhpmevent27,14)
∧ (执行 csrw mhpmevent28,142)
∧ (执行 csrw mhpmevent29,100)
∧ (执行 csrw mhpmevent30,0)
∧ (执行 csrw mhpmevent31,196)
∧ (mhpmevent27..31 的 EVENT1..3 字段为 0)
∧ (将 mhpmcounter27..31 清零)
∧ (执行 16 次 stride-256 冷缓存行读负载)
∧ (负载访问地址的地址位[7:6]均为 00)
∧ (全部负载访问映射到 L2 bank 0 的 slice 0)
∧ (CoupledL2 事件槽 14 对应 Slice0 l2_cache_access_rd)
∧ (CIRCT 将 10-bit 动态索引截断为低 7 位并对越界索引槽补零)

完整规则：
(RTL 提交 2acbf327cf7fb514593acc00d4c41117ec499e08) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (numPCntHc=17) ∧ (L2NBanks=4) ∧ (HPerfMonitor 的 hcEvents 事件表长度=68) ∧ (MhpmeventBundle 的 EVENT0 字段为无 WARL 约束的 10-bit RW 字段) ∧ (HPerfCounter 以 10-bit EVENT0 字段直接动态索引 68 项 PerfEvent Vec) ∧ (mcountinhibit=0) ∧ (执行 csrw mhpmevent27,14) ∧ (执行 csrw mhpmevent28,142) ∧ (执行 csrw mhpmevent29,100) ∧ (执行 csrw mhpmevent30,0) ∧ (执行 csrw mhpmevent31,196) ∧ (mhpmevent27..31 的 EVENT1..3 字段为 0) ∧ (将 mhpmcounter27..31 清零) ∧ (执行 16 次 stride-256 冷缓存行读负载) ∧ (负载访问地址的地址位[7:6]均为 00) ∧ (全部负载访问映射到 L2 bank 0 的 slice 0) ∧ (CoupledL2 事件槽 14 对应 Slice0 l2_cache_access_rd) ∧ (CIRCT 将 10-bit 动态索引截断为低 7 位并对越界索引槽补零) ⇒ 越界 selector 142 静默别名到槽 14 使 mhpmcounter28 与合法 selector 14 的 mhpmcounter27 同为 0x14，越界 selector 100/196 等价 noEvent 使 mhpmcounter29/31 为 0，mhpmevent 回读保留写入值且不触发异常；issue 期望越界 selector 应以明确且文档化的方式处理而不是静默别名

## 输入与程序审查

- 原始 issue `case/issue.json`：标题为 HPerfCounter out-of-bounds dynamic index: CSR-writable event selector beyond range counts the wrong event；作者 LeeHaofeng；状态 open；label `type: bug/reported`、`module: unknown`；描述声明由静态分析工具发现，未提供运行日志、`rtl_commit` 或原始程序/附件。
- 输入目录 `case/attachments/original_input/` 仅含原始 `description.md` 与 `metadata.json`，无可运行 BIN/ELF，因此按 issue 描述构造最小裸机自检程序 `repro_hperf_oob_selector`。
- 构造程序四件套：`case/programs/bin/repro_hperf_oob_selector.bin`（8376 字节）、`case/programs/elf/repro_hperf_oob_selector.elf`（14808 字节，`elf_kind=reconstructed`）、`case/programs/disasm/repro_hperf_oob_selector.disasm`、`case/programs/src/repro_hperf_oob_selector.s`，链接脚本与编译脚本为 `case/programs/src/link.ld`、`case/programs/src/build.sh`；SHA256 与重建记录见 `case/programs/programs.json`。
- 回编译验证：在全新临时目录执行 `bash case/programs/src/build.sh <output-dir>`（xPack GCC 15.2.0，`-march=rv64gcv -mabi=lp64d`），重建 BIN 与保留 BIN 及 ELF/反汇编逐字节一致（`cmp -s`，SHA256 相同）。
- 程序自检逻辑：写 `mhpmevent27..31` 的 EVENT0 selector 为 `14`（合法 Slice0 `l2_cache_access_rd`）、`142`（128+14，越界）、`100`（68..127，越界）、`0`（noEvent）、`196`（128+68，越界），回读 CSR 后清零 `mhpmcounter27..31`，执行相同 16 次 stride-256 冷缓存行读负载及延迟循环，读取五个计数器并输出 RESULT 行；通过平台 good-trap 指令 `0x0005006b` 终止。

## RTL 分析与最小复现

RTL 分析基于精确匹配 EMU 的提交 `2acbf327cf7fb514593acc00d4c41117ec499e08` 与对应子模块提交：

- `src/main/scala/utility/HardwarePerfMonitor.scala:46-55`（子模块 utility `fcb82239ad34510a22de26452a872ad7779fdcb4`）：`HPerfCounter` 的 `io.hpm_event: UInt(64.W)` 直接截取低 40 位并以 10-bit 字段动态索引 `events_sets: Vec(numPCnt, PerfEvent)`：`events_incr_0 = RegNext(io.events_sets(io.hpm_event(9,0)))`、`_1` 取 `(19,10)`、`_2` 取 `(29,20)`、`_3` 取 `(39,30)`，没有范围检查或合法值约束。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:775-789`：`MhpmeventBundle` 的 EVENT0..3 为普通 `RW(9,0)`/`RW(19,10)`/`RW(29,20)`/`RW(39,30)`，未声明 WARL legalValues；`MachineLevel.scala:203-211` 实现 `mhpmevents` 索引 `3 to 0x1F`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1286-1297`：将 `mhpmevents.slice(24, 29)` 的 rdata 送入 `HPerfMonitor`；`hcEvents` 长度为 `numPCntHc * coreParams.L2NBanks`，`hpmHc = HPerfMonitor(csrevents, hcEvents)` 后再与前端/后端/LSU 事件合并。
- 配置规模：`src/main/scala/top/Configs.scala:460-465` 的 DefaultConfig 指定 `L2CacheConfig(... banks=4 ...)`，`L2CacheConfig`（`Configs.scala:278-331`）设置 `L2NBanks=banks=4`；`Parameters.scala:892` 定义 `numPCntHc = 17`，故 `HPerfMonitor` 事件 Vec 共 `17*4 = 68` 项。`L2Top.scala:133` 的 `BankBinder(coreParams.L2NBanks, 64)` 按地址位 `[7:6]` 选 bank；rocket-chip `46f1efefa1ff431bffe3262e4830bc50316842f4` `tilelink/BankBinder.scala:72-74` 对 4 bank/粒度 64 生成 mask `0xC0`，因此 stride-256 负载全部映射到 bank/slice 0。
- 事件槽布局：`coupledL2@b2b1701aa83959d94043e2d05a5fae512e388f5a` 的 `CoupledL2.scala:494-497` 构造以 slot 0 为 noEvent 的 perfEvents；`tl2tl/Slice.scala:221`、`tl2tl/MSHRCtl.scala:248-253`（4 事件）、`tl2tl/MainPipe.scala:762-777`（13 事件）填充 slice 事件，其中 slice 局部索引 13 为 `l2_cache_access_rd`，对应全局槽 `1 + 17*0 + 13 = 14`。
- 触发机制：Chisel/CIRCT 对动态 Vec 索引按索引宽度截断并补齐越界槽为全零。10-bit selector 使用低 7 位：写入 `142 = 128 + 14` 后实际读取槽 `14`，与合法 selector `14` 计数相同；`100` 位于 68..127，低 7 位仍为 100 但越界，结果补零；`196 = 128 + 68`，低 7 位为 68（越界），结果补零。即越界 selector 既会静默别名到合法事件，也会等价 noEvent，而 CSR 回读保留原写入值，软件无法察觉。
- 最小复现构造：`case/programs/src/repro_hperf_oob_selector.s`，编译命令 `bash case/programs/src/build.sh <output-dir>`；目标运行命令见下节，反汇编目标 PC `0x800000d8` 为 `b1c02773 csrrs x14,mhpmcounter28,x0`。

## 运行结果

- 运行命令（包内相对路径）：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 -i case/programs/bin/repro_hperf_oob_selector.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/repro_hperf_oob_selector.bin-selfcheck.vcd`
- `repro_hperf_oob_selector.bin`（constructed-bin，origin `constructed:case/programs/src/repro_hperf_oob_selector.s`）× selfcheck → `good_trap`（退出码 0，耗时 374.648 秒，`timed_out=false`）
  - 运行日志 `run/runs/repro_hperf_oob_selector.bin-selfcheck/emu.log` 第 5 行：`Core  0's Commit SHA is: 2acbf327cf, dirty: 0`
  - 第 8 行：`RESULT: RB27=000000000000000e RB28=000000000000008e RB29=0000000000000064 RB30=0000000000000000 RB31=00000000000000c4 C27=0000000000000014 C28=0000000000000014 C29=0000000000000000 C30=0000000000000000 C31=0000000000000000 ALIAS=1 NOEVENT_ZERO=1 READBACK_OK=1 TRAP=0000000000000000 TRAPCNT=0000000000000000 STATUS=ALIAS_REPRODUCED`
  - 第 29830 行：`[PERF ][time=               23719] SimTop.cpu.l_soc.core_with_l2.l2top.inner.Core 0: HIT GOOD TRAP at pc = 0x80000294`；第 29831 行：`Core-0 instrCnt = 4,062, cycleCnt = 23,714, IPC = 0.171291`
  - 对照结果：合法 selector 14 的 mhpmcounter27 与越界 selector 142 的 mhpmcounter28 均为 `0x14`（20），越界 selector 100/196 与 noEvent selector 0 的计数器均为 0，且五次 mhpmevent 回读均等于写入值、未触发异常；自检期望匹配（`selfcheck.matches_expected=true`）。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 RTL commit/config/cores 的 RTL EMU 上由程序实际触发，CSR 可写越界 selector 未按 WARL/文档化方式处理，而是经动态索引截断静默别名到无关事件或等价 noEvent，与 issue 描述的缺陷机制及架构影响一致）
- Issue 期望：对超出范围的事件选择器应有明确且文档化的处理，而不是静默错误计数/别名到其他事件。
- 实际观察：越界 selector 142 与合法 selector 14 计数完全相同（均为 20），越界 selector 100/196 等同于 noEvent（均为 0），CSR 回读保持写入的原始越界值。
- 理由：回读与合法/越界对照排除程序写入失败或负载未触发计数；结果与 `HardwarePerfMonitor` 10-bit 动态索引 68 项 Vec 的 CIRCT 低 7 位截断与越界补零语义严格对应；issue 明确指出期望行为不是静默别名。
- 替代解释：已排除程序错误（READBACK_OK=1、合法 selector 14 得到非零计数 20、noEvent 为 0）；也排除环境/配置不匹配（EMU 内嵌 commit marker `2acbf327cf, dirty: 0`，build.log 记录 DefaultConfig、1 core、trace 开启，SHA256 校验一致）。
  - 证据：`run/runs/repro_hperf_oob_selector.bin-selfcheck/emu.log`、`run/runs/repro_hperf_oob_selector.bin-selfcheck/result.json`、`run/result.json:ai_triage`。

## RISC-V 规范分析

已按最新验证的官方手册 v20260120（Privileged Volume II）核对：

- §3.1.10 Hardware Performance Monitor（印刷第 46 页 / PDF 第 53 页）：`mhpmevent3-mhpmevent31` 是 64-bit WARL 寄存器，控制对应计数器递增事件；事件含义由平台定义，event 0 为 “no event”；计数器可以合法实现为只读 0。
- §2.3.3 WARL（印刷第 25 页 / PDF 第 32 页）：写不支持的值不触发异常，读取返回值可以是任意合法值但应确定性依赖非法写入值与 hart 架构状态。
- §14.1 Count Overflow Control（印刷第 148 页 / PDF 第 155 页）：`mhpmevent` CSR 选择/控制计数，规范未标准化其内部字段。
- 综合判定：`implementation_defined`（高置信度）；事件选择器具体合法值/越界行为未由规范强制规定，观察到的事件 0 noEvent 行为合规。因此该问题属于实现未提供合理、文档化的越界选择器处理而导致静默别名，而非违反规范强制条款；完整引用与判定见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形在运行期间捕获于 `run/wave_full/repro_hperf_oob_selector.bin-selfcheck.vcd`（4,756,968,146 字节，SHA256 `590152a7d131fe42e5512925b84bfa3305b64734cda472179a12c3a75cd32c52`，`complete=true`，`truncated=false`），使用 wavekit 0.8.3 在 `report/wave_analysis.json` / `report/wave_analysis_report.md` 完成分析后已按策略清理，仅在 `run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 保留路径、字节数、SHA256、`complete`、`purged=true`、`purged_at`、`purge_reason=wave_analysis_report_written` 元数据，完整波形不进入交付包。
- 关键窗口波形 `run/wave/repro_hperf_oob_selector.bin-selfcheck_window.vcd`（cycles `8380..9420`，113,330 字节，SHA256 `b240be73f1a7f0b0d9130d39b1959ffbfad4209e195c7c3beb2bd3279b1029d6`）与事件文本 `run/wave/text/repro_hperf_oob_selector.bin-selfcheck_events.txt` 随包交付，清单见 `run/wave/wave_manifest.json`。
- 一致性判定：`bug_consistency.verdict = consistent`，置信度 `high`（1 个 run）。目标 PC `0x800000d8` 与反汇编 `csrrs x14,mhpmcounter28,x0` 对应，波形中在 16 个 rob_commit 事件观察到该 PC（如 cycle 8530 的 `io_commits_info_1_debug_pc`）；UART 输出周期 23769 完整包含运行日志 RESULT 行（C27=C28=0x14、C29=C30=C31=0、ALIAS=1、NOEVENT_ZERO=1、STATUS=ALIAS_REPRODUCED）；C5 trap CSR 核对与 C6 issue 日志 CSR 映射因本程序无陷阱且 issue 无原始日志而标为 unknown，未发现矛盾。

## 结论

`reproduced`（`reproduced=true`、`is_rtl_bug=true`、`deliver=true`）。在精确匹配 RTL commit `2acbf327cf7fb514593acc00d4c41117ec499e08`、DefaultConfig、1 core 的 trace-enabled RTL EMU 上构造并实际运行最小自检程序，确认 mhpmevent 越界事件选择器经动态索引截断静默别名到合法事件或等价 noEvent 的运行时 RTL 缺陷；波形分析与规范分析完成且波形一致性为 `consistent`。仍需注意 RTL commit 系按 issue 创建日期与共享 exact_verified_reuse EMU 内嵌 marker 推断、配置/核数为推断值、构造程序/重建 ELF 及 selfcheck 无外部参考模型等限制，详见 `README.md` 与 `run/result.json:warnings`。

产物目录 `.` · [result.json](run/result.json)
