## Summary

On `kunminghu-v3`, `VirtualStoreQueue` computes the retire mask `retireCarryVec` relative to `deqPtrVec` in cycle T
and applies it one cycle later (`retireVec := RegNext(retireCarryVec)`), in cycle T+1. If a retire is already being
applied in cycle T, `deqPtrVec` advances by `retireCount` at the end of T, so in T+1 the mask selects entries that are
shifted by that amount. The `reqNum` sum is taken over the wrong entries and `XSError("retirePtr update error!")`
fires.

## Where

`src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala`:

```scala
val retireBaseVec = VecInit((0 until CommitWidth).map(i =>
  retireRobIdxVec(i).isBeforeSlot(robHeadPtr) && retireAllocatedVec(i)))   // relative to deqPtrVec (cycle T)
val retireCount = PopCount(retireVec)
val deqPtrVecNext = deqPtrVec.map(_ + retireCount)
...
retireCarryVec(i) := (retireBaseVec(i) && retireCarryVec(i - 1)) || releaseHit
retireVec(i) := RegNext(retireCarryVec(i), false.B)                        // used in cycle T+1
...
deqReqNumVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).reqNum.asUInt))  // read with deqPtrVec of T+1
deqPtrVec := deqPtrVecNext
```

In the normal path the problem is masked. Entries retired in T are no longer `allocated` in T+1, so `retireBaseVec`
cannot select them twice. The `preCommitRelease` lanes (`releaseHit`) do not go through that check. A release lane
set in the cycle right after a retire therefore produces a mask that is off by the number of entries just retired.

## What we observe

Reproducer: a single unit-stride `vse8.v` with `vl=1`, `e8`, `m8` and a base address at offset 7 from a 64-byte
boundary (source below, 30 committed instructions). The store is split into 8 uops that occupy 8 VSQ entries
with `reqNum = 1` each. In the waveform (MinimalConfig):

- cycles 2156 and 2157: the first two entries are released one per cycle through the pre-commit path;
- cycle 2158: a 6-lane mask computed against the previous `deqPtr` is applied. It includes entry 8, which is not
  allocated and keeps a stale `reqNum`, so the sum is 32 instead of 6;
- `retirePtr update error!` fires at time 2164, and the run aborts after 30 instructions.

We have not determined why only a misaligned base triggers the release-after-retire sequence. With base offset 0
(`vl` = 1, 7, 17, 123) the same store passes.

## When it shows up

The logic is the same at `ce3ea79074` (the base of PR #6628) and at `3b3f15c9bd`. The only change to this file in
between is the compressed ROB (`5bad13640d`, `321029dfa2`), which replaced the ROB-index comparisons with
`isBeforeSlot` / `isSameSlot`. Our hypothesis is that this changes the timing so that releases and retires now happen
in consecutive cycles. We have not confirmed this.

On current `kunminghu-v3` the reproducer first fails for another reason: vector stores write the whole register group
regardless of `vl` (#6659), and difftest reports a store mismatch. The VSQ error becomes visible once vector stores
honour `vl`. We hit it with PR #6628 rebased onto `3b3f15c9bd`:

| Build (MinimalConfig, difftest vs. NEMU) | `vse8` misaligned (4 cases) | other vector tests (34) |
|---|---|---|
| PR #6628 at `c0dd59c8e4` on its base `ce3ea79074` | pass | 33/34 (`vcopy`, see PR #6628) |
| PR #6628 rebased onto `3b3f15c9bd` | **4 fail, `retirePtr update error!`** | 33/34 |
| same, minus #6822 or minus #6768 | 4 fail | 33/34 |
| same, plus the test patch below | pass | 33/34 |

Scalar workloads are not affected in our runs. About 3,000 SPEC CPU 2026 checkpoint runs with a kernel without vector
code show 0 occurrences of this error.

## Test patch (diagnostic, not a proposed fix)

Do not compute a new retire mask while one is being applied (commit 64b8b8dea5 on branch `fix-mem-vsq-retire-mask-test`, linked below):

```scala
private val retireInFlight = retireVec.asUInt.orR
retireCarryVec(i) := (... original expression ...) && !retireInFlight
```

With it, all 8 `vse8` cases (offsets 0 and 7) pass. `coremark-2-iteration` and `microbench` pass difftest with seeds 0
and 1, with unchanged cycle counts (518,517 and 341,447). This patch can delay a retire by one cycle after every retire,
which may cost store throughput. A real fix would probably compute the mask against `deqPtrVecNext`, or shift it by
`retireCount`, instead of waiting a cycle. We have not measured the cost or tried that version.

## How to reproduce

1. Build `emu` with `CONFIG=MinimalConfig` from branch
   [`fix-vector-pr6628-rebase`](https://github.com/antoniofloresgil/XiangShan-upstream/tree/fix-vector-pr6628-rebase).
   It contains the commits of PR #6628 replayed onto `3b3f15c9bd` with their original authors. Branch
   [`fix-mem-vsq-retire-mask-test`](https://github.com/antoniofloresgil/XiangShan-upstream/tree/fix-mem-vsq-retire-mask-test)
   adds the test patch on top.
2. Assemble the program below (rv64gcv, linked at `0x80000000`, raw binary).
3. Run `./build/emu -i vse8-misaligned.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`.

Related: #6659, PR #6628.

<details><summary>Reproducer: vse8-misaligned.S</summary>

```asm
  .text
  .globl _start
_start:
  li t0, 0x200
  csrs mstatus, t0
  li t0, 128
  vsetvli t1, t0, e8, m8, ta, ma
  vmv.v.i v0, 5
  li t0, 1
  vsetvli t1, t0, e8, m8, ta, ma
  la a0, dst
  addi a0, a0, 7
  vse8.v v0, (a0)
  .rept 40
  addi t2, t2, 1
  .endr
  la a0, dst          # read back with scalar loads so a wrong memory value reaches a GPR
  ld s2, 0(a0)
  ld s3, 8(a0)
  ld s4, 16(a0)
  ld s5, 120(a0)
  ld s6, 128(a0)
  .rept 20
  addi t2, t2, 1
  .endr
  li a0, 0
  .word 0x0000006b
1: j 1b
  .align 6
dst: .fill 256, 1, 0xaa
```

</details>
