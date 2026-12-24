### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch (`3c75c53c90d86bcff671db46bfe981d3d2845c6f`, kunminghu-v3 HEAD as of 2026-12-07).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

**Branch**: kunminghu-v3

### Describe the bug

Each `ResolveQueue` entry holds a per-entry branch table `branches = Vec(ResolveEntryBranchNumber /* = 8 */, …)` (`src/main/scala/xiangshan/frontend/ftq/Bundles.scala:60-61`). The write-slot index is computed without any saturation check (`src/main/scala/xiangshan/frontend/ftq/ResolveQueue.scala:139-140`):

```scala
val firstEmpty = mem(enqIndex(i)).bits.branches.indexWhere(!_.valid)
val branchSlot = mem(enqIndex(i)).bits.branches(firstEmpty + PopCount(hitPrevious(i)))
```

When more than 8 resolves for the same `ftqIdx` arrive before the entry is dequeued — dequeue is blocked on every beat that has a same-index resolve (`ResolveQueue.scala:163-168`) — `indexWhere(!_.valid)` returns 0 for a full vector, so **the 9th resolve overwrites slot 0 while it is still valid**, and subsequent resolves keep corrupting slot contents (the write index also reaches 8, i.e. out of the `Vec(8)` range). The original branch's training data (cfiPosition/target/taken/attribute) is silently destroyed, and BPU later trains on the corrupted entry (`io.bpuTrain`).

**Second consequence (confirmed, see To Reproduce §2):** the overwrite can also erase the entry's **only** slot carrying `mispredict=1`. `trainFirstMispredictMask` reconstructs "which branch mispredicted first" solely from the `mispredict` bits currently stored in the entry's slots; once that bit is gone, the mispredict vector is all-zero and the mask degenerates to all-ones — so the whole wrong-path suffix after the mispredicted branch participates in BPU training as if the redirect had never happened. The outcome resembles #6138, but the triggering mechanism is different: there the mispredict resolve has not yet arrived; here it arrived, was recorded, and was then erased by the slot wrap.

Note this is **not** the 16-entry ring overflow, which is separately guarded (`full = distance >= ResolveQueueSize - 4`, `ResolveQueue.scala:49`) and verified safe in our testing.

### Expected behavior

- A recorded mispredict must survive until the entry trains: e.g. a per-entry sticky record of the first mispredict (flag + cfiPosition) that is set on a mispredicted resolve and not cleared by slot overwrite, or a rule that never overwrites a slot holding `mispredict=1`. (The mask-defeat case above shows the overwrite is not merely a bounded training-data loss.)
- Independently, as code hygiene: when all 8 slots are valid, additional same-`ftqIdx` resolves should get explicit drop semantics (saturate-and-count like `resolveQueueFullDropResolve`, or a comment documenting that overwriting slot 0 is intentional), instead of an unsaturated 3-bit wrapped index that also goes out of the `Vec(8)` range.

### Environment

- Repo
  - XiangShan commit id: `3c75c53c90d86bcff671db46bfe981d3d2845c6f` (kunminghu-v3, HEAD as of 2026-12-07)
- Build & Run
  - Build command: `make emu NO_XSDEV_IMAGE=1 CONFIG=DefaultConfig EMU_TRACE=1 EMU_THREADS=8 -j32` (Verilator 5.052)
  - Run command: `emu --no-diff --ram-size=128MB --max-cycles=<N> --image=<bin>`; waveform windows captured with `--dump-wave-full`

### To Reproduce

**1. Slot overflow (original).** Bare-metal workload `p01-resolveq-branchslot`: one 64B fetch block containing **12 conditional branches that are always not-taken** (`beq x0, x1, .+4` with `x1=1`; correctly predicted NT, so the entry is never flushed), repeated 500×. A single fetch block can hold far more than 8 conditional branches (`FetchBlockInstNum = 32`), and the entry cannot dequeue while same-index resolves keep arriving, so the 8-slot table overflows deterministically on every iteration.

Observed on EMU (DefaultConfig), waveform window `wave-c8000-l6000` (sha256 `b3b906d9…`):

```
entry mem_2 (ftqIdx=17, startPc=0x80000d00):
ts 21922  entry valid=1; slot0/1/2 filled (cfiPosition 1/3/5)
ts 21924  slot3/4/5 filled
ts 21926  slot6/7 filled (8/8 full);  slot0 cfiPosition 1 -> 13 (overwritten)
ts 21928  slot0 cfiPosition 13 -> 23; slot1 also rewritten
ts 21930  entry dequeued -> BPU trains on the corrupted contents
```

**2. Mask defeat (new).** Workload `p01-resolveq-maskdefeat`: a 13-CFI block trained all-not-taken; at the trigger the 3rd CFI mispredicts (taken), making the remaining 10 CFIs wrong-path. (Resolve order is arranged so the mispredicted branch lands in slot 0; measured overwrite behavior shows slot 0 is rewritten from the 9th arrival onward.) An 8-CFI control block (no overflow) runs in the same image.

Observed, waveform window `wave-c50000-l17524` (sha256 `f4dff3a3…`):

```
A: 13-CFI block (entry mem_2, startPc=0x80000d00):
ts 102868  entry created; slot0 = CFI#3 (mispredicted), mispredict=1
ts 102872  slot0 overwritten by CFI#9 -> mispredict bit erased (1 -> 0)
ts 102874  io_bpuTrain_valid=1 (entry dequeues and trains)
ts 102876  io_toBpu_train_valid=1: all 8 branches[i].valid=1, zero mispredict bits
           -> mask degenerates to all-ones; full wrong-path suffix trains

B: 8-CFI control (entry mem_0):
ts 119996  slot3 = CFI#4 (mispredicted), mispredict=1 survives to dequeue
ts 120000  io_toBpu_train_valid=1: mispredict present; mask keeps only the
           prefix up to the mispredict position; wrong-path suffix masked
```

**Attachments**: `p01-resolveq-branchslot-evidence.tar.gz` (§1 workload source, built ELF/BIN, waveform event tables, REPRODUCE.md) and `p01-resolveq-maskdefeat-evidence.tar.gz` (§2 workload source, A/B waveform event tables, REPRODUCE.md).

### Additional context

- [p01-resolveq-branchslot-evidence.tar.gz](https://github.com/user-attachments/files/36017259/p01-resolveq-branchslot-evidence.tar.gz)
- p01-resolveq-maskdefeat-evidence.tar.gz *(to be uploaded in the comments)*
