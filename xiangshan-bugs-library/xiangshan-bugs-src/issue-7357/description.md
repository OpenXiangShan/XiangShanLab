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

On RV64, `htval` and `mtval2` keep every bit of a CSR write and return it on a read.

- `htval` is built from `XtvalBundle` ([HypervisorLevel.scala:85][hl85]).
- `mtval2` is built from `Mtval2Bundle` ([MachineLevel.scala:355][ml355], [:792][ml792]).
- Both bundles extend `FieldInitBundle`, whose only field is `RW(63, 0)` ([CSRBundles.scala:42-54][cb42]).
- The write path passes the written value on unchanged ([NewCSR.scala:482-494][nc482]), and an `RW` field stores it whole ([CSRModule.scala:36-37][cm36]). The read path does not mask it either.

So after `csrw htval, t0` with `t0 = 0xC000000000000000`, `csrr` returns `0xC000000000000000`. The same holds for `mtval2`.

Trap entry never sets these bits:

- `htval` gets a value of at most 64 bits, shifted right by 2 ([CSREvents/TrapEntryHSEvent.scala:148-150][hs148]).
- `mtval2` gets the same shifted value, or the cause of the unexpected trap on a double trap ([CSREvents/TrapEntryMEvent.scala:144-148][me144]).
- A guest physical address has at most 64 bits, so bits 63:62 of a 2-bit-shifted one are always zero.
- XiangShan's cause numbers are below 2^12: exception numbers are below 64, and the interrupt number is `HIIDWidth` = 12 bits wide ([TrapHandleModule.scala:123][th123]). So a cause value it writes can have bit 63 (Interrupt) set, but not bit 62.

The privileged specification, version 20250508, defines WARL fields in the section "Write Any Values, Reads Legal Values (WARL)":

> Some read/write CSR fields are only defined for a subset of bit encodings, but allow any value to be written while guaranteeing to return a legal value whenever read.

Its hypervisor chapter says this of the two registers, in the sections "Hypervisor Trap Value (`htval`) Register" and "Machine Second Trap Value (`mtval2`) Register":

> `htval` is a **WARL** register that must be able to hold zero and may be capable of holding only an arbitrary subset of other 2-bit-shifted guest physical addresses, if any.

> `mtval2` is a **WARL** register that must be able to hold zero and may be capable of holding only an arbitrary subset of other 2-bit-shifted guest physical addresses, if any.

For Ssdbltrp, the section "Double Trap Control in `sstatus` Register" adds:

> The `mtval2` register is then set to what would be otherwise written into the `mcause` register by the _unexpected trap_.

So a read of `htval` must return a value with bits 63:62 clear, and a read of `mtval2` a value with bit 62 clear. The problem is not which legal value is returned: the value returned is not legal at all.

[hl85]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/HypervisorLevel.scala#L85
[ml355]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala#L355
[ml792]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala#L792
[cb42]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala#L42-L54
[nc482]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L482-L494
[cm36]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/CSRModule.scala#L36-L37
[hs148]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala#L148-L150
[me144]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala#L144-L148
[th123]: https://github.com/OpenXiangShan/XiangShan/blob/46137f8f78b17f29e59a9958df74d9e05317db21/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala#L123

### Expected behavior

After the writes above, `htval` reads with bits 63:62 clear and `mtval2` reads with bit 62 clear, so the program under To Reproduce ends with a good trap. One way to get this is to make bits 63:62 of `htval` and bit 62 of `mtval2` read-only zero (`mtval2` needs bit 63 for the cause of a double trap). The severity is low: software normally reads these registers only after a guest-page fault or a double trap.

### Environment

- XiangShan commit id: kunminghu-v3 `46137f8`. The line numbers above are for this commit. The current HEAD, `d42c055`, differs from it only in `.github/CODEOWNERS`.
- The same bundles are used at kunminghu-v2 HEAD `f2145ad`: MachineLevel.scala:330 and :724, CSRBundles.scala:42-54, HypervisorLevel.scala:85.
- No emulator was built for this report, so the hardware and tool fields are left out.

### To Reproduce

The full emulator was not run.

The bug was observed on the CSR function unit, simulated alone. That unit is the Chisel module `CSR` (`backend/fu/wrapper/CSR.scala`), which contains `NewCSR`. It was generated for DefaultConfig at kunminghu-v3 `3c75c53` and for KunminghuV2Config at kunminghu-v2 `e7bab53`. On it, CSR writes in M-mode of `1 << 62`, `1 << 63` and all ones read back unchanged in both registers. The NewCSR files cited above are unchanged between `46137f8` and the current kunminghu-v3 HEAD `d42c055`, and the definitions of both registers and the write path are the same at `3c75c53`.

A minimal workload, in M-mode, for the emulator built with DefaultConfig:

```
li   t0, 3
slli t0, t0, 62        # 0xC000000000000000
csrw htval, t0
csrr t1, htval
csrw mtval2, t0
csrr t2, mtval2
srli a0, t1, 62        # htval bits 63:62
srli t2, t2, 62
andi t2, t2, 1         # mtval2 bit 62
or   a0, a0, t2
.word 0x0005006b       # trap with code a0: GOOD TRAP only if a0 == 0
```

This program was not run. By the code above, it should end with HIT BAD TRAP and a0 = 3 (htval bits 63:62 read as 3, mtval2 bit 62 as 1). Once both reads are legal, it should end with HIT GOOD TRAP.

### Additional context

- NEMU also keeps all 64 bits of both registers. Both are `uint64_t pad0 : 64` (`src/isa/riscv64/local-include/csr.h:1011` for `mtval2` and `:1577` for `htval`, NEMU master `6c23059`). `csr_write` has no case for them, so `default: *dest = src;` applies (`src/isa/riscv64/system/priv.c:2990`). So DiffTest with NEMU does not report this, and a change to the RTL alone would make DiffTest report a mismatch at the `csrr`.
- CVA6 had the same behaviour in both registers: openhwfoundation/cva6#3537, fixed by openhwfoundation/cva6#3542 (merged 2026-09-15), which keeps only bits GPLEN-3:0 on a CSR write.
- AI use: drafted with an AI assistant (Claude Code, Claude Opus 5.5) and reviewed by me before filing.
