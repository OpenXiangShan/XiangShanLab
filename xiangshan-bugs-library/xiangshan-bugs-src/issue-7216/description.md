### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

When a virtual supervisor timer interrupt (VSTIP, cause 6) triggers a VS double trap, XiangShan selects `mtvec` but uses the guest timer interrupt number **5** to index it. With `mtvec.MODE=Vectored`, the RTL computes `BASE + 0x14`. For the same trap inputs, Spike's M-mode path computes `BASE + 0x18`.

This follows up on [#6038](https://github.com/OpenXiangShan/XiangShan/issues/6038), which proposed a zero offset. Keeping the original interrupt offset, as Spike does, still leaves a four-byte difference. **Which cause number should index `mtvec` when the hart enters M-mode?**

In [TrapHandleModule.scala](https://github.com/OpenXiangShan/XiangShan/blob/04d38fe2acf604921bc3fe74b34e39a93a0115bc/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala#L84-L114), the vector table and the interrupt number depend on different signals.

1. `vs_EX_DT=1` makes `traptoVS=0` and `trapToHS=0`. The module selects `mtvec` and sets `entryPrivState=ModeM`.
2. `vsHasIR` remains high because the interrupt was originally selected for VS-mode. For a standard VSTIP with `virtualIRIsHvictlInject=0`, `adjustinterruptNO` subtracts one from 6.
3. `hasIR` remains high, so `pcFromXtvec` selects entry 5. [NewCSR.scala](https://github.com/OpenXiangShan/XiangShan/blob/04d38fe2acf604921bc3fe74b34e39a93a0115bc/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1207-L1224) forwards this address to `io.trapTargetPc`.

[TrapEntryMEvent.scala](https://github.com/OpenXiangShan/XiangShan/blob/04d38fe2acf604921bc3fe74b34e39a93a0115bc/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala#L117-L148) writes `mcause=16` and preserves the original cause in `mtval2=0x8000000000000006` on RV64.

### Expected behavior

I expect entry **6** for VSTIP. The [Ssdbltrp register update rule](https://github.com/riscv/riscv-isa-manual/blob/main/src/priv/supervisor.adoc) (`norm:sstatus_sdt_double_trap_regs`) describes how the original trap would update registers on entry to M-mode, with special handling for `mcause` and `mtval2`. I read this rule as covering the PC. The [H extension](https://github.com/riscv/riscv-isa-manual/blob/main/src/priv/hypervisor.adoc) specifies the `6 -> 5` translation for VS-mode (`norm:hideleg_trans`) and assigns code 6 to the virtual timer interrupt in M-mode. Applying the [vectored mtvec rule](https://github.com/riscv/riscv-isa-manual/blob/main/src/priv/machine.adoc) gives `BASE + 4 * 6`.

[Spike's trap dispatch](https://github.com/riscv-software-src/riscv-isa-sim/blob/262df8bfac33b0419688429dd066487744db5c79/riscv/processor.cc#L424-L465) clears delegation on a supervisor double trap. With `hvictl.VTI=0`, execution reaches the [M-mode branch](https://github.com/riscv-software-src/riscv-isa-sim/blob/262df8bfac33b0419688429dd066487744db5c79/riscv/processor.cc#L505-L530), which uses the original `bit` for the vector offset. The VS branch alone applies `bit - 1`.

| Standard interrupt | Original cause | XiangShan RTL | Spike M-mode path for the same trap inputs |
| --- | ---: | --- | --- |
| VSSIP | 2 | `BASE + 0x04` | `BASE + 0x08` |
| VSTIP | 6 | `BASE + 0x14` | `BASE + 0x18` |
| VSEIP | 10 | `BASE + 0x24` | `BASE + 0x28` |

### Environment

-

### To Reproduce

The following inputs isolate the calculation in `TrapHandleModule`.

1. Set `privState=ModeVS`, `vsstatus.SDT=1`, `mstatus.MDT=0`, `mnstatus.NMIE=1` and `mtvec=0x80001001` (vectored, base `0x80001000`).
2. Set `trapInfo.valid=1`. In `trapInfo.bits`, set `isInterrupt=1`, `intrVec=6`, `irToVS=1`, `irToHS=0`, `virtualIRIsHvictlInject=0` and `trapVec=0`.
3. Trace `entryPrivState`, `hasDTExcp` and `pcFromXtvec`. The RTL gives `ModeM`, `1` and `0x80001014`. The expected address under the interpretation above is `0x80001018`.
4. As a control, set `vsstatus.SDT=0` and `vstvec=0x80002001`. Normal VS entry should still use guest cause 5 and reach `0x80002014`.

### Additional context

The candidate software path depends on [#7134](https://github.com/OpenXiangShan/XiangShan/issues/7134). Its R1 case reports that XiangShan `emu` exposed both `vsstatus.SDT=1` and `vsstatus.SIE=1` in VS-mode after re-enabling `henvcfg.DTE`. The same setup left `SDT=0` on Spike. That report measured the status bits only.
