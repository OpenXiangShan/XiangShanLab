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

When a scalar store crosses a 16-byte (or 4 KB) boundary, hits a stage-1 store exception (such as a Sv39 Store/AMO Page Fault), and must replay in stage 2—either because it is not yet at the `StoreQueue` commit head (`s1_misalignNeedReplay`) or because `StoreMisalignBuffer` is busy (`!io.misalign_enq.req.ready`)—`StoreUnit` stage 1 still asserts `io.lsq.bits.updateAddrValid = 1`. `StoreQueue` latches `addrvalid = 1` for that entry and advances `stAddrReadySqPtr` past the store while stage 2 rejects the store back to the issue queue (`io.feedback_slow.bits.hit = 0`) without recording `hasException`. As a result, `LoadQueueRAW` prematurely evicts younger overlapping loads before the store actually splits and writes memory.

This produces silent intra-hart RAW data corruption under standard RISC-V lazy demand paging (`V = 0 -> V = 1` without a remote `sfence.vma` IPI, permitted by the RISC-V Privileged Specification):

- **2-core SMP pure U-mode (`misalign-replay-raw-2c-smp.bin`)**: Core 0 runs strictly in U-mode (`mstatus.MPP = 00`) with no mapping for the page tables (`U = 0` S-mode-only) and zero privileged instructions. Core 1 (S-mode) lazily installs the valid leaf PTE for `VP0` (`0x80207000`, `V = 1, R = 1, W = 1, U = 1, A = 1, D = 1`) followed by `fence rw, rw` and local `sfence.vma`. When Core 0's reissued cross-4 KB store `sd s5, -2(t4)` (`0x80207ffe..0x80208005`) succeeds on its second pass and commits `0x5555aabbccddeeff` to `0x80208000` with zero traps, the younger overlapping load `ld a0, 0(s3)` (`0x80208000`) has already been evicted from `LoadQueueRAW` and silently commits stale `0x5555666677778888`, failing the U-mode self-check (`a0 != a3`, trap count `s8 = 0`) with `HIT BAD TRAP` and zero RTL assertions.
- **1-core speculative replay (`misalign-replay-raw.bin`, `s1_misalignNeedReplay = 1`)** and **1-core `StoreMisalignBuffer`-busy head-of-SQ replay (`misalign-replay-raw-smb-busy.bin`, `s1_misalignNeedReplay = 0 && !io.misalign_enq.req.ready`)**: reproduce the same silent RAW corruption on 1 core for both stage-2 replay conditions, immediately aborting NEMU difftest with `a0 different (right = 0x5555aabbccddeeff, wrong = 0x5555666677778888)` and failing `--no-diff` with `HIT BAD TRAP` and zero RTL assertions.

First, `StoreUnit` marks a cross-16-byte scalar store as needing replay whenever it is not yet at `io.sqCommitPtr` (`s0_misalignNeedReplay`), and in stage 1 requests `StoreMisalignBuffer` enqueue via `s1_toMisalignBufferValid`:

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:184-187
  val s0_rs_cross16Bytes = s0_addr_Up_low(4) =/= s0_addr_low(4)
  val s0_misalignWith16Byte = !s0_rs_cross16Bytes && !s0_addr_aligned && !s0_use_flow_prf
  val s0_misalignNeedReplay = s0_rs_cross16Bytes && (!(s0_uop.sqIdx === io.sqCommitPtr ||
    s0_uop.robIdx === io.sqCommitRobIdx && s0_uop.uopIdx === io.sqCommitUopIdx) || !s0_vecIsFirstActiveElement && s0_use_flow_vec)
```

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:436-439
  val s1_toMisalignBufferValid = s1_valid && !s1_in.isHWPrefetch &&
    !s1_frm_mabuf && !s1_isCbo && s1_in.isMisalign && !s1_in.misalignWith16Byte &&
    GatedValidRegNext(io.csrCtrl.hd_misalign_st_enable)
  io.misalign_enq.req.valid := s1_toMisalignBufferValid && !s1_misalignNeedReplay
```

Even after `sqCommitPtr` advances to the store (`s1_misalignNeedReplay = 0`), an older committed cross-4 KB store waiting in `StoreMisalignBuffer.s_block` keeps `req_valid = true.B` and holds `io.enq(i).req.ready = false.B` until it dequeues from `StoreQueue`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:195-197
  io.enq.zipWithIndex.map{
    case (reqPort, index) => reqPort.req.ready := reqSelCanEnq(index) && (!req_valid || cross4KBPageBoundary && cross4KBPageEnq)
  }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:304-315
      } .elsewhen(writeBack && isCrossPage) {
        bufferState := s_block
      } .otherwise {
        bufferState := s_wb
      }
    }

    is (s_block) {
      when (io.sqControl.toStoreMisalignBuffer.doDeq) {
        bufferState := s_idle
        req_valid := false.B
```

Second, in stage 2, `s2_misalignNeedReplay` captures **both** replay conditions—`!io.misalign_enq.req.ready` (buffer busy) and `s1_misalignNeedReplay` (not at commit head). When `s2_misalignNeedReplay` is set for a scalar store, stage 2 forces `io.feedback_slow.bits.hit := false.B` (so the issue queue retains and reissues the store) and gates off `s2_misalign_cango` and `io.lsq_replenish.updateAddrValid` (so `StoreQueue` does not finalize `hasException` or clear `waitStoreS2`):

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:515-525
  io.misalign_enq.revoke := s2_exception || RegNext(s1_tlb_miss)
  val s2_misalignNeedReplay = RegEnable(s1_toMisalignBufferValid && (!io.misalign_enq.req.ready || s1_misalignNeedReplay), false.B, s1_fire)
  val s2_misalignBufferNack = !io.misalign_enq.revoke && s2_misalignNeedReplay
...
  io.feedback_slow.valid := GatedValidRegNext(feedback_slow_valid)
  io.feedback_slow.bits  := RegEnable(s1_feedback.bits, feedback_slow_valid)
  io.feedback_slow.bits.hit  := RegEnable(s1_feedback.bits.hit, feedback_slow_valid) && !s2_misalignNeedReplay
```

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:536-554
  val s2_misalign_cango = Mux(
    s2_in.isvec,
    !s2_mis_align || s2_misalignNeedReplay || s2_exception,
    !s2_misalignNeedReplay && (!s2_mis_align || s2_exception)
  )
...
  val s2_updateAddrValid = !s2_mis_align && (!s2_frm_mabuf || s2_out.isFinalSplit) || s2_exception
  io.lsq_replenish.updateAddrValid := s2_updateAddrValid && (s2_in.isvec || !s2_misalignNeedReplay)
  io.lsq_replenish.isvec := s2_out.isvec || s2_frm_mab_vec
```

However, stage 1 unconditionally sets `io.lsq.bits.updateAddrValid` whenever `s1_exception` is asserted, without gating scalar stores on `!(s1_toMisalignBufferValid && (!io.misalign_enq.req.ready || s1_misalignNeedReplay))`:

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:417-422
  io.lsq.valid     := s1_valid && !s1_in.isHWPrefetch
  io.lsq.bits      := s1_out
  io.lsq.bits.miss := s1_tlb_miss
  io.lsq.bits.isvec := s1_out.isvec || s1_frm_mab_vec
  io.lsq.bits.updateAddrValid := (!s1_in.isMisalign || s1_in.misalignWith16Byte) && (!s1_frm_mabuf || s1_in.isFinalSplit) || s1_exception
  io.lsq.bits.isMisalign := s1_out.isMisalign
```

Third, `StoreQueue` latches `addrvalid(stWbIndex) := true.B` directly from stage-1 `io.storeAddrIn(i).bits.updateAddrValid` and advances `addrReadyPtrExt` (`io.stAddrReadySqPtr`) across the store even though the store was rejected for replay and has not executed its splits:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:526-532
    when (io.storeAddrIn(i).fire &&
          io.storeAddrIn(i).bits.updateAddrValid &&
          !io.storeAddrIn(i).bits.miss) {
      addrvalid(stWbIndex) := true.B
      nc(stWbIndex) := io.storeAddrIn(i).bits.nc

    }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:436-441
  val addrReadyLookupVec = (0 until IssuePtrMoveStride).map(addrReadyPtrExt + _.U)
  val addrReadyLookup = addrReadyLookupVec.map(ptr => allocated(ptr.value) &&
   (mmio(ptr.value) || addrvalid(ptr.value) || vecMbCommit(ptr.value))
    && ptr =/= enqPtrExt(0))
  val nextAddrReadyPtr = addrReadyPtrExt + PriorityEncoder(VecInit(addrReadyLookup.map(!_) :+ true.B))
  addrReadyPtrExt := nextAddrReadyPtr
```

Finally, `LoadQueueRAW` sees `!isBefore(io.stAddrReadySqPtr, uop(i).sqIdx)` (`deqNotBlock = true`) and deallocates the younger overlapping load:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:187-194
  for (i <- 0 until LoadQueueRAWSize) {
    val deqNotBlock = Mux(!allAddrCheck, !isBefore(io.stAddrReadySqPtr, uop(i).sqIdx), true.B)
    val needCancel = uop(i).robIdx.needFlush(io.redirect)

    when (allocated(i) && (deqNotBlock || needCancel || olderCommittedVec(i))) {
      allocated(i) := false.B
      freeMaskVec(i) := true.B
    }
  }
```

When the store subsequently replays at the commit head with `StoreMisalignBuffer` idle, translates cleanly through the updated PTE, and splits to write `0x5555aabbccddeeff`, the younger load is no longer present in `LoadQueueRAW`, so no RAW violation rollback occurs and the load commits stale `0x5555666677778888`.

Observed cycle sequence in `misalign-replay-raw-2c-smp.bin` (2-core SMP, Core 0 strictly U-mode):

| Cycle (`time`) | Observed event |
|---:|---|
| `6858` | Core 0 drops to U-mode (`privilegeMode = 0`) and remains in U-mode for the entire run (`0` `sfence.vma` on Core 0); Core 1 runs in S-mode (`privilegeMode = 1` from `6806`). |
| `7623` / `7624` | Core 0 `StoreQueue.addrReadyPtrExt` stops at `3` (`S`'s `sqIdx`); younger load `L` (`ld a0, 0(s3)` at `0x80208000`) loads stale `0x5555666677778888` and allocates `LoadQueueRAW.allocated_0 = 1`. |
| `7718` | Speculative pass 1 of `S` (`sqIdx = 3`, `s1_misalignNeedReplay = 1`) hits `exceptionVec(15) = 1` in Core 0 `StoreUnit_1` stage 1 (`io_lsq_valid = 1, miss = 0`) and asserts `io_lsq_bits_updateAddrValid = 1`. |
| `7719` | Core 0 `StoreQueue.addrvalid_3` latches `1`, while `StoreUnit_1` stage 2 drives `io_feedback_slow_valid = 1, io_feedback_slow_bits_hit = 0, io_lsq_replenish_updateAddrValid = 0`. |
| `7720` / `7721` | Core 0 `StoreQueue.addrReadyPtrExt` prematurely advances `3 -> 4`; `LoadQueueRAW.allocated_0` clears `1 -> 0`, evicting `L`. |
| `7792` / `7869` | Core 1 (S-mode) drains the valid `VP0` leaf PTE (`0x80602038`) from its Sbuffer to L1D/L2 coherence and executes local `sfence.vma`. |
| `7867` | Core 0 younger cold indirect jump `jr t5` fires `io_redirect_valid = 1`, clearing the cached DTLB `pf` entry for `VP0` without flushing `S` or `L`. |
| `7948..7967` | `S` reaches the commit head, translates through Core 1's valid `VP0` PTE, splits via `StoreMisalignBuffer`, and writes `0x5555aabbccddeeff` to `0x80208000` with no `LoadQueueRAW` match. |
| `8107` | Core 0 (U-mode) observes `s8 = 0` (0 traps) and `a0 = 0x5555666677778888 != a3 = 0x5555aabbccddeeff`, hitting `fail_bug` (`Core 0: HIT BAD TRAP at pc = 0x8080042c`, `0` RTL assertions). |

Observed key cycles in `misalign-replay-raw-smb-busy.bin` (1-core `StoreMisalignBuffer`-busy head-of-SQ trigger):

| Cycle (`time`) | Observed event |
|---:|---|
| `6971` / `7006` / `7007` | Younger load `L` allocates `LoadQueueRAW.allocated_0 = 1`; older cross-4 KB store `S0` (`sqIdx = 26`) retires in ROB (advancing `sqCommitPtr` to `27 = S`) and enters `StoreMisalignBuffer.bufferState = s_block (5)` (`io_misalign_enq_req_ready = 0` for `7007..7170`). |
| `7025..7028` | `S` (`sqIdx = 27 == sqCommitPtr`, so `s1_misalignNeedReplay = 0`!) hits `exceptionVec(15) = 1` with `io_misalign_enq_req_valid = 1, io_misalign_enq_req_ready = 0, miss = 0` and still asserts `io_lsq_bits_updateAddrValid = 1` (`7025`) -> `addrvalid_27 = 1` and `feedback_slow.hit = 0` (`7026`) -> `addrReadyPtrExt: 27 -> 28` (`7027`) -> `LoadQueueRAW.allocated_0: 1 -> 0` (`7028`). |
| `7097` / `7141` / `7171` | `S_old` drains valid `PTE[VP0]` to L1D (`7097`); `jr t5` clears DTLB `pf` (`7141`); `S0` dequeues and frees `StoreMisalignBuffer` (`7171`). |
| `7273..7297` / `7423` | `S` splits via `StoreMisalignBuffer` and commits `0x5555aabbccddeeff`; `L` silently commits stale `0x5555666677778888` (`--diff` aborts NEMU at `cycleCnt = 7,297`; `--no-diff` hits `fail_bug` at `cycleCnt = 7,423`, `0` assertions). |

### Expected behavior

A replayed scalar cross-16-byte store does not assert `io.lsq.bits.updateAddrValid` or advance `StoreQueue.stAddrReadySqPtr` until it stops replaying (both at `sqCommitPtr` and accepted by `StoreMisalignBuffer`) and either finishes its final split or reports a non-replayed exception. If the store succeeds with zero traps and commits `0x5555aabbccddeeff` to `0x80208000`, the younger overlapping load `L` observes `0x5555aabbccddeeff` (matching `a3`, Spike, Sail, and NEMU) and exits with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest.
- Build commands:
  ```bash
  # 2-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1

  # 2-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0

  # 1-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # 1-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[storeunit-misalign-replay-early-addrvalid.zip](https://github.com/user-attachments/files/36828035/storeunit-misalign-replay-early-addrvalid.zip)

Attachment: `storeunit-misalign-replay-early-addrvalid.zip`. It contains three self-contained RV64GC Sv39 reproducer sources, their compiled `.bin` images, single-change controls (each `control-aligned-store*.bin` changes only `sd s5, -2(t4)` to aligned `sd s5, 0(t4)`, a 2-byte diff), `build.sh` (rebuilds all seven images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip storeunit-misalign-replay-early-addrvalid.zip -d repro && cd repro
sh build.sh

# 2-core SMP pure U-mode reproducer + 2-byte control
./build/emu -i misalign-replay-raw-2c-smp.bin     --no-diff        -C 25000
./build/emu -i control-aligned-store-2c-smp.bin   --no-diff        -C 25000

# 1-core speculative replay (s1_misalignNeedReplay = 1) + controls
./build/emu -i misalign-replay-raw.bin            --diff <nemu-so> -C 20000
./build/emu -i misalign-replay-raw.bin            --no-diff        -C 20000
./build/emu -i control-aligned-store.bin          --diff <nemu-so> -C 20000
./build/emu -i control-fence-before-store.bin     --diff <nemu-so> -C 20000

# 1-core StoreMisalignBuffer-busy head-of-SQ (s1_misalignNeedReplay = 0 && !req.ready) + control
./build/emu -i misalign-replay-raw-smb-busy.bin   --diff <nemu-so> -C 25000
./build/emu -i misalign-replay-raw-smb-busy.bin   --no-diff        -C 25000
./build/emu -i control-aligned-store-smb-busy.bin --diff <nemu-so> -C 25000
```

| Image | Config / Build | Mode | Result |
|---|---|---|---|
| `misalign-replay-raw-2c-smp.bin` | 2-core default & `STOP_COND=0` | `--no-diff` & `--diff` | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x8080042c` (pure U-mode `fail_bug`: `a0 != a3`, trap count `s8 = 0`), `Core-0 instrCnt = 4,298`, `cycleCnt = 8,107`, `0` assertions |
| `control-aligned-store-2c-smp.bin` | 2-core default & `STOP_COND=0` | `--no-diff` & `--diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80800420`, `Core-0 instrCnt = 4,301`, `cycleCnt = 8,120`, `0` assertions |
| `misalign-replay-raw.bin` | 1-core default & `STOP_COND=0` | `--diff` | `rc=1`, `a0 different at pc = 0x008000002c, right = 0x5555aabbccddeeff, wrong = 0x5555666677778888`, `Core 0: ABORT at pc = 0x8000002c`, `instrCnt = 6,332`, `cycleCnt = 7,275`, `0` assertions |
| `misalign-replay-raw.bin` | 1-core default & `STOP_COND=0` | `--no-diff` | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x80000310` (`fail_bug`: `a0 != a3`, `s8 = 0`), `instrCnt = 6,338`, `cycleCnt = 7,348`, `0` assertions |
| `control-aligned-store.bin` | 1-core default & `STOP_COND=0` | `--diff` & `--no-diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80000304`, `instrCnt = 6,339`, `cycleCnt = 7,302`, `0` assertions |
| `control-fence-before-store.bin` | 1-core default & `STOP_COND=0` | `--diff` & `--no-diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80000308`, `instrCnt = 6,340`, `cycleCnt = 7,434`, `0` assertions |
| `misalign-replay-raw-smb-busy.bin` | 1-core default & `STOP_COND=0` | `--diff` | `rc=1`, `a0 different at pc = 0x008000009c, right = 0x5555aabbccddeeff, wrong = 0x5555666677778888`, `Core 0: ABORT at pc = 0x8000009c`, `instrCnt = 6,375`, `cycleCnt = 7,297`, `0` assertions |
| `misalign-replay-raw-smb-busy.bin` | 1-core default & `STOP_COND=0` | `--no-diff` | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x800003bc` (`fail_bug`: `a0 != a3`, `s8 = 0`), `instrCnt = 6,382`, `cycleCnt = 7,423`, `0` assertions |
| `control-aligned-store-smb-busy.bin` | 1-core default & `STOP_COND=0` | `--diff` & `--no-diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800003b0`, `instrCnt = 6,382`, `cycleCnt = 7,356`, `0` assertions |

### Additional context

_No response_
