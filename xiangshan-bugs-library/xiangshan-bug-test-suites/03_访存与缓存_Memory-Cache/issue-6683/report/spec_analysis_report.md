# #6683 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`（置信度 `high`）。
- 核心判断：软件只把主存页 `0x80100000` 的 PMA cacheability 设为 `c=0`，实现却将其当作 MMIO，并在 CHI 请求上编码为 `Device`，最终被 memory NCB 拒绝并触发内部断言中止。这违反 RISC-V 特权规范 §3.6.6 关于“缓存性不应改变主存/I/O 分类”和“非缓存访问必须由存储器本身满足”的要求，也偏离 §3.6/§3.6.1 对 PMA 访问结果与主存/I/O 分类的规定。
- 对应运行证据：`run/runs/uncache_pma-selfcheck/emu.log` L8-L15；`run/wave/uncache_pma_window.vcd`；`run/wave/text/uncache_pma_events.txt`；`run/result.json`。
- RTL 依据：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89` 下的 `src/main/scala/xiangshan/backend/fu/PMA.scala:212-219`、`StoreUnit.scala:469-470`、`LoadUnit.scala:1223`、`Top.scala:123-157,521-524`，以及 `coupledL2` `55d8e69c` 的 `MMIOBridge.scala:119,264-268`、`openLLC` `9e6f7820` 的 `NCBParameters.scala:179-193`、`NCBUpstreamRXREQ.scala:1045-1059`。

## 规范依据

### F1 缓存性不应改变主存/I/O 分类

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release。
- 卷/章节：Volume II §3.6.6 Coherence and Cacheability PMAs。
- 页码：手册第 68 页 / PDF 第 75 页。
- 规范原文：
  > The cacheability of a memory region should not affect the software view of the region except for differences reflected in other PMAs, such as main memory versus I/O classification, memory ordering, supported accesses and atomic operations, and coherence.
- 规范要求：cacheability 是独立的 PMA 属性；仅清除 cacheability 不应自行把主存区域重分类为 I/O/Device，也不应导致软件可见的访问能力发生非 PMA 规定的变化。

### F2 非缓存访问必须由存储器本身满足

- 手册版本：同 F1。
- 卷/章节：Volume II §3.6.6 Coherence and Cacheability PMAs。
- 页码：手册第 69 页 / PDF 第 76 页。
- 规范原文：
  > If a PMA indicates non-cacheability, then accesses to that region must be satisfied by the memory itself, not by any caches. For implementations with a cacheability-control mechanism, the situation may arise that a program uncacheably accesses a memory location that is currently cache-resident. In this situation, the cached copy must be ignored.
- 规范要求：PMA 标记为 non-cacheable 后，访问必须由存储器本体满足并忽略当前缓存副本；实现不能因为该属性而中止访问。

### F3 PMA 失败应产生架构可见结果，而非内部断言中止

- 手册版本：同 F1。
- 卷/章节：Volume II §3.6 Physical Memory Attributes。
- 页码：手册第 64 页 / PDF 第 71 页。
- 规范原文：
  > To aid in system debugging, we strongly recommend that, where possible, RISC-V processors precisely trap physical memory accesses that fail PMA checks. Precisely trapped PMA violations manifest as instruction, load, or store access-fault exceptions, distinct from virtual-memory page-fault exceptions. Precise PMA traps might not always be possible, for example, when probing a legacy bus architecture that uses access failures as part of the discovery mechanism. In this case, error responses from peripheral devices will be reported as imprecise bus-error interrupts.
- 规范要求：PMA 失败的首选结果是精确的 instruction/load/store access-fault；若精确捕获不可行，应以 imprecise bus-error 报告。规范并未把“内部断言导致模拟中止”定义为合法的架构结果。

### F4 主存与 I/O 是 PMA 的核心分类

- 手册版本：同 F1。
- 卷/章节：Volume II §3.6.1 Main Memory versus I/O Regions。
- 页码：手册第 65 页 / PDF 第 72 页。
- 规范原文：
  > The most important characterization of a given memory address range is whether it holds regular main memory or I/O devices. Regular main memory is required to have a number of properties, specified below, whereas I/O devices can have a much broader range of attributes.
- 规范要求：`0x80100000` 属于常规主存；仅把 PMA 的 `c` 位设为 0，不应把它变成 I/O/Device 区域。

## 行为对比

- Issue/架构期望：程序在 M-mode 先把 `0x80100000` 页当作可缓存主存访问，再通过 `pmaaddr0=0x200401FF`、`pmacfg0=0x1b` 将该 4 KiB 页设为 `R/W/A_NAPOT` 且 `c=0`，随后执行 `0x800000b0: sd t3,0(s0)`。按规范，该 store 应作为 non-cacheable 主存访问由存储器满足，忽略之前弄脏的缓存行，后续依赖 load/store 与自检应继续完成并打印 `HIT GOOD TRAP`；若平台选择拒绝该访问，则应由架构异常或 imprecise bus-error 报告。
- 实际 RTL 行为：
  - `case/programs/src/uncache_pma.S:29-44` 与 `case/programs/disasm/uncache_pma.disasm:36-41,50-59` 确认 PMA 配置与首个非缓存 store 为 `0x800000b0: sd t3,0(s0)`。
  - 波形 cycles 4458..4477 中 ROB head 持续停在 `0x800000b0`，`commit_w=0`、`commitValid_0=0`，说明该 store 未完成。
  - cycle 4475：memory NCB `uNCB200` 收到 `Addr=0x80100000`、`Opcode=0x1c`（WriteNoSnpPtl）、`MemAttr=0x2`（Device）、`Size=3`（8B）的 CHI 请求。
  - cycle 4476：`uRXREQ` 寄存该请求并置 `debug_IllegalMemAttr=1`、`debug_IllegalMemAttr_Device=1`；`run/runs/uncache_pma-selfcheck/emu.log:8-15` 记录 `Core 0: ABORT at pc = 0x800000cc` 与 `Assertion failed: illegal MemAttr asserted: Device`。
  - RTL 链路上，`PMA.scala:217` 将 `c=0` 设为 `resp.mmio := !cfg.c`；`StoreUnit.scala:469-470` 与 `LoadUnit.scala:1223` 将其传播为 `memBackTypeMM`；`MMIOBridge.scala:264-268` 以 `device = !isBackTypeMM` 生成 CHI Device；`Top.scala:521-524` 只把低 2 GiB 路由到 MMIO NCB，因此 `0x80100000` 仍进入 memory NCB，但携带了该 NCB 默认拒绝的 Device 属性，最终触发 `NCBUpstreamRXREQ.scala:1045-1059` 的断言。
- 偏差与证据：架构要求“仅改变 cacheability 仍保持主存语义、由存储器完成非缓存访问”，实现却把主存请求编码成 I/O/Device 并被 memory NCB 拒绝；软件既未得到正常完成，也未得到 access-fault 或 imprecise bus-error，而是模拟器直接因内部断言中止。

## 判定与推理

- 为什么构成规范违背：§3.6.6 明确区分 cacheability 与 main memory/I/O classification，并规定非缓存访问必须由存储器本体满足；§3.6.1 将主存与 I/O 的分类列为最重要的 PMA 属性。DUT 仅因 `c=0` 就把主存访问编码为 Device 并使访问无法完成，直接违反上述规范要求。§3.6 关于 PMA 失败的精确 trap 是“strongly recommend”，同时允许 imprecise bus-error，因此本分析不把“必须是精确 access-fault”当作唯一违规点；违规点在于 DUT 既未完成合法访问，也未给出任何规范允许的架构异常/中断结果。
- 实现定义与规范边界：RISC-V 手册不规定 XiangShan 的平台特有 PMA CSR 位布局、CHI `MemAttr` 位编码、OpenNCB 的 `acceptMemAttrDevice` 参数，也不要求使用 Device 或 `WriteNoSnpPtl`。这些是实现/互连细节。规范明确的是架构后果：cacheability 不应改变主存/I/O 分类，non-cacheable 主存访问应由存储器完成，PMA 失败应产生架构可见异常或错误，而非内部断言中止。
- 替代解释或反例：若平台真的把 `0x80100000` 定义为 I/O 区域，那么 Device 属性可能合理；但本程序与 issue 均把该地址作为主存页测试，`0x80100000` 也位于 `Top.scala` 的低 2 GiB MMIO 路由之外并路由到 memory NCB。另一个可能的辩解是 cacheability 改变属于平台特有行为，但 §3.6.6 明确将 cacheability 与 main memory/I/O 分类分离，不能仅清除 `c` 位就把主存视为 I/O。放宽 memory NCB 的 `acceptMemAttrDevice` 也只会屏蔽症状，不改变“主存被编码为 I/O/Device”的分类错误。

## 覆盖范围与未确认项

- 已核对章节：Privileged v20260120 §3.6、§3.6.1、§3.6.6。
- 已核对证据：`uncache_pma.bin` 运行日志、关键窗口波形与事件文本、程序源码与反汇编、`run/result.json`、`report/wave_analysis_report.md`，以及对应 RTL/子模块源码行号。
- 未核对 / 待确认：未修改 RTL 并重跑验证修复；未单独触发程序中后续的 misaligned PMA access-fault 分支（该分支在首次非缓存 store 断言前未到达）；未与 Spike/NEMU 做参考模型对比（本次为 `--no-diff`）；未覆盖其他 PMA 配置、地址区域或特权级。

## 参考

- RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
  - §3.6 Physical Memory Attributes：手册第 64 页 / PDF 第 71 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=71>
  - §3.6.1 Main Memory versus I/O Regions：手册第 65 页 / PDF 第 72 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=72>
  - §3.6.6 Coherence and Cacheability PMAs：手册第 68 页 / PDF 第 75 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=75>
  - §3.6.6 Coherence and Cacheability PMAs：手册第 69 页 / PDF 第 76 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=76>
- XiangShan issue #6683：<https://github.com/OpenXiangShan/XiangShan/issues/6683>
- XiangShan RTL `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`：
  - `src/main/scala/xiangshan/backend/fu/PMA.scala:212-219`
  - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:469-470`
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1223`
  - `src/main/scala/top/Top.scala:123-157,521-524`
- 子模块 RTL：
  - `coupledL2` `55d8e69c`：`src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:119,264-268`
  - `openLLC` `9e6f7820`：`openNCB/src/main/scala/openncb/NCBParameters.scala:179-193`、`openNCB/src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:1045-1059`
