### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

In `XSNoCTop` configurations with both PLIC and IMSIC connected, a PLIC request can set the machine external interrupt pending bit (`mip.MEIP`) even when software has disabled delivery by writing `0` to the machine interrupt file’s `eidelivery` register.

The core computes `mip.MEIP` as follows:

```scala
regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip
```

With `eidelivery = 0`, the IMSIC drives `aiaToCSR.meip` low. The PLIC signal (`platformIRP.MEIP`) feeds the OR directly, so it can still set the pending bit on its own.

AIA §3.8.1 defines `0` as “Interrupt delivery is disabled” and `0x40000000` as “Interrupt delivery from a PLIC or APLIC is enabled (optional)”. The bundled IMSIC masks writes with `x & 1.U`, so software cannot select `0x40000000`, yet the RTL allows direct PLIC delivery even with `eidelivery = 0`.

### Expected behavior

With machine-level `eidelivery = 0`, a PLIC request alone should leave `mip.MEIP` clear.

RISC-V Advanced Interrupt Architecture §3.8.1 defines the delivery modes as follows:

> 0 = Interrupt delivery is disabled  
> 1 = Interrupt delivery from the interrupt file is enabled  
> 0x40000000 = Interrupt delivery from a PLIC or APLIC is enabled (optional)

The same section specifies that `eidelivery` controls the interrupt source:

> The eidelivery register affects only whether an external interrupt appears in a hart's \*ip register (MEI or SEI in mip or sip, or a bit in hgeip) and what the source of such an interrupt may be (either the interrupt file or a separate external interrupt controller such as an APLIC).

### Environment

- Configuration: `XSNoCTop` with both PLIC and IMSIC connected.
- XiangShan RTL: `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`, line 302 on `kunminghu-v2` (`3624cdcaa`) and line 325 on `kunminghu-v3` (`fbd072c3a`).
- IMSIC write mask: `ChiselAIA/src/main/scala/IMSIC.scala`.

### To Reproduce

This finding is based on static RTL inspection.

### Additional context

_No response_
