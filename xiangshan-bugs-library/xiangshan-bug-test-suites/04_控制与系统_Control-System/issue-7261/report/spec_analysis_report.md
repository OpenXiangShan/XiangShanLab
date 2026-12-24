# #7261 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_sstateen0.bin-selfcheck/emu.log:3`（UART RESULT）、`run/wave/repro_sstateen0.bin-selfcheck_window.vcd`（cycles 8645-8647/8657/8684-8685/8704/8707）、`report/wave_analysis.json`、`case/programs/disasm/repro_sstateen0.disasm`
- 核心判断：在 `mstateen0.SE0=1, mstateen0.C=1, hstateen0.SE0=1, hstateen0.C=0` 配置下，VS 模式访问 `sstateen0` 时 `C` 位（bit0）应表现为只读零，对它的写应被忽略；实际 RTL 在 VS 下读回 0，但写路径更新了共享 backing register `reg.C`，使陷阱回 HS 后读 `sstateen0` 得到 bit0=1，而 `hstateen0`/`mstateen0` 未变。该行为违反 §2.1 与 §4.1 对只读位/只读零位的写忽略要求。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（经 `/xs-riscv-manual` 核验为最新正式版）
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`
- PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`
- 章节号说明：issue 描述引用旧版编号 §6.1.1、§6.1.2、§2.1、§2.4；在 v20260120 中对应 §4.1 State Enable Extensions、§4.2 State Enable 0 Registers、§2.1 CSR Address Mapping Conventions（§2.4 为 CSR Field Modulation，本判定不依赖）。

### F1 CSR Address Mapping Conventions（`violation`）

- 卷/章节：Volume II §2.1 CSR Address Mapping Conventions
- 页码：手册第 13 页 / PDF 第 20 页
- 规范原文：
  > Attempts to write a read-only register raise illegal-instruction exceptions. A read/write register might also contain some bits that are read-only, in which case writes to the read-only bits are ignored.
- 规范要求：读写 CSR 中可以包含只读位；对这些只读位的写入必须被忽略。
- 行为对比：run/runs/repro_sstateen0.bin-selfcheck/emu.log L3：VS 读回 vs=0x0，但陷阱回 HS 后 HS 读回 post=0x1，hstateen=0x8000000000000000、mstateen=0x8000000000000001 未变；波形 cycle 8645-8647 显示 sstateen0.reg_C 由 0 变为 1，而 hstateen0.C 始终为 0。
- 判定理由：sstateen0 是读写 CSR，但其 C 位在 hstateen0.C=0 时于 VS 下是只读零位；按 §2.1，写入该只读位应被忽略。RTL 读路径用 regOut 掩码，写路径却直接更新共享 backing register reg.C，使被忽略的写入泄漏到 HS 可见状态。

### F2 State Enable Extensions（`violation`）

- 卷/章节：Volume II §4.1 State Enable Extensions
- 页码：手册第 76 页 / PDF 第 83 页
- 规范原文：
  > For every bit in an hstateen CSR that is zero (whether read-only zero or set to zero), the same bit appears as read-only zero in sstateen when accessed in VS-mode.
- 规范要求：hstateen CSR 中为 0 的位（无论只读零还是被置 0），在 VS 模式访问 sstateen 时必须表现为只读零。
- 行为对比：运行 L3 显示 pre=0x0、vs=0x0、post=0x1；波形 cycle 8646 sstateen0.w_wen=1、w_wdata=0x1、fromHstateen0_C=0，cycle 8647 reg_C 变为 1 而 regOut_C 仍为 0；cycle 8707 HS 读 sstateen0 返回 0x1。
- 判定理由：规范要求 hstateen0.C=0 使 VS 下 sstateen0.C 成为只读零。RTL 仅在读输出 regOut 上按 fromHstateen0 掩码，未在写使能/写数据路径上阻止更新共享 reg.C，导致 VS 的写入改变架构状态并在 HS 可见，直接违反该条。

### F3 State Enable Extensions（`violation`）

- 卷/章节：Volume II §4.1 State Enable Extensions
- 页码：手册第 76 页 / PDF 第 83 页
- 规范原文：
  > Each standard-defined bit of a stateen CSR is WARL and may be read-only zero or one, subject to the following conditions. Bits in any stateen CSR that are defined to control state that a hart doesn't implement are read-only zeros for that hart. Likewise, all reserved bits not yet given a defined meaning are also read-only zeros.
- 规范要求：stateen CSR 的标准定义位是 WARL，可以为只读零或只读一；未实现状态对应位及保留位为只读零。
- 行为对比：波形显示 sstateen0 的读掩码 regOut_C 在 VS 下正确为 0，但共享 reg_C 被写入为 1；HS 读 sstateen0 返回 1。
- 判定理由：该条与 §2.1 共同定义只读零位的写行为：只读零位不是可写 WARL 存储位。实现把 sstateen0.C 作为可写共享存储，再由 hstateen0 掩码读出，导致 VS 写入落在只读零位对应的底层状态上，违反只读零语义。

### F4 State Enable 0 Registers（`compliant`）

- 卷/章节：Volume II §4.2 State Enable 0 Registers
- 页码：手册第 78 页 / PDF 第 85 页
- 规范原文：
  > The C bit controls access to any and all custom state. ... The SE0 bit in mstateen0 controls access to the hstateen0, hstateen0h, and the sstateen0 CSRs. The SE0 bit in hstateen0 controls access to the sstateen0 CSR.
- 规范要求：sstateen0 的 C 位是 bit0；mstateen0.SE0 控制对 hstateen0 与 sstateen0 的访问，hstateen0.SE0 控制对 sstateen0 的访问。
- 行为对比：运行 L3 显示 VS 执行 csrsi 0x10c,1 与 csrr sstateen0 未触发非法指令，随后故意 ecall 正常委托到 HS（scause=0xA、sepc=0x800000e0）；波形 cycle 8645 addr=0x10c、src=0x1、privState_V=1。
- 判定理由：SE0 访问控制本身工作正常：mstateen0.SE0=1 与 hstateen0.SE0=1 允许 VS 访问 sstateen0，C 位确为 bit0。本 issue 的缺陷不在访问权限，而在 C 位作为只读零位时的写掩码缺失。

## 行为对比

- Issue/架构期望：`mstateen0=0x8000000000000001`（SE0=1,C=1）、`hstateen0=0x8000000000000000`（SE0=1,C=0）时，HS 预读 `sstateen0=0`；VS 执行 `csrsi sstateen0,1` 写被掩码的 bit0 应被忽略，VS 读回 0；`ecall` 委托回 HS 后 HS 读 `sstateen0` 的 bit0 应为 0。
- 实际 RTL 行为：UART RESULT 行为 `pre=0000000000000000 vs=0000000000000000 post=0000000000000001 hstateen=8000000000000000 mstateen=8000000000000001 scause=000000000000000A sepc=00000000800000E0 BUG_REPRODUCED`（`run/runs/repro_sstateen0.bin-selfcheck/emu.log:3`），终态 `HIT GOOD TRAP at pc = 0x80000220`。
- 偏差与证据：波形 cycle 8645-8647 观测 VS 写 `csrMod.io_in_bits_addr=0x10c`、`src=1`、`sstateen0.w_wen=1`、`w_wdata=1`、`fromHstateen0_C=0`，`sstateen0.reg_C` 由 0 变 1 而 `regOut_C` 仍为 0；cycle 8657 VS 读返回 0；cycle 8684-8685 返回 HS 后 `scause=0xa`、`sepc=0x800000e0`、`regOut_C=1`；cycle 8704 HS 读 `hstateen0=0x8000000000000000`，cycle 8707 HS 读 `sstateen0=0x1`，`hstateen0.reg_C=0`、`mstateen0.reg_C=1`。
- RTL 因果链：`SupervisorLevel.scala:174-180 @ 3c75c53c90` 中 `sstateen0.regOut := Mux(privState.isVirtual, fromHstateen0, fromMstateen0) & reg` 仅掩码读输出；写路径由 `NewCSR.scala` 的 `wenLegalReg && addr === id.U` 生成 `wBundle.wen`，直接更新 `reg`（`StateEnBundle.scala` 中 `Sstateen0Bundle` 的 `C=RW(0)`），未在 VS 写时按 `hstateen0` 掩码，故写入泄漏到共享寄存器并在 HS 可见。
- 参考证据：issue 描述引用 Spike `sstateen_csr_t::unlogged_write` 的掩码行为；本次包内未提供可运行 Spike 日志，规范结论依据 v20260120 原文与波形/RTL 证据。

## 判定与推理

- 为什么构成规范违背：§2.1（手册第 13 页 / PDF 第 20 页）明确写入读写 CSR 中只读位的操作必须被忽略；§4.1（手册第 76 页 / PDF 第 83 页）规定 hstateen 中为 0 的位在 VS 访问 sstateen 时表现为只读零。波形直接证明 VS 对只读零位 C 的写入改变了共享 `reg.C`，并在 HS 读回为 1，属于架构可见状态泄漏，不是实现自由度。
- 实现定义与未规定部分：C 位本身是标准定义的 stateen 位，mstateen0/hstateen0 可按 WARL 配置；但一旦 hstateen0.C=0，VS 视图下 sstateen0.C 必须只读零，实现不能通过保留底层可写存储来改变 HS 可见值。
- 替代解释或反例：程序已在 HS 预读 `sstateen0=0`、VS 读回 0、HS 读 `hstateen0`/`mstateen0` 未变，排除初始化错误、HS 直接改写或 mstateen0/hstateen0 被改动；`scause=0xA`、`sepc=0x800000e0` 与故意 ecall 一致，排除异常路径错乱。

## 覆盖范围与未确认项

- 已核对章节：Volume II §2.1（手册第 13 页 / PDF 第 20 页）、§4.1（手册第 76 页 / PDF 第 83 页）、§4.2（手册第 78 页 / PDF 第 85 页），均按 `/xs-riscv-manual` 在 `v20260120` 上核验印刷页与 PDF 页。
- 未核对 / 待确认：未在包内重建并运行修复版 RTL EMU；未运行 ACT4 覆盖审计；未验证 stateen 其他位（FCSR、JVT 或扩展控制位）的 VS 写掩码行为；§2.4 与本判定无直接依赖。

## 参考

- RISC-V Privileged ISA, `v20260120`: `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`（§2.1 PDF p20；§4.1 PDF p83；§4.2 PDF p85）
- XiangShan RTL @ `3c75c53c90d86bcff671db46bfe981d3d2845c6f`：`src/main/scala/xiangshan/backend/fu/NewCSR/SupervisorLevel.scala:174-180`、`StateEnBundle.scala`、`NewCSR.scala`、`CSRModule.scala`
- 包内证据：`run/runs/repro_sstateen0.bin-selfcheck/emu.log`、`run/wave/repro_sstateen0.bin-selfcheck_window.vcd`、`report/wave_analysis.json`、`report/wave_analysis_report.md`、`case/programs/src/repro_sstateen0.s`、`case/programs/disasm/repro_sstateen0.disasm`
