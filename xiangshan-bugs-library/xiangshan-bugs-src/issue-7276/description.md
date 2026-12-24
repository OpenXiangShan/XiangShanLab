### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

In `MemTrigger` (`Debug.scala`), `DcacheLineBitsEq()` implements Option 1 of the `Sdtrig` Cache Operations rule—comparing `mcontrol6` (`store = 1, select = 0`) against every byte in the 64-byte cache block `[cacheLineBase, cacheLineLast]` for `cbo.clean`, `cbo.flush`, `cbo.inval`, and `cbo.zero`. However, when a `cbo.*` instruction fires an `mcontrol6(action = 0)` breakpoint exception, the faulting virtual address reported to `mtval`/`stval`/`vstval` (`xtval`) does not reflect the matching address in the cache block due to two issues:

- [`NewStoreUnit.scala#L362-L376`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L362-L376) & [`NewStoreUnit.scala#L485-L492`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L485-L492)
- [`NewStoreUnit.scala#L831-L835`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L831-L835)
- [`Debug.scala#L292-L298`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala#L292-L298) & [`Debug.scala#L333-L349`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala#L333-L349)

```scala
  // NewStoreUnit.scala (StoreUnitS1)
  val triggerAction = storeTrigger.io.toLoadStore.triggerAction
  val bp = TriggerAction.isBreakpoint(triggerAction)
  ...
  // pointer-masked address from the TLB, reported in tval on a store fault
  stageInfo.fullva := fullva

  // Debug.scala (BaseTrigger)
  val triggerFireOH = PriorityEncoderOH(triggerFireVec)
  val triggerVaddr  = Mux(triggerFireVec.asUInt.orR, PriorityMux(triggerFireOH, VecInit(tdataVec.map(_.tdata2))).asUInt, 0.U(VAddrBits.W))
```

1. **`StoreUnitS1` ignores `storeTrigger.io.toLoadStore.triggerVaddr`**:
   - Unlike `LoadUnitS1` (`NewLoadUnit.scala#L655-L659`) and `VSegmentTrigger` (PR `#6882` / `#6888` for issue `#6851`), `StoreUnitS1` leaves `storeTrigger.io.toLoadStore.triggerVaddr` unconnected and unconditionally assigns `stageInfo.fullva := fullva` (which `StoreUnitS3` forwards to `io.exceptionInfo.bits.vaddr`).
   - Example (`match = EQ`): executing `cbo.zero 0(rs1)` with `rs1 = 0x8000_1004` (cache block `[0x8000_1000, 0x8000_103f]`) against an `mcontrol6(match = EQ, store = 1, action = 0)` trigger at `tdata2 = 0x8000_1028` raises a breakpoint exception (`cause = 3`) with `xtval = 0x8000_1004` (an address that did not match the `EQ` trigger), whereas Spike reports `0x8000_1028`.
2. **`BaseTrigger.triggerVaddr` hardcodes `tdata2` regardless of `matchType` on cache-block matches**:
   - Even if `storeTrigger.io.toLoadStore.triggerVaddr` is wired into `StoreUnitS1`, `BaseTrigger` always drives `triggerVaddr` with raw `tdata2`:
     - When `match = GE (2)` with `rs1 = 0x8000_1058` (cache block `[0x8000_1040, 0x8000_107f]`) and `tdata2 = 0x8000_1010`, raw `tdata2 = 0x8000_1010` lies outside the accessed cache block (the first accessed byte satisfying `addr >= tdata2` is `max(cacheLineBase, tdata2) = 0x8000_1040`).
     - When `match = LT (3)` with `rs1 = 0x8000_1058` and `tdata2 = 0x8000_1050`, raw `tdata2 = 0x8000_1050` does not satisfy `addr < tdata2` (the first accessed byte satisfying `addr < tdata2` is `cacheLineBase = 0x8000_1040`).

### Expected behavior

Per RISC-V Debug / `Sdtrig` Specification v1.0 (`mcontrol6` and Section 5.3.2 *Cache Operations*) and Spike (`riscv/mmu.h#L236-L268`, `triggers.cc#L651`):
- *"The faulting virtual address for an `mcontrol6` trigger with `action`=0 is the address being accessed and which caused that trigger to fire."*
- When a `cbo.*` instruction matches an `mcontrol6(store = 1, select = 0, action = 0)` trigger over `[cacheLineBase, cacheLineLast]` (and no higher-priority TLB page/guest-page/access fault is present), `xtval` should report the matching accessed byte address within the cache block (`tdata2` for `EQ`, `max(cacheLineBase, tdata2)` for `GE`, and `cacheLineBase` for `LT`), while preserving `fullva` whenever a higher-priority TLB fault (`pf` / `gpf` / `af`) occurs.

### Environment

- Software: Ubuntu 22.04.5 LTS / macOS, Verilator 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `12360363272542ed6397365dc087d5dfbbd684bd` (`DefaultConfig`)
  - Elaborated `StoreUnitS1.sv` + `MemTrigger_3.sv` (`DefaultConfig`, aligned with post-PR `#7044` `fullva` trigger input; `NewStoreUnit.scala` and `Debug.scala` are identical on this logic through `123603632725`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone Verilator testbench (`tb_cbo_trig_tval.sv` + `mk_cbo_trig_dut.py`) instantiating unmodified `StoreUnitS1` + `MemTrigger_3` (`ORIG`) side-by-side with patched `StoreUnitS1` + `MemTrigger_3` (`FIX`, matching `fix.diff`), checked against Spike's byte-by-byte 64-byte cache-block reference across 3 directed `EQ`/`GE`/`LT` cases, 2 negative controls (simultaneous store page fault priority and non-CBO scalar store), and 50,000 randomized transactions.

### To Reproduce

Reproducer files (`tb_cbo_trig_tval.sv`, `mk_cbo_trig_dut.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/fireceW/aad135715427cac35fda1cf5e39c2f90`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
[TEST1_CBO_EQ] SPIKE=0x0000000080001028(bp=1) | ORIG=0x0000000080001004(FAIL) | FIX=0x0000000080001028(PASS)
[TEST2_CBO_GE_BELOW] SPIKE=0x0000000080001040(bp=1) | ORIG=0x0000000080001058(FAIL) | FIX=0x0000000080001040(PASS)
[TEST3_CBO_LT] SPIKE=0x0000000080001040(bp=1) | ORIG=0x0000000080001058(FAIL) | FIX=0x0000000080001040(PASS)
[CTRL1_CBO_PF_PRIO] SPIKE=0x0000000080001004(bp=1) | ORIG=0x0000000080001004(PASS) | FIX=0x0000000080001004(PASS)
[CTRL2_SCALAR_STORE] SPIKE=0x0000000080001028(bp=1) | ORIG=0x0000000080001028(PASS) | FIX=0x0000000080001028(PASS)
================================================================================
 SUMMARY: ORIG_DIRECTED_FAILS=3/3 | FIX_DIRECTED_FAILS=0/3 | CTRL_FAILS=0/2
 RANDOM_50K_VS_SPIKE: ORIG_MISMATCHES=8378/50000 | FIX_MISMATCHES=0/50000
```

### Additional context

Computing the cache-block match address in `BaseTrigger` when `isCacheLine` is true (`EQ -> tdata2`, `GE -> max(cacheLineBase, tdata2)`, `LT -> cacheLineBase`) and selecting `Cat(fullva(XLEN - 1, VAddrBits), storeTrigger.io.toLoadStore.triggerVaddr)` for `stageInfo.fullva` in `StoreUnitS1` when `bp && !hasException && isCbo` aligns `cbo.*` breakpoint `xtval` reporting with `Sdtrig` and Spike without affecting TLB fault `xtval` priority or non-CBO stores.
