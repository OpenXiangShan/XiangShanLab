### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

On Kunminghu-v3, an interrupt that is pending and enabled when mret or csrsi mstatus completes can be deferred across a long sequence of retired instructions.

The trap is delayed past ordinary ALU instructions (addi), not only past loads and stores.

In the worst observed case, the interrupt is taken at instruction offset 129 from _blk, after a 128-instruction block containing 32 stores and 96 addi instructions, followed by one additional instruction.

Kunminghu-v2 takes the same interrupt after at most one instruction.

On Kunminghu-v3, an interrupt that is pending and enabled when mret or csrsi mstatus completes can be deferred across a long sequence of retired instructions.

The trap is delayed past ordinary ALU instructions (addi), not only past loads and stores.

In the worst observed case, the interrupt is taken at instruction offset 129 from _blk, after a 128-instruction block containing 32 stores and 96 addi instructions, followed by one additional instruction.

Kunminghu-v2 takes the same interrupt after at most one instruction.

Suspected root cause: ROB-entry-level interrupt safety.

In src/main/scala/xiangshan/backend/rename/CompressUnit.scala:

val allowInterruptsVec = io.in.map{ x =>
  !CommitType.isLoadStore(x.bits.commitType) &&
  !FuType.isFence(x.bits.fuType) &&
  !FuType.isCsr(x.bits.fuType) &&
  !FuType.isVset(x.bits.fuType) &&
  !FuType.isAMO(x.bits.fuType)
}

val unsafeMaskBits = Cat(
  io.in.zip(allowInterruptsVec).map {
    case (in, allow) => in.valid && !allow
  }.reverse
)

entryInterruptSafeByToken(t) :=
  !(entryMaskByToken(t) & unsafeMaskBits).orR

The compressed ROB computes interruptSafe for an entire ROB entry rather than for each individual instruction.

In Rob.scala, interrupt acceptance depends on:

intrEnable =
  intrBitSetReg &&
  !hasWaitForward &&
  deqPtrEntry.interruptSafe &&
  !deqHasFlushed

When an addi shares a compressed ROB entry with a store, the entire entry becomes interrupt-unsafe.

Consequently, a sequence of compressed entries containing stores may prevent interrupt acceptance across many otherwise interruptible ALU instructions.

Kunminghu-v2 uses per-instruction interrupt-safety classification, which explains why the same test exhibits a much shorter delay.

### Expected behavior

<html>
<body>
<!--StartFragment--><h3 data-pm-slice="1 1 []"><span>Experimental results</span></h3>
Variant | Spike | Kunminghu-v2 | Kunminghu-v3
-- | -- | -- | --
csrsi, STRIDE=2 (64 instructions) | 0 | 1 | 65
csrsi, STRIDE=4 (128 instructions) | 0 | 1 | 9
csrsi, STRIDE=8 (256 instructions) | 0 | 1 | 9
mret, STRIDE=2 (64 instructions) | 0 | 1 | 65
mret, STRIDE=4 (128 instructions) | 0 | 1 | 129
mret, STRIDE=8 (256 instructions) | 0 | 1 | 17

<p><span>Tested revisions:</span></p><ul data-spread="false"><li><p><span>Kunminghu-v2: </span><code dir="ltr"><span>e520652de5</span></code></p></li><li><p><span>Kunminghu-v3: </span><code dir="ltr"><span>726d04003c</span></code></p></li><li><p><span>Reference: Spike</span></p></li></ul><p><span>All six variants reproduce deterministically.</span></p><p><span>An </span><code dir="ltr"><span>idx</span></code><span> of 65 or 129 indicates that interrupt entry occurs only after the complete instruction block and one subsequent instruction.</span></p><p><span>On Kunminghu-v2, </span><code dir="ltr"><span>idx=1</span></code><span> corresponds to the behavior previously reported in #6500, where the initial store executes before interrupt entry.</span></p><p><span>The longer delay was also reproduced in a larger test program, including an </span><code dir="ltr"><span>mret</span></code><span> transition to U-mode with Sv39 enabled.</span></p><p><span>In another variant, replacing the store following the first </span><code dir="ltr"><span>li</span></code><span> with </span><code dir="ltr"><span>nop</span></code><span> restored timely interrupt entry (</span><code dir="ltr"><span>idx=0</span></code><span>).</span></p><p><span>The result therefore depends on instruction composition and is consistent with the suspected compressed-ROB mechanism.</span></p><h3><span>Expected behavior</span></h3><p><span>The RISC-V Privileged Architecture specifies that interrupt trap conditions must be reevaluated immediately following an </span><code dir="ltr"><span>xRET</span></code><span> instruction or a write to an interrupt-related CSR.</span></p><p><span>Reference:</span></p><p><a href="https://github.com/riscv/riscv-isa-manual/blob/main/src/priv/machine.adoc" data-rich-text-autolink=""><span>https://github.com/riscv/riscv-isa-manual/blob/main/src/priv/machine.adoc</span></a></p><p><span>Normative rule: </span><code dir="ltr"><span>norm:intr_mip_mie_xret_csrwr</span></code></p><p><span>In these tests, the interrupt is pending and enabled immediately after </span><code dir="ltr"><span>mret</span></code><span> or </span><code dir="ltr"><span>csrsi mstatus</span></code><span>.</span></p><p><span>Expected behavior is therefore to take the interrupt before executing the first instruction of </span><code dir="ltr"><span>_blk</span></code><span>, as demonstrated by Spike (</span><code dir="ltr"><span>idx=0</span></code><span>).</span></p><p><span>Even if certain memory, fence, CSR or vector instructions cannot directly serve as interrupt boundaries in the current implementation, ordinary ALU instructions should not become non-interruptible merely because they share compressed ROB entries with stores.</span></p><!--EndFragment-->
</body>
</html>

### Environment

Branch: kunminghu-v3

Tested commit: 726d04003c

Configuration: Default

Simulator: Verilator (make emu)

Comparison: Kunminghu-v2 e520652de5

Reference: Spike (rv64imafd_zicsr_zifencei)

Compiler: riscv64-unknown-elf-gcc

Execution: ./build/emu -i <variant>.bin -I 2000000 --no-diff

With DiffTest enabled, NEMU follows the DUT's interrupt behavior, so the mismatch is not reported by DiffTest.

The relevant code was also inspected at newer commit 3b3f15c9bd. However, this revision was not rebuilt or executed.

### To Reproduce

The attached repro.S runs in M-mode using physical addresses without paging.

The relevant sequence is:

    csrw mideleg, zero
    li   t0, 2
    csrw mie, t0
    csrw mip, t0

    # VIA_MRET:
    # Configure MPP=U and mepc=_blk,
    # then execute mret.
    #
    # Default:
    # csrsi mstatus, 8

_blk:
    .rept 32
    sd   t5, 0(s0)
    .rept STRIDE-1
    addi t5, t5, 1
    .endr
    .endr

The trap handler prints:

idx = (mepc - _blk) / 4

This measures the instruction offset at which the trap is taken relative to _blk.

The current reproducer does not print mcause.

### Additional context

[crob_irq_repro.zip](https://github.com/user-attachments/files/35569067/crob_irq_repro.zip)
