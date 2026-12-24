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

A committed scalar store (`sd`) can be silently dropped from `StoreQueue` and never written to memory when it commits in the same ROB row behind 48 vector store flows (`3 x vsse8.v`, 16 elements each) and a younger mispredicted branch 160 ROB entries later redirects before `StoreQueue` finishes propagating `committed` across all 49 entries. A subsequent `ld` to the same address reads stale `0` instead of the committed value `0x1122334455667788`.

First, ROB sends `io.lsq.pendingPtr := RegNext(deqPtr)` to `StoreQueue`, and `StoreQueue` registers `io.rob.pendingPtr` one additional cycle via `GatedRegNext`:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:867-868
  io.lsq.pendingPtr := RegNext(deqPtr)
  io.lsq.pendingPtrNext := RegNext(deqPtrVec_next.head)
```

Second, `StoreQueue` marks at most `CommitWidth` (8) entries `committed(ptr) := true.B` per cycle starting from `cmtPtrExt(0)` once `isNotAfter(uop(ptr).robIdx, GatedRegNext(io.rob.pendingPtr))` holds, and gates each slot's commit on `!needCancel(ptr)`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1153-1182
  for (i <- 0 until CommitWidth) {
    // don't mark misalign store as committed
    val ptr = cmtPtrExt(i).value
    val isCommit = WireInit(false.B)
    when (
      allocated(ptr) &&
      isNotAfter(uop(ptr).robIdx, GatedRegNext(io.rob.pendingPtr)) &&
      !needCancel(ptr) &&
      (!waitStoreS2(ptr) || isVec(ptr))) {
      if (i == 0){
        // TODO: fixme for vector mmio
        when ((mmioState === s_idle) || (mmioState === s_wait && scommit > 0.U)){
          when ((isVec(ptr) && vecMbCommit(ptr)) || !isVec(ptr)) {
            isCommit := true.B
            committed(ptr) := true.B
            commitVec(0) := true.B
          }
        }
      } else {
        when ((isVec(ptr) && vecMbCommit(ptr)) || !isVec(ptr)) {
          isCommit := commitVec(i - 1) || committed(ptr)
          committed(ptr) := commitVec(i - 1) || committed(ptr)
          commitVec(i) := commitVec(i - 1)
        }
      }
    }
  }

  commitCount := PopCount(commitVec)
  cmtPtrExt := cmtPtrExt.map(_ + commitCount)
```

When ROB commits a row at cycle `u` (`deqPtr` advances `1:88 -> 1:96`) containing a non-store instruction at slot `mod8 = 0` (`1:88`), three 16-flow `vsse8.v` instructions at `1:89..1:91` (48 `StoreQueue` entries), and a scalar `sd` at `1:92` (the 49th `StoreQueue` entry, slot `45`), `GatedRegNext(io.rob.pendingPtr)` equals `1:88` at `u + 2` (where `isNotAfter(1:89, 1:88)` is false) and advances to `1:96` at `u + 3`. Because `StoreQueue` advances `cmtPtrExt` by 8 entries per cycle, `committed(45)` remains `0` through cycle `u + 9` and would only set on `u + 9 -> u + 10`.

Third, `RobPtr.needFlush` compares circular ROB pointers with `isAfter`, and `StoreQueue` computes `needCancel(i)` using `!committed(i)` without tracking ROB commit independently:

```scala
// src/main/scala/xiangshan/backend/rob/RobBundles.scala:211-214
  def needFlush(redirect: Valid[Redirect]): Bool = {
    val flushItself = redirect.bits.flushItself() && this === redirect.bits.robIdx
    redirect.valid && (flushItself || isAfter(this, redirect.bits.robIdx))
  }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1499-1505
  for (i <- 0 until StoreQueueSize) {
    needCancel(i) := allocated(i) && !committed(i) && uop(i).robIdx.needFlush(io.brqRedirect)
    when (needCancel(i)) {
      allocated(i) := false.B
      completed(i) := false.B
    }
  }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1518-1528
  val lastCycleCancelCount = PopCount(RegEnable(needCancel, io.brqRedirect.valid)) // 1 cycle after redirect
  val lastCycleRedirect = RegNext(io.brqRedirect.valid) // 1 cycle after redirect
  val enqNumber = validVStoreFlow.reduce(_ + _)

  val lastlastCycleRedirect=RegNext(lastCycleRedirect)// 2 cycle after redirect
  val redirectCancelCount = RegEnable(lastCycleCancelCount + lastEnqCancel, 0.U, lastCycleRedirect) // 2 cycle after redirect

  when (lastlastCycleRedirect) {
    // we recover the pointers in 2 cycle after redirect for better timing
    enqPtrExt := VecInit(enqPtrExt.map(_ - redirectCancelCount))
  }.otherwise {
```

A younger `bne` at `robIdx = 0:92` (exactly `RobSize = 160` entries after the committed `sd` at `1:92`, so opposite flag and equal value) dispatches at `u + 2` and delivers `io.brqRedirect` to `StoreQueue` at `u + 9`. At cycle `u + 9`, `committed(45)` is still `0`, `isAfter(1:92, 0:92)` wraps to `true`, and `needCancel(45)` fires. This blocks `commitVec(0)`, clears `allocated(45) := false.B`, includes slot `45` in `redirectCancelCount`, and rolls `enqPtrExt` back over the committed scalar store, permanently dropping the store so later loads read `0`.

### Expected behavior

The ROB-committed scalar store `sd s3, 0(s2)` is never cancelled by a younger branch redirect; the subsequent `ld t0, 0(s2)` reads `0x1122334455667788`, prints `OK`, passes NEMU difftest, and exits with `HIT GOOD TRAP`.


### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores, Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  ```

### To Reproduce

[storequeue-vec-commit-lag-cancel.zip](https://github.com/user-attachments/files/36720973/storequeue-vec-commit-lag-cancel.zip)

Attachment: `storequeue-vec-commit-lag-cancel.zip`. It contains `sq-commit-lag.S`, `link.ld`, `build.sh` (rebuilds all three `.bin` images and checks `SHA256SUMS`), the positive image (`sq-commit-lag.bin`), two 1-knob controls (`control-mod8-align.bin`, swapping only the single `auipc` from before `vsse8.v` to after `sd` so `vsse8.v` starts at `mod8 = 0` and `StoreQueue` commits one cycle earlier; and `control-no-mispredict.bin`, keeping the exact `mod8 = 1..4` layout without mispredicting the branch), and a short README.

```bash
unzip storequeue-vec-commit-lag-cancel.zip -d repro && cd repro && sh build.sh
./build/emu -i sq-commit-lag.bin          --diff <nemu-so> -C 15000
./build/emu -i sq-commit-lag.bin          --no-diff        -C 15000
./build/emu -i control-mod8-align.bin     --diff <nemu-so> -C 15000
./build/emu -i control-no-mispredict.bin  --diff <nemu-so> -C 15000
```

| Image | Target / Mode | Result |
|---|---|---|
| `sq-commit-lag.bin` | 1C (`--diff`) | `t0 different at pc = 0x00800003cc, right = 0x1122334455667788, wrong = 0x0000000000000000`; `ABORT at pc = 0x800003cc`, `Guest cycle spent: 4,699` |
| `sq-commit-lag.bin` | 1C (`--no-diff`) | Prints `LOST`; `HIT BAD TRAP at pc = 0x80000438`, `Guest cycle spent: 5,047` |
| `sq-commit-lag.bin` | 2C (`--diff` & `--no-diff`) | Prints `LOST`; `HIT BAD TRAP at pc = 0x80000438`, `Guest cycle spent: 5,106` |
| `control-mod8-align.bin` | 1C & 2C (`--diff` & `--no-diff`) | Prints `OK`; `HIT GOOD TRAP at pc = 0x800003e0`, `Guest cycle spent: 4,903 (1C) / 4,962 (2C)` |
| `control-no-mispredict.bin` | 1C & 2C (`--diff` & `--no-diff`) | Prints `OK`; `HIT GOOD TRAP at pc = 0x800003f0`, `Guest cycle spent: 4,998 (1C) / 5,057 (2C)` |

### Additional context

_No response_
