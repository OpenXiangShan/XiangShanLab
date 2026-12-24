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

A multi-row ROB rollback can pre-arm `deqVlsCanCommit` during `s_walk`, causing ROB to act on a vector load/store at the ROB head immediately upon returning to `s_idle` without waiting for `ExceptionGen`'s 3-cycle writeback merge pipeline. This produces two architectural failures:

1. **Swallowed exception (`vstart != 0`)**: a faulting non-segment vector load (`vle32.v` with `vstart = 1`, taking a PMP Load Access Fault on element 1) commits cleanly without entering `mtvec`, falling straight through to the next instruction with `mcause = 0`, `mepc` unchanged, and `vstart = 0`.
2. **Corrupted `vstart` and vector destination register (`vstart == 0`)**: an ordinary `vstart = 0` multi-uop indexed vector load (`vluxei64.v v8, (s2), v2`, `e64, m2, vl = 4`) whose higher-index uop 1 faults early (`vstart = 2`) and lower-index uop 0 faults late (`vstart = 0`) on rollback exit takes the trap with `vstart = 2` instead of `0` and leaves corrupted data in `v8`.

First, `robDeqGroup` is shared between commit rows (`state === s_idle`) and rolled-back rows (`state === s_walk`), while `rawInfo(0)` (`deqPtrEntry`) always indexes `robDeqGroup` by `deqPtr(2, 0)`:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:244-263
  val changeBankAddrToDeqPtr = (walkPtrVec.head + CommitWidth.U) > lastWalkPtr
  when(io.redirect.valid){
    robBanksRaddrNextLine := UIntToOH(walkPtrHead.value(walkPtrHead.value.getWidth-1, bankAddrWidth))
  }.elsewhen(allCommitted || io.commits.isWalk && !changeBankAddrToDeqPtr){
    robBanksRaddrNextLine := Mux(robBanksRaddrThisLine.head(1) === 1.U, 1.U, robBanksRaddrThisLine << 1)
  }.elsewhen(io.commits.isWalk && changeBankAddrToDeqPtr){
    robBanksRaddrNextLine := UIntToOH(deqPtr.value(deqPtr.value.getWidth-1, bankAddrWidth))
  }.otherwise(
    robBanksRaddrNextLine := robBanksRaddrThisLine
  )
  val robDeqGroup = Reg(Vec(bankNum, new RobCommitEntryBundle))
  val rawInfo = VecInit((0 until CommitWidth).map(i => robDeqGroup(deqPtrVec(i).value(bankAddrWidth-1, 0)))).toSeq
  ...
  for (i <- 0 until CommitWidth) {
    connectCommitEntry(robDeqGroup(i), robBanksRdataThisLineUpdate(i))
    when(allCommitted){
      connectCommitEntry(robDeqGroup(i), robBanksRdataNextLineUpdate(i))
    }
  }
```

Second, `deqVlsCanCommit` delays `(deqIsVlsException || deqIsVlsFlushPipe) && deqPtrEntry.commit_w` by 2 cycles so `ExceptionGen` can finish merging late vector writebacks, but omits `&& state === s_idle`:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:572-591
  val deqPtrEntry = rawInfo(0)
  ...
  val deqNeedFlush = deqPtrEntry.needFlush && deqPtrEntry.commit_v && deqPtrEntry.commit_w
  val deqHitExceptionGenState = exceptionDataRead.valid && exceptionDataRead.bits.robIdx === deqPtr
  val deqNeedFlushAndHitExceptionGenState = deqNeedFlush && deqHitExceptionGenState
  val exceptionGenStateIsException = exceptionDataRead.bits.exceptionVec.asUInt.orR || exceptionDataRead.bits.singleStep || TriggerAction.isDmode(exceptionDataRead.bits.trigger)
  val commit_w_delay = RegNext(deqPtrEntry.commit_w)
  val deqHasException = deqNeedFlushAndHitExceptionGenState && exceptionGenStateIsException && commit_w_delay
  val deqHasFlushPipe = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.flushPipe && !deqHasException && commit_w_delay
  ...
  val deqIsVlsException = deqHasException && deqPtrEntry.isVls && !exceptionDataRead.bits.isEnqExcp
  val deqIsVlsFlushPipe = deqHasFlushPipe && deqPtrEntry.isVls
  val deqCanException = deqHasException && (!deqIsVlsException || deqVlsCanCommit)
  val deqCanFlushPipe = deqHasFlushPipe && (!deqIsVlsFlushPipe || deqVlsCanCommit)
  // delay 2 cycle wait exceptionGen out
  // vls exception can be committed only when RAB commit all its reg pairs
  deqVlsCanCommit := RegNext(RegNext((deqIsVlsException || deqIsVlsFlushPipe) && deqPtrEntry.commit_w)) && rab.io.status.commitEnd
```

During `s_walk`, `deqHitExceptionGenState` stays true whenever `ExceptionGen.current` already holds an entry for `deqPtr` (either `flushPipe = 1` from enqueue in Case 1, or the early higher-index uop 1 fault in Case 2). If the same column `deqPtr(2, 0)` of the walked rows has `commit_w = 1` on the penultimate walk cycle (setting `commit_w_delay`) and `commit_w = 1, isVls = 1, needFlush = 1` on the next walk cycle (from a younger completed vector load/store), `(deqIsVlsException || deqIsVlsFlushPipe) && deqPtrEntry.commit_w` evaluates to `1` during `s_walk` and pre-arms the 2-stage `RegNext` chain so `deqVlsCanCommit = 1` on the first `s_idle` cycle after rollback finishes.

Third, `ExceptionGen` requires 3 cycles (`s0 -> s1 -> s2`) to merge a late vector writeback into `current`, and clears both `currentValid` and `s1_out_valid` when `io.flush` asserts:

```scala
// src/main/scala/xiangshan/backend/rob/ExceptionGen.scala:102-108
  val s0_out_valid = wb_valid.map(x => RegNext(x))
  val s0_out_bits = wb_bits.zip(wb_valid).map{ case(b, v) => RegEnable(b, v)}

  // s1: compare last six and current flush
  val s1_valid = VecInit(s0_out_valid.zip(s0_out_bits).map{ case (v, b) => v && !(b.robIdx.needFlush(io.redirect) || io.flush) })
  val s1_out_bits = RegEnable(getOldest(s0_out_valid, s0_out_bits), s1_valid.asUInt.orR)
  val s1_out_valid = RegNext(s1_valid.asUInt.orR)
```

```scala
// src/main/scala/xiangshan/backend/rob/ExceptionGen.scala:118-140
  val current_flush = current.robIdx.needFlush(io.redirect) || io.flush
  val s1_flush = s1_out_bits.robIdx.needFlush(io.redirect) || io.flush

  val isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn
  when (currentValid) {
    when (current_flush) {
      currentValid := Mux(s1_flush, false.B, s1_out_valid)
    }
    when (s1_out_valid && !s1_flush) {
      ...
      }.elsewhen (current.robIdx === s1_out_bits.robIdx) {
        current.exceptionVec := Mux(isVecUpdate, s1_out_bits.exceptionVec, current.exceptionVec)
        current.hasException := Mux(isVecUpdate, s1_out_bits.hasException, current.hasException)
        current.flushPipe := (s1_out_bits.flushPipe || current.flushPipe) && !s1_out_bits.exceptionVec.asUInt.orR
        ...
        current.vstart    := Mux(isVecUpdate, s1_out_bits.vstart,     current.vstart)
        current.vstartEn  := Mux(isVecUpdate, s1_out_bits.vstartEn,   current.vstartEn)
```

Fourth, on the rollback-exit cycle (`state === s_idle`), the ROB head's late faulting writeback is still in `ExceptionGen` stage `s1`, yet `deqVlsCanCommit` is already `1`. `io.flushOut.valid` fires immediately:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:644-653
  io.flushOut.valid := (state === s_idle) && deqPtrEntryValid && (intrEnable || deqCanException || deqCanFlushPipe) && !lastCycleFlush
  ...
  io.flushOut.bits.level := Mux(deqHasReplayInst || intrEnable || deqHasException || needModifyFtqIdxOffset, RedirectLevel.flush, RedirectLevel.flushAfter) // TODO use this to implement "exception next"
  io.flushOut.bits.interrupt := true.B
  io.flushOut.bits.satpFlush := isFlushPipe && exceptionDataRead.bits.satpFlushPipe
  io.flushOut.bits.isVlsException := deqHasException && deqIsVlsException
```

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:790-794
  when(deqHasCommitted){
    deqHasFlushed := false.B
  }.elsewhen(deqNeedFlush && io.flushOut.valid && !io.flushOut.bits.flushItself()){
    deqHasFlushed := true.B
  }
```

In Case 1, `DecodeUnitComp` sets `blockBackward` and `flushPipe` for `vstart != 0` at lines 209–210, then overwrites `blockBackward` with `is*Segment` for non-segment vector loads/stores, allowing younger instructions and a rollback behind the `vstart = 1` ROB head while keeping `flushPipe = 1`:

```scala
// src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala:207-210
  // when vstart is not zero, the last uop will modify vstart to zero
  // therefore, blockback and flush pipe
  csBundle(numOfUop - 1.U).blockBackward := vstartReg =/= 0.U
  csBundle(0.U).flushPipe := vstartReg =/= 0.U
```

```scala
// src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala:1763-1764
      csBundle.head.waitForward := isUsSegment
      csBundle(numOfUop - 1.U).blockBackward := isUsSegment
```

Because `ExceptionGen.current` still has `flushPipe = 1, exceptionVec = 0` on the rollback-exit cycle, ROB fires `io.flushOut` with `RedirectLevel.flushAfter`, wipes `ExceptionGen` (erasing the Load Access Fault still in `s1`), latches `deqHasFlushed := true.B`, and commits the faulting `vle32.v` without trapping.

In Case 2, `vstart == 0` requires no `DecodeUnitComp` overwrite (`blockBackward` is legitimately `0`). Because `ExceptionGen.current` still holds uop 1's `vstart = 2` while uop 0's `vstart = 0` fault is still in `s1`, ROB fires `io.flushOut` with `isVlsException = 1` and commits `vstart = 2` to CSR instead of `0` while corrupting `v8`.

### Expected behavior

In Case 1, the faulting `vle32.v` (`vstart = 1`) traps to `m_trap_vec` with `mcause = 5`, `mepc = 0x8000012c`, `mtval = 0x80020000`, and `vstart = 1`, printing `OK` and exiting with `HIT GOOD TRAP`.

In Case 2, the faulting `vluxei64.v` (`vstart = 0`) traps to `m_trap_vec` with `mcause = 5`, `vstart = 0`, and unmodified `v8 = 0`, printing `OK` and exiting with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores, Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  ```

### To Reproduce

[rob-vls-cancommit-rollback-race.zip](https://github.com/user-attachments/files/36721218/rob-vls-cancommit-rollback-race.zip)

Attachment: `rob-vls-cancommit-rollback-race.zip`. It contains `rob-vls-drop-trap.S` (Case 1, `vstart = 1`), `rob-vls-wrong-vstart.S` (Case 2, `vstart = 0`), `link.ld`, `build.sh` (rebuilds all four `.bin` images and checks `SHA256SUMS`), both positive images (`rob-vls-drop-trap.bin`, `rob-vls-wrong-vstart.bin`), their 1-instruction controls (`control-drop-trap.bin`, `control-wrong-vstart.bin`, built with `-DCONTROL=1`, flipping only the younger branch `beq` -> `bne` so no rollback occurs), and a short README.

```bash
unzip rob-vls-cancommit-rollback-race.zip -d repro && cd repro && sh build.sh
./build/emu -i rob-vls-drop-trap.bin     --diff <nemu-so> -C 15000
./build/emu -i rob-vls-drop-trap.bin     --no-diff        -C 15000
./build/emu -i control-drop-trap.bin     --diff <nemu-so> -C 15000
./build/emu -i rob-vls-wrong-vstart.bin  --diff <nemu-so> -C 15000
./build/emu -i rob-vls-wrong-vstart.bin  --no-diff        -C 15000
./build/emu -i control-wrong-vstart.bin  --diff <nemu-so> -C 15000
```

| Image | Target / Mode | Result |
|---|---|---|
| `rob-vls-drop-trap.bin` | 1C & 2C (`--diff`) | `mode/mepc/mtval/mcause/vstart different at pc = 0x0080000168` (`mcause: right=5 wrong=0`, `vstart: right=1 wrong=0`); `ABORT at pc = 0x80000168`, `Guest cycle spent: 4,761 (1C) / 4,820 (2C)` |
| `rob-vls-drop-trap.bin` | 1C & 2C (`--no-diff`) | Prints `BUG`; `HIT BAD TRAP at pc = 0x80000204`, `Guest cycle spent: 5,075 (1C) / 5,134 (2C)` |
| `control-drop-trap.bin` | 1C & 2C (`--diff` & `--no-diff`) | Prints `OK`; `HIT GOOD TRAP at pc = 0x8000025c`, `Guest cycle spent: 5,000 (1C) / 5,059 (2C)` |
| `rob-vls-wrong-vstart.bin` | 1C & 2C (`--diff`) | `v8_low`/`v8_high` corrupted and `vstart different at pc = 0x008000015c, right = 0, wrong = 2`; `ABORT at pc = 0x8000015c`, `Guest cycle spent: 4,743 (1C) / 4,802 (2C)` |
| `rob-vls-wrong-vstart.bin` | 1C & 2C (`--no-diff`) | Prints `VST`; `HIT BAD TRAP at pc = 0x800002a0`, `Guest cycle spent: 5,056 (1C) / 5,115 (2C)` |
| `control-wrong-vstart.bin` | 1C & 2C (`--diff` & `--no-diff`) | Prints `OK`; `HIT GOOD TRAP at pc = 0x80000258`, `Guest cycle spent: 4,978 (1C) / 5,037 (2C)` |


### Additional context

_No response_
