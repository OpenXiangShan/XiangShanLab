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

The Zicbop software instruction prefetch (`prefetch.i`) pipeline from `NewLoadUnit` through `Ftq.prefetchQueue` (`PrefetchQueue`) into `ICachePrefetchPipe` violates `OriginOK`, `ScopeOK`, `TimeOK`, and `StatusOK`:

1. **Ungated `swInstrPrefetch.valid` on S1 kill (`NewLoadUnit.scala:607, 790`, `Ftq.scala:304`)**:
   - `prefetch.i` sets `noQuery = true` in `NewLoadUnit` S0 (`NewLoadUnit.scala:214`), deferring translation and permission checks to the frontend ITLB and PMP.
   - In `NewLoadUnit` S1, redirect `kill` is computed (`NewLoadUnit.scala:607`), yet `io.swInstrPrefetch.valid := pipeIn.valid && isSwInstrPrefetch` (`NewLoadUnit.scala:790`) omits `!kill`. `Ftq.scala:304-309` forwards that `valid` directly into `prefetchQueue.io.enqFromSw`. A killed `prefetch.i` therefore enqueues its target VA into `PrefetchQueue`.

2. **No flush port on `PrefetchQueue` (`PrefetchQueue.scala:33-85`, `Ftq.scala:421-428`, `ICachePrefetchPipe.scala:102-108`)**:
   - `PrefetchQueue` stores only `(vAddr, source)` (`PrefetchSource.Sw`), exposes **no flush input**, and clears entries solely when `io.deq.fire` occurs.
   - On a backend redirect (branch misprediction, trap/exception, U-to-S/M `ecall` transition, or `sret`/`mret`), `Ftq` resets `bpuPtr`/`pfPtr`/`fetchPtr` (`Ftq.scala:421-428`) but leaves `PrefetchQueue` untouched. `ICachePrefetchPipe` suppresses `io.fromFtq.ready` only during the single-cycle redirect pulse and dequeues the retained `Sw` entry afterward (and BPU flush checks skip `Sw` entries because `source.inStream` is false).

3. **Cross-privilege permission evaluation on dequeue (`TLB.scala:88`, `Frontend.scala:190`, `ICachePrefetchPipe.scala:473`)**:
   - When the retained U-mode or killed `prefetch.i` entry later dequeues into `ICachePrefetchPipe`, ITLB and frontend PMP evaluate it under the **then-current** privilege mode (`imode`) and translation CSR state (`satp`/`vsatp`/`hgatp`/PMP), allowing a U-mode `prefetch.i` targeting a supervisor-only (`PTE.U = 0`) cacheable page to pass permission checks after a U-to-S `ecall` and emit an `ICacheMissUnit` TileLink `Acquire` that refills the supervisor-only page into L1 ICache.

4. **Secondary `PrunedAddr.signGuard` issue (`PrefetchQueue.scala:36`, `PrunedAddr.scala:174`, `Ftq.sv:445915`)**:
   - Enqueue applies `PcInit(vaddr).signGuard` (`{vaddr[49], vaddr[49:1]}`), unconditionally copying bit 49 into the guard bit. For a legal 50-bit GPA with bit 49 set under VS-stage Bare + Sv48x4 G-stage, subsequent sign extension makes bits `63:50` nonzero and triggers a false guest-page fault in `TLB.scala:728`.

#### Observed Full-Core `./build/emu` Bare-Metal `.S` + FST Waveform Output (Verbatim from `poc/reproduced.log`)

The bare-metal Sv39 regression test (`poc/poc.S`) uses three distinct, never-previously-executed supervisor-only (`PTE.U = 0, R|X|A|D|V`) pages (`VA_S1 = 0x8002_0000`, `VA_S2 = 0x8002_1000`, `VA_S3 = 0x8002_2000`) plus a hot L1I reference page (`0x8002_3000`):

- **Case 1 (Baseline, `VA_S1 = 0x8002_0000`, no `prefetch.i`)**: Cold L1I miss (`95` cycles).
- **Case 2 (Negative Control, `VA_S2 = 0x8002_1000`, `prefetch.i` drained in U-mode)**: U-mode `prefetch.i` dequeues under `imode = 0` (U-mode), is rejected by ITLB (`pf_instr = 1`, zero `missReq`/`memAcquire`), and stays cold (`93` cycles).
- **Case 3 (Bug Trigger, `VA_S3 = 0x8002_2000`, `prefetch.i` followed immediately by `ecall`)**: U-mode `prefetch.i` enqueues under `imode = 0`, survives the `ecall` (`imode: 0 -> 1` and `ICachePrefetchPipe.io_flush = 1`) in `PrefetchQueue`, dequeues with `source = Sw(1)` under `imode = 1` (S-mode), passes ITLB (`pf_instr = 0`), issues `ICachePrefetchPipe.io_missReq` and `ICacheMissUnit.io_memAcquire` (Prefetch MSHR `source = 4`), and refills `VA_S3` into L1I so the subsequent S-mode call hits L1I (`39` cycles vs `95`/`93`).

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
BUG12: hot=26 c1_ctrl=95 c2_udrain=93 c3_bug=39
BUG_REPRODUCED=true
dump wave to poc/build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000210
Core-0 instrCnt = 2,589, cycleCnt = 17,059, IPC = 0.151767
Seed=0 Guest cycle spent: 17,065 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 241,086ms
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.prefetcher: req0_Sw,                    8
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.prefetcher: req0_Fdip,                 2177
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.prefetcher: req1_Sw,                    6
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.prefetcher: miss_Sw,                    3
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.prefetcher: miss_Fdip,                  424
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.ftq.prefetchQueue: drop,                    2
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.ftq.prefetchQueue: enq_total,                   14
[PERF ][time=               17064] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.ftq.prefetchQueue: enq_sw,                   14
[FST][cyc=10454] Case 2: U-mode prefetch.i enqueued VA_S2=0x80021000 into PrefetchQueue (imode=0)
[FST][cyc=10702] Case 2: PrefetchQueue dequeued Sw(1) VA_S2=0x80021000 while still in U-mode (imode=0)
[FST][cyc=10703] Case 2: ITLB rejected VA_S2=0x80021000 in U-mode (imode=0, pf_instr=1)
[FST][cyc=11708] Case 3: U-mode prefetch.i enqueued VA_S3=0x80022000 into PrefetchQueue (imode=0)
[FST][cyc=11725] U->S ecall transition (imode 0->1) with PrefetchQueue NON-EMPTY (enqPtr=6, deqPtr=7)
[FST][cyc=11726] Case 3: ICachePrefetchPipe.io_flush=1 under imode=1, PrefetchQueue UNFLUSHED (enqPtr=6, deqPtr=7)
[FST][cyc=11799] Case 3: PrefetchQueue dequeued U-mode Sw(1) VA_S3=0x80022000 under S-mode (imode=1)!
[FST][cyc=11800] Case 3: ITLB ACCEPTED VA_S3=0x80022000 under S-mode (imode=1, pf_instr=0)!
[FST][cyc=11802] Case 3: ICachePrefetchPipe.io_missReq fired for S-only PA=0x80022000 under imode=1!
[FST][cyc=11803] Case 3: ICacheMissUnit.io_memAcquire fired for S-only PA=0x80022000 (source=4, Prefetch MSHR, imode=1)!
case2_umode_pf_rejected_no_missreq = True
case3_pq_unflushed_across_ecall    = True
case3_sw_dequeued_and_fetched_in_s = True
FST_BUG12_CONFIRMED=true
[run_poc.sh] PASS: BUG-12 reproduced end-to-end (architectural timing + FST waveform).
```

#### Supporting Module-Level RTL Simulation (`poc/rtl_unit/reproduced.log`)

The preserved Verilator 5.054 unit test wiring `NewLoadUnit.sv` directly to `PrefetchQueue.sv` additionally confirms killed S1 `prefetch.i` emission (`s1_dcache_kill = 1 && swInstrPrefetch.valid = 1`) and `.signGuard` bit-49 propagation (`signGuard_bit49 = 1`):

```text
case1_killed_s1_prefetchi_emits_valid         = true (s1_dcache_kill=1 && swInstrPrefetch.valid=1)
case1_killed_entry_retained_and_dequeued      = true (PrefetchQueue has no flush port)
case2_umode_entry_survives_trap_redirect      = true
case2_signguard_copies_bit49_into_guard       = true
predicate_result                              = unflushed_prefetchqueue_and_ungated_s1_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

Under the RISC-V Unprivileged ISA (`Zicbop` Cache-Block Prefetch Operations), a software prefetch whose originating access would not be permitted must access neither cache nor memory:

```text
Expected invariants:
  - Killed S1 prefetch.i (s1.kill == 1)        => NewLoadUnit.io.swInstrPrefetch.valid == 0
  - Redirect / privilege / translation change  => PrefetchQueue flushes all valid entries and resets enqPtr/deqPtr (pq.io.deq.valid == 0 post-redirect)
  - Cross-context boundary                     => no U-mode or killed prefetch.i entry may dequeue into ICachePrefetchPipe under a later privilege context; Case 3 must remain cold (~93-95 cycles) with zero S-mode ITLB acceptance or ICacheMissUnit Acquire for VA_S3
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Config Reachability**: `top.DefaultConfig(1)` -> `XSCore` -> `MemBlock.newLoadUnits(i).s1.swInstrPrefetch` -> `FrontendInlinedImp.ftq.prefetchQueue` -> `ICacheImp.prefetcher` (`ICachePrefetchPipe`) -> `ITLB`/`PMP`/`ICacheMissUnit` (L1I prefetch enable resets to `1`)

### To Reproduce

All regression files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36839594/poc.zip):

1. `poc/poc.S` & `poc/link.ld` — Self-contained bare-metal Sv39 RISC-V assembly test (`_start` at `0x80000000`) measuring three distinct supervisor-only pages (`VA_S1` baseline, `VA_S2` U-mode drained negative control, `VA_S3` immediate `ecall` bug trigger) plus hot L1I reference via `rdcycle`.
2. `poc/monitor_bug12.py` — `pywellen` FST waveform monitor verifying `PrefetchQueue`, `ICachePrefetchPipe`, `ITLB`, and `ICacheMissUnit` signals across the tight cycle window `[10300, 12050]`.
3. `poc/run_poc.sh` — One-shot build, full-core `emu` execution, FST verification, and temporary waveform cleanup script (exits `0` iff both architectural timing and FST waveform predicates confirm the bug).
4. `poc/reproduced.log` — Verbatim captured output on `./build/emu`.
5. `poc/rtl_unit/` — Preserved Verilator 5.054 module-level `NewLoadUnit.sv` + `PrefetchQueue.sv` testbench.

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Excerpts

1. `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:607-609, 790-791`:
```scala
  val kill = !pipeIn.valid || io.kill ||
             robIdx.needFlush(redirect) || robIdx.needFlush(redirectNext) ||
             (robIdx.needFlush(redirectNextNext) && isUnalignTail)
  ...
  io.swInstrPrefetch.valid := pipeIn.valid && isSwInstrPrefetch
  io.swInstrPrefetch.bits.vaddr := vaddr
```

2. `src/main/scala/xiangshan/frontend/ftq/PrefetchQueue.scala:33-65`:
```scala
  class PrefetchQueueIO extends Bundle {
    class Enqueue extends PrefetchQueueEntry {
      def :=(that: SoftIPrefetchBundle): Unit = {
        this.vAddr  := PcInit(that.vaddr).signGuard
        this.source := PrefetchSource.Sw
      }
    }
    ...
    val enq: Vec[DecoupledIO[Enqueue]] = Vec(EnqueueNum, Flipped(DecoupledIO(new Enqueue)))
    val fdip: Fdip = Input(new Fdip)
    val deq: DecoupledIO[Dequeue] = DecoupledIO(new Dequeue)
    // No flush input!
  }
```

3. `src/main/scala/xiangshan/frontend/ftq/Ftq.scala:304-309, 421-428`:
```scala
  (prefetchQueue.io.enqFromSw zip io.softPrefetch).foreach { case (qPort, ioPort) =>
    qPort.valid := ioPort.valid
    qPort.bits  := ioPort.bits
  }
  ...
  io.toICache.redirectFlush := redirect.valid
  when(redirect.valid) {
    val newFtqIdx = redirect.bits.newFtqIdx
    Seq(bpuPtr, pfPtr, fetchPtr).foreach(_ := newFtqIdx)
    pnrPtr := newFtqIdx
  }
```

#### Recommended RTL Fix

1. Gate S1 software instruction prefetch emission once per live accepted instruction: `io.swInstrPrefetch.valid := pipeIn.fire && !kill && isSwInstrPrefetch`.
2. Add a highest-priority synchronous `flush` input to `PrefetchQueue` that clears all entry valid bits, resets `enqPtr` and `deqPtr`, and blocks simultaneous enqueue/dequeue; trigger it on backend redirects and privilege/translation/PMP context changes, and cancel matching in-flight `ICachePrefetchPipe` and miss state.
3. Preserve full XLEN effective address metadata for `checkfullva` across the software prefetch path instead of unconditionally sign-extending bit 49 via `.signGuard`.
