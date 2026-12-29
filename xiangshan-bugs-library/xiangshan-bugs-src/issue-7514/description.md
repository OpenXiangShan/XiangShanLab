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

User programs can permanently stop the hart. The program below does so with scalar integer code in user mode:

1. Its 64 stores wait behind a load that misses in all caches. They retire once the load has returned.
2. About 320 instructions later, one branch is mispredicted.
3. The store queue cancels stores that have already retired. It then accepts no new stores.
4. The next `fence` waits for the store queue, which never drains.

Timer interrupts do not bring the hart back. The machine-mode handler starts, then hangs at its first memory instruction.

We simulated the core that `DefaultConfig` generates at 25153ef7cf40, using GSIM and our own memory model. The program stops at all four memory latencies that we tried (60 to 400 cycles). The control program differs in one instruction, which keeps the branch from being taken. It ends at all four latencies.

### Expected behavior

Mispredicted branches cancel younger stores only. Retired stores reach memory. The program below should therefore end with `a0 = 0`, as the control program does.

### Environment

- Software
  - clang version: 21.1.8 (for the program below)
  - java version: OpenJDK 21
  - mill version: 0.12.17
- Repo
  - XiangShan commit id: `25153ef7cf40b346292b4be9d2916f034fa33206`
- Build & Run
  - Build command: `mill -i xiangshan.runMain top.TopMain --config DefaultConfig --issue E.b --num-cores 1 --target chirrtl --llc OpenLLC --fpga-platform --reset-gen --disable-always-basic-diff --disable-perf`, followed by GSIM. We compiled with Chisel 7.13.0 (the branch uses 7.16.0-xiangshan-2).
  - Run command: our own memory model. The commands for your emulator are below.

### To Reproduce

Save the program below as `retired-stores.S` and build it twice:

```
FLAGS="--target=riscv64-unknown-elf -march=rv64ima_zicsr -mabi=lp64 -mcmodel=medany -mno-relax -nostdlib -static -fuse-ld=lld -Wl,-Ttext=0x80000000 -Wl,--no-relax -x assembler-with-cpp"
clang $FLAGS retired-stores.S -o fail.elf
clang $FLAGS -DCONTROL retired-stores.S -o control.elf
llvm-objcopy -O binary fail.elf fail.bin
llvm-objcopy -O binary control.elf control.bin
```

Then run both binaries:

```
make emu CONFIG=DefaultConfig EMU_THREADS=2 -j10
./build/emu -b 0 -e 0 -i fail.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
./build/emu -b 0 -e 0 -i control.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

We have not run your emulator. For `fail.bin`, we expect it to report that core 0 no longer commits instructions. For `control.bin`, we expect `HIT GOOD TRAP`.

<details>
<summary>retired-stores.S</summary>

```asm
# XiangShan kunminghu-v3, DefaultConfig: this user-mode program stops the hart for good.
# M mode only boots and reports. Rounds 0 and 1 run the same code. The branch behind the filler is taken in round 1 only, where it is mispredicted.
# With -DCONTROL the branch is never taken and the program ends. Right end: a0 = 0. If a0 = n + 1, store n of a round is missing.
#ifndef STORES
#define STORES 64                # 30 is the smallest number that we saw fail
#endif
  .option norvc
  .option norelax
  .text
  .globl _start
_start:                          # M mode
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li    t0, 1
  slli  t0, t0, 42
  csrc  mstatus, t0              # mstatus.MDT = 0
  la    t0, report
  csrw  mtvec, t0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0              # user mode may use all memory
  li    t0, 0x1800
  csrc  mstatus, t0
  la    t0, user
  csrw  mepc, t0
  mret
  .balign 64
user:                            # U mode
  li    s1, 0x80010000           # the doublewords
  li    s2, 0x80100000           # one untouched line per round
  li    s0, 0                    # round
round:
  addi  s4, s0, 1                # value of this round
  .set i, 0
  .rept STORES
  sd    x0, i(s1)                # the lines are in the L1D and owned
  .set i, i+8
  .endr
  slli  t0, s0, 16
  add   a0, s2, t0
#ifdef CONTROL
  li    a1, 0
#else
  mv    a1, s0
#endif
  fence rw, rw
  ld    t0, 0(a0)                # misses in every cache and holds the head of the ROB
  .set i, 0
  .rept STORES
  sd    s4, i(s1)                # they finish and retire when the load is back
  .set i, i+8
  .endr
  .rept 40                       # filler: 160 ROB entries, two instructions each
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  auipc gp, 0
  .endr
  xor   x0, s4, s1
  bnez  a1, 1f                   # not taken in round 0, taken in round 1
  xor   x0, s4, s1
1:
  fence rw, rw                   # never completes in round 1
  .set i, 0
  .rept STORES
  ld    t1, i(s1)
  li    a0, i/8 + 1
  bne   t1, s4, 2f
  .set i, i+8
  .endr
  addi  s0, s0, 1
  li    t0, 2
  bne   s0, t0, round
  li    a0, 0
2:
  ecall
  .balign 64
report:                          # M mode
  .word 0x0005006b               # the trap of XiangShan's emulator, code in a0
  j     .
```

</details>

### Additional context

**Cause** in `src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala`:
- Line 184 cancels stores by ROB age alone. This comparison inverts once the branch is 160 or more ROB entries behind the store. Retired stores that still wait in the queue then count as younger than the branch.
- The state `release` (lines 236 to 248) should let retired stores leave first. It ends after one group because dequeuing clears `allocated` one cycle before the head pointer moves (lines 165 and 270).
- The cancel then moves the tail of the queue behind its head (line 215), which blocks the queue.

**History**: 9051202e6803 (16 September) introduced the defect. In our tests of the queue alone, the version just before it keeps all stores. #7303 made the defect easier to reach because the queue now takes four entries every second cycle, down from eight.

**Repair**: the change below keeps the queue in `release` while a group is leaving. With this change, all 40 runs that stop today end with all stores in memory. Our 20 control runs still end.

```diff
--- a/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
@@ -233,7 +233,9 @@
 
   enqPtrVec := enqPtrVecNext
 
-  val headIsRetired = dataEntries(deqPtrHead.value).robIdx.isBeforeSlot(robHeadPtr) && ctrlEntries(deqPtrHead.value).allocated
+  // A dequeued group clears `allocated` one cycle before the head pointer moves. More retired stores can follow it.
+  val headIsRetired = retireVec.reduce(_ || _) ||
+    dataEntries(deqPtrHead.value).robIdx.isBeforeSlot(robHeadPtr) && ctrlEntries(deqPtrHead.value).allocated
   //redirect logic
   switch(state) {
     is(WalkState.idle) {
```

**Related**: #7358 and #7465 concern the store queue of `kunminghu-v2`. #6597 reports another stall in this file that needs a segmented vector store.

**AI use**: Claude Opus 5.6 (in Claude Code) wrote this report, the program and the repair.
