# #6127 RISC-V 规范分析

## 结论摘要

- 规范判定：`implementation_defined`
- 置信度：`high`
- 手册版本：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture，v20260120 Official Release（`latest_verified`）
- 对应运行证据：`run/runs/repro_hperf_oob_selector.bin-selfcheck/emu.log:5,8,29830-29831`；RTL commit `2acbf327cf7fb514593acc00d4c41117ec499e08`

总体结论：RISC-V 特权规范把 `mhpmevent3..31` 定义为 WARL 事件选择 CSR，但把非零 event 编码及各字段布局交给平台定义；规范未规定越界 selector 必须触发异常、钳位或映射到固定事件。本次观察到的越界 selector 静默别名/补零属于实现定义行为，与 issue 期望的“明确、文档化的行为而非静默别名”不符，属于真实 RTL 实现缺陷（`is_rtl_bug=true`），但不应归类为直接的 ISA 规范违背。

## 规范依据

### F1：Volume II §3.1.10 Hardware Performance Monitor

- 手册版本：v20260120 Official Release（`latest_verified`）
- 卷/章节：Volume II §3.1.10 Hardware Performance Monitor
- 页码：手册第 46 页 / PDF 第 53 页
- 规范原文：
  > The hardware performance monitor includes 29 additional 64-bit event counters, mhpmcounter3-mhpmcounter31. The event selector CSRs, mhpmevent3-mhpmevent31, are 64-bit WARL registers that control which event causes the corresponding counter to increment. The meaning of these events is defined by the platform, but event 0 is defined to mean "no event." All counters should be implemented, but a legal implementation is to make both the counter and its corresponding event selector be read-only 0.
- 规范要求：`mhpmevent3..mhpmevent31` 是控制对应 `mhpmcounter3..mhpmcounter31` 递增事件的 64-bit WARL CSR；各 event 的语义由平台定义，仅 event 0 被定义为 “no event”；合法实现也可将计数器及其 selector 做成只读 0。

### F2：Volume II §2.3.3 Write Any Values, Reads Legal Values (WARL)

- 卷/章节：Volume II §2.3.3 Write Any Values, Reads Legal Values (WARL)
- 页码：手册第 25 页 / PDF 第 32 页
- 规范原文：
  > Implementations will not raise an exception on writes of unsupported values to a WARL field. Implementations can return any legal value on the read of a WARL field when the last write was of an illegal value, but the legal value returned should deterministically depend on the illegal written value and the architectural state of the hart.
- 规范要求：向 WARL 字段写入不支持的值不得触发异常；读取应返回合法值，且该值确定性地依赖写入值与 hart 架构状态。

### F3：Volume II §14.1 Count Overflow Control

- 卷/章节：Volume II §14.1 Count Overflow Control（Sscofpmf）
- 页码：手册第 148 页 / PDF 第 155 页
- 规范原文：
  > The current Privileged specification defines mhpmevent CSRs to select and control event counting by the associated hpmcounter CSRs, but provides no standardization of any fields within these CSRs.
- 规范要求：`mhpmevent` 用于选择与控制事件计数，但规范未标准化 CSR 内任何字段布局；`Sscofpmf` 仅增加溢出与特权过滤位。

### F4：Volume II §3.1.10 Hardware Performance Monitor（event 0）

- 页码：手册第 46 页 / PDF 第 53 页
- 规范原文：
  > The meaning of these events is defined by the platform, but event 0 is defined to mean "no event."
- 规范要求：event selector 值 0 表示 “no event”，对应计数器不得递增。

## 行为对比

- Issue/架构期望：写入越界（≥ `numPCnt`，本配置下为 68）`mhpmevent` EVENT selector 时，硬件应以明确、文档化的方式处理，而不是静默别名到无关事件槽位；合法 selector 14 对应 `Slice0_l2_cache_access_rd`，应只由 `mhpmevent27`/`mhpmcounter27` 统计。
- 实际 RTL 行为：在 `2acbf327cf7fb514593acc00d4c41117ec499e08` DefaultConfig 1-core EMU 上，程序写入 `mhpmevent27..31` = 14,142,100,0,196，读回完全一致（`READBACK_OK=1`）。16 次 stride-256 冷读后 `mhpmcounter27=20`、`mhpmcounter28=20`、`mhpmcounter29=0`、`mhpmcounter30=0`、`mhpmcounter31=0`，输出 `ALIAS=1 NOEVENT_ZERO=1 TRAP=0 TRAPCNT=0 STATUS=ALIAS_REPRODUCED`，最终 `HIT GOOD TRAP at pc = 0x80000294`（`instrCnt=4062`，`cycleCnt=23714`）。
- 偏差与证据：`utility@fcb82239ad34510a22de26452a872ad7779fdcb4` 的 `src/main/scala/utility/HardwarePerfMonitor.scala:46-55` 直接用 10-bit `io.hpm_event` 切片索引 `Vec(numPCnt)`；`MachineLevel.scala:775-789` 的 `MhpmeventBundle` 将 `EVENT0..3` 定义为无 `WARL/legalValues` 约束的普通 RW；`NewCSR.scala:1286-1297` 以 `mhpmevents.slice(24,29)` 驱动 `HPerfMonitor`，其事件 Vec 来自 L2 的 `numPCntHc * L2NBanks = 17 * 4 = 68` 项。CIRCT 动态索引把 10-bit 索引截断为低 7 位并对越界槽补 0，因此 142(`0x08e = 128+14`) 别名到槽 14，100（68..127）被补零，196(`0x0c4 = 128+68`) 落到越界槽 68 被补零。
- event 0 对照：`mhpmevent30=0` 时 `mhpmcounter30=0`，符合 event 0 = no event。100/196 也得到 0 并非因为它们是 event 0，而是动态索引越界补零的实现副产物。

## 判定与推理

- 为什么不是直接规范违背：§3.1.10 与 §14.1 明确将非零 event 语义及 `mhpmevent` 字段布局交由平台定义；§2.3.3 仅要求 WARL 写入不触发异常、读取确定性返回合法值。DUT 对 14/142/100/0/196 均未触发异常且读回确定，规范没有强制要求越界 selector 必须钳位为 0 或触发异常。
- 为什么仍构成真实 RTL 缺陷：issue 的预期行为要求越界 selector 不得静默别名到无关事件槽位。RTL 接受全部 10-bit 写入却用未做范围检查的动态索引进入 68 项 Vec，导致软件可控的 CSR 位段直接引发越界索引截断/补零与事件误计数，这是实现层面的明确缺陷，而不是规范允许的良性行为。
- 是否属于实现定义/未规定：是。非零 event 编码和越界处理均属平台/实现定义；报告按 `implementation_defined` 记录，不将其宣称为 ISA 规范违背。
- 替代解释与反例：已通过合法 selector 14 得到非零计数、selector 0 得到 0、五个 selector 读回与写入一致，排除程序未写入或计数器被抑制；别名结果与 CIRCT 动态索引截断/补零语义及 68 项 Vec 容量严格对应，排除偶然计数。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.10 (p46/PDF53)、§2.3.3 (p25/PDF32)、§14.1 (p148/PDF155)。
- 未核对 / 待确认：未运行完整指令集合规套件；未穷举 0..1023 全部 selector；未在其他 CONFIG/核数下验证；未核对平台对非标准 EVENT 编码的独立文档。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=53
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=32
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=155
- https://github.com/OpenXiangShan/XiangShan/issues/6127
- RTL 证据：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:775-789`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1286-1297` @ `2acbf327cf7fb514593acc00d4c41117ec499e08`；`utility@fcb82239ad34510a22de26452a872ad7779fdcb4:src/main/scala/utility/HardwarePerfMonitor.scala:46-55`
