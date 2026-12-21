# #6502 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log`（cycle limit，`instrCnt=220`，`cycleCnt=12,000`），以及 `report/wave_analysis.json` 的 W2/W3/W5/W6/C6/C7
- 核心结论：`mnstatus.NMIE=0` 的 unexpected-trap/critical-error 规则只适用于 **M-mode** 中发生的 trap，或将要进入 M-mode 的 trap；S-mode 的 delegated `ecall` 不在该规则内。XiangShan 在 `trapEntryHSEvent` 与 `criticalErrors` 中无条件使用 `NMIE`，导致 S-mode delegated 异常被错误升级为 critical error 并冻结 ROB。

## 规范依据

### F1：NMIE=0 的 unexpected trap 限定于 M-mode

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`
- 卷/章节：Volume II §3.1.6.2 Double Trap Control in mstatus Register
- 页码：手册第 33 页 / PDF 第 40 页
- 规范原文：
  > However, a trap that occurs when executing in M-mode with mnstatus.NMIE set to 0 is an unexpected trap.
- 规范要求：NMIE=0 触发 unexpected trap / critical error 的条件限定为“executing in M-mode”；S-mode 中同步异常的 delegated 处理不属于该条件。

### F2：delegated trap 必须进入 S-mode trap handler 并更新 scause/sepc

- 手册版本：同上
- 卷/章节：Volume II §3.1.8 Machine Trap Delegation (medeleg and mideleg) Registers
- 页码：手册第 42 页 / PDF 第 49 页
- 规范原文：
  > In harts with S-mode, the medeleg and mideleg registers must exist, and setting a bit in medeleg or mideleg will delegate the corresponding trap, when occurring in S-mode or U-mode, to the S-mode trap handler.
  >
  > When a trap is delegated to S-mode, the scause register is written with the trap cause; the sepc register is written with the virtual address of the instruction that took the trap;
- 规范要求：`medeleg[9]=1` 时，S-mode 的 `ecall`（exception code 9，见 §3.1.15，手册第 50 页 / PDF 第 57 页）必须交给 S-mode trap handler，并写入 `scause=0x9`、`sepc=0x800000e4`。

### F3：NMIE=0 仅关闭非屏蔽中断

- 手册版本：同上
- 卷/章节：Volume II §8.3 RNMI CSRs
- 页码：手册第 92 页 / PDF 第 99 页
- 规范原文：
  > When NMIE=1, non-maskable interrupts are enabled. When NMIE=0, all interrupts are disabled.
- 规范要求：NMIE 是全局中断使能；规范未把 S-mode 的同步委托异常变成 critical error。

### F4：NMIE=0 的异常特殊处理限定于 M-mode

- 手册版本：同上
- 卷/章节：Volume II §8.5 RNMI Operation
- 页码：手册第 93 页 / PDF 第 100 页
- 规范原文：
  > If the hart encounters an exception while executing in M-mode with the mnstatus.NMIE bit clear, the actions taken are the same as if the exception had occurred while mnstatus.NMIE were set, except that the program counter is set to the RNMI exception trap handler address.
- 规范要求：即便在 M-mode 中，NMIE=0 的特殊规则也是将异常导向 RNMI handler；S-mode 的 delegated 异常不满足“while executing in M-mode”这一前提。

## 行为对比

- Issue/架构期望：`mnstatus.NMIE=0`、`medeleg[9]=1`、`stvec=0x80000170` 时，S-mode 在 PC `0x800000e4` 执行 `ecall`，应更新 `scause=0x9`、`sepc=0x800000e4` 并进入 `stvec`；`sret` 后继续执行并输出 `RESULT: OK`。
- phase1 对照（`NMIE=1`）：波形 cycle `8478` 显示 `trapToHS=1`、`handleTrapUnderHS=1`、`trapEntryHSEvent.valid=1`、`out_scause_valid=1`、`out_sepc_valid=1`、`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x80000058`；cycle `8480` endpoint CSR 更新为 `scause=0x9`、`sepc=0x80000058`。
- phase2 实际 RTL 行为（`NMIE=0`）：波形 cycle `10419` 显示 `mnstatus.regOut_NMIE=0`，但 `trapHandleMod.trapToHS=1`、`handleTrapUnderHS=1`、`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x800000e4`；与此同时 `trapEntryHSEvent.valid=0`、`out_scause_valid=0`、`out_sepc_valid=0`。cycle `10420` `criticalErrorState=1`、`rob.io_csr_criticalErrorState=1`、`rob.blockCommit=1`，随后 cycles `10420..12000` 的 `rob.io_commits_isCommit` 和 `rob.io_commits_commitValid_0` 恒为 0。
- CSR 结果：cycles `10424..12004` endpoint `scause=0x9`、`sepc=0x8000005c` 仍是 phase1 遗留值，未写入目标 `sepc=0x800000e4`。
- 程序输出：完整波形 UART 仅输出 `P1:OK\nP2:NMIE=0\n`，没有 `RESULT: OK`，与 `emu.log:8-9,29831-29832` 一致。

## 判定与推理

- 为什么构成规范违背：§3.1.6.2 与 §8.5 均把 NMIE=0 的 unexpected-trap/异常重定向规则限定为 **executing in M-mode**；§8.3 只说明 NMIE=0 屏蔽中断；§3.1.8 要求 `medeleg[9]=1` 时 S-mode `ecall` 正常进入 S-mode trap handler。当前 RTL 将 `NMIE` 作为所有 `trapEntry*` 的全局门控，并用 `!mnstatus.regOut.NMIE && hasTrap && !entryDebugMode` 无条件置位 critical error，未按异常来源特权级区分，因此把合法的 S-mode delegated 异常误判为 critical error。
- RTL 对应：`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:804` 的 `trapEntryHSEvent.valid := ... && mnstatus.regOut.NMIE` 解释了 cycle `10419` 的门控失效；`NewCSR.scala:1519-1522` 的 `("csr_dbltrp_inMN", !mnstatus.regOut.NMIE && hasTrap && !entryDebugMode)` 解释了 cycle `10420` 的 `criticalErrorState=1`；`TrapHandleModule.scala:70,86-90` 已正确给出 `handleTrapUnderHS=1` 与 `trapToHS=1`；`Rob.scala:769-770` 将 `criticalErrorState` 并入 `blockCommit`，导致实际提交冻结。
- 是否属于实现定义/未规定行为：不属于。异常委托和 NMIE=0 的 M-mode 适用范围均有明确规范性文本，且 issue 所给 Spike 参考与该文本一致；当前是 RTL 对规范的直接违背。
- 替代解释或反例：NEMU 与该 RTL 存在相同偏差（issue 描述提到 `intr.c:114`），所以 difftest 无法捕获；但 NEMU 的实现偏差不改变 ISA 规范要求。M-mode 中 NMIE=0 触发 critical error 的行为在规范中有依据，与本 issue 的 S-mode delegated 场景不同。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.6.2（第 33 页 / PDF 40）、§3.1.8（第 42 页 / PDF 49）、§3.1.15（第 50 页 / PDF 57）、§8.3（第 92 页 / PDF 99）、§8.5（第 93 页 / PDF 100）。
- 未核对 / 待确认：未在 Spike 上重跑本最小程序；未覆盖 M-mode NMIE=0 的预期 critical error 路径、非委托 S/U→M 异常、U-mode 与 VS-mode 路径；未运行完整合规套件。

## 参考

- RISC-V Privileged Architecture v20260120 PDF：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=40>
- §3.1.8：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=49>
- §8.3：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=99>
- §8.5：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=100>
- Issue：<https://github.com/OpenXiangShan/XiangShan/issues/6502>
- RTL：XiangShan `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`
