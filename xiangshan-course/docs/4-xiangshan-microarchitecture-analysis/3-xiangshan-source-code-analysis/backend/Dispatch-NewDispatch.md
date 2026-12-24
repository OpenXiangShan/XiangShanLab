# XiangShan Kunminghu Dispatch (`NewDispatch`) — Code-Grounded Deep Dive

> Scope: the Dispatch stage of the Kunminghu v2 backend, implemented by `xiangshan.backend.dispatch.NewDispatch`.
> All behavior statements below are grounded in the effective Chisel source at the commit recorded in §1. Where a Design Doc claim does not match the effective code, the code wins and the mismatch is recorded in §3.3.

---

## 1. Scope and Evidence

```text
Branch/path:                 kunminghu-v2, src/main/scala/xiangshan/backend/dispatch/NewDispatch.scala
Source commit:               e7bab53e66dfb3c4a1d11cf9519b0396f8576cae (local HEAD)
Working tree:                NewDispatch.scala and CtrlBlock.scala contain comment-only edits; effective behavior equals HEAD
Design Doc baseline:         No canonical XiangShan-Design-Doc checkout was available.
                             Consulted course copy:
                             /nfs/home/yaoliping/XiangShanLab/xiangshan-course/docs/
                               4-xiangshan-microarchitecture-analysis/
                               2-xiangshan-design-document/6_Dispatch_Queue.md
                             (repository: OpenXiangShan/XiangShanLab; commit not recorded by the local checkout)
XiangShan source baseline:   https://github.com/OpenXiangShan/XiangShan.git, branch kunminghu-v2,
                             commit e7bab53e66dfb3c4a1d11cf9519b0396f8576cae
Comparison:                  no
Files/modules read:          backend/dispatch/NewDispatch.scala (947 lines)
                             backend/CtrlBlock.scala (instantiation, rename pipe, ROB wiring, LFST disable)
                             backend/PipeGroupConnect.scala
                             backend/rename/BusyTable.scala, backend/regcache/RegCacheTagTable.scala
                             backend/rob/Rob.scala, backend/rob/RobBundles.scala
                             backend/Bundles.scala (DecodedInst, DynInst)
                             backend/issue/IssueBlockParams.scala, backend/exu/ExeUnitParams.scala
                             backend/BackendParams.scala, Parameters.scala
                             mem/lsqueue/LSQWrapper.scala (LsqEnqCtrl), mem/mdp/StoreSet.scala (LFST)
Theory/course/design docs:   XiangShanLab course Design Doc `6_Dispatch_Queue.md`;
                             theory-code mapping reference (Tomasulo/scoreboard, structural hazards,
                             superscalar width, ROB precise state, LSQ ordering)
Effective instantiation path:
  CtrlBlockImp (CtrlBlock.scala:90)
    -> NewDispatch
        -> 5 x BusyTable incl. VlBusyTable      (NewDispatch.scala:231-240)
        -> RegCacheTagTable                     (NewDispatch.scala:231)
        -> LsqEnqCtrl (inside LSQWrapper.scala) (NewDispatch.scala:520)
Subsystem:                   Backend rename/dispatch boundary
Special paths covered:       load/store, LSQ capacity, ROB backpressure, redirect recovery,
                             exception/single-step/eliminated-move routing, old-vd suppression,
                             queue/port arbitration, timing/latency, performance counters
```

### 1.1 Evidence table

| Topic | Source lines | Core code | What it proves |
| --- | --- | --- | --- |
| Instantiation | `CtrlBlock.scala:90` | `val dispatch = Module(new NewDispatch)` | Dispatch is a real backend stage, not documentation. |
| Dispatch-visible IQs | `NewDispatch.scala:50-51` | `allIssueParams = backendParams.allIssueParams.filter(_.StdCnt == 0)` | STD IQs are excluded from dispatch routing; they are "copy" queues. |
| 6-wide boundary | `Parameters.scala:150`, `NewDispatch.scala:100-101` | `RenameWidth: Int = 6`; `Vec(RenameWidth, ...)` | Dispatch consumes/produces up to six uops per cycle. |
| 34 IQ enqueue ports | `NewDispatch.scala:95` | `val IQEnqSum = allIssueParams.map(_.numEnq).sum` | 17 non-STD IQs x `numEnq=2` = 34 output Decoupled ports. |
| Post-rename data | `NewDispatch.scala:101`, `Bundles.scala:181-304` | `fromRename = Vec(RenameWidth, Flipped(DecoupledIO(new DynInst)))` | Dispatch works on renamed `DynInst`: physical sources/destination, `robIdx`, LSQ indices, exception metadata. |
| Pre-rename lookahead | `NewDispatch.scala:100`, `CtrlBlock.scala:584-585` | `renameIn = Vec(RenameWidth, Flipped(ValidIO(new DecodedInst)))` | Routing looks one cycle ahead at decode/rename input, keyed by `fuType`. |
| Rename-to-dispatch register | `CtrlBlock.scala:704`, `PipeGroupConnect.scala:22-56` | `PipeGroupConnect(renameOut, dispatch.io.fromRename, ...)` | A full-group register separates Rename and Dispatch; lanes are not compacted. |
| ROB enqueue register | `CtrlBlock.scala:712-716` | `sink.valid := RegNext(source.valid && !rob.io.redirect.valid)` | Dispatch-to-ROB is registered by one cycle; payload is held stable by `RegEnable`. |
| LFST disabled | `CtrlBlock.scala:664-667` | `dispatch.io.lfst.resp := 0.U.asTypeOf(...)` | MDP/LFST responses are forced to zero in this configuration even though `StoreSetEnable = true`. |
| LSQ control instantiation | `NewDispatch.scala:520-540` | `val lsqEnqCtrl = Module(new LsqEnqCtrl)` | LSQ pointers/counters and backpressure are owned by `LsqEnqCtrl`, not Dispatch. |
| Redirect | `NewDispatch.scala:524`, `CtrlBlock.scala:706` | `lsqEnqCtrl.io.redirect := RegNext(io.redirect)` | LSQ redirect is delayed one cycle relative to Dispatch's own redirect input. |

---

## 2. Branch Comparison

Not requested. No base/target comparison is performed in this document.

---

## 3. Theory, Intent, and Effective Code

### 3.1 Theory-to-Code Mapping

| Theory concept | Course source | Code artifact | Concrete signal/state | How XiangShan implements it | Difference from textbook model |
| --- | --- | --- | --- | --- | --- |
| Superscalar / multi-issue | Superscalar and OoO basics | `RenameWidth`, `IQEnqSum` | `RenameWidth=6`; 34 IQ enqueue ports; `numEnq=2` per IQ | Up to six renamed uops cross the boundary per cycle, fanned out to many narrower IQ ports. | Width is not limited by a single issue width: each IQ can accept only two uops/cycle, so the 6-wide bundle is scattered. |
| Structural hazard | Scoreboard / reservation stations | `allowDispatch`, `uopBlockByIQ`, `lsqCanAccept`, `enqRob.canAccept` | Prefix flow counters, prefix IQ counts, LSQ free counters, ROB allowance | Four independent resource gates; any false stalls the lane (and upstream, in most cases, the whole bundle). | Gating is mostly per-bundle/prefix, not a global arbiter; ROB and LSQ gates are global, IQ gate is per-lane. |
| Data hazard / operand readiness | Tomasulo wakeup/select | Five `BusyTable`s + `VlBusyTable` | `allocPregs`, `wbPregs`, `wakeUp*`, `og0Cancel`, `ldCancel`, `table`, `readBypass` | Busy bits are set at rename allocation, cleared by writeback/fast wakeup, re-set by load cancel, and read with same-cycle allocation bypass. | Readiness is a bit (busy/ready), not a data-carrying reservation station; data is read later from the regfile/RegCache. |
| Register renaming | Rename lecture | `DynInst.psrc/pdest`, `srcState` | Physical register indices and `srcState(numRegSrc)(5)` | Dispatch consumes already-renamed physical sources and carries per-type readiness into the IQ entry. | Dispatch does not rename; it is a consumer of Rename's map/free-list result. |
| Tomasulo issue-queue allocation | Tomasulo | `toIssueQueues`, `IQSelUop` | `IQSelUop: Vec(IQEnqSum, ValidIO(DynInst))` | The uop is written into a chosen IQ with precomputed `srcState`; the IQ will re-check wakeup later. | Dispatch assigns the queue; the IQ keeps the entry and performs select/wakeup. |
| ROB precise state | ROB lecture | `enqRob`, `robIdx`, `updatedUop` | `RobEnqIO`, `allocatePtrVec`, `hasBlockBackward`, `hasWaitForward` | Dispatch tags the uop with a speculative `robIdx` from Rename and enqueues into ROB; ordering is restored by ROB pointers. | Dispatch only allocates; commit/exception priority lives in `Rob`. |
| Memory ordering / LSQ | LSQ lecture | `LsqEnqCtrl`, `LsqEnqIO` | `lqPtr`, `sqPtr`, `lqCounter`, `sqCounter`, `numLsElem` | Dispatch reserves load/store queue entries and assigns speculative `lqIdx`/`sqIdx` before the instruction executes. | Address, split, and ordering checks happen later in LSU/LSQ; Dispatch only reserves conservative flow. |
| Move elimination | Rename/move-elimination lecture | `DynInst.eliminatedMove`, `isDropAmocasSta` | `fromRenameUpdate.valid`, `updatedUop` | An eliminated move still enters ROB but is suppressed from IQ/LSQ execution. | Dispatch is where the "ROB-only" routing decision is materialized. |
| Bypass / RegCache | Bypass and RegCache lecture | `RegCacheTagTable` | `readPorts`, `wakeupFromIQ`, `allocPregs`, `og0Cancel` | Integer source tags are read in Dispatch and updated by allocation/wakeup/cancel; the tag travels with the uop. | Dispatch does not forward data; it forwards RegCache metadata to the IQ/datapath. |

### 3.2 Design intent (from the course Design Doc)

The consulted Design Doc positions Dispatch as the "crossroads" between Rename and every backend resource: it simultaneously checks operand readiness, LSQ capacity, IQ entry capacity, and ROB capacity, then routes each uop to one of several replicated IQs (`6_Dispatch_Queue.md:16-28`, `77-108`). Its stated core submodules are the BusyTables, `RegCacheTagTable`, the LSQ enqueue controller, and an IQ load balancer (`:110-128`). Its stated key algorithms are:

- pairwise IQ occupancy comparison and ranking (`:130-160`),
- segmented 3-cycle IQ re-sorting (`:162-176`, `:416-452`),
- prefix uop packing into per-IQ ports (`:294-315`),
- conservative LSQ flow accounting (`:239-292`),
- serialization via `waitForward`/`blockBackward` and ROB acceptance (`:324-399`).

The effective code implements the same architectural idea, but several timing-optimization details in the Doc belong to an older `Dispatch.scala` and are absent from `NewDispatch.scala`. §3.3 records each mismatch.

### 3.3 Design Doc traceability and discrepancies

| ID | Design Doc file/heading/figure | Atomic claim | XiangShan source:lines | Relationship | Status/discrepancy |
| --- | --- | --- | --- | --- | --- |
| D1 | `6_Dispatch_Queue.md` 6.1 | Dispatch is a multi-destination sorting/routing point between Rename and IQ/ROB/LSQ. | `NewDispatch.scala:97-150`, `CtrlBlock.scala:704-752` | algorithm / connection | **Verified.** |
| D2 | 6.2.2 (lines 110-128) | Instantiates `RegCacheTagTable`, four `BusyTable`s and one `VlBusyTable`. | `NewDispatch.scala:231-240` | instantiation | **Verified** (four `BusyTable` + one `VlBusyTable` + one `RegCacheTagTable`). |
| D3 | 6.2.3 (lines 136-147) | `compareMatrix(i)(j)` compares `issueQueueCountAddEnq(exuidx(i)) < issueQueueCountAddEnq(exuidx(j))`. | `NewDispatch.scala:369-376` | algorithm | **Partial / version mismatch.** Effective code compares `issueQueueCount(exuidx(i)) < issueQueueCount(exuidx(j))`; there is no `issueQueueCountAddEnq` symbol in the tree. |
| D4 | 6.2.3 (lines 155-160) | `IQSortWire(i) := compareMatrix.map(x => PopCount(x) === (iqNum-1-i).U)`. | `NewDispatch.scala:377-381` | algorithm | **Verified**, except the effective register is named `IQSort`, not `IQSortWire`. |
| D5 | 6.5.2 (lines 162-176, 416-452) | IQ ranking is updated in 3-cycle segments (`updateInterval=3`, `segmentNum`, `newIQSort`, `IQSortUpdate`). | Searched `NewDispatch.scala` and entire `src/main/scala`; no `updateInterval`, `segmentNum`, `IQSortUpdate`, `enableDispatchIQBalanceOpt`. | algorithm | **Not found / version mismatch.** Effective `IQSort` is fully recomputed from `compareMatrix` every cycle and registered; no segmentation. |
| D6 | 6.2.3 (lines 180-194) | Route multi-IQ FU by `Mux1H(fuTypeOH, minIQSelAll)(Mux1H(fuTypeOH, popFuTypeOH))`; single-IQ by `uopSelIQSingle`. | `NewDispatch.scala:421-441` | algorithm | **Verified**, including the two-level `Mux1H` and occurrence-count index. |
| D7 | 6.3.1 (lines 213-229) | Ready/valid conditions use `allowDispatch`, `!uopBlockByIQ`, `thisCanActualOut`, `lsqCanAccept`, `!isMove`, `!hasException`, `!singleStep`. | `NewDispatch.scala:453-457` | algorithm | **Partial.** Effective fields are `!eliminatedMove`, `!hasException`, `!fromRenameUpdate.bits.singleStep`; there is no `isMove` field on `DynInst` in this commit (Rename filters moves earlier via `DecodedInst.isMove`). |
| D8 | 6.3.2 (lines 245-264) | Conservative flows: non-memory 0, scalar LS 1, vector unit-stride 2, other vector 16. | `NewDispatch.scala:605-631` | parameter / algorithm | **Verified.** |
| D9 | 6.3.2 (lines 280-286) | `loadBlockVec`, `storeAMOBlockVec`, `vloadBlockVec`, `lsStructBlockVec` enforce per-class structural limits inside dispatch. | `NewDispatch.scala:549-572` | algorithm | **Partial / dead logic.** The vectors are computed and `dontTouch`ed for debug, but `lsStructBlockVec` is not read by `allowDispatch` or any other functional path. Per-class limits now live in LSQ counters/capacity. |
| D10 | 6.3.3 (lines 294-315) | `uopBlockByIQ` blocks when a target IQ's prefix assignment exceeds `numEnq`; Doc says "any IQ blocks the whole bundle". | `NewDispatch.scala:494-501` | algorithm | **Partial.** The predicate is per-lane: `uopBlockByIQ(i) = OR_j (prefix_count(i,j) > numEnq or IQ-not-ready)`. It blocks each affected lane, not the whole bundle uniformly. |
| D11 | 6.3.4 / 6.4.1 (lines 324-399) | `thisCanActualOut = !blockedByWaitForward && notBlockedByPrevious && enqRob.canAccept`. | `NewDispatch.scala:790-825` | algorithm | **Verified.** |
| D12 | 6.5.3 (lines 495-503) | `maxIQSize = max(numEntries) + 6` to compensate multi-cycle IQ-count delay. | `NewDispatch.scala:94` | parameter | **Not found.** Effective `maxIQSize = allIssueParams.map(_.numEntries).max` (=24); no `+6`. It is used only as the width of `IQValidNumVec`. |
| D13 | 6.5.3 (lines 467-493) | `needAppendIQValidNumVec` pre-adds this cycle's enqueue count; `issueQueueCount = RegNext(io.IQValidNumVec + needAppend...)`. | Searched whole tree; symbol absent. | algorithm | **Not found / version mismatch.** Effective code uses `io.IQValidNumVec` directly in `compareMatrix`; compensation is gone. |
| D14 | 6.5.4 (lines 507-524) | Rich dispatch stall counters. | `NewDispatch.scala:853-946` | state/perf | **Partial.** Counters exist but names and semantics differ (`stall_cycle_rob`, `stall_cycle_int_dq0/1`, `dispatch_utili`, `slots_fire`, top-down counters). |
| D15 | Whole document | Source file is `Dispatch.scala`. | `src/main/scala/xiangshan/backend/dispatch/` contains only `NewDispatch.scala`. | file identity | **Version mismatch.** `Dispatch.scala` no longer exists in this commit. |
| D16 | 6.4.1 (lines 347-384) | `blockedByWaitForward` and `notBlockedByPrevious` implement in-order dispatch. | `NewDispatch.scala:801-818`, `Rob.scala:186-193, 393-401, 456-461` | algorithm / state | **Verified**, with additional registered ROB request and `hasBlockBackward` feedback in `CtrlBlock.scala:717`. |
| D17 | Not covered by Doc | Single-step FSM, old-vd suppression, LFST request, AMOCAS drop flag, RegCacheTagTable details. | `NewDispatch.scala:314-361, 459-466, 745-756` | additional effective behavior | **Design gap.** Doc is silent; code behavior is described in §7/§8. |
| D18 | 6.6 summary | "Move skips Dispatch". | `NewDispatch.scala:456`, `CtrlBlock.scala:584` | behavior | **Partial.** `isMove` is excluded from the pre-rename `renameIn` valid, but the renamed uop still traverses the Dispatch stage and enters ROB; only IQ/LSQ execution is suppressed. |

#### Design Doc discrepancies summary

1. **Old implementation name and timing scheme.** The Doc describes `Dispatch.scala` with a 3-cycle segmented IQ sort and `enableDispatchIQBalanceOpt`. The effective module is `NewDispatch.scala`, and `IQSort` is a single-cycle full sort followed by a register.
2. **No enqueue-count compensation.** `issueQueueCountAddEnq`, `needAppendIQValidNumVec`, `IQSortValidCnt`, `IQSortValidCntAddEnq`, and `maxIQSize + 6` are absent. Load balancing sees raw `IQValidNumVec` and a one-cycle-old sort.
3. **Per-class structural block vectors are dead.** `loadBlockVec`/`storeAMOBlockVec`/`vloadBlockVec`/`lsStructBlockVec` are computed but not consumed functionally; they only exist under `dontTouch` for debug.
4. **Field names changed.** `isMove` is a pre-rename `DecodedInst` field; the renamed `DynInst` uses `eliminatedMove`, and the Doc's ready expression is otherwise accurate.
5. **`uopBlockByIQ` is not a whole-bundle block.** It is a per-lane predicate.
6. **The Doc omits effective behavior:** single-step state machine, old-vd dependency suppression based on `vl`/`vta`/`vma`/`vm`, `isDropAmocasSta`, `numLsElem` normalization, and the LFST request path (which is effectively disabled downstream).

---

## 4. Module Contract: Who / Why / How / From / To

| Block | Who | Why | How | From what | To what |
| --- | --- | --- | --- | --- | --- |
| `NewDispatch` itself | Backend control (`CtrlBlockImp`) | Reconcile a 6-wide renamed stream with heterogeneous, narrower backend resources while preserving program order. | Combinational gates + one-cycle lookahead registers (`uopSelIQ`, `conserveFlowTotal`) + two small FSMs (`singleStep`, ROB flags). | `fromRename` (`DynInst`, post-rename), `renameIn` (`DecodedInst`, pre-rename lookahead), `IQValidNumVec`, LSQ free counts, ROB accept, redirect, wakeup/writeback/cancel. | `toIssueQueues` (34 Decoupled ports), `enqRob` (6 lanes), `toMem.lsqEnqIO`, BusyTable/RegCacheTag updates, `lfst.req`. |
| `BusyTable` x4 + `VlBusyTable` | Dispatch, updated by Rename allocation and WB/wakeup/cancel from execute | Answer "is this physical source ready?" without reading the regfile; maintain readiness across allocation, wakeup, writeback, and cancellation. | One bit per physical register in a `RegEnable` array; read with same-cycle allocation bypass; wakeup/cancel masks. | `allocPregs` from `fromRename.bits.pdest`; `wbPregs`; `wakeUp*`; `og0Cancel`; `ldCancel`. | `allSrcState`, `srcState` written into the IQ entry; `VlBusyTable` side tables drive old-vd suppression. |
| `VlBusyTable` side tables | Dispatch/VlBusyTable | `vl` readiness alone is insufficient: vector tail/whole masking depends on whether `vl==0` and `vl==vlmax`. | Two extra bit arrays (`nonzeroTable`, `vlmaxTable`) updated on vl writeback from int/vf ports; other ports conservatively mark busy. | `io_vl_Wb.vlWriteBackInfo`, `io.wbPregs`, allocation, load cancel. | `io_vl_read.vlReadInfo`, used in `ignoreOldVd`. |
| `RegCacheTagTable` | Dispatch | Carry a small integer-register cache tag so the datapath can bypass the regfile when possible. | Tag table with read ports per int source/lane; invalidate on allocation; update on IQ wakeup; cancel on `og0Cancel`/`ldCancel`. | `allocPregs(0)`, `wakeUpInt ++ wakeUpMem`, cancels. | `fromRenameUpdate.bits.regCacheIdx`, `useRegCache` -> IQ -> datapath. |
| IQ load balancer (`compareMatrix`/`IQSort`/`minIQSelAll`) | Dispatch | Spread uops of replicated FUs over their IQs to avoid one queue filling while siblings are empty. | Pairwise occupancy comparison -> total order -> registered one-hot ranking -> occurrence-count selection. | `IQValidNumVec` (per-EXU counts), `fuTypeOH`/`popFuTypeOH`, pre-rename `fuType`. | `uopSelIQ` one-hot target per lane. |
| Uop packer (`uopSelIQMatrix`/`IQSelUop`) | Dispatch | Convert per-lane IQ choices into per-IQ, per-port uop slots without duplication or loss. | Prefix counts per IQ; port `p` takes the lane whose prefix count equals `p+1`; valid from `fromRenameUpdate.valid`. | `uopSelIQ`, `fromRenameUpdate`. | `toIssueQueues` 34 Decoupled ports. |
| `LsqEnqCtrl` | LSQ wrapper, controlled by Dispatch | Allocate load/store queue entries and return speculative indices; absorb redirect recovery. | Circular pointers + free counters; prefix flow sums; registered `canAccept` with worst-case reservation; 3-stage redirect recovery. | `enq.needAlloc/req`, `iqAccept`, `lcommit/scommit`, cancel counts, redirect. | `enqLsq` to LSQ, `resp.lqIdx/sqIdx`, `lqFreeCount/sqFreeCount`, `canAccept`. |
| ROB flow control | `Rob`, used by Dispatch | Preserve in-order allocation and drain, and serialize `waitForward`/`blockBackward` instructions. | `allowEnqueue` with two thresholds; `hasBlockBackward`/`hasWaitForward` flags; allocated ROB pointer per `firstUop`. | Dispatch `req`, redirect, commits/walks, vector exception busy. | `canAccept`, `canAcceptForDispatch`, `isEmpty`, `resp` (`robIdx` allocation). |
| Single-step FSM | Dispatch | After `dret`, execute exactly one instruction, then report a single-step exception at commit. | Two states `s_updateRobidx`/`s_holdRobidx`; hold the first post-`dret` `robIdx`; compare each uop against it; flip the ROB flag on walk. | `io.singleStep`, `fromRename(0).fire`, `enqRob.req(0).valid`, `redirect`. | `updatedUop.singleStep` (ROB), `fromRenameUpdate.singleStep` (IQ suppression). |
| LFST request path | Dispatch / MemCtrl | Classical store-set load-wait prediction. | Request per fired uop with `storeSetHit`; response overrides `loadWaitBit`/`waitForRobIdx`. | `updatedUop.storeSetHit/ssid/robIdx`. | `lfst.resp` -> `updatedUop` (but forced to zero in `CtrlBlock`). |

---

## 5. Interfaces and Dataflow

### 5.1 Interface inventory

| Interface | Direction (Dispatch view) | Width / type | Payload / qualifier | Consumer / producer | Notes |
| --- | --- | --- | --- | --- | --- |
| `renameIn` | input | `Vec(6, Valid(DecodedInst))` | pre-rename decode uop, `fuType`, `fuOpType`, `vpu`, `valid` | CtrlBlock decode/rename pipe | Used only for lookahead routing and LSQ-flow estimation; not the executed payload. |
| `fromRename` | input | `Vec(6, Decoupled(DynInst))` | renamed uop: `psrc/pdest`, `srcType`, `robIdx`, `eliminatedMove`, `singleStep`, `vpu`, `blockBackward`, `waitForward` | Rename-to-Dispatch `PipeGroupConnect` | `ready` is the per-lane dispatch decision. |
| `toRenameAllFire` | output | `Bool` | all valid lanes fired | `PipeGroupConnect.outAllFire` | Also enables lookahead route/flow updates. |
| `enqRob` | inout (`RobEnqIO`) | 6 lanes + `canAccept`, `canAcceptForDispatch`, `isEmpty`, `resp` | `updatedUop`, `needAlloc`, `robIdx` | ROB via CtrlBlock register | `req` is driven by Dispatch; accept/empty/resp come from ROB. |
| `IQValidNumVec` | input | `Vec(25, UInt(5))` | per-EXU IQ occupancy (not per-IQ) | Issue block `toDispatch` | Used by `compareMatrix`. |
| `toIssueQueues` | output | `Vec(34, Decoupled(DynInst))` | per-IQ, per-port uop | Int/Fp/Vf/Mem issue blocks | Order is `intUops ++ fpUops ++ vfUops ++ memUops` (`CtrlBlock.scala:751-752`). |
| `wbPregsInt/Fp/Vec/V0/Vl` | input | `Vec(numPregWb(type), Valid(pregIdx))` | writeback physical register | WB network | Clears busy bits for all types. |
| `wakeUpAll` (int/fp/vec/mem) | input | `MixedVec(Valid(IssueQueueIQWakeUpBundle))` | fast wakeup with `pdest`, dependency, `is0Lat`, exu index | IQ wakeup network | Sets ready early; cancellable. |
| `og0Cancel` | input | `ExuVec` | per-EXU 0-latency cancel | datapath | Re-busies a wrongly woken register. |
| `ldCancel` | input | `Vec(LdExuCnt, LoadCancelIO)` | load pipeline cancel/dependency | load units | Re-busies / clears load dependency. |
| `vlWriteBackInfo` | input | 4 x `Bool` | `vl` is zero / is vlmax from int or vf WB | vl writeback | Updates VlBusyTable side tables. |
| `fromMem` | input | `lcommit`, `scommit`, `lqDeqPtr`, `sqDeqPtr`, `lqCancelCnt`, `sqCancelCnt` | LSQ commit/cancel accounting | MemBlock | Drives `LsqEnqCtrl` counters. |
| `toMem.lsqEnqIO` | output/inout | `LsqEnqIO` | `needAlloc`, `req`, `iqAccept`, `resp` | `LsqEnqCtrl` -> LSQ | Registered inside `LsqEnqCtrl`. |
| `redirect` | input | `Valid(Redirect)` | flush, `robIdx`, `flushItself` | redirect generator | Dispatch uses `s1_s3_redirect`; LSQ control sees `RegNext(redirect)`. |
| `singleStep` | input | `Bool` | debug single-step mode | CSR | Gated/registered in CtrlBlock. |
| `lfst` | inout | `Vec(6, Valid(LFSTReq))` + `Vec(6, Flipped(Valid(LFSTResp)))` | store-set ID, `robIdx`, `shouldWait` | `MemCtrl` / `LFST` | Response forced to zero at `CtrlBlock.scala:665`. |
| perf-only | input | `robHead`, `stallReason`, `lqCanAccept`, `sqCanAccept`, `robFull`, top-down | counters only | ROB/MemBlock | No functional effect. |

### 5.2 Dataflow (normal path)

1. **Pre-rename lookahead.** `renameIn` is the decode-pipe output (`DecodedInst`) before Rename. Because Rename is combinational (`Rename.scala:420-421`), this is the same instruction group that will appear on `fromRename` after the Rename-to-Dispatch register. Dispatch precomputes `uopSelIQ` from `renameIn.fuType` when the current group drains.
2. **Renamed payload arrives.** `fromRename` carries physical sources, destination, `robIdx`, `srcType`, `eliminatedMove`, `singleStep`, vector control (`vpu`), and ordering flags.
3. **Readiness.** All five BusyTables are read for every lane and source slot. `allSrcState(i)(j)(k)` is formed; for vector instructions the old-`vd` slot is overridden by `ignoreOldVd`.
4. **Routing.** `uopSelIQ` (registered) selects one IQ per lane: a multi-IQ FU uses `minIQSelAll` (occupancy ranking); a single-IQ FU uses `uopSelIQSingle` (direct one-hot). `uopSelIQMatrix` turns this into per-IQ port counts.
5. **Port packing.** `IQSelUop` selects the uop for each of the 34 IQ enqueue ports using `PriorityMux` over prefix-count equality; `toIssueQueues.valid` is taken from `fromRenameUpdate.valid`.
6. **ROB/LSQ allocation.** `updatedUop` (ROB-facing) is built; `enqRob.req.valid = fromRename.fire`; `LsqEnqCtrl` receives `needAlloc`/`req` and returns speculative `lqIdx/sqIdx`.
7. **Backpressure.** `fromRename.ready = allowDispatch && !uopBlockByIQ && thisCanActualOut && lsqCanAccept`. `thisCanActualOut` includes `waitForward`/`blockBackward` ordering and `enqRob.canAccept`.
8. **ROB enqueue** is registered once more in CtrlBlock; **IQ enqueue** is same-cycle combinational from `fromRenameUpdate`; **LSQ enqueue** is registered once inside `LsqEnqCtrl`.

### 5.3 Module-interface diagram

```mermaid
flowchart LR
  subgraph Front[Frontend / Rename]
    Dec[Decode pipe]
    Ren[Rename]
  end
  subgraph Disp[Dispatch]
    ND[NewDispatch]
    BT[BusyTables x5]
    RC[RegCacheTagTable]
    IQS[IQ sort / pack]
    LEC[LsqEnqCtrl]
    SS[singleStep FSM]
  end
  subgraph Back[Backend sinks]
    IQ[Issue Queues 17 x numEnq=2]
    ROB[ROB 160]
    LSQ[LSQ]
  end
  Dec -->|renameIn: DecodedInst| Ren
  Ren -->|fromRename: DynInst| ND
  ND <-->|read / alloc / wakeup / cancel| BT
  ND <-->|tag read / alloc / wakeup| RC
  ND -->|uopSelIQ, srcState| IQS
  IQS -->|toIssueQueues: 34 Decoupled| IQ
  ND -->|enqRob: 6 registered lanes| ROB
  ND <-->|lsqEnqIO| LEC
  LEC <-->|enqLsq / resp / counters| LSQ
  ROB -->|canAccept, canAcceptForDispatch, isEmpty| ND
  LSQ -->|lqFreeCount, sqFreeCount, canAccept| ND
  IQ -->|IQValidNumVec| ND
  ND <-->|wakeup / wb / cancel| Back
  SS -->|singleStep bit| ND
```

### 5.4 Pipeline-stage graph

```mermaid
flowchart LR
  Dec[Decode pipe<br/>DecodedInst] -->|renameIn lookahead| Ren[Rename<br/>combinational]
  Ren -->|renameOut| PGD[PipeGroupConnect<br/>1-cycle register]
  PGD -->|fromRename valid/bits| Disp[Dispatch decision<br/>ready/route/LSQ]
  Disp -->|toIssueQueues| IQenq[IQ enqueue<br/>same cycle]
  Disp -->|enqRob req| RobReg[CtrlBlock RegNext<br/>1 cycle]
  RobReg -->|rob.io.enq| ROB[ROB write]
  Disp -->|enq.needAlloc/req| LsqReg[LsqEnqCtrl RegNext<br/>1 cycle]
  LsqReg -->|enqLsq| LSQ[LSQ write]
  LSQ -->|resp.lqIdx/sqIdx| Disp
```

---

## 6. Parameters, Indices, and Storage

### 6.1 Key parameters

| Parameter | Owner / source | Effective value in this configuration | Affected structure / behavior |
| --- | --- | --- | --- |
| `RenameWidth` | `Parameters.scala:150` | 6 | Every `Vec` in Dispatch, `fromRename.ready`, `toRenameAllFire`, max uops/cycle. |
| `CommitWidth` / `RobSize` | `Parameters.scala:151,178` | 8 / 160 | ROB acceptance thresholds (`Rob.scala:934-935`). |
| `IssueQueueSize` | `Parameters.scala:181` | 24 | Int IQ depth; `maxIQSize=24` (width of `IQValidNumVec`). |
| FP IQ depth | `Parameters.scala:430-437` | 18 | FP queues, `numEnq=2`. |
| VF IQ depth | `Parameters.scala:452-459` | 16 / 16 / 10 | Vector queues; `numEnq=2`. |
| Mem IQ depth | `Parameters.scala:475-499` | 16 (STA/LDU/STD), 14 (VLSU) | Mem queues; `numEnq=2`. |
| `numEnq` | `IssueBlockParams.scala:318-320` | 2 per IQ | `IQEnqSum=34`; per-IQ packing limit; `uopBlockByIQ`. |
| `VirtualLoadQueueSize` | `Parameters.scala:167` | 72 | `lqCounter` free-space arithmetic, `allowDispatch`. |
| `StoreQueueSize` | `Parameters.scala:174` | 56 | `sqCounter` free-space arithmetic, `allowDispatch`. |
| `LSQEnqWidth` | `Parameters.scala:784` | 6 (= `RenameWidth`) | Dispatch-to-LSQ request width. |
| `LSQLdEnqWidth` | `Parameters.scala:785` | `min(6, numLoadDp=6)=6` | `lqMaxAllocate` reservation in `LsqEnqCtrl`. |
| `LSQStEnqWidth` | `Parameters.scala:786` | `min(6, numStoreDp=4)=4` | `sqMaxAllocate` reservation. |
| `LoadPipelineWidth` | `Parameters.scala:214` | 3 | `numVLoadDeq` (now only used in dead block vectors). |
| `VecMemUnitStrideMaxFlowNum` | `Parameters.scala:222` | 2 | Conservative flow for vector unit-stride. |
| `VecMemLSQEnqIteratorNumberSeq` | `Parameters.scala:223` | six 16s | `flowTotalWidth = (16*6).U.getWidth = 7 bits`. |
| `StoreSetEnable` | `Parameters.scala:894` | true | Code takes the LFST-response branch, but the response is zeroed in CtrlBlock. |

### 6.2 IQ count and ordering

`allIssueParams` filters `StdCnt == 0` (`NewDispatch.scala:51`). `StdCnt` counts exu params containing `StdCfg` (`IssueBlockParams.scala:183`). In this configuration:

| Scheduler | Non-STD IQs | EXUs | IQ names |
| --- | --- | --- | --- |
| Int | 4 | 8 | IQ0: ALU0/BJU0, IQ1: ALU1/BJU1, IQ2: ALU2/BJU2, IQ3: ALU3/BJU3 |
| Fp | 3 | 5 | FEX0/FEX1, FEX2/FEX3, FEX4 |
| Vf | 3 | 5 | VFEX0/VFEX1, VFEX2/VFEX3, VFEX4 |
| Mem | 7 | 7 | STA0, STA1, LDU0, LDU1, LDU2, VLSU0, VLSU1 |
| **Total** | **17** | **25** | 34 enqueue ports |

`io.IQValidNumVec` has `exuNum=25` entries, not 17. `compareMatrix` indexes it with `exuidx(i)` (global EXU index), so occupancy is effectively per-EXU/per-IQ for the replicated groups. The 17 IQ order matches `CtrlBlock.scala:751-752` (`intUops ++ fpUops ++ vfUops ++ memUops`), which is why `IQSelUop`'s flat `temp` index aligns with `toIssueQueues`.

### 6.3 Index calculations

| Index / pointer | Formula | Width / wrap | Allocation / selection rule | Consumer |
| --- | --- | --- | --- | --- |
| BusyTable read index | `readidx = i * idxRegType(k).size + idxRegType(k).indexOf(j)` (`NewDispatch.scala:300`) | `numRegSrcType * RenameWidth` | Lane-major, then source-position order; built to match `readAddr` flattening at `:272`. | `allSrcState`, `ignoreOldVd`, `rcTagTable.readPorts` |
| `allSrcState` source slot `j`, type `k` | `readEn && busyResp || isImm` (`:292-312`) | `numRegSrc x 5` | Type checked by `SrcType.isXp/isFp/isVp/isV0`; `vl` uses `true.B`. | `IQSelUop.bits.srcState(j)` |
| `ignoreOldVd` | `readEn && vlReady && vlNonzero && !isDependOldVd && (ignoreTail || ignoreWhole)` (`:314-335`) | per lane, vec type | Tail: `vl==vlmax && (vm!=0 || vma) && !isWritePartVd`; whole: `(vm!=0 || vma) && vta`. | `srcType(old vd)=no`, `allSrcState(old vd)` |
| `compareMatrix(i)(j)` | `i<j: count(exu_i) < count(exu_j)`; `i>j: !compareMatrix(j)(i)` (`:369-376`) | `iqNum x iqNum` Bool | Strict total order; equal counts are resolved in favor of the **higher** IQ index because the lower index's `<` is false. | `IQSort` |
| `IQSort(rank)` | `compareMatrix.map(row => PopCount(row) === iqNum-1-rank)` (`:377-381`) | `iqNum x iqNum` one-hot, registered | `rank=0` -> emptiest; `rank=iqNum-1` -> fullest. Always a permutation. | `minIQSelAll` |
| Per-lane target rank | `IQSort(i % iqNum)` (`:384`) | `i=0..5` | Lanes beyond `iqNum` reuse ranks 0,1,...; combined with occurrence-count lookup this yields round-robin by FU occurrence. | `minIQSel` |
| Occurrence count | `popFuTypeOH(k) = PopCount(fuTypeOH(0..k-1))` (`:408-420`) | 3 bits for width 6 | Excludes the current lane. The k-th occurrence of a multi-IQ FU group uses rank `k % iqNum`. | `minIQSelAll` second index |
| `uopSelIQMatrix(i)(j)` | `PopCount(uopSelIQ(0..i)(j))` (`:442-447`) | 3 bits | Prefix count of lanes selecting IQ `j`. | `IQSelUop`, `uopBlockByIQ` |
| IQ enqueue port | For IQ `q`, port `p`: `oh = uopSelIQMatrix(_)(q) === p+1`; `IQSelUop = PriorityMux(oh, fromRenameUpdate)` (`:468-474`) | 1 bit per lane | Port 0 gets the earliest lane whose prefix count is 1, etc. | `toIssueQueues` |
| IQ overflow predicate | `x > issue.numEnq` when IQ ready, `x.orR` when not ready (`:494-500`) | per lane/IQ | Blocks the lane whose prefix count exceeds `numEnq`, or any lane targeting a non-ready IQ. | `uopBlockByIQ` |
| Conservative flow per lane | `high = #non-unit vector`, `low = 2*#unit-stride + 1*#scalar`; `flowTotal = Cat(high, low)` (`:615-660`) | 7 bits = 3 high + 4 low | Exact worst-case flow for a 6-lane bundle (low max 12 < 16). | `allowDispatch` |
| `flowTotal` register | `toRenameAllFire ? renameIn-prefix : fromRename-prefix` (`:663-668`) | 7 bits x 6 | Lookahead/generation alignment with the group in the Rename register. | `allowDispatch` |
| `lqIdx` / `sqIdx` | `lqPtr + prefix(loadFlow)`, `sqPtr + prefix(storeFlow)` (`LSQWrapper.scala:416-423`) | LqPtr/SqPtr width | Speculative; pointers advance only on accepted `needAlloc`. | `fromRenameUpdate.bits.lqIdx/sqIdx`, IQ entry, LSQ enqueue |
| ROB allocation pointer | `allocatePtrVec(i) = enqPtr + PopCount(req(0..i-1).valid && firstUop)` (`Rob.scala:191-194`) | RobPtr | One ROB entry per `firstUop`; compression means a lane may not advance the pointer. | ROB entry write, `enq.resp` |
| `robIdxCanCommitStepping` | held `fromRename(0).bits.robIdx` while in `s_holdRobidx`; flag flipped on redirect (`:337-361`) | RobPtr | Marks the only instruction allowed to commit in single-step mode. | `updatedUop.singleStep` |

### 6.4 Storage structures

| Structure | Reset / initial | Update (set) | Update (clear) | Read / bypass | Conflict priority | Flush / redirect |
| --- | --- | --- | --- | --- | --- | --- |
| `BusyTable.table` (`BusyTable.scala:152-176`) | 0 (ready) | `allocPregs` (allocate => busy) and `ldCancelMask`; int preg 0 is forced ready | `wbPregs` or `wakeUpMask` => ready | `res.resp = !(table(req) || allocBypass)` (`:172-175`); `loadDependency(req)` | `wakeUpMask/wbMask` have priority over `allocMask/ldCancelMask` in the `when` chain (`:156-170`); however allocation of the same preg in the same cycle is bypassed as ready via `readBypass`, so a fresh allocation is visible to the reader. | No direct flush; redirect recovery is via rename snapshots and later allocation/writeback. Load cancel is qualified by dependency and `LoadShouldCancel`. |
| `loadDependency` array | 0 | wakeup from load sets the producer's dependency bit; non-load wakeup shifts dependency left | shift each cycle | `res.loadDependency` | `wakeUpMask(idx)` selects the winning wakeup (`Mux1H`) | `ldCancel` contributes `ldCancelMask`, which re-busies and is prioritized with allocation. |
| `VlBusyTable.nonzeroTable` | 0 (unknown/zero) | int/vf vl WB records `isZero`; other WB/alloc/cancel => unknown (busy) | vl WB with known nonzero | `is_nonzero := !nonzeroTable(req)` | int/vf dedicated WB ports (`intSchdVlWbPort`, `vfSchdVlWbPort`) have priority; other ports conservatively set unknown (`:227-239`) | Load cancel re-busies; no explicit flush. |
| `VlBusyTable.vlmaxTable` | 0 | int/vf WB records `isVlmax`; other WB/alloc/cancel => unknown | vl WB with known vlmax | `is_vlmax := !vlmaxTable(req)` | same as above (`:241-253`) | same as above. |
| `RegCacheTagTable` | valid bits cleared | read tag on `ren`; alloc invalidates/updates; IQ wakeup writes | cancel (`og0Cancel`, `ldCancel`) clears/invalidate | `readPorts.addr/tag/valid` -> `regCacheIdx/useRegCache` | Wakeup/cancel priority is in the table implementation; Dispatch only supplies masks. | No snapshot; stale tags are prevented by invalidate-on-alloc/cancel. |
| `IQSort` registers | reset 0 (no valid ranking until first cycle) | every cycle from `compareMatrix` | overwritten every cycle | `minIQSelAll` | Full overwrite; no partial update | No flush; a redirect does not clear it, but occupancy will re-rank. |
| `uopSelIQ` registers | reset 0 | `toRenameAllFire` -> route `renameIn` | per-lane `fromRename(i).fire` -> 0; else hold (`:430-441`) | `uopSelIQMatrix` | All-fire has priority over individual fire | A redirect flushes `fromRename` in `PipeGroupConnect`; the routing is recomputed when a new group drains. |
| `conserveFlowTotal` registers | reset 0 | `toRenameAllFire` -> `renameIn` prefix flows; else `fromRename` prefix flows (`:663-668`) | overwritten every cycle | `allowDispatch` | all-fire vs not-fire mux | No explicit flush; follows the current/next group. |
| `singleStepState`, `robidxStepHold`, `robidxStepReg`, `robidxCanCommitStepping` | `s_updateRobidx`, 0 | lane-0 fire while `singleStep` -> `s_holdRobidx`, hold `robIdx`; redirect flips flag | `!singleStep` -> `s_updateRobidx` | `updatedUop.singleStep`, `fromRenameUpdate.singleStep` | `!singleStep` reset path has priority (`:346-351`) | Redirect flips the ROB flag to follow the walk pointer (`:356-359`). |
| `enqRob.req` register (CtrlBlock) | invalid | `RegNext(dispatch req.valid && !rob.redirect.valid)` | each cycle | ROB | Redirect clears the registered valid | Redirect kills the whole registered request. |
| `LsqEnqCtrl.lqPtr/sqPtr`, `lqCounter/sqCounter` | 0 / full sizes | `+ lqAllocNumber/sqAllocNumber` on `!redirect && canAccept`; counter `+ lcommit - alloc` | `- cancelCnt` on t3 recovery; counter `+ lcommit + cancelCnt` | `lqFreeCount/sqFreeCount`, `resp` | t3 update has priority over enqueue; otherwise non-redirect enqueue; else commit-only (`LSQWrapper.scala:389-402`) | 3-stage delayed redirect recovery (t1/t2/t3); enqueue is blocked during t2_update. |
| `LsqEnqCtrl.canAccept` | `RegInit(false)` | recomputed each cycle as `RegNext(ldCanAccept && sqCanAccept && !t2_update)` | each cycle | Dispatch `lsqCanAccept` | Registered, so it reflects the previous cycle's counters and alloc prefix | Drops during redirect recovery; forces the whole Dispatch bundle to stall. |

---

## 7. Algorithm, FSM, and Scenario

### 7.1 Algorithm table

| Algorithm | Owner | Inputs | State | Priority/selection | Output | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| Operand readiness aggregation | BusyTables + Dispatch | `psrc`, `srcType`, busy responses, `vl` side info, imm flags | 5 busy tables | Type-specific OR over source slots; imm always ready; old-vd may be ignored | `srcState(j)` per uop | `NewDispatch.scala:292-335`, `485` |
| IQ ranking | Dispatch | `IQValidNumVec`, group EXU indices | `compareMatrix`, `IQSort` | Strict pairwise `<`; equal counts favor higher IQ index; full sort every cycle, registered | one-hot rank vector per group | `NewDispatch.scala:369-394` |
| Per-lane IQ choice | Dispatch | `fuType` of `renameIn`, `fuTypeOH`, `popFuTypeOH`, `minIQSelAll`, `uopSelIQSingle` | `uopSelIQ` register | Multi-IQ group: rank by occurrence count; single-IQ: direct map; else zero | one-hot IQ target | `NewDispatch.scala:402-441` |
| Uop packing | Dispatch | `uopSelIQMatrix`, `fromRenameUpdate` | combinational | Prefix count equal to port index; `PriorityMux` picks the earliest lane | `IQSelUop`, `toIssueQueues` | `NewDispatch.scala:442-505` |
| IQ overflow block | Dispatch | prefix counts, per-IQ `ready`, `numEnq` | combinational | IQ ready: block when prefix > `numEnq`; IQ not ready: block any assigned lane | `uopBlockByIQ` | `NewDispatch.scala:494-501` |
| LSQ conservative flow | Dispatch | `fuType`, `fuOpType`, `vpu`, `numLsElem` | `conserveFlowTotal` register | Prefix worst-case flow: 0/1/2/16; compare with free counters | `allowDispatch` | `NewDispatch.scala:605-691` |
| LSQ allocation | `LsqEnqCtrl` | `needAlloc`, `req.valid`, `numLsElem`, `iqAccept`, commit/cancel | pointers/counters | Prefix sum of accepted load/store flow; register `canAccept`; reserve max width | `lqIdx/sqIdx`, `enqLsq`, free counts | `LSQWrapper.scala:363-433` |
| In-order dispatch | Dispatch + ROB | `waitForward`, `blockBackward`, ROB `canAccept`, `isEmpty` | `hasWaitForward`, `hasBlockBackward` | `waitForward` blocks self and suffix while ROB non-empty; `blockBackward` blocks suffix; ROB gate global | `thisCanActualOut` | `NewDispatch.scala:790-825`, `Rob.scala:186-193,393-401,456-461` |
| Single-step marking | Dispatch | `singleStep`, lane-0 fire, held `robIdx`, redirect | 2-state FSM + 2 robIdx regs | Hold the first post-`dret` robIdx; all other uops get `singleStep`; ROB flag flips on walk | `singleStep` bit in IQ/ROB | `NewDispatch.scala:337-361, 465, 758` |
| Old-vd suppression | Dispatch + VlBusyTable | `vl` ready/nonzero/vlmax, `vta/vma/vm`, `isDependOldVd`, `isWritePartVd` | side tables | If tail/whole is provably masked off and old vd is not architecturally read, drop the old-vd dependency | `srcType(old vd)=no` | `NewDispatch.scala:314-335, 459` |
| Store-set load wait | Dispatch / LFST | `storeSetHit`, `ssid`, `robIdx` | LFST table (MemCtrl) | Response overrides `loadWaitBit`/`waitForRobIdx` | `updatedUop` | `NewDispatch.scala:744-756`; disabled by `CtrlBlock.scala:665` |

#### IQ ranking details, initialization, and ties

- On reset, all `IQSort` entries are 0. Routing for the first real group therefore selects no IQ until one cycle after `IQValidNumVec` is valid and the ranking register has been written. This is a one-cycle warm-up after reset, not a deadlock: `uopBlockByIQ` sees all targets zero, so if no IQ is selected, the uop is not enqueued to an IQ but can still enter ROB. Verification must check that the first group after reset is not lost; in practice the first dispatch cycle after reset is preceded by Rename/LSQ activity that writes `IQSort`. If this is not guaranteed, it is a reset/liveness risk.
- The comparison matrix is a **strict total order**, not a partial order. For `i<j`, `compareMatrix(i)(j)` is the raw `<`; for `i>j` it is the negation. Therefore, when two IQs have equal occupancy, the higher-index row wins the comparison, and every row gets a distinct `PopCount` in `0..iqNum-1`. `IQSort` is always one-hot for each rank.
- `IQSort` is recomputed from `IQValidNumVec` every cycle and registered. `minIQSelAll` therefore uses last cycle's occupancy, not the current combinational count. This is a deliberate timing cut; no `needAppendIQValidNumVec` compensation exists in this commit.
- `minIQSelAll(group)(k) = IQSort(k % iqNum)` for the k-th occurrence of the group. With `RenameWidth=6` and `numEnq=2`, groups with three or more IQs never exceed two assignments per IQ for a 6-lane bundle; groups with two IQs can assign three occurrences to the rank-0 IQ, and the third occurrence is blocked by `uopBlockByIQ`.

#### Uop packing details

`IQSelUop` is built per IQ and per port:

```scala
// NewDispatch.scala:468-474
for (i <- 0 until issue.numEnq) {
  val oh = Wire(Vec(renameWidth, Bool()))
  oh := uopSelIQMatrix.map(_(iqidx)).map(_ === (i + 1).U)
  IQSelUop(temp) := PriorityMux(oh, fromRenameUpdate)
  IQSelUop(temp).valid := PriorityMuxDefault(oh.zip(fromRenameUpdate.map(_.valid)), false.B)
  ...
}
```

Consequences:

- Port 0 receives the earliest lane assigned to that IQ, port 1 the second, etc. `PriorityMux` implements the "earliest lane wins" rule; no explicit age matrix is needed because prefix counts encode lane order.
- `IQSelUop.valid` is `fromRenameUpdate.valid`, not `fromRename.valid`. Eliminated moves, exceptions, and single-step uops therefore do **not** consume an IQ port even if `uopSelIQ` points at one.
- `srcState(j)` is selected from the same lane (`PriorityMux(oh, allSrcState)(j)`) and then masked by `selSrcState`, which encodes which register types that IQ's FUs actually read. For a `std`-containing IQ, `maskForStd` forces both int and fp positions to be considered for source 1 (`:475-485`).

#### IQ overflow and `uopBlockByIQ`

```scala
// NewDispatch.scala:494-501
val uopBlockMatrix = Wire(Vec(renameWidth, Vec(issueQueueNum, Bool())))
val uopBlockMatrixForAssign = allIssueParams.zipWithIndex.map { case (issue, iqidx) => {
  val result = uopSelIQMatrix.map(_(iqidx)).map(x => Mux(io.toIssueQueues(temp).ready, x > issue.numEnq.U, x.orR))
  temp = temp + issue.numEnq
  result
}}.transpose
uopBlockByIQ := uopBlockMatrix.map(_.reduce(_ || _))
```

- If the IQ's enqueue port is ready, lane `i` is blocked only when its prefix count for that IQ is greater than `numEnq`. The first `numEnq` lanes fit; later lanes stall until a new cycle re-packs them.
- If the IQ's enqueue port is not ready, any lane with a nonzero prefix count for that IQ is blocked, including a lane that would otherwise fit.
- `uopBlockByIQ(i)` is the OR across all IQs. A lane is blocked if any target IQ is unavailable.
- The block is not explicitly chained to later lanes. See `V_DISPATCH_PREFIX_HOLE` in §12.

#### Conservative LSQ flow and `allowDispatch`

The effective flow model is built from three prefix indicators:

```scala
// NewDispatch.scala:615-621, 623-631
conserveFlows = Mux(isVls, Mux(isUnitStride, VecMemUnitStrideMaxFlowNum.U, 16.U),
                    Mux(isLS, 1.U, 0.U))
conserveFlowsIs16 = isVls && !isUnitStride
conserveFlowsIs2  = isVls &&  isUnitStride
conserveFlowsIs1  = isLS
```

`conserveFlowTotalDispatch(i)` counts, over lanes `0..i`:

- `highCount = PopCount(conserveFlowsIs16)` — each contributes 16,
- `lowCount = sum(Cat(is2, is1))` — unit-stride contributes 2, scalar contributes 1,

and packs them as `Cat(highCount, lowCount)`. With six lanes, `lowCount <= 12`, so the 4-bit low field never truncates. For `RenameWidth != 6`, the code uses `(highCount << 4) + lowCount` instead (`:639`, `:659`).

`allowDispatch` is a serial chain:

```scala
// NewDispatch.scala:679-691
for (index <- allowDispatch.indices) {
  val flowTotal = conserveFlowTotal(index)
  val allowDispatchPrevious = if (index == 0) true.B else allowDispatch(index - 1)
  when(isStoreVec(index) || isVStoreVec(index)) {
    allowDispatch(index) := (sqFreeCount > flowTotal) && allowDispatchPrevious
  }.elsewhen(isLoadVec(index) || isVLoadVec(index)) {
    allowDispatch(index) := (lqFreeCount > flowTotal) && allowDispatchPrevious
  }.elsewhen(isAMOVec(index)) {
    allowDispatch(index) := allowDispatchPrevious
  }.otherwise {
    allowDispatch(index) := allowDispatchPrevious
  }
}
```

Important properties:

- `flowTotal` is the **combined** prefix flow of scalar loads, scalar stores, and vector loads/stores. A store lane compares the combined total against `sqFreeCount`; a load lane compares the same combined total against `lqFreeCount`. This is deliberately conservative, not a per-queue decomposition.
- The comparison is strict `>`: at least `flowTotal + 1` free entries are required.
- The chain means a blocked lane blocks every later lane, including non-memory lanes. This is what preserves prefix order.
- `AMO` inherits the previous lane's decision and does not reserve LSQ flow at this point; `req.valid` later excludes AMO/serializing vector cases from LSQ allocation.
- `loadBlockVec`, `storeAMOBlockVec`, `vloadBlockVec`, and `lsStructBlockVec` (`:549-572`) are not used here. They are debug-only (`dontTouch`), a Design-Doc/version mismatch.

#### LSQ allocation and redirect recovery

`LsqEnqCtrl` (instantiated at `NewDispatch.scala:520`) receives:

- `needAlloc`: 2 for store/vstore, 1 for load/vload, 0 otherwise; forced 0 when the lane does not fire (`NewDispatch.scala:694-705`).
- `req.valid`: lane fires and is not AMO, not segment, and not a `vleff` fix-vl last uop (`:706`).
- `req.bits.numLsElem`: vector `numLsElem`, or 1 for scalar (`:712`).

Inside `LsqEnqCtrl`:

```scala
// LSQWrapper.scala:363-376
val blockVec = io.enq.iqAccept.map(!_) :+ true.B
val loadQueueElem  = needEnqLoadQueue.zip(numLsElem).map(x => Mux(x._1, x._2, 0.U))
val storeQueueElem = needEnqStoreQueue.zip(numLsElem).map(x => Mux(x._1, x._2, 0.U))
val loadFlowPopCount = 0.U +: loadQueueElem.zipWithIndex.map { ... prefix sums ... }
val lqAllocNumber = PriorityMux(blockVec.zip(loadFlowPopCount))
val sqAllocNumber = PriorityMux(blockVec.zip(storeFlowPopCount))
```

`blockVec` is the per-lane "not accepted" mask plus a final `true`. `PriorityMux` therefore selects the prefix sum **up to the first lane that did not fire**, or the full sum if all lanes fired. This is the LSQ-side prefix-order rule.

Pointer/counter update:

```scala
// LSQWrapper.scala:383-402
val t1_redirect = RegNext(io.redirect.valid)
val t2_redirect = RegNext(t1_redirect)
val t2_update = t2_redirect && !VecInit(io.enq.needAlloc.map(_.orR)).asUInt.orR
val t3_update = RegNext(t2_update)
when (t3_update) {
  lqPtr := lqPtr - t3_lqCancelCnt
  lqCounter := lqCounter + io.lcommit + t3_lqCancelCnt
  ...
}.elsewhen (!io.redirect.valid && io.enq.canAccept) {
  lqPtr := lqPtr + lqAllocNumber
  lqCounter := lqCounter + io.lcommit - lqAllocNumber
  ...
}.otherwise { ... commit only ... }
```

`canAccept` and response indices:

```scala
// LSQWrapper.scala:406-423
val lqMaxAllocate = LSQLdEnqWidth   // 6
val sqMaxAllocate = LSQStEnqWidth   // 4
val ldCanAccept = lqCounter >= lqAllocNumber +& lqMaxAllocate.U
val sqCanAccept = sqCounter >= sqAllocNumber +& sqMaxAllocate.U
io.enq.canAccept := RegNext(ldCanAccept && sqCanAccept && !t2_update)
resp.lqIdx := lqPtr + loadFlowPopCount(i)
resp.sqIdx := sqPtr + storeFlowPopCount(i)
```

Key consequences:

- `canAccept` reserves a full worst-case next-cycle allocation (`+6` loads, `+4` stores) in addition to the current prefix. It is registered, so Dispatch acts on last cycle's capacity.
- `resp.lqIdx/sqIdx` use the **full prefix** `loadFlowPopCount(i)`, even if a lane did not fire. This is only correct if accepted lanes form a prefix; the `blockVec` pointer update also assumes that. See `V_LSQ_PREFIX`.
- `enqLsq` is registered once more (`:425-433`): `toLsq.valid := RegNext(do_enq)`, with `lqIdx/sqIdx` captured from the combinational response.

#### In-order dispatch: `waitForward` and `blockBackward`

```scala
// NewDispatch.scala:801-825
blockedByWaitForward(0) := !io.enqRob.isEmpty && isWaitForward(0)
for (i <- 1 until RenameWidth) {
  blockedByWaitForward(i) := blockedByWaitForward(i - 1) ||
    (!io.enqRob.isEmpty || Cat(fromRename.take(i).map(_.valid)).orR) && isWaitForward(i)
}
val nextCanOut = VecInit((0 until RenameWidth).map(i => !isBlockBackward(i)))
val notBlockedByPrevious = VecInit((0 until RenameWidth).map(i =>
  if (i == 0) true.B else Cat((0 until i).map(j => nextCanOut(j))).andR))
thisCanActualOut := VecInit((0 until RenameWidth).map(i =>
  !blockedByWaitForward(i) && notBlockedByPrevious(i) && io.enqRob.canAccept))
```

- `waitForward` means "this uop may not execute speculatively; wait until the ROB is empty of older instructions." A `waitForward` lane blocks itself and every later lane while `enqRob.isEmpty` is false or any earlier lane is valid.
- `blockBackward` means "later uops may not pass me." It blocks all later lanes, but not itself.
- `io.enqRob.canAccept` is the ROB's dispatch-facing accept, which already includes `hasBlockBackward` and a registered one-cycle check of the previous bundle (`CtrlBlock.scala:717`).
- ROB sets `hasWaitForward` when a `waitForward` uop is enqueued (`Rob.scala:442-444`) and clears it on any commit or walk (`:399-401`). It sets `hasBlockBackward` when a `blockBackward` uop is enqueued (`:458-460`) and clears it when the ROB becomes empty (`:395-397`). The empty signal is registered and includes the current request (`:464`).

### 7.2 Single-step FSM

```mermaid
stateDiagram-v2
  [*] --> s_updateRobidx
  s_updateRobidx --> s_updateRobidx: !singleStep
  s_updateRobidx --> s_holdRobidx: singleStep && fromRename[0].fire && enqRob.req[0].valid
  s_holdRobidx --> s_updateRobidx: !singleStep
  s_holdRobidx --> s_holdRobidx: singleStep && !redirect
  s_holdRobidx --> s_holdRobidx: redirect (flag flip)
```

| State | Meaning | Entry | Exit / hold | Outputs | Block / recovery | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| `s_updateRobidx` | Free-running; the held `robIdx` tracks `robidxStepHold` | reset and `!singleStep` | On the first lane-0 fire in single-step, go to `s_holdRobidx` and capture `fromRename(0).bits.robIdx` | `robidxCanCommitStepping := robidxStepHold` | None; normal dispatch | `:337-354` |
| `s_holdRobidx` | Exactly one instruction is marked for commit; all others become single-step exceptions | lane-0 fire while `singleStep` | Hold; on redirect flip `robidxStepReg.flag` and reload; `!singleStep` resets | `robidxCanCommitStepping` used to compute `singleStep` per uop | Redirect flips the ROB walk flag so the comparison follows the post-redirect walk pointer | `:355-361`, `:465`, `:758` |

The comparison is a full `RobPtr` equality, not just an index: `robIdx =/= robidxCanCommitStepping`. The held value is updated every cycle from `robidxCanCommitStepping` (`:344`), which in `s_updateRobidx` is `robidxStepHold`.

A subtlety: the entry condition uses `io.enqRob.req(0).valid`, but Dispatch itself drives `enqRob.req(0).valid := fromRename(0).fire` (`:832`). The effective entry condition is therefore lane-0 fire (twice), without checking `rob.redirect`. The registered request to ROB is separately qualified with `!rob.redirect.valid` in `CtrlBlock.scala:714`. A redirect in the same cycle as the first post-`dret` fire can therefore set the hold state while the ROB request is killed; the redirect flag flip in `s_holdRobidx` is intended to recover the walk pointer, but this interaction is a verification point (`V_SINGLESTEP_REDIRECT`).

### 7.3 Scenario matrix

| Scenario | Trigger | Resource / requesters | Winner / loser | State update | Retry / redirect / replay | Consumer | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Normal dispatch | All gates true | 6 lanes, 17 IQs, ROB, LSQ | All valid lanes fire; each IQ port takes earliest assigned lane | `uopSelIQ` recomputed for next group; `conserveFlowTotal` latched; BusyTable allocs applied; LSQ pointers advanced | None | IQ/ROB/LSQ | `:430-505`, `:663-668`, `LSQWrapper.scala:389-402` |
| ROB full / pressure | `enqRob.canAccept = false` | Entire bundle | All lanes stall; `fromRename.ready=false` | ROB flags unchanged | Retry next cycle; upstream Rename backpressures | IQ/LSQ | `:825`, `Rob.scala:192-193,934-935` |
| LSQ capacity low | `lsqCanAccept = false` or `allowDispatch(i)=false` | Entire bundle / suffix | All lanes (global) or suffix (allowDispatch) stall | LSQ pointers unchanged | Retry; `LsqEnqCtrl` counters update on commit | IQ/ROB/LSQ | `:540`, `:679-691`, `LSQWrapper.scala:409-415` |
| IQ port overflow | Prefix count for an IQ > `numEnq`, or IQ not ready | Lanes targeting that IQ | Lanes at/after the overflow stall; other lanes may fire | `uopBlockByIQ` | Re-pack next cycle; no IQ state change | IQ | `:494-501` |
| IQ load-balance | Multiple IQs available | Multi-IQ group lanes | Rank 0 (emptiest) gets occurrence 0; rank 1 occurrence 1; ... | `IQSort` updates every cycle from `IQValidNumVec` | Loser waits for next ranking/cycle | IQ | `:369-401` |
| `waitForward` | `isWaitForward(i)` and ROB non-empty or earlier valid | Lane i + suffix | Those lanes stall until ROB drains/commits | ROB `hasWaitForward` set on enqueue, cleared on commit/walk | Retry; ROB drain | Dispatch/ROB | `:801-805`, `Rob.scala:399-401,442-444` |
| `blockBackward` | `isBlockBackward(i)` | Lanes after i | Earlier lanes can fire; i and later are blocked by `notBlockedByPrevious` for later lanes | ROB `hasBlockBackward` set on enqueue, cleared when empty | Retry; ROB empty | Dispatch/ROB | `:811-818`, `Rob.scala:395-397,458-460` |
| Redirect | `io.redirect.valid` | Pipeline, registered ROB request, LSQ control | `PipeGroupConnect` flushes; registered ROB request killed; LSQ control recovers 2-3 cycles later | `singleStep` flag flip; `uopSelIQ`/flow regs follow new group; LSQ pointers rolled back by cancel counts | Restart from redirect target | All sinks | `CtrlBlock.scala:704,714`, `NewDispatch.scala:524`, `LSQWrapper.scala:383-402` |
| Exception / single-step | `hasException` or `singleStep` | Lane | Enters ROB, suppressed from IQ (`fromRenameUpdate.valid=false`) | `updatedUop.hasException` OR `singleStep`; `numWB=0` for single-step | Commit raises exception / trap | ROB | `:455-456`, `:796-799`, `:834-835` |
| Eliminated move | `eliminatedMove` | Lane | Enters ROB, no IQ/LSQ execution | `fromRenameUpdate.valid=false`; routing lane may be zero | Commit handles architectural move | ROB | `:456`, `:739` |
| Old-vd suppression | Masked tail/whole vector op with nonzero `vl` | Vector source slot | Old `vd` dependency removed; `srcType=no` | `allSrcState(oldVd)=true` via ignore term | None | IQ | `:314-335`, `:459` |
| AMO / segment / `vleff` fix-vl | `isAMO`, `isSegment`, `isfofFixVlUop` | LSQ | `needAlloc` may be set, but `req.valid=false`; no LSQ entry | LSQ pointer does not advance for these lanes | Handled by their own execution paths | LSQ/IQ | `:694-706` |
| BusyTable same-cycle alloc + read | Rename allocates `pdest` and reads it in the same group | BusyTable read port | Read sees `!busy` via `readBypass` | Table bit set next cycle | None | `srcState` | `BusyTable.scala:172-175` |
| BusyTable same-cycle wakeup + alloc/cancel | Wakeup and cancel/alloc target same preg | BusyTable update | `wakeUpMask/wbMask` win in `when` chain; alloc read bypass still applies | Table becomes ready (wakeup) or busy (cancel), per priority | `og0Cancel`/`ldCancel` correct wrong wakeups | `srcState` | `BusyTable.scala:118-170` |

---

## 8. Timing and Pipeline

### 8.1 Latency/throughput table

| Path / class | Start | End | Fixed / best-case | Variable contributors | Initiation interval / bottleneck | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| Rename input -> Dispatch payload | `renameIn` (decode pipe) | `fromRename` valid | 1 cycle | Rename free-list stall (`canOut=false`) holds `renameIn`; Rename is combinational | 1/cycle, width 6 | `CtrlBlock.scala:576-586,704`, `Rename.scala:166,420-421` |
| Dispatch decision -> IQ enqueue | `fromRename.valid` | `toIssueQueues.valid/fire` | 0 cycles (combinational) | `uopSelIQ` is registered from the previous all-fire cycle; `uopBlockByIQ` and `IQSelUop` are combinational | Up to 34 ports, but 2/cycle/IQ and 6 lanes total | `:421-441, 468-505` |
| Dispatch -> ROB entry | `fromRename.fire` | ROB `robEntries` write | 1 cycle (CtrlBlock `RegNext`) | `!rob.redirect.valid` qualification; ROB `canAccept` recomputed when the registered request arrives | 6 lanes/cycle at Dispatch; ROB threshold reserves 2 widths | `CtrlBlock.scala:712-716`, `Rob.scala:191-204,934-935` |
| Dispatch -> LSQ entry | `fromRename.fire` | `enqLsq` valid | 1 cycle (`LsqEnqCtrl` `RegNext(do_enq)`) | `!redirect`, `canAccept` | 6 requests/cycle max, 6 load / 4 store flow reservation | `LSQWrapper.scala:425-433,409-415` |
| LSQ index return | `lqPtr/sqPtr` + prefix flow | `fromRenameUpdate.lqIdx/sqIdx` | 0 cycles (combinational) | Pointers are registers; prefix flow combinational | 1/cycle | `LSQWrapper.scala:416-423`, `NewDispatch.scala:553-558` |
| IQ ranking update | `IQValidNumVec` | `IQSort` register | 1 cycle (registered) | Full O(N^2) comparison + PopCount per group | Once per cycle; routing uses previous ranking | `:369-401` |
| LSQ flow lookahead | `renameIn`/`fromRename` | `conserveFlowTotal` register | 1 cycle (registered) | `toRenameAllFire` selects source | Once per cycle | `:663-668` |
| ROB capacity check | `numValidEntries` | `allowEnqueue(ForDispatch)` | 0 cycles combinational, but `numValidEntries` is state | Commit/walk and in-flight registered requests | Threshold 148 (dispatch) / 154 (enqueue) | `Rob.scala:934-935` |
| LSQ capacity check | `lqCounter/sqCounter`, prefix flow | `lsqCanAccept` | 1 cycle (registered) | Commit, cancel, prefix flow | Reserves 6 load + 4 store slots | `LSQWrapper.scala:409-415` |
| Redirect recovery (LSQ) | `io.redirect` | pointers/counters correct | 2-3 cycles (`t1`..`t3`) | `needAlloc` in flight; cancel counts | Blocks `canAccept` during `t2_update` | `LSQWrapper.scala:383-402` |

### 8.2 Throughput analysis

- **Best case:** six uops per cycle leave Rename, all six fire, enter ROB, and are distributed over 34 IQ ports. The IQ side can accept at most `numEnq=2` per IQ, so the 6-wide bundle must spread over at least three IQs. In this configuration there are 4 int, 3 fp, 3 vf, and 7 mem IQs, so 6 mixed uops fit unless they are all of a 2-IQ group.
- **Dispatch-limited cases:**
  - LSQ capacity: `lsqCanAccept` is global; when it drops, even non-memory uops stall. This is a deliberate simplification, not an LSQ-only gate.
  - ROB: `canAcceptForDispatch` uses the stricter `RobSize - 2*RenameWidth = 148` threshold, so Dispatch stops 12 entries before the physical full point, leaving room for the registered request and transient commit/redirect effects.
  - IQ packing: a 6-lane bundle of a 2-IQ multi-exu group (e.g., FP div, store-address) assigns three occurrences to the rank-0 IQ; the third occurrence is blocked. The bundle then cannot fully fire in one cycle.
- **Steady state:** one Dispatch bundle per cycle, six uops, provided the gates stay true. The rename-to-dispatch register and the ROB/LSQ registers do not add throughput loss; they add latency and require the lookahead route/flow registers to stay aligned.
- **Not proven by code alone:** the exact synthesized critical path. The combinational logic includes 5 BusyTable reads x 6 lanes x up to 5 sources, a full pairwise IQ sort in registers, the prefix matrix, and two levels of `Mux1H`/`PriorityMux`. The code shows the structure; only synthesis/STA can rank the paths.

### 8.3 Handshake timing (normal dispatch and backpressure)

```waveform-draw
{
  "signal": [
    { "name": "clk", "wave": "p........" },
    { "name": "toRenameAllFire", "wave": "01..0.1.." },
    { "name": "fromRename[0].valid", "wave": "01..0.1.." },
    { "name": "fromRename[0].ready", "wave": "0.10..1.." },
    { "name": "fromRename[0].fire", "wave": "0..10.1.." },
    { "name": "fromRename[0].bits", "wave": "x==..x..", "data": ["uopA", "uopB"] },
    { "name": "uopBlockByIQ[0]", "wave": "0...10..." },
    { "name": "lsqCanAccept", "wave": "1..0....." },
    { "name": "toIssueQueues[0].valid", "wave": "0..10...." },
    { "name": "toIssueQueues[0].ready", "wave": "1........" },
    { "name": "enqRob.req[0].valid", "wave": "0...10..." }
  ],
  "config": { "hscale": 1 }
}
```

Reading: cycle 1 the group is valid and all gates true; cycle 2 fires and the IQ enqueue is visible combinationally, while the ROB request appears one cycle later in cycle 3. In cycle 3 `uopBlockByIQ` rises and `lsqCanAccept` falls, so cycle 4 stalls; `fromRename[0].bits` holds. Cycle 5 recovers and fires again.

### 8.4 Handshake timing (LSQ accept, index return, redirect recovery)

```waveform-draw
{
  "signal": [
    { "name": "clk", "wave": "p........." },
    { "name": "fromRename.fire", "wave": "01..0.1..." },
    { "name": "enq.iqAccept", "wave": "01..0.1..." },
    { "name": "lqAllocNumber", "wave": "x=..x=x...", "data": ["2", "1"] },
    { "name": "enq.canAccept", "wave": "1..0..1..." },
    { "name": "resp.lqIdx", "wave": "x=..x=x...", "data": ["p", "p+2"] },
    { "name": "enqLsq.valid", "wave": "0..10.1..." },
    { "name": "redirect", "wave": "0....10..." },
    { "name": "t2_update", "wave": "0......10." },
    { "name": "t3_update", "wave": "0.......10" }
  ],
  "config": { "hscale": 1 }
}
```

Reading: the combinational `resp.lqIdx` is returned in the same cycle as the fire; `enqLsq.valid` is the registered copy one cycle later. A redirect in cycle 5 kills the enqueue path; `t2_update` and then `t3_update` roll the pointers back using the cancel counts. `canAccept` is low during the recovery interval.

---

## 9. Exceptions, Privilege, and Architectural Visibility

- **Exception uops.** `fromRename.bits.hasException` prevents `fromRenameUpdate.valid`, so the uop does not enter an IQ and cannot execute. It still fires and enters ROB (`updatedUop.hasException`), where commit raises the exception. Dispatch does not compute exception priority; it preserves Rename's exception vector.
- **Single-step.** `fromRenameUpdate.bits.singleStep` also suppresses IQ enqueue; `updatedUop.singleStep` is ORed into ROB's `hasException`, and `numWB` is forced to 0 for a single-step uop (`:834-835`). The instruction is therefore archived as a trap without executing. The exception is commit-visible, not speculative.
- **AMOCAS store half.** `isDropAmocasSta = isAMOCAS && uopIdx(0)==0` (`:463`) marks the store half that must be dropped from normal store execution; this is passed to the IQ/LSQ consumers. Dispatch does not drop the uop itself.
- **Segment / `vleff` fix-vl.** Segment instructions and the last `vleff` fix-vl uop are excluded from LSQ enqueue at Dispatch (`:706`); segment is routed to the single segment-capable VLSU IQ by the FU/IQ mapping. Dispatch does not perform the segment split or exception generation.
- **AMO.** AMO does not reserve LSQ flow at `allowDispatch` beyond the chain and is excluded from `enqLsq.req.valid`; it is handled by the AMO execution path. Dispatch does not generate AMO exceptions.
- **Privilege / CSR.** No privilege check, CSR read, TLB access, or permission check exists in Dispatch. It only forwards `isXSTrap`/exception/trigger metadata that Rename produced.
- **Redirect.** Redirect is speculative-state cleanup, not an exception. Dispatch's redirect input is `s1_s3_redirect` (`CtrlBlock.scala:706`); the registered ROB request is killed by `!rob.redirect.valid` (`:714`); LSQ control sees a delayed redirect (`NewDispatch.scala:524`). The `singleStep` FSM flips the ROB flag on redirect to follow the walk pointer.
- **Architectural visibility.** The only architecturally visible effects of Dispatch are (a) the `robIdx` ordering point allocated by ROB, (b) the LSQ indices reserved for memory ops, and (c) the `singleStep` exception marking. All BusyTable/RegCache/IQ state is speculative and rebuilt after redirect.

---

## 10. Predictor, Memory, and Special Paths

Not a predictor module. The relevant special paths are:

- **Load/store allocation:** §7.1 and §7.3.
- **Memory-dependence prediction (MDP):** the `lfst` request is built, but the response is forced to zero in `CtrlBlock.scala:665`; `rename.io.waittable` and `rename.io.ssit` are also zeroed (`:666-667`). Therefore the `StoreSetEnable` branch in `NewDispatch.scala:751-753` reads `shouldWait=0` and `robIdx=0` for every uop. `loadWaitBit` and `waitForRobIdx` are effectively inactive in this configuration. The per-cycle `lfst.req.valid = fire && updatedUop.storeSetHit` still toggles, but it cannot produce a wait. The performance counters `waittable_load_wait`, `storeset_load_wait`, `storeset_load_strict_wait`, and `storeset_store_wait` (`:776-788`) will count zero for the storeset terms unless `storeSetHit` is independently set by Rename (which also receives zeroed `ssit`).
- **Vector split accounting:** Dispatch carries `numLsElem` and reserves conservative flow, but does not split vector elements. Actual splitting is downstream. `numLsElem` for non-vector LS is normalized to 1 for LSQ (`:712`), then set to 0 when passed to IQ by the IQ consumer; the comment at `:709-711` documents this.
- **Move elimination:** §7.3.
- **Debug single-step:** §7.2.

---

## 11. Diagrams

### 11.1 Data path

```mermaid
flowchart LR
  RI[renameIn<br/>DecodedInst] -->|fuType, vpu| ROUTE[Route lookahead<br/>fuTypeOH / popFuTypeOH]
  ROUTE --> IQSORT[compareMatrix -> IQSort<br/>registered]
  ROUTE --> MINSEL[minIQSelAll / uopSelIQSingle]
  IQSORT --> MINSEL
  MINSEL --> USEL[uopSelIQ reg]
  FR[fromRename<br/>DynInst] --> BT[BusyTables<br/>5 x read]
  BT --> SRC[allSrcState + old-vd suppression]
  FR --> FLOW[conserveFlowTotal<br/>prefix flow reg]
  FLOW --> AD[allowDispatch chain]
  FR --> PACK[uopSelIQMatrix<br/>prefix counts]
  USEL --> PACK
  PACK --> IQSU[IQSelUop<br/>PriorityMux per port]
  SRC --> IQSU
  IQSU --> TOIQ[toIssueQueues<br/>34 ports]
  FR --> UU[updatedUop<br/>ROB-facing]
  UU --> ROBREQ[enqRob.req]
  FR --> LSQREQ[enq.needAlloc / req]
  LSQREQ --> LEC[LsqEnqCtrl]
  LEC -->|resp lqIdx/sqIdx| IQSU
  LEC -->|canAccept / free counts| AD
  ROBREQ --> RDEC{thisCanActualOut<br/>waitForward / blockBackward}
  AD --> RDEC
  RDEC --> READY[fromRename.ready]
  READY -->|toRenameAllFire| ROUTE
```

### 11.2 Module interface

```mermaid
flowchart LR
  subgraph Up[Rename / Decode]
    DEC[Decode pipe]
    REN[Rename]
  end
  subgraph D[NewDispatch]
    ND[Routing + gating + packing]
    BT[BusyTables]
    RC[RegCacheTagTable]
    SS[singleStep FSM]
    LEC[LsqEnqCtrl]
  end
  subgraph Down[Backend sinks]
    IQ[17 IQs / 34 enq ports]
    ROB[ROB]
    LSQ[LSQ]
  end
  DEC -->|renameIn| ND
  REN -->|fromRename| ND
  ND -->|read req| BT
  BT -->|resp| ND
  ND -->|alloc / wakeup / cancel| BT
  ND -->|tag read / alloc| RC
  RC -->|tag / use| ND
  ND -->|toIssueQueues| IQ
  IQ -->|IQValidNumVec| ND
  ND -->|enqRob.req| ROB
  ROB -->|canAccept / canAcceptForDispatch / isEmpty| ND
  ND -->|enq.needAlloc / req| LEC
  LEC -->|canAccept / free counts / resp| ND
  LEC -->|enqLsq| LSQ
  LSQ -->|lcommit / scommit / cancel| LEC
  SS -->|singleStep| ND
```

### 11.3 FSM

See §7.2 for the single-step `stateDiagram-v2`.

---

## 12. Verification and Cross-Boundary Checks

### 验证特别注意

| Verification ID | Risk / invariant | Directed stimulus | Expected observation | Required checker / coverage |
| --- | --- | --- | --- | --- |
| `V_DISPATCH_RESET_FIRST` | After reset, `uopSelIQ`/`IQSort` are zero; the first valid group must not be lost or mis-routed. | Hold reset, release, send one 6-lane bundle with known FU types; alternate with a reset in the middle of a group. | First group either stalls until `IQSort`/`uopSelIQ` are aligned, or is routed exactly once; no ROB entry without an IQ entry. | Reset/first-request checker; ROB-entry vs IQ-entry scoreboard; coverage of reset during valid (`NewDispatch.scala:338-344,377-401,421-441`). |
| `V_DISPATCH_PREFIX_HOLE` | `fromRename.ready` is per-lane while `allowDispatch`, `blockedByWaitForward`, and `notBlockedByPrevious` are prefix chains; `uopBlockByIQ` is per-IQ. A blocked middle lane with a later firing lane would break in-order ROB allocation and LSQ prefix indices. | Construct a 6-lane bundle with 3 uops of a 2-IQ multi-exu group (e.g., FP div) in lanes 0/2/4 and an independent uop in lane 5; hold the third div's target IQ at `numEnq`. | Either lane 5 must not fire while lane 4 stalls, or ROB `allocatePtrVec` and LSQ `resp.lqIdx` must remain monotonic. No `PopCount(enqOH) >= 2` assertion in ROB. | Prefix-order checker: for all lanes, `fire(i) && !fire(j)` for `j<i` must not occur; ROB `allocatePtrVec` uniqueness; LSQ pointer vs `resp.lqIdx` consistency; trace `NewDispatch.scala:455-457,494-501,826-833`, `Rob.scala:191-204`, `LSQWrapper.scala:363-423`. |
| `V_IQ_PORT_OVERFLOW` | Prefix packing must place exactly `numEnq` uops per ready IQ and block the rest; no uop may be duplicated into two IQs or silently dropped. | Fill all six lanes with a 2-IQ group (e.g., store-address) and check the third occurrence; separately deassert one IQ's `ready`. | At most two `toIssueQueues` ports per IQ carry the same lane; blocked lanes remain in `fromRename`; each uop reaches at most one IQ. | Arbiter/one-hot checker on `IQSelUop` and `uopSelIQMatrix`; no-duplicate-lane checker; IQ-not-ready coverage (`NewDispatch.scala:442-505`). |
| `V_IQ_RANK_TIE` | Equal `IQValidNumVec` values must still produce a one-hot `IQSort`; the higher-index tie rule must match the intended load balance. | Set all IQs in a group to the same occupancy; vary one IQ by one. | `IQSort` is one-hot for every rank; rank 0 selects the highest-index IQ on a full tie; changing one count moves exactly one rank. | `PopCount(IQSort(i)) == 1` assertion; ranking permutation checker; coverage of all-equal and one-off counts (`NewDispatch.scala:369-401`). |
| `V_LSQ_PREFIX` | `lqAllocNumber/sqAllocNumber` use the accepted prefix; `resp.lqIdx/sqIdx` use the full prefix. A non-prefix fire would make the pointer and indices disagree. | Mix load/store/vector lanes; deassert `iqAccept` for lane k and fire later lanes; inject AMO/segment/`vleff` lanes. | Pointer advances only by the accepted prefix; every accepted lane's `lqIdx/sqIdx` equals the pointer it will occupy in LSQ; excluded lanes reserve no entry. | Pointer/index consistency checker; LSQ occupancy model; coverage of AMO, segment, `vleff` (`LSQWrapper.scala:363-433`, `NewDispatch.scala:694-714`). |
| `V_LSQ_REDIRECT_RECOVERY` | Redirect recovery is 2-3 cycles and `canAccept` must stay low until `t3_update`; otherwise new allocations can race the cancel-count rollback. | Redirect while LSQ enqueues are in flight; assert cancel counts; send new dispatch immediately after redirect. | `lsqCanAccept` deasserts during `t2_update`; pointers/counters return to the post-redirect value; no duplicated or leaked entries; `enqLsq.valid` is killed by redirect. | Redirect/replay checker; pointer-age checker (`lqPtr/lqCounter` wrap); LSQ occupancy; coverage of `t1/t2/t3` (`LSQWrapper.scala:383-402,428-432`). |
| `V_LSQ_GLOBAL_STALL` | `lsqCanAccept` gates every lane, including non-memory uops. A full LSQ must stall the whole bundle, and release must restore full throughput. | Fill LQ/SQ to the reservation boundary; place a non-memory uop in the same bundle; drain one entry. | Whole bundle stalls while `lsqCanAccept=0`; after drain, the same bundle fires; no non-memory uop is lost. | Backpressure amplification checker; throughput recovery; coverage at `lqCounter == lqAllocNumber + 6` and `sqCounter == sqAllocNumber + 4` (`NewDispatch.scala:540,679-691`, `LSQWrapper.scala:409-415`). |
| `V_ROB_DOUBLE_MARGIN` | `canAcceptForDispatch` uses `RobSize - 2*RenameWidth = 148`, while actual enqueue uses `RobSize - RenameWidth = 154`; the registered request needs the extra margin. | Fill ROB to 147/148/153/154 entries; send registered dispatch requests; commit one entry per cycle. | Dispatch stops at the correct threshold; the registered request still fits at `canAccept`; no ROB overwrite or `PopCount(enqOH)>=2`. | ROB occupancy/pointer checker; no-double-accept; coverage at both thresholds (`Rob.scala:192-193,934-935`, `CtrlBlock.scala:712-717`). |
| `V_BUSYTABLE_SAME_CYCLE` | Allocation, writeback, wakeup, and load cancel can hit the same physical register in one cycle; read bypass must make a same-group allocation visible, while a cancel must not leave a stale ready bit. | Allocate `p0` and read it in the same 6-lane group; simultaneously wake up and cancel the same `p0`; cancel a load-produced register. | Read returns ready for a fresh allocation (bypass); wakeup wins over allocation in the table; cancel re-busies; no uop reads a canceled producer as ready. | Storage conflict checker; same-index RW; multi-writer priority; load-cancel checker (`BusyTable.scala:118-176`). |
| `V_OLD_VD` | Dropping the old-`vd` dependency is only legal when `vl` is known nonzero and the tail/whole is provably masked, and when the instruction does not depend on old `vd`. | Sweep `vl=0`, `vl=vlmax`, `vl<vlmax`, `vm=0/1`, `vta/vma`, `isWritePartVd`, `isDependOldVd`; make old `vd` busy. | `ignoreOldVd=1` only for the precisely masked cases; otherwise `srcState(old vd)=busy`; `srcType(old vd)=no` only when ignored. | Vector masking scoreboard; coverage of all `vl/vta/vma/vm` combinations; check `allSrcState` and `srcType` (`NewDispatch.scala:314-335,459`, `BusyTable.scala:255-258`). |
| `V_SINGLESTEP` | The FSM must hold exactly one post-`dret` robIdx, mark all others single-step, survive redirect/walk, and not lose the first instruction. | Enter single-step, dispatch one instruction, redirect before commit, walk the ROB, then dispatch again; overlap `singleStep` deassert with a lane-0 fire. | Only one instruction commits; all others raise single-step; the held `robIdx` follows the walk flag after redirect; no double exception. | FSM checker; robIdx scoreboard; redirect/walk coverage (`NewDispatch.scala:337-361,465,758`; `CtrlBlock.scala:714`). |
| `V_WAIT_FORWARD_BLOCK` | `waitForward` blocks self and suffix while ROB is non-empty; `blockBackward` blocks only later lanes; both must release on commit/empty. | Enqueue a `waitForward` uop behind older instructions; enqueue a `blockBackward` uop followed by independent uops; drain ROB. | `blockedByWaitForward` is a prefix; `notBlockedByPrevious` is a suffix block; release occurs only after commit/walk or ROB empty; no permanent deadlock. | Ordering/forward-progress checker; ROB flag lifecycle; coverage of `hasWaitForward`/`hasBlockBackward` set/clear (`NewDispatch.scala:801-825`, `Rob.scala:393-401,442-461`). |
| `V_MDP_DISABLED` | `CtrlBlock` forces `lfst.resp=0` and zeroes `waittable`/`ssit`; the `StoreSetEnable` branch therefore must not inject a wait. | Enable store-set-like activity in Rename, dispatch loads/stores with `storeSetHit`; observe `loadWaitBit`/`waitForRobIdx` and the storeset counters. | `loadWaitBit=0`, `waitForRobIdx=0`; no load waits due to MDP; counters reflect zero storeset waits. | MDP/waittable scoreboard; compare `storeSetHit` and response; check `CtrlBlock.scala:664-667` vs `NewDispatch.scala:744-756`. |
| `V_ELIMINATED_MOVE` | Eliminated moves must enter ROB, not IQ/LSQ; routing must not let a move consume an IQ port or perturb another lane's prefix count. | Place an eliminated move in different lanes among ALU/load/store uops; redirect before commit. | Move gets a ROB entry, `fromRenameUpdate.valid=0`, no IQ/LSQ entry; other lanes' IQ port indices are unchanged. | Move-elimination checker; IQ occupancy vs ROB occupancy; coverage of `eliminatedMove` at all lanes (`NewDispatch.scala:455-456,739`, `CtrlBlock.scala:584`). |
| `V_LFST_REQ` | The LFST request is still generated; if MDP is re-enabled, request/response alignment and redirect cancellation must be correct. | Re-enable `lfst.resp` in a test configuration; store then load with a store-set hit; redirect between request and use. | Request `valid` is qualified by `fire && storeSetHit`; response applies to the same lane; stale response after redirect is not used. | Request/response alignment checker; redirect-stale-dependency checker (`NewDispatch.scala:744-756`, `StoreSet.scala:344-347`). |

### 跨边界代码解析

Dispatch does **not** compute virtual addresses, cache-line offsets, or MMIO/uncache attributes. The address boundary is deferred to the LSU/VLSU and LSQ. What Dispatch does at the boundary is reserve resources and carry metadata; the table records the exact reachable dispatch-side behavior and where the real boundary handling begins.

| Boundary | First fragment | Second fragment | Independent checks | Merge/ordering state | Failure and recovery |
| --- | --- | --- | --- | --- | --- |
| Virtual page (deferred) | A load/store/vector lane enters Dispatch with `numLsElem`, `fuType`, `fuOpType`, `vpu`; Dispatch reserves conservative flow (`NewDispatch.scala:605-631`) and returns a speculative `lqIdx/sqIdx` (`LSQWrapper.scala:416-423`). | The next page's fragment is generated later by LSU/VLSU address generation and split logic, not by Dispatch. | No TLB/PMP/PMA/permission check exists in Dispatch. Dispatch only forwards `hasException`/`isXSTrap` from Rename to ROB. | Ordering state is the LSQ index order and ROB `robIdx`; Dispatch reserves flow but does not merge fragments. | If translation/fault occurs later, the load/store is replayed or raises at commit; Dispatch-side recovery is redirect + LSQ pointer rollback (`LSQWrapper.scala:383-402`). |
| Cache line (deferred) | A memory lane is reserved in LSQ; `numLsElem` is carried for vector ops. | The cache-line split and beat assembly happen at DCache/LSU; Dispatch has no set/way/beat logic. | No tag/meta/MSHR access in Dispatch. The only capacity check is LSQ free count/flow (`NewDispatch.scala:679-691`, `LSQWrapper.scala:409-415`). | No line-level merge/assembly state in Dispatch; ordering is LSQ allocation order. | A miss/replay is handled downstream; Dispatch sees only LSQ backpressure. |
| MMIO/uncache (deferred) | An uncache/MMIO load/store is dispatched like any memory op; `isAMO`, `isSegment`, `vleff` fix-vl are excluded from LSQ enqueue at `NewDispatch.scala:706`. | The PMA/PBMT classification and uncache entry allocation happen later in MemBlock. | No PMA/PBMT/MMIO check in Dispatch. | No uncache entry/response arbitration in Dispatch. | Commit gating/resend/exception are handled by MemBlock/ROB; Dispatch may have already reserved an LSQ slot, released through the normal commit/cancel path. |
| Vector segment / `vleff` (Dispatch-visible exclusion) | Segment uops are still dispatched to the IQ (single segment-capable VLSU IQ; `Parameters.scala:489-490`). | Their LSQ enqueue is suppressed (`req.valid=false`), while `allowDispatch` still reserves worst-case flow 16 for non-unit vector. | `isSegment` and `isfofFixVlUop` are computed at `NewDispatch.scala:595-603,706`. | No fragment merge; the segment execution path owns split/ordering. | If the segment path faults/replays, Dispatch has no state to repair beyond the normal redirect/LSQ rollback. |

Boundary-plus-redirect scenario: a vector load lane in the same bundle as a redirect. Dispatch may have already computed `resp.lqIdx` and presented it to the IQ in the fire cycle, while `enqLsq.valid` is registered and killed by `!redirect.valid` (`LSQWrapper.scala:428`). The IQ entry is killed by the pipeline flush; the LSQ pointer is restored by `t3_update` using `lqCancelCnt` (`:389-393`). The checker must confirm no LSQ entry is allocated and no IQ entry survives with a stale `lqIdx`.

---

## 13. Dynamic Operation and Summary

### 13.1 Normal operation

1. Rename produces a 6-lane group into the Rename-to-Dispatch register. In the previous cycle, Dispatch already computed `uopSelIQ` from the pre-rename `renameIn` and latched `conserveFlowTotal` from the same group.
2. `fromRename` becomes valid. BusyTables return readiness for every physical source; `allSrcState` is built; vector old-`vd` is dropped if the mask/tail conditions prove it unnecessary.
3. `allowDispatch` checks the conservative LSQ flow prefix; `uopBlockByIQ` checks IQ prefix counts against `numEnq` and per-IQ ready; `thisCanActualOut` checks `waitForward`/`blockBackward` and ROB acceptance; `lsqCanAccept` is the global LSQ gate.
4. All lanes fire. `IQSelUop` presents one uop per IQ port; `toIssueQueues.valid` is `fromRenameUpdate.valid`. `enqRob.req` is driven with `updatedUop`; the ROB register captures it next cycle. `LsqEnqCtrl` captures `needAlloc`/`req`, returns `lqIdx/sqIdx` combinationally, and registers `enqLsq` for the LSQ.
5. BusyTable allocation marks the new `pdest` busy; a same-group read of that destination sees the bypass. `RegCacheTagTable` records the integer tag.
6. `toRenameAllFire` causes the next `renameIn` group's route/flow to be latched, and `PipeGroupConnect` admits the next group.

### 13.2 Blocked / recovery operation

- **ROB pressure:** `enqRob.canAccept` falls at 148 valid entries (dispatch threshold); all lanes stall, `fromRename` holds, Rename backpressures Decode. Commit/walk frees entries; `canAccept` rises and the same group fires.
- **LSQ pressure:** `lsqCanAccept` falls when `lqCounter < lqAllocNumber + 6` or `sqCounter < sqAllocNumber + 4`; the entire bundle stalls, including non-memory uops. LSQ commit (`lcommit/scommit`) increases the counters; dispatch resumes.
- **IQ port pressure:** `uopBlockByIQ` blocks the affected lane (and, via prefix packing, later lanes targeting the same overflowed IQ); other lanes may still fire. Next cycle the route/prefix matrix re-packs.
- **Redirect:** `PipeGroupConnect` flushes; the registered ROB request is killed; `singleStep` may flip its held ROB flag; `LsqEnqCtrl` waits `t1/t2/t3`, then restores `lqPtr/sqPtr` from cancel counts. Dispatch's lookahead registers (`uopSelIQ`, `conserveFlowTotal`) are recomputed for the new group. No stale IQ/LSQ entry may survive.
- **Single-step:** the first post-`dret` instruction sets `s_holdRobidx`; all other uops are marked `singleStep`, enter ROB with `hasException`, and are suppressed from IQ. Commit raises the single-step exception; the next instruction is again the only one allowed to commit.

### 13.3 Confirmed behavior and source commit

- Confirmed source: branch `kunminghu-v2`, commit `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`.
- Dispatch is a 6-wide, multi-destination allocation/routing stage with 17 non-STD IQs (34 enqueue ports), a 160-entry ROB path, and an LSQ enqueue path with conservative flow accounting.
- Effective IQ routing is a full, registered pairwise sort plus occurrence-count round-robin; the Design Doc's segmented 3-cycle sort and enqueue-count compensation are not present.
- Effective LSQ gating is a global registered `canAccept` plus a per-lane prefix `allowDispatch` chain; per-class block vectors in the Doc are dead/debug-only.
- Effective MDP is disabled by zeroing `lfst.resp`, `waittable`, and `ssit`.

### 13.4 Key parameters, resources, latency, throughput

| Item | Value / behavior |
| --- | --- |
| Width | 6 uops/cycle (`RenameWidth`) |
| IQ ports | 34 (17 IQs x 2 enqueue ports) |
| IQ depths | 24 int; 18 fp; 16/16/10 vf; 16 mem (14 VLSU) |
| ROB | 160 entries; dispatch threshold 148, enqueue threshold 154 |
| LQ / SQ | 72 / 56 entries |
| LSQ reservation | +6 load flows, +4 store flows in `canAccept` |
| Dispatch-to-IQ latency | 0 cycles after the Rename-to-Dispatch register |
| Dispatch-to-ROB latency | 1 cycle (CtrlBlock register) |
| Dispatch-to-LSQ latency | 1 cycle (`LsqEnqCtrl` register) |
| LSQ index return | same cycle (combinational from `lqPtr/sqPtr` + prefix) |
| Redirect recovery (LSQ) | 2-3 cycles (`t1`/`t2`/`t3`) |

### 13.5 Main risks and open questions

1. **Prefix-order invariant.** `fromRename.ready` is per-lane, while ROB allocation, LSQ allocation, `allowDispatch`, and the wait/block chains are prefix-based. A rare mixed-FU bundle that blocks a middle lane while allowing a later lane could break ordering. This needs directed simulation (`V_DISPATCH_PREFIX_HOLE`). The code does not contain an explicit `fire(i) -> !fire(j>i)` chain.
2. **Reset/first-group routing.** `uopSelIQ` and `IQSort` are registers with zero reset. The first group after reset must not be lost; the interaction with Rename's free-list stall and `PipeGroupConnect` admission should be checked (`V_DISPATCH_RESET_FIRST`).
3. **Single-step + redirect race.** The FSM entry reads `io.enqRob.req(0).valid`, which Dispatch itself drives, and does not check `rob.redirect`; the registered request is killed separately. The flag-flip recovery is designed for walk, but the exact cycle of a redirect coincident with the first post-`dret` fire needs waveform confirmation (`V_SINGLESTEP`).
4. **LSQ pointer/index consistency under holes.** `lqAllocNumber` uses the accepted prefix while `resp.lqIdx` uses the full prefix. This is safe only if accepted lanes form a prefix; see risk 1. Also confirm the `t3_update` rollback when a redirect lasts more than one cycle and `lqCancelCnt` arrives late (`V_LSQ_PREFIX`, `V_LSQ_REDIRECT_RECOVERY`).
5. **Excluded-but-reserved lanes.** AMO, segment, `vleff` fix-vl, exception, single-step, and eliminated-move lanes may set `needAlloc` while `req.valid=false`, or fire without entering IQ. Check that no LQ/SQ slot leaks and no IQ entry is orphaned (`V_LSQ_PREFIX`, `V_ELIMINATED_MOVE`).
6. **MDP dead configuration.** `CtrlBlock.scala:665` zeroes the LFST response. If the intent is to enable MDP, this is a functional disconnect; if the intent is to disable it, the `StoreSetEnable=true` branch and counters are misleading. This is a design/configuration discrepancy, not a Dispatch algorithm bug (`V_MDP_DISABLED`).
7. **Design Doc drift.** The course Design Doc describes an older `Dispatch.scala`; anyone using it for verification must translate `issueQueueCountAddEnq`, segmented sorting, `IQSortUpdate`, `enableDispatchIQBalanceOpt`, `+6 maxIQSize`, and `isMove` to the effective `NewDispatch` signals before writing tests.
8. **Not proven without elaboration:** the synthesized critical path, the exact cycle-by-cycle behavior of `t2_update` when redirect persists, and whether `needMultiExu` covers every executing `fuType` in future configurations. A coverage assertion that every dispatched FU type maps to either `needMultiExu` or `needSingleIQ` would close the last gap; the current code does not assert it, and an unmapped FU would silently produce a zero `uopSelIQ` (ROB entry without IQ entry).
