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

Under Sv39 + Sv39x4 two-stage translation with RVV enabled, when a single-uop strided vector load (`vlse16.v`, `e16, m1, vl = 8`) faults on element 4 (`lqIdx = L + 4`, G-stage page fault) while 48 younger cold non-GPF scalar loads execute ahead of it and fill the `load_filter` partition, the core enters a permanent livelock with no assertion fired. `robPendingPtr` freezes on `vlse16.v`, `ldWbPtr` freezes at `L`, `el4` never gets replayed out of `LoadQueueReplay`, and all three load replay banks spin indefinitely in an 18-cycle limit cycle (14 replay cycles + 4 cooldown cycles) until timeout (`EXCEEDING CYCLE/INSTR LIMIT` under `--no-diff`, 15,000-cycle stuck abort under NEMU difftest).

`VLSplitBufferImp` assigns consecutive `lqIdx = issueUop.lqIdx + splitIdx` to elements `el0..el7`. Because `VirtualLoadQueue` gates per-element completion with `!io.ldin(i).bits.isvec` and only commits vector load entries once `VMergeBuffer` finishes the entire uop (`entries(i).allReady()`), `ldWbPtr` stays frozen at `L` even after `el0..el3` complete:

```scala
// src/main/scala/xiangshan/mem/vector/VSplit.scala:525-526
class VLSplitBufferImp(implicit p: Parameters) extends VSplitBuffer(isVStore = false){
  io.out.bits.uop.lqIdx := issueUop.lqIdx + splitIdx
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:232-234
    when (vecLdCommit(i) && isvec(i)) {
      committed(i) := true.B
    }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:262-269
    when (io.ldin(i).valid) {
      val hasExceptions = ExceptionNO.selectByFu(io.ldin(i).bits.uop.exceptionVec, LduCfg).asUInt.orR
      when (!need_rep && need_valid && !io.ldin(i).bits.isvec) {
        committed(loadWbIndex) := true.B
...
      }
    }
```

```scala
// src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:356-360
  for (i <- 0 until uopSize){
    when(allocated(i) && entries(i).allReady() && !needCancel(i)){
      uopFinish(i) := true.B
    }
  }
```

In `LoadQueueReplay.scala`, program-order oldest selection only checks `OldestSelectStride = 4` entries (`io.ldWbPtr` .. `io.ldWbPtr + 3`). Because `el4` sits at `L + 4`, `issOldestValid` is always `0` and arbitration falls back to enqueue-order `AgeDetector`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:453-481
  val OldestSelectStride = 4
  val oldestPtrExt = (0 until OldestSelectStride).map(i => io.ldWbPtr + i.U)
  val s0_oldestMatchMaskVec = (0 until LoadQueueReplaySize).map(i => (0 until OldestSelectStride).map(j => s0_loadNormalReplaySelMask(i) && uop(i).lqIdx === oldestPtrExt(j)))
...
    val ageOldest = AgeDetector(LoadQueueReplaySize / LoadPipelineWidth, s0_remEnqSelVec(rport), s0_remFreeSelVec(rport), s0_remPriorityReplaySelVec(rport))
...
    val issOldestValid = l2HintFirst || ParallelORR(s0_remOldestSelVec(rport))
    val issOldestIndexOH = Mux(l2HintFirst, PriorityEncoderOH(s0_remOldestHintSelVec(rport)), PriorityEncoderOH(s0_remOldestSelVec(rport)))

    val oldest = Wire(Valid(UInt()))
    val oldestSel = Mux(issOldestValid, issOldestIndexOH, ageOldestIndexOH)
```

Because `vlse16.v`'s base address is delayed by a dependent `mul` chain, the 48 younger cold scalar loads enter `LoadQueueReplay` earlier and fill the 4-entry `load_filter` partition for `el4`'s port (`Repeater.scala:235-238`). When `el4` hits the warmed GPF entry in `dtlb_ld`, `TLB.scala` latches `need_gpa := true.B` and `resp_gpa_refill := false.B`, its `getGpa` PTW request is dropped by the full `load_filter` partition (`hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)`), and `el4` enqueues into `LoadQueueReplay` behind the younger loads:

```scala
// src/main/scala/xiangshan/cache/mmu/Repeater.scala:235-238
    for (i <- 0 until Width) {
      canenq(i) := !(Cat(VecInit(v.slice(i * 4, (i + 1) * 4))).andR)
      enqidx(i) := firstValidIndex(v.slice(i * 4, (i + 1) * 4), false.B) + (i * 4).U
    }
```

```scala
// src/main/scala/xiangshan/cache/mmu/Repeater.scala:298-302
    for (i <- 0 until LdExuCnt) {
      hintIO.req(i).id := enqidx(i)
      hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)
      hintIO.req(i).tlbWaitRob := false.B
    }
```

While `need_gpa = 1` and `resp_gpa_refill = 0`, `TLB.scala` blocks all non-`getGpa` PTW refills (`!need_gpa`) and forces every non-matching miss to replay (`io.tlbreplay(idx) := true.B`) without issuing a PTW request or setting `tlb_wait_rob`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:267
  val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
```

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:599-609
    when (req_out_v(idx) && missVec(idx)) {
      // NOTE: for an miss tlb request: either send a ptw request, or ask for a replay
      when (ptw_just_back || ptw_already_back || need_replay(idx)) {
        io.tlbreplay(idx) := true.B;
      } .elsewhen (need_gpa && !need_gpa_req_match && !resp_gpa_refill) {
        // not send any unrelated ptw request when l1tlb is in need_gpa state
        io.tlbreplay(idx) := true.B;
      } .otherwise {
        io.ptw.req(idx).valid := true.B;
      }
    }
```

In `LoadQueueReplay.scala`, each replayed younger load retains its earlier `schedIndex` (`enqIndex = Mux(enq.bits.isLoadReplay, enq.bits.schedIndex, ...)`) with `blocking = 0` (`tlb_full = 1` or `tlb_wait_rob = 0`), remaining permanently older in `AgeDetector` than `el4`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:632
    val enqIndex = Mux(enq.bits.isLoadReplay, enq.bits.schedIndex, freeList.io.allocateSlot(offset))
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:694-698
      when (replayInfo.cause(LoadReplayCauses.C_TM)) {
        blocking(enqIndex) := replayInfo.tlb_wait_rob || !replayInfo.tlb_full &&
          !(io.tlb_hint.resp.valid && (io.tlb_hint.resp.bits.id === replayInfo.tlb_id || io.tlb_hint.resp.bits.replay_all))
        tlbHintId(enqIndex) := replayInfo.tlb_id
      }
```

Because no PTW responses arrive (`need_gpa_count` stays `0`, never reaching `NeedGpaRespCountLimit = 512`) and `ColdDownThreshold = 12` pauses the entire replay bank without granting priority to `el4`, the younger loads permanently starve `el4` and livelock the core.

### Expected behavior

Element 4 of `vlse16.v` is replayed, completes its `getGpa` PTW request, raises Load Guest Page Fault (`mcause = 21`, `mtval = 0xc0004000`, `mtval2 = 0x30001000`), and exits with `HIT GOOD TRAP`.

### Environment


- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[lqr-vload-need-gpa-livelock.zip](https://github.com/user-attachments/files/36614462/lqr-vload-need-gpa-livelock.zip)

Attachment: `lqr-vload-need-gpa-livelock.zip`. It contains `vload-need-gpa-livelock.S`, `link.ld`, `vload-need-gpa-livelock.bin` (`GPF_ELEM = 4`, `N_YOUNG = 48`), two controls (`control-elem3.bin` moving the G-stage fault to `GPF_ELEM = 3`, inside `OldestSelectStride = 4`, and `control-no-young.bin` setting `N_YOUNG = 0`), `build.sh` (rebuilds all three images and checks `SHA256SUMS`), and a short README.

In VS-mode, the program warms 8 strided pages (`0xc0000000..0xc0007000`, with element `GPF_ELEM` set to G-stage `R=W=X=0`), evicts L2TLB and page-table cache lines, delays `vlse16.v` (`e16, m1, vl = 8`) via 12 dependent `mul` instructions, and issues `N_YOUNG` younger cold scalar loads across distinct 8-page sectors (`0xc2008000 + k * 0x8000`). On taking the expected `mcause = 21` trap, the M-mode handler prints `C=<mcause> V=<mtval> G=<mtval2> W=<warmup_traps>` and exits with `HIT GOOD TRAP`.

```bash
./build/emu -i vload-need-gpa-livelock.bin --no-diff -C 250000
./build/emu -i vload-need-gpa-livelock.bin --diff <nemu-so> -C 250000
./build/emu -i control-elem3.bin           --diff <nemu-so> -C 250000
./build/emu -i control-no-young.bin        --diff <nemu-so> -C 250000
```

| Image | Mode | Result |
|---|---|---|
| `vload-need-gpa-livelock.bin` | `--no-diff` | No UART output; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800015d4`, `instrCnt = 144,282, cycleCnt = 250,000` |
| `vload-need-gpa-livelock.bin` | NEMU difftest | `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x800015d4`, `instrCnt = 144,282, cycleCnt = 69,907` |
| `control-elem3.bin` | `--no-diff` & NEMU difftest | `C=0000000000000015 V=00000000c0003000 G=0000000030000c00 W=0000000000000001`; `Core 0: HIT GOOD TRAP at pc = 0x800020b0`, `instrCnt = 145,008, cycleCnt = 60,250` |
| `control-no-young.bin` | `--no-diff` & NEMU difftest | `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001`; `Core 0: HIT GOOD TRAP at pc = 0x800020b0`, `instrCnt = 145,007, cycleCnt = 60,103` |

### Additional context

_No response_
