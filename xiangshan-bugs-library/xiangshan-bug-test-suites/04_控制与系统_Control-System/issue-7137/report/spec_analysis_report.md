# #7137 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log` L1（`RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED`）；RTL 提交 `015cc225bb165353b4deab0673ba0fbfe4643587` 中 `src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249`、`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala`（`BaseTriggerIO.fromLoadStore.vaddr: UInt(VAddrBits.W)`、`MemTrigger.highBitsEq`）、`src/main/scala/xiangshan/mem/ls/LoadUnit.scala:1158`

## 规范依据

- 手册版本：The RISC-V Debug Specification, edition `v1.0`（`edition_status: latest_verified`；`https://docs.riscv.org/reference/debug/` 在线跳转到 `v1.0`，PDF 取自 `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`）。`/xs-riscv-manual` 覆盖 ISA 卷（v20260120），不含 Debug Specification，因此本次规范核验直接使用官方最新 Debug Specification v1.0 PDF
- 卷/章节：RISC-V Debug Specification v1.0 §5.7.12 Match Control Type 6 (mcontrol6, at 0x7a1)
- 页码：手册第 78 页 / PDF 第 83 页（章节标题）、手册第 80 页 / PDF 第 85 页（`select` 字段）、手册第 83 页 / PDF 第 88 页（`match` 字段与 XLEN 比较规则）；另 §5.7.3 Trigger Data 2 (tdata2, at 0x7a2)，手册第 68 页 / PDF 第 73 页
- 规范原文（§5.7.12 match，印刷页 83 / PDF 页 88）：
  > 0 (equal): Matches when any compare value equals tdata2.  
  > 2 (ge): Matches when any compare value is greater than (unsigned) or equal to tdata2.  
  > 3 (lt): Matches when any compare value is less than (unsigned) tdata2.  
  > All comparisons only look at the lower XLEN (in the current mode) bits of the compare values and of tdata2.
- 规范原文（§5.7.12 select，印刷页 80 / PDF 页 85）：
  > select: This bit determines the contents of the XLEN-bit compare values.  
  > 0 (address): There is at least one compare value and it contains the lowest virtual address of the access.
- 规范要求：RV64 下 mcontrol6 地址匹配（select=0）的比较值是完整的 XLEN=64 位虚拟地址，`match=2 (ge)`/`match=3 (lt)` 是对 64 位无符号值的 `>=`/`<` 比较，`match=0 (equal)` 是对 64 位值的相等比较；`tdata2` 是 `XLEN-1:0` 的 64 位比较值（§5.7.3，印刷页 68 / PDF 页 73）。

## 行为对比

- Issue/架构期望：探针 load 的有效地址为 `0x80001000`。在 M 态、mcontrol6 `M=1`、`LOAD=1`、`action=0 (breakpoint exception)`、`mstatus.MIE=1` 下：
  - T0 `match=equal, tdata2=0x0000000080001000` → 应触发断点异常（结果 1）；
  - T1 `match=ge, tdata2=0x0004000000000000`（即 2^50）→ `0x80001000 < 2^50`，不应触发（结果 0）；
  - T2 `match=lt, tdata2=0x0004000000000000` → `0x80001000 < 2^50`，应触发（结果 1）；
  - T3 `match=equal, tdata2=0x00f0000080001000` → 与 `0x80001000` 不等，不应触发（结果 0）。
- 实际 RTL 行为：运行日志 `run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log` L1 输出 `RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED`，即 T1 偷触发、T2 漏触发、T3 因 50 位别名偷触发；终态 `HIT GOOD TRAP at pc = 0x80000640`，`Core  0's Commit SHA is: 015cc225bb, dirty: 0`，`instrCnt = 1,067, cycleCnt = 12,096`。
- 偏差与证据：RTL 中 `TriggerCmp`（`backend/fu/util/Trigger.scala:239-249`）只比较 `data(VAddrBits-1,0)` 与 `tdata(VAddrBits-1,0)`（`VAddrBits=50`）；`BaseTriggerIO.fromLoadStore.vaddr`/`toLoadStore.triggerVaddr` 为 `UInt(VAddrBits.W)`，`LoadUnit.scala:1158` 将 TLB 的 `triggerVa`（`MMUBundle.scala:612` 为 `UInt(XLEN.W)`）送入 50 位端口；`Debug.scala` 的 `highBitsEq`、`DcacheLineBitsEq` 也在 `VAddrBits` 宽度上切片。由此 `tdata2=2^50` 被截成 0（T1/T2 反相），`tdata2=0x00f0000080001000` 被截成 `0x80001000`（T3 别名）。该 50 位截断同时丢弃了地址高 14 位，违反 select=0 比较值为 XLEN 位地址的要求。

## 判定与推理

- 为什么构成规范违背：规范明确要求 EQ/GE/LT 对比较值与 `tdata2` 的低 XLEN 位（RV64 为 64 位）进行比较，而 DUT 在接口与比较器两处把宽度缩到 `VAddrBits=50`，导致架构可见的断点异常错误触发（T1、T3）和错误遗漏（T2）。这是直接可观测的运行时行为差异，不是实现定义或未规定行为。
- 是否属于实现定义、未规定、扩展或 draft 行为：否。`match=0/2/3` 的含义和 XLEN 比较规则是 v1.0 正式版明文规定；issue 所述 `VAddrBits=50` 截断属于实现缺陷，不是允许的 WARL 让步。
- 替代解释或反例：已用 T0 对照排除“触发功能本身未启用/配置无效”等解释（T0=1 证明 M 态 mcontrol6 地址匹配与断点异常路径正常）；T1/T2 使用同一 `tdata2` 的互补 GE/LT，T3 与 T0 构成同低 50 位别名对照，直接指向 50 位截断这一根因。

## 覆盖范围与未确认项

- 已核对章节：Debug Specification v1.0 §5.7.12（select、match 字段与 XLEN 比较规则、章节标题/字段布局）、§5.7.3（tdata2 为 XLEN 位读/写字段）。
- 未核对 / 待确认：issue 还提到 PC/execute 触发与向量 `highBitsEq` 的 46 位 vs 60 位问题，本程序只覆盖标量 load 地址匹配；未使用外部 Spike/NEMU 参考模型；未覆盖 NAPOT、数据匹配（select=1）、chain 与其他触发类型；程序在 M 态而非 issue 的 S 态/s=1 配置下运行（原因见 `report/run_report.md`）。

## 参考

- RISC-V Debug Specification v1.0 PDF：`https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`（§5.7.12 PDF p83/p85/p88；§5.7.3 PDF p73）
- 在线入口：`https://docs.riscv.org/reference/debug/`（重定向到 `v1.0`）
- 本地证据：`case/programs/src/repro_mcontrol6_width.s`、`case/programs/disasm/repro_mcontrol6_width.disasm`、`run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
