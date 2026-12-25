### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `NewLoadUnit` (`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`), an already-faulting load can simultaneously commit an exception writeback to ROB (`io.ldout.toRob.valid = 1`) **and** enqueue a replay request into `LoadQueueReplay` (`io.lqWrite.valid = 1 && io.lqWrite.bits.rep_info.need_rep = 1`) via two distinct RTL paths:

1. **Unaligned split load: faulting head + replaying tail (`NewLoadUnit.scala:1490-1494, 1556-1605`) — reproduced end-to-end on full-core `./build/emu`**:
   - When a cross-16B-bank / cross-page unaligned load's head faults (Load Page Fault `excp[13]` or Load Access Fault `excp[5]`, or hits `matchInvalid`), S4 sets `s4HeadAlwaysWriteback = 1` so S3 forces `shouldWriteback = 1` (`io.ldout.toRob.valid = 1`) regardless of the tail.
   - Simultaneously, `lqWriteNeedReplay := useS4HeadReplay || causeOrR` (`NewLoadUnit.scala:1600`) does **not** gate on `!exception` or `!(s4HeadValid && s4HeadAlwaysWriteback)`. Whenever the tail encounters a replay cause (e.g., cold DCache miss `C_DM`, bit 6), S3 simultaneously writes back the head's exception to ROB **and** enqueues a `C_DM` replay into `LoadQueueReplay`.
   - In full-core `./build/emu` simulation, `LoadQueueReplay` accepts the replay for the already-faulting load (`allocated = 1`, `cause = 0x40 (C_DM)`, `vaddr = 0xC0000FFC / 0xC0002FFC`, `pending = 0`), holding it live as a replayable entry until the M-mode trap redirect arrives 6 cycles later.

2. **Operator-precedence defect on `specialModeReplay` (`NewLoadUnit.scala:1078, 1135, 1556-1605`) — verified in `poc/rtl_unit/`**:
   - In S2, `alwaysWriteback := exception || isMMIOReplay` and `troubleMaker := !isPrefetch && !alwaysWriteback` (`NewLoadUnit.scala:1076-1078`) are intended to suppress all replay causes when an exception occurs.
   - However, `NewLoadUnit.scala:1135` writes:
     ```scala
     cause(C_TM) := (troubleMaker && tlbMiss || specialModeReplay)
     ```
     Because `&&` binds tighter than `||`, `specialModeReplay` sets `cause(C_TM)` even when `troubleMaker` is `false.B`. For any valid younger faulting load (`lqIdx != lqHeadPtr`) while `io.specialMode == 1` (entered after a scalar load stalls at ROB head for `specialThreshold = 2048` consecutive cycles in `LoadQueueReplay.scala:1051`), S3 asserts both `io.ldout.toRob.valid = 1` and `io.lqWrite.bits.rep_info.need_rep = 1` (`C_TM`).

3. **Downstream `LoadQueueReplay` consequence (`LoadQueueReplay.scala:822-845, 929-952` & `NewLoadUnit.scala:262-264`)**:
   - `LoadQueueReplay` accepts the replay entry, clears its saved exception vector (`uop(enqIndex).exceptionVec.zeroInit()`), and stores only the truncated 50-bit `vaddr`. On replay re-issue, `LoadQueueReplay` passes that 50-bit `vaddr` as `fullva`, and `NewLoadUnit` S0 skips the first-issue full 64-bit address canonicality check (`checkfullva`).
   - *(Qualification: ROB `slotNeedFlush`, `ExceptionGen.scala:97-100`, and `ExceptionInfoGen.scala:140-143` retain the initial fault against a later exception-free writeback, so silent trap loss is not established; this is a confirmed `StatusOK` completion/replay mutual-exclusivity violation with an `OriginOK` replay-reissue defect.)*

#### Observed Full-Core `./build/emu` Output (Verbatim from `poc/reproduced.log`)

```text
B1:13/0x00000000c0000ffc B2:5/0x00000000c0002ffc W=9693..9847 OK
Core  0's Commit SHA is: 015c647a02, dirty: 0
Core 0: HIT GOOD TRAP at pc = 0x8000034e
Core-0 instrCnt = 1,571, cycleCnt = 18,545, IPC = 0.084713

=== [FST MONITOR] NewLoadUnit_0..2 Dual-WB + LoadQueueReplay Acceptance Scan ===
  [cyc=  9698] LDU0: toRob.valid=1 excp13(LPF)=1 excp5(LAF)=0 robIdx=(1, 21) vaddr=0x00c0000ffc fullva=0x00c0000ffc | lqWrite.valid=1 need_rep=1 causes=[6] rep_from_unalign_head=0  <-- BUG: FAULTING LOAD DUAL ROB-WB + LRQ REPLAY!
           -> LoadQueueReplay ACCEPTED entry[4]: allocated=1 cause=0x40 (C_DM) vaddr=0x00c0000ffc pending=0 (held live for 6 cycles until trap redirect!)
  [cyc=  9789] LDU0: toRob.valid=1 excp13(LPF)=0 excp5(LAF)=1 robIdx=(1, 31) vaddr=0x00c0002ffc fullva=0x00c0002ffc | lqWrite.valid=1 need_rep=1 causes=[6] rep_from_unalign_head=0  <-- BUG: FAULTING LOAD DUAL ROB-WB + LRQ REPLAY!
           -> LoadQueueReplay ACCEPTED entry[5]: allocated=1 cause=0x40 (C_DM) vaddr=0x00c0002ffc pending=0 (held live for 6 cycles until trap redirect!)

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
caseB1_unalign_head_lpf_dual_wb_and_C_DM_replay = true
caseB2_unalign_head_laf_dual_wb_and_C_DM_replay = true
lrq_accepted_replay_entry_for_faulting_load     = true
total_dual_wb_replay_events                     = 2
predicate_result = faulting_load_dual_wb_and_replay_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

Exception completion and LRQ replay enqueue must be strictly mutually exclusive (`StatusOK`), preserving Sv48 address-checking and exception-priority invariants (RISC-V Privileged Architecture, Supervisor ISA):

```text
Expected invariants in NewLoadUnit S2/S3:
  - In S2: cause(C_TM) == (troubleMaker && (tlbMiss || specialModeReplay))
  - In S3: !(io.ldout.toRob.valid && io.ldout.toRob.bits.exceptionVec.orR &&
             io.lqWrite.valid && io.lqWrite.bits.rep_info.need_rep)
  - Whenever replay is suppressed on a faulting / s4HeadAlwaysWriteback load,
    io.lqWrite.bits.rep_info.need_rep == 0 and io.lqWrite.bits.rep_info.cause == 0.
```

### Environment

- Repository: `OpenXiangShan/XiangShan`
- Branch: `kunminghu-v3`
- Commit (`HEAD`): `015c647a026c519a437c7c20937458a62647c5a0`
- Config Reachability: `top.DefaultConfig(1)` -> `XSTile` -> `XSCore` -> `MemBlockInlinedImp.newLoadUnits` (`NewLoadUnit` S1/S2/S3/S4) -> `LsqWrapper` -> `LoadQueueReplay`/`VirtualLoadQueue` -> `Backend.CtrlBlock.Rob` (hardware load misalignment enabled by default, `VAddrBits = 50`)

### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36839785/poc.zip):

1. `poc/poc.S` — Bare-metal RISC-V assembly program (`_start` at `0x80000000`) configuring Sv39 and PMP0, warming DTLB in S-mode, evicting tail cache lines via `cbo.flush`, and executing two single cross-page unaligned `ld` instructions in U-mode:
   - Case B1: `ld a5, 0(0xC0000FFC)` (head `PTE.U=0` Load Page Fault `mcause=13` + cold DCache-miss tail `0xC0001000`).
   - Case B2: `ld a5, 0(0xC0002FFC)` (head PMP0 `R=W=X=0` Load Access Fault `mcause=5` + cold DCache-miss tail `0xC0003000`).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_newloadunit.py` — `pywellen` FST checker scanning `inner_LoadUnit_0..2` and `loadQueueReplay` for simultaneous `io_ldout_toRob_valid && excp` + `io_lqWrite_valid && need_rep` and verifying `LoadQueueReplay` accepts the entry.
4. `poc/run_poc.sh` — One-shot compile, tight-window FST capture (`-b 9550 -e 9950`), verification, and waveform cleanup script.
5. `poc/reproduced.log` — Verbatim captured output from running `./run_poc.sh` on full-core `./build/emu`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness covering both Case A (`io.specialMode=1` `C_TM` precedence defect) and Case B directly on `NewLoadUnit.sv`.

Run:

```bash
./run_poc.sh
```

Verbatim observed summary from `poc/reproduced.log`:

```text
=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
caseB1_unalign_head_lpf_dual_wb_and_C_DM_replay = true
caseB2_unalign_head_laf_dual_wb_and_C_DM_replay = true
lrq_accepted_replay_entry_for_faulting_load     = true
total_dual_wb_replay_events                     = 2
predicate_result = faulting_load_dual_wb_and_replay_reproduced
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-13 reproduced end-to-end on full-core XiangShan emu.
```

### Additional context

#### Exact RTL Locations & Excerpts

1. `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:1076-1078, 1135`:
```scala
  val alwaysWriteback = exception || isMMIOReplay
  val troubleMaker = !isPrefetch && !alwaysWriteback
  ...
  cause(C_TM) := (troubleMaker && tlbMiss || specialModeReplay)
```

2. `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:1490-1495, 1556-1605`:
```scala
  val shouldWriteback = Mux(
    s4HeadValid,
    s4HeadAlwaysWriteback || s4HeadWritebackDependOnTail && s3ShouldWriteback,
    s3ShouldWriteback
  )
  ...
  val ldoutValid = pipeIn.valid && shouldWriteback && !uop.vecWen && endPipe
  ...
  val useS4HeadReplay = s4HeadValid && s4HeadShouldReplay
  val lqWriteNeedReplay = useS4HeadReplay || causeOrR
```

3. `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:843-844, 929-952`:
```scala
  replay_req(i).bits.vaddr := replay_req_vaddr
  replay_req(i).bits.fullva := replay_req_vaddr
  ...
  when (needEnqueue(w) && enq.ready) {
    allocated(enqIndex) := true.B
    uop(enqIndex)       := enq.bits.uop
    uop(enqIndex).exceptionVec.zeroInit()
    ...
    vaddr(enqIndex) := enq.bits.vaddr
  }
```

#### Recommended RTL Fix

1. Fix operator precedence in `NewLoadUnit` S2 (`NewLoadUnit.scala:1135`):
   ```scala
   cause(C_TM) := troubleMaker && (tlbMiss || specialModeReplay)
   ```
2. In `NewLoadUnit` S3 (`NewLoadUnit.scala:1596-1605`), suppress `lqWriteNeedReplay` whenever `exception || (s4HeadValid && s4HeadAlwaysWriteback)`, and clear the outgoing replay-cause one-hot vector (`lqWriteCauseOH`) whenever replay is suppressed so `LoadQueueReplay`'s cause-consistency assertions remain satisfied.
3. Add formal/simulation assertions verifying that `!(io.ldout.toRob.valid && exception && io.lqWrite.valid && io.lqWrite.bits.rep_info.need_rep)` across both special-mode and unaligned head/tail combinations.
