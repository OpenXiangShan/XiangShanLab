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

Hi!
(this issue contains AI-generated text/code)

Interrupts can drop the fetch fault of jumps and trap returns to malformed addresses. The program then continues at another address, which is valid.

For example, the program below jumps to `0x0001000080001500`. If the timer interrupt is taken in the first cycle in which the faulting instruction is at the head of the ROB:

1. `mepc` receives `0x80001500`, which is the target without its upper bits.
2. The handler returns to this address with `mret`. The code there runs and the fetch fault is lost.
3. The next jump of the program, also to a malformed address, reports the old target in `mepc` and `mtval`.

We simulated the core that `DefaultConfig` generates at 58266cbd75ad, using GSIM and our own memory model. The program runs in machine mode without address translation. It tries 80 distances between the interrupt and the jump: 12 of them lose the fault and then report the old target. Jumps in U mode are affected as well (4 of 64 distances). With the interrupt disabled (`-DCONTROL`), all jumps fault with the right address.

**Waiting interrupts** (added later): the fault can also be lost without precise timing. The second program below goes to a malformed address with `mret`, which also enables an interrupt that already waits. We simulated this with 128 malformed addresses. In all cases, `mepc` received the shortened address and the code there ran. `sret` from S mode to S mode loses the fault in the same way: with all 128 addresses without address translation and with 125 of them in Sv39.

The first instruction at the shortened address matters. If it writes a register, such as `addi sp, sp, -16` at the start of a function, the write-back state of its ROB entry comes one cycle later and the fault is lost. With a `nop` there (`-DNOP`), all 128 addresses raise the fault.

### Expected behavior

`mepc` receives the malformed target or another invalid address, so that the fault is raised after `mret`. The privileged manual says: "Prior to writing `mepc`, implementations may convert an invalid address into some other invalid address that `mepc` is capable of holding." Both programs should therefore end with `a0 = 0`, as they do with `-DCONTROL`.

### Environment

- Software
  - clang version: 21.1.8 (for the programs below)
  - java version: OpenJDK 21
  - mill version: 0.12.17
- Repo
  - XiangShan commit id: `58266cbd75ad1287145a816de571d09cfafc95ae`
- Build & Run
  - Build command: `mill -i xiangshan.runMain top.TopMain --config DefaultConfig --issue E.b --num-cores 1 --target chirrtl --llc OpenLLC --fpga-platform --reset-gen --disable-always-basic-diff --disable-perf`, followed by GSIM. We compiled with Chisel 7.13.0 (the branch uses 7.16.0-xiangshan-2).
  - Run command: our own memory model, with the programs built with `-DBENCH`. The commands for your emulator are below.

### To Reproduce

Save the program below as `interrupt-on-bad-jump.S` and build it twice:

```
FLAGS="--target=riscv64-unknown-elf -march=rv64ima_zicsr -mabi=lp64 -mcmodel=medany -mno-relax -nostdlib -static -fuse-ld=lld -Wl,-Ttext=0x80000000 -Wl,--no-relax -x assembler-with-cpp"
clang $FLAGS interrupt-on-bad-jump.S -o fail.elf
clang $FLAGS -DCONTROL interrupt-on-bad-jump.S -o control.elf
llvm-objcopy -O binary fail.elf fail.bin
llvm-objcopy -O binary control.elf control.bin
```

Then run both binaries:

```
make emu CONFIG=DefaultConfig EMU_THREADS=2 -j10
./build/emu -b 0 -e 0 -i fail.bin --no-diff
./build/emu -b 0 -e 0 -i control.bin --no-diff
```

We have not run your emulator. For `fail.bin`, we expect `HIT BAD TRAP`. `a0` is then the number of lost faults plus 256 for each old target (3084 in our simulation). For `control.bin`, we expect `HIT GOOD TRAP`.

<details>
<summary>interrupt-on-bad-jump.S</summary>

```asm
# XiangShan kunminghu-v3, DefaultConfig: a timer interrupt right behind a jump to a malformed address. M mode, no address translation.
# Case k: `jr a2` goes to M = ((k + 1) << 48) | A, after two trainings with a valid target. The program awaits a tick of `time` shortly before the interrupt and jumps k + 2 cycles later.
# Right: a fetch fault with mepc = M. An interrupt in between has to leave M or another invalid address in mepc.
# Wrong: the interrupt leaves mepc = A, a valid address. mret then runs the code at A and the fault is lost.
# Then a second jump goes to another malformed address M2. Right: mepc = mtval = M2. Wrong: both hold the old M.
# Expected end: a0 = 0. a0 = number of cases with a lost fault + 256 * number of cases with the old address. a0 = 0x10000 + mcause: another trap.
# -DCONTROL leaves the timer interrupt disabled.
#ifndef CASES
#define CASES 80                 /* at most 128 */
#endif
#ifdef BENCH
#define LEAD 3                   /* our bench: 50 cycles per tick */
#else
#define LEAD 2                   /* XiangShan's emulator: 100 cycles per tick */
#endif
  .option norvc
  .option norelax
  .text
  .globl _start
_start:
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li    t0, 1
  slli  t0, t0, 42
  csrc  mstatus, t0              # mstatus.MDT = 0
  la    t0, trap
  csrw  mtvec, t0
  csrw  mie, x0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0
  li    t0, 0x38004000           # mtimecmp
  li    t1, -1
  sd    t1, 0(t0)
  li    t0, 0x1880               # MPP = M, MPIE = 1
  csrs  mstatus, t0
  li    s0, 0                    # case
  li    gp, 0                    # lost faults
  li    tp, 0                    # old addresses
next:
  li    t0, CASES
  bgeu  s0, t0, alldone
  addi  t1, s0, 2
  slli  t1, t1, 2
  la    s11, sled_end
  sub   s11, s11, t1             # entry into the sled
  slli  t1, s0, 6
  la    s9, blk
  add   s9, s9, t1               # own copy of the jump
  la    s2, valid                # training
  li    s5, 0                    # 1: the code at A has run
  li    s6, 0                    # 0 training, 1 the jump, 2 the second jump
  li    s7, 0
  li    s8, 0                    # tick to wait for
again:
  csrw  mie, x0
  la    t3, user
  csrw  mepc, t3
  mret
  .balign 64
trap:
  csrr  t3, mcause
  csrr  t4, mepc
  csrr  t5, mtval
  bltz  t3, irq
  beqz  s6, trained
  li    t6, 11
  beq   t3, t6, 1f               # ecall
  li    t6, 1
  bne   t3, t6, other            # fetch fault
1:
  addi  t6, s6, -2
  beqz  t6, second
  csrw  mie, x0
  add   gp, gp, s5
  li    s6, 2
  la    t3, user2
  csrw  mepc, t3
  mret
irq:
  csrw  mie, x0
  mret                           # back to the address that the hardware has written
second:
  xor   t4, t4, s4
  xor   t5, t5, s4
  or    t4, t4, t5
  snez  t4, t4
  add   tp, tp, t4
  addi  s0, s0, 1
  j     next
trained:
  addi  s7, s7, 1
  li    t3, 2
  bltu  s7, t3, again
  li    s6, 1
  la    s2, A
  addi  t1, s0, 1
  slli  t1, t1, 48
  or    s2, s2, t1               # M
  la    s4, A2
  addi  t1, s0, 0x80
  slli  t1, t1, 48
  or    s4, s4, t1               # M2
  rdtime t0
  addi  t0, t0, 16
  li    t1, 0x38004000
  sd    t0, 0(t1)                # the interrupt comes in 16 ticks
  fence iorw, iorw
  ld    t1, 0(t1)
  addi  s8, t0, -LEAD
#ifdef CONTROL
  li    t3, 0
#else
  li    t3, 0x80
#endif
  csrw  mie, t3
  la    t3, user
  csrw  mepc, t3
  mret
other:
  li    a0, 0x10000
  add   a0, a0, t3
  j     over
alldone:
  slli  a0, tp, 8
  add   a0, a0, gp
over:
#ifdef BENCH
  li    t0, 0x10100000           # our bench: prints words written to offset 8, 0x5555 at offset 0 ends the run
  sw    a0, 8(t0)
  li    a0, 0x5555
  fence iorw, iorw
  sw    a0, 0(t0)
#else
  .word 0x0005006b               # the trap of XiangShan's emulator, code in a0
#endif
  j     .
# ---------------------------------------------------------------- the jumping program
  .balign 4096
user:
  rdtime a0
  bltu  a0, s8, user             # the tick before the interrupt
  sltu  a1, a0, s8
  li    a5, 3
  jr    s11
  .balign 64
sled:
  .rept 256
  xori  a1, a1, 1                # one cycle each
  .endr
sled_end:
  andi  a1, a1, 0
  add   a2, s2, a1
  jr    s9
  .balign 128
valid:
  .rept 24
  nop
  .endr
  ecall
  .balign 64
A:                               # runs only if the fault is lost
  addi  s5, s5, 1                # writes a register, which matters here
  ecall
  .balign 64
A2:
  ecall
  .balign 64
user2:
  jr    s4
  .balign 64
blk:
  .rept 128
  jr    a2                       # THE JUMP
  .rept 15
  nop
  .endr
  .endr
```

</details>

The second program, `interrupt-before-mret.S`, shows an interrupt that already waits:

```
clang $FLAGS interrupt-before-mret.S -o mret.elf
llvm-objcopy -O binary mret.elf mret.bin
./build/emu -b 0 -e 0 -i mret.bin --no-diff
```

We expect `HIT BAD TRAP` with `a0` = 1. With `-DCONTROL` or `-DNOP`, we expect `HIT GOOD TRAP`.

<details>
<summary>interrupt-before-mret.S</summary>

```asm
# XiangShan kunminghu-v3, DefaultConfig: mret to a malformed address while a timer interrupt waits. M mode, no address translation.
# Right: the interrupt leaves the malformed address (or another invalid one) in mepc. The mret of the handler then raises the fetch fault. a0 = 0.
# Wrong: the interrupt leaves A in mepc, the address without its upper bits. The code at A runs and the fault is lost. a0 = 1.
# -DCONTROL leaves the interrupt disabled. -DNOP puts a nop in front of the code at A.
  .option norvc
  .option norelax
  .text
  .globl _start
_start:
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li    t0, 1
  slli  t0, t0, 42
  csrc  mstatus, t0              # mstatus.MDT = 0
  la    t0, trap
  csrw  mtvec, t0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0
  li    t0, 0x1880               # MPP = M, MPIE = 1
  csrs  mstatus, t0
  li    t0, 0x38004000           # mtimecmp = 0: the timer interrupt waits
  sd    x0, 0(t0)
1:
  csrr  t1, mip
  andi  t1, t1, 0x80
  beqz  t1, 1b
#ifndef CONTROL
  li    t1, 0x80
  csrw  mie, t1
#endif
  la    t2, A
  li    t3, 1
  slli  t3, t3, 48
  or    t2, t2, t3
  csrw  mepc, t2                 # malformed: bit 48 is set
  mret                           # sets mstatus.MIE
  .balign 64
trap:
  csrr  t3, mcause
  bltz  t3, irq
  li    a0, 0
  li    t4, 1
  beq   t3, t4, over             # fetch fault
  li    a0, 1
  li    t4, 11
  beq   t3, t4, over             # ecall behind A
  li    a0, 2                    # another trap
  j     over
irq:
  csrw  mie, x0
  mret                           # back to the address that the hardware has written
over:
#ifdef BENCH
  li    t0, 0x10100000           # our bench: prints words written to offset 8, 0x5555 at offset 0 ends the run
  sw    a0, 8(t0)
  li    a0, 0x5555
  fence iorw, iorw
  sw    a0, 0(t0)
#else
  .word 0x0005006b               # the trap of XiangShan's emulator, code in a0
#endif
  j     .
  .balign 64
A:                               # runs only if the fault is lost
#ifdef NOP
  nop
#endif
  addi  sp, sp, -16              # writes a register, which matters here
  ecall
```

</details>

### Additional context

**Cause** in `src/main/scala/xiangshan/backend` (line numbers of b16357d26a84):
- `rob/Rob.scala`, line 614, hands on `isFetchMalAddr` only together with `deqHasExcp`. This signal waits for the write-back state of the previous cycle (lines 503 and 513). Interrupts do not wait for it (line 493). In the first cycle at the head of the ROB, they are therefore taken without the flag if this state is missing. This is the case if the instruction writes a register, because its enqueue marks the ROB entry as changed (`metadataChanged`, lines 336 and 354). Interrupts that already wait are taken in this first cycle, which explains why they need no precise timing.
- Without the flag, `fu/NewCSR/CSREvents/TrapEntryMEvent.scala` (lines 136 to 138) writes the shortened PC to `mepc`. `sepc` is affected in the same way.

**Repair**: with the change below, both flags no longer wait for the write-back state. We applied it by hand to the simulator that GSIM generated at 0066fb1e, which has the same `Rob.scala` as b16357d26a84. Both programs then end with `a0 = 0`, although the interrupt still hits this cycle at 12 distances of the first one. We have not run the change at 58266cbd75ad.

<details>
<summary>repair.diff</summary>

```diff
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -610,8 +610,10 @@
   out.exception.bits.isForVSnonLeafPTE := out.readGPAMemData.isForVSnonLeafPTE
   out.exception.bits.isFormer := RegEnable(excpIsFormer, excpHappen)
   out.exception.bits.exceptionVec extendFrom RegEnable(excpState.bits.excpVec, excpHappen)
-  out.exception.bits.satpFlushFirstFetchFault := RegEnable(excpState.bits.satpFlushFirstFetchFault && deqHasExcp, excpHappen)
-  out.exception.bits.isFetchMalAddr := RegEnable(excpState.bits.isFetchMalAddr && deqHasExcp, excpHappen)
+  // An interrupt does not wait for commitHeadAllWritebackedReg, so these flags must not depend on it.
+  val headHasExcp = deqNeedFlushAndHitExcpGenState && excpGenStateIsExcp
+  out.exception.bits.satpFlushFirstFetchFault := RegEnable(excpState.bits.satpFlushFirstFetchFault && headHasExcp, excpHappen)
+  out.exception.bits.isFetchMalAddr := RegEnable(excpState.bits.isFetchMalAddr && headHasExcp, excpHappen)
   out.exception.bits.crossPageIPFFix := RegEnable(excpState.bits.crossPageIPFFix, excpHappen)
   out.exception.bits.interruptState := RegEnable(trapInterrupt, excpHappen)
   out.exception.bits.isHls := RegEnable(excpUopInfo.isHls, excpHappen)
```

</details>

**Related**: from reading the code, neither of these covers this case:
- #7186 and its repair #7193 are about interrupts on the jump itself. Here, the jump has already retired.
- #7194 changes the same line of `Rob.scala`, but `isFetchMalAddr` is still dropped when an interrupt is taken instead of the fault.

**AI use**: Claude Opus 5.6 (in Claude Code) wrote this report, the programs and the change.
