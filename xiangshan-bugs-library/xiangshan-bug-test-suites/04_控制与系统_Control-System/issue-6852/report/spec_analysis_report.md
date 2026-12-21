# #6852 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/instret-selfcheck/emu.log:3-8,27870,27873-27874`、`case/programs/disasm/instret.disasm`、`report/wave_analysis.json`

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，`v20260120 Official Release`（`latest_verified`，<https://docs.riscv.org/reference/isa/v20260120/>）
- 卷/章节：Volume I §6.1 CSR Instructions；§6.1.1 CSR Access Ordering
- 页码：§6.1 印刷页 49 / PDF 页 68；§6.1.1 印刷页 49 / PDF 页 68
- 规范原文：
  > Some CSRs, such as the instructions-retired counter, instret, may be modified as side effects of instruction execution. In these cases, if a CSR access instruction reads a CSR, it reads the value prior to the execution of the instruction.

  > In particular, unless specified otherwise, a CSR access is performed after the execution of any prior instructions in program order whose behavior modifies or is modified by the CSR state and before the execution of any subsequent instructions in program order whose behavior modifies or is modified by the CSR state. Furthermore, an explicit CSR read returns the CSR state before the execution of the instruction.
- 规范要求：`instret/minstret` 会由更老指令的执行副作用更新；显式 CSR 读必须排在所有可能修改该 CSR 的更老指令之后，并返回本指令执行前的值。因此两次 `csrr` 之间若有 8 条更老指令，差值必须恰好为 9。

## 行为对比

- Issue/架构期望：A-E 五组测试的每一次差值都应为 `0x9`；`instret` 与 `minstret`、独立 ALU、依赖乘链、load-use 链和 divide 链都不应影响顺序语义。
- 实际 RTL 行为：在精确匹配 commit `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`instret.bin` 输出 A/B `0x5 0x0 0x0 0x0`、C `0x5 0x5 0x0 0x22`、D/E 全 `0`，全部偏离 `0x9`；程序打印 `FAIL` 并以 `HIT BAD TRAP at pc=0x80000180` 结束（`instrCnt=4648`、`cycleCnt=26499`）。
- 偏差与证据：`CSROoORead.scala:10-38` 的 `waitForwardInOrderCsrReadList` 没有 `instret/minstret`，`Rename.scala:290-297` 对不在列表中的 CSRR 不设置 `waitForward/blockBackward`，所以计数器读可能越过更老指令。波形在 cycles `26548..26554` 的 `rob_commit` 观察到最终 bad-trap PC `0x80000180`，与日志和反汇编一致；但内部计数器 CSR 总线未采样。

## 判定与推理

- 为什么构成规范违背：§6.1 与 §6.1.1 同时要求计数器读看到更老指令的退休更新并保持 CSR 访问顺序；实际差值 0、5、34 等证明至少一次读取发生在更老指令完成之前。这不是 `cycle`/`time` 这类读取时刻可未指定的计数器：`instret/minstret` 被定义必须精确统计已退休指令，程序对同一 8 条指令序列的重复读取稳定失败。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。`instret/minstret` 的顺序和读取值由已批准规范明确约束；即使 `mcycle`/`time` 的采样时刻可以放宽，也不适用于本 case 的退休指令计数器。
- 替代解释或反例：若问题来自测试程序或环境，A-E 应在不同依赖形状下表现一致地正确；实际五组均失败，且 RTL 列表恰好缺少这两个计数器，`Rename` 路径恰好解除等待。未发现可解释该差值的程序或参考模型问题。

## 覆盖范围与未确认项

- 已核对章节：Volume I §6.1 与 §6.1.1（`v20260120 Official Release`，印刷页 49 / PDF 页 68）。
- 未核对 / 待确认：HPM/event counter 变体未单独运行；未重新运行附件 Sail 模拟器；波形未采样内部 `instret/minstret` CSR 总线，trap CSR 更新也未读取到；未运行完整架构合规测试套件，未在修复后的 RTL 上回归。

## 参考

- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=68>
- `run/runs/instret-selfcheck/emu.log`
- `case/programs/disasm/instret.disasm`
- `report/wave_analysis.json`
- <https://github.com/OpenXiangShan/XiangShan/issues/6852>
