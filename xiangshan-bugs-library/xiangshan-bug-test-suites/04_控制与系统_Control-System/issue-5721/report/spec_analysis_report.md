# #5721 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log`；RTL `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1211-1218`、`Debug.scala:80-83`、`DebugLevel.scala:134-148,172-184`

## 规范依据

- 手册版本：RISC-V Debug Specification，v1.0 Official Release，edition_status=`latest_verified`，URL https://docs.riscv.org/reference/debug/v1.0/Sdtrig.html
- 卷/章节：Debug Specification §5.7.12 Match Control Type 6 (mcontrol6, at 0x7a1)
- 页码：手册第 82 页 / PDF 第 87 页（章节标题位于手册第 78 页 / PDF 第 83 页）
- 规范原文：
  > Because chain affects the next trigger, hardware must zero it in writes to mcontrol6 that set dmode to 0 if the next trigger has dmode of 1. In addition hardware should ignore writes to mcontrol6 that set dmode to 1 if the previous trigger has both dmode of 0 and chain of 1. Debuggers must avoid the latter case by checking chain on the previous trigger if they’re writing mcontrol6. Implementations that wish to limit the maximum length of a trigger chain (eg. to meet timing requirements) may do so by zeroing chain in writes to mcontrol6 that would make the chain too long.
- 规范要求：向 mcontrol6 写入 dmode=0 时，如果下一个 trigger 的 dmode=1，硬件必须把 chain 清为 0。

## 行为对比

- Issue/架构期望：在 Debug Mode 中配置 trigger[1].dmode=1 后，M-mode 向 trigger[0].tdata1 写入 `0x6000000000000844`（type=Mcontrol6、dmode=0、chain=1、M=1、EXECUTE=1），读回应为 `0x6000000000000044`（chain=0），且 trigger[1] 的 action=1 execute 断点仍可在 `target_func` 触发。
- 实际 RTL 行为：`run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log` 输出
  `RESULT: t1_tdata1=6800000000001044 t1_tdata2=0000000080000184 t0_tdata1=6000000000000844 t0_tdata2=00000000DEAD0000 chain=0000000000000001 continued=0000000000000001 BUG_REPRODUCED`。
  trigger[0].tdata1 读回仍为 `0x6000000000000844`（chain=1 未清零），且 CPU 从 `target_func` 返回并继续执行（continued=1），说明被链在 trigger[0] 之后的 trigger[1] 断点没有触发。
- 偏差与证据：`NewCSR.scala:1211-1214` 的 `canWriteDmode` 仅检查前一个 trigger（`idx-1`），`Debug.scala:80-83` 的 `newTriggerChainIsLegal` 仅检查链长不超过 `TriggerChainMaxLength`，均未检查下一个 trigger（`idx+1`）的 dmode；因此 `DebugLevel.scala:172-184` 的 `res.CHAIN := this.CHAIN.asBool && chainable` 保留了 chain=1。

## 判定与推理

- 规范使用 `must`，属于强制要求，不是实现定义或可选行为。
- 本实现仅实现了链长限制（规范允许的可选额外约束），缺少规范要求的 forward dmode 检查，导致软件可写入不合规格的 chain 状态并抑制后续 trigger 断点，构成规范违背。
- 替代解释：若 chain=1 使 trigger[1] 与 trigger[0] 形成链式条件，trigger[1] 只在 trigger[0] 也匹配时才触发；trigger[0].tdata2=0xDEAD0000 在 `target_func` 执行时不会匹配，故 trigger[1] 的 execute breakpoint 被合法地抑制，这与运行中 `continued=1` 的行为一致，说明根因确实是缺失的 chain 清零。

## 覆盖范围与未确认项

- 已核对章节：Debug Specification §5.7.12（mcontrol6 chain/dmode 规则，含触发链长度说明）。
- 未核对 / 待确认：未用 OpenOCD 复跑 issue 中完整命令行流程；仅用程序与 JTAG DMI 驱动验证同一 mcontrol6.chain 写行为。其他 trigger 类型（如 itrigger/etrigger）和不同特权/扩展组合未纳入本结论。

## 参考

- https://docs.riscv.org/reference/debug/v1.0/Sdtrig.html
- https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=87
- 程序与运行记录：`case/programs/src/mcontrol6_chain_dmode.s`、`run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log`
