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

When a trapping vector load or store (for example, an S-mode `vse32.v` raising Store/AMO Access Fault `scause = 7` delegated to `stvec`) is immediately followed at the trap handler entry by another trapping vector load (`vle32.v` raising Load Access Fault `mcause = 5`, at element 0 with `vstart = 0` or element 1 with `vstart = 1`) with no intervening instruction committing between the two traps, the core permanently deadlocks before executing the second trap handler (`mtvec`), firing zero RTL assertions.

First, when the first trapping vector load/store reaches ROB head, `handleVlsExcp` sets `deqVlsExcpLock := true.B` and pulses `deqVlsExceptionNeedCommit := true.B` once, but `deqVlsExcpLock` is cleared only when `deqPtrVec.head =/= deqPtrVec_next.head`:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:585-608
  val deqIsVlsException = deqHasException && deqPtrEntry.isVls && !exceptionDataRead.bits.isEnqExcp
  val deqIsVlsFlushPipe = deqHasFlushPipe && deqPtrEntry.isVls
  val deqCanException = deqHasException && (!deqIsVlsException || deqVlsCanCommit)
  val deqCanFlushPipe = deqHasFlushPipe && (!deqIsVlsFlushPipe || deqVlsCanCommit)
  // delay 2 cycle wait exceptionGen out
  // vls exception can be committed only when RAB commit all its reg pairs
  deqVlsCanCommit := RegNext(RegNext((deqIsVlsException || deqIsVlsFlushPipe) && deqPtrEntry.commit_w)) && rab.io.status.commitEnd

  // lock at assertion of deqVlsExceptionNeedCommit until condition not assert
  val deqVlsExcpLock = RegInit(false.B)
  val handleVlsExcp = deqIsVlsException && deqVlsCanCommit && !deqVlsExcpLock && state === s_idle
  when(handleVlsExcp) {
    deqVlsExcpLock := true.B
  }.elsewhen(deqPtrVec.head =/= deqPtrVec_next.head) {
    deqVlsExcpLock := false.B
  }

  // Only assert once when deqVlsExcp occurs until condition not assert to avoid multi message passed to RAB
  when (deqVlsExceptionNeedCommit) {
    deqVlsExceptionNeedCommit := false.B
  }.elsewhen(handleVlsExcp){
    deqVlsExceptionCommitSize := deqPtrEntry.realDestSize
    deqVlsExceptionNeedCommit := true.B
  }
```

Second, because an exception asserts `redirectOutValid` in `RobDeqPtrWrapper`, `deqPtrVec_next` holds `deqPtrVec` across the trap redirect instead of advancing. Consequently `deqPtrVec.head =/= deqPtrVec_next.head` never becomes true, and `deqVlsExcpLock` remains latched `true.B` when execution enters the first trap handler:

```scala
// src/main/scala/xiangshan/backend/rob/RobDeqPtrWrapper.scala:67-98
  val exceptionEnable = io.deq_w(deqPosition) && io.exception_state.valid && io.exception_state.bits.not_commit && io.exception_state.bits.robIdx === deqPtrVec(0)
  val redirectOutValid = io.state === 0.U && io.deq_v(deqPosition) && (intrEnable || exceptionEnable)
  ...
  val deqPtrVec_next = Mux(io.state === 0.U && !redirectOutValid && !io.blockCommit, commitDeqPtrVec, deqPtrVec)

  deqPtrVec := deqPtrVec_next

  io.next_out := deqPtrVec_next
  io.out      := deqPtrVec
```

Third, when the first instruction at `stvec` is a trapping vector load (`vle32.v`) with no prior instruction committing to advance `deqPtrVec.head`, the stale `deqVlsExcpLock = true.B` suppresses `handleVlsExcp` and `deqVlsExceptionNeedCommit`. `Rob` therefore drives `rab.io.fromRob.commitSize := 0.U`, so `Rab` computes `newSpecialWalkSize = 0` on the redirect, never enters `s_special_walk`, and never sends `toVecExcpMod.logicPhyRegMap`:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:358-365
  val deqVlsExceptionNeedCommit = RegInit(false.B)
  val deqVlsExceptionCommitSize = RegInit(0.U(log2Up(MaxUopSize + 1).W))
  val deqVlsCanCommit= RegInit(false.B)
  rab.io.fromRob.commitSize := Mux(deqVlsExceptionNeedCommit, deqVlsExceptionCommitSize, commitSizeSum)
  rab.io.fromRob.walkSize := walkSizeSum
  rab.io.fromRob.vecLoadExcp.valid := RegNext(exceptionDataRead.valid && exceptionDataRead.bits.isVecLoad)
  rab.io.fromRob.vecLoadExcp.bits.isStrided := RegEnable(exceptionDataRead.bits.isStrided, exceptionDataRead.valid)
  rab.io.fromRob.vecLoadExcp.bits.isVlm := RegEnable(exceptionDataRead.bits.isVlm, exceptionDataRead.valid)
```

```scala
// src/main/scala/xiangshan/backend/rob/Rab.scala:133-144
  val newCommitSize = io.fromRob.commitSize
  val newWalkSize = io.fromRob.walkSize

  val commitSizeNxt = commitSize + newCommitSize - commitCount
  val walkSizeNxt = walkSize + newWalkSize - walkCount

  val newSpecialWalkSize = Mux(io.redirect.valid && !io.snpt.useSnpt, commitSizeNxt, 0.U)
  val specialWalkSizeNext = specialWalkSize + newSpecialWalkSize - specialWalkCount

  commitSize := Mux(io.redirect.valid && !io.snpt.useSnpt, 0.U, commitSizeNxt)
  specialWalkSize := specialWalkSizeNext
  walkSize := Mux(io.redirect.valid, 0.U, walkSizeNxt)
```

```scala
// src/main/scala/xiangshan/backend/rob/Rab.scala:255-263
  for (i <- 0 until RabCommitWidth) {
    val valid = (state === s_special_walk) && vecLoadExcp.valid && io.commits.commitValid(i)
    io.toVecExcpMod.logicPhyRegMap(i).valid := RegNext(valid)
    io.toVecExcpMod.logicPhyRegMap(i).bits match {
      case x =>
        x.lreg := RegEnable(io.commits.info(i).ldest, valid)
        x.preg := RegEnable(io.commits.info(i).pdest, valid)
    }
  }
```

Finally, `Rob` still asserts `vecExcpInfo.valid` unconditionally for the second trapping vector load, advancing `VecExcpDataMergeModule` from `State.noExcp` into `State.waitRab`. Because `Rab` never supplies `logicPhyRegMap`, `collectedAllRegMap` remains `false.B` indefinitely, keeping `o.status.busy` stuck `true.B` and permanently blocking `Rob`'s `io.enq.canAccept` / `io.enq.canAcceptForDispatch` so no instruction in `mtvec` can ever enqueue or commit:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:745-748
  vecExcpInfo.valid := exceptionHappen && !intrEnable && exceptionDataRead.bits.vstartEn && exceptionDataRead.bits.isVecLoad && !exceptionDataRead.bits.isEnqExcp
  when (exceptionHappen) {
    vecExcpInfo.bits.nf := exceptionDataRead.bits.nf
    vecExcpInfo.bits.vsew := exceptionDataRead.bits.vsew
```

```scala
// src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala:247-260
  collectedAllRegMap := ((~commitNeeded.asUInt).asUInt | (commitNeeded.asUInt & filteredRabCommited.asUInt & filteredRatCommited.asUInt)).andR

  switch(state) {
    is(State.noExcp) {
      when (i.fromExceptionGen.valid) {
        stateNext := State.waitRab
      }
    }
    is(State.waitRab) {
      when (collectedAllRegMap) {
        stateNext := State.mergeVd
        currentIdx := sWaitRab_useNewVdUntil
      }
    }
```

```scala
// src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala:486-486
  o.status.busy := DelayN(state.isOneOf(State.waitRab, State.mergeVd, State.mvOldVd), 1)
```

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:192-193
  io.enq.canAccept := allowEnqueue && !hasBlockBackward && rab.io.canEnq && vtypeBuffer.io.canEnq && !io.fromVecExcpMod.busy
  io.enq.canAcceptForDispatch := allowEnqueueForDispatch && !hasBlockBackward && rab.io.canEnqForDispatch && vtypeBuffer.io.canEnqForDispatch && !io.fromVecExcpMod.busy
```

### Expected behavior

A trapping vector load executed as the first instruction after an earlier trapping vector load/store completes its exception handling, clears `VecExcpDataMergeModule` back to `State.noExcp`, enters `mtvec`, prints `OK`, and reaches `HIT GOOD TRAP`.

### Environment

- XiangShan `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  # kunminghu-v2 1-core
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # kunminghu-v2 2-core (default and STOP_COND=0)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[rob-vls-excp-lock-deadlock.zip](https://github.com/user-attachments/files/36693827/rob-vls-excp-lock-deadlock.zip)

Attachment: `rob-vls-excp-lock-deadlock.zip`. It contains `vls-excp-lock-deadlock.S` (PMP TOR denies `[0x80020000, 0x80022000)` in S-mode; `medeleg` delegates only Store/AMO Access Fault `mcause = 7` to `stvec`, while Load Access Fault `mcause = 5` traps to `mtvec`), `link.ld`, `build.sh` (rebuilds all four images and verifies `SHA256SUMS`), two positive images (`vls-excp-lock-e0.bin` faulting on element 0 at `0x80020000`, and `vls-excp-lock-e1.bin` faulting on element 1 at `0x80020000` from base `0x8001fffc`), two 1-knob controls (`control-vls-excp-lock-e0.bin` and `control-vls-excp-lock-e1.bin`, where `CTRL=1` inserts a single `nop` at `stvec` before `vle32.v`), and a short README.

```bash
unzip rob-vls-excp-lock-deadlock.zip -d repro && cd repro
sh build.sh

./build/emu -i vls-excp-lock-e0.bin         --diff <nemu-so> -C 30000
./build/emu -i vls-excp-lock-e0.bin         --no-diff        -C 30000
./build/emu -i control-vls-excp-lock-e0.bin --diff <nemu-so> -C 30000

./build/emu -i vls-excp-lock-e1.bin         --diff <nemu-so> -C 30000
./build/emu -i vls-excp-lock-e1.bin         --no-diff        -C 30000
./build/emu -i control-vls-excp-lock-e1.bin --diff <nemu-so> -C 30000
```

| Image | Target / Mode | Result |
|---|---|---|
| `vls-excp-lock-e0.bin` | `kunminghu-v2` 1C, `--diff` | Prints `S`; `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; NEMU mismatch (`mode right = 3 wrong = 1`, `mcause right = 5 wrong = 0`, `mtval right = 0x80020000 wrong = 0`, `mepc right = 0x800000e0 wrong = 0x800000d0`); `Core 0: ABORT at pc = 0x80000144`, `instrCnt = 181, cycleCnt = 19,741` |
| `vls-excp-lock-e0.bin` | `kunminghu-v2` 1C, `--no-diff` | Prints `S`; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000144`, `instrCnt = 181, cycleCnt = 30,000`, zero assertions |
| `control-vls-excp-lock-e0.bin` | `kunminghu-v2` 1C, `--diff` & `--no-diff` | Prints `S` then `OK`; `Core 0: HIT GOOD TRAP at pc = 0x80000124`, `instrCnt = 195, cycleCnt = 5,043`, passes NEMU difftest |
| `vls-excp-lock-e1.bin` | `kunminghu-v2` 1C, `--diff` | Prints `S`; `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; same NEMU mismatch; `Core 0: ABORT at pc = 0x80000144`, `instrCnt = 182, cycleCnt = 19,742` |
| `vls-excp-lock-e1.bin` | `kunminghu-v2` 1C, `--no-diff` | Prints `S`; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000144`, `instrCnt = 182, cycleCnt = 30,000`, zero assertions |
| `control-vls-excp-lock-e1.bin` | `kunminghu-v2` 1C, `--diff` & `--no-diff` | Prints `S` then `OK`; `Core 0: HIT GOOD TRAP at pc = 0x80000124`, `instrCnt = 196, cycleCnt = 5,043`, passes NEMU difftest |
| `vls-excp-lock-e0.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` | Prints `S`; `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; same NEMU mismatch; `Core 0: ABORT at pc = 0x80000144`, `instrCnt = 181, cycleCnt = 19,800` |
| `vls-excp-lock-e0.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `S`; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000144`, `instrCnt = 181, cycleCnt = 30,000`, zero assertions |
| `control-vls-excp-lock-e0.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` & `--no-diff` | Prints `S` then `OK`; `Core 0: HIT GOOD TRAP at pc = 0x80000124`, `instrCnt = 195, cycleCnt = 5,102`, passes NEMU difftest |
| `vls-excp-lock-e1.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` | Prints `S`; `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; same NEMU mismatch; `Core 0: ABORT at pc = 0x80000144`, `instrCnt = 182, cycleCnt = 19,801` |
| `vls-excp-lock-e1.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `S`; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000144`, `instrCnt = 182, cycleCnt = 30,000`, zero assertions |
| `control-vls-excp-lock-e1.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` & `--no-diff` | Prints `S` then `OK`; `Core 0: HIT GOOD TRAP at pc = 0x80000124`, `instrCnt = 196, cycleCnt = 5,102`, passes NEMU difftest |

### Additional context

_No response_
