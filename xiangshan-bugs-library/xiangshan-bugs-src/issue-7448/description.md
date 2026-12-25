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

In XiangShan's DTLB `PTWFilter` / `PTWFilterEntry` (`src/main/scala/xiangshan/cache/mmu/Repeater.scala`, elaborated as `PTWFilter_1.sv` for `MemBlock.dtlbRepeater`), three access-class / status metadata bugs corrupt `fromHwPrefetch` and `getGpa` on PTW responses delivered to L1 DTLBs:

1. **Intra-group `OriginOK` defect (`Repeater.scala:173, 194`)**:
   - In `PTWFilterEntry` (load group `filters_0`, 4 ports: 3 demand load ports + 1 Stream/Stride hardware prefetch port), when a request matches an already-allocated `(vpn, s2xlate)` slot, `enqvalid(i)` is `false.B`.
   - Because `fromHwPrefetch(enqidx(i))` is written **only** inside `when (enqvalid(i))`, a demand load (`fromHwPrefetch = 0`) that merges into an in-flight Stream/Stride hardware prefetch slot (`fromHwPrefetch = 1`) never clears `fromHwPrefetch`. On PTW response, the demand load receives `fromHwPrefetch = 1`.

2. **Cross-group `ScopeOK` defect (`Repeater.scala:336-341`, `MemBlock.scala:741`, `TLBStorage.scala:53-54`)**:
   - `PTWFilter` instantiates three independent `PTWFilterEntry` groups (load `filters_0`, store `filters_1`, prefetch `filters_2`), yet drives a **single shared** `io.tlb.resp.bits.data.fromHwPrefetch` wire using last-connect loop priority (`prefetch > store > load`).
   - `MemBlock.scala:741-748` distributes per-group valid strobes (`vector(0)` / `vector(4)` / `vector(6)`) while broadcasting that single shared `data.fromHwPrefetch` bit to all DTLBs. When both a demand group (e.g., demand-only `dtlb_st` `filters_1`, which has zero hardware prefetchers!) and the prefetch group (`filters_2`, e.g. SMS) match the same PTW response, `filters_2`'s `fromHwPrefetch = 1` overwrites the demand DTLB's refill metadata. If that response carries a page fault (`s1.pf = 1`), `TLBStorage.scala:54` marks the installed entry in `hwPrefetchPfVec` so subsequent demand lookups reject it.

3. **Intra-group `StatusOK` `getGpa` merge/first-match collapse (`Repeater.scala:145, 173, 193, 214`)**:
   - Slot merge matching ignores `getGpa`, and PTW response metadata is read only from `ptwResp_EntryMatchFirst`. When a normal demand request (`getGpa = 0`) merges into an existing `getGpa = 1` slot (or a superpage response matches multiple slots), `PTWFilter` returns `getGpa = 1`, which can suppress an otherwise eligible normal TLB refill (`TLB.scala:91, 167, 287`; note: active ROB-head GPA capture in `TLB.scala` relies directly on `need_gpa` + VPN/stage match, so incorrect final `htval` is not established from this bit alone, though `need_gpa_count` is perturbed). Verified directly on `PTWFilter_1.sv` in `poc/rtl_unit/`.

#### Full-Core End-to-End Reproduction on `./build/emu` (`DefaultConfig(1)`)

A self-contained bare-metal RISC-V assembly program (`poc/poc.S`, 100% default reset CSRs) triggers BOTH **Case 1 (Intra-group `OriginOK`)** and **Case 2 (Cross-group `ScopeOK`)** plus downstream `dtlb_ld` and `dtlb_st` TLB storage pollution live on full-core `./build/emu`:

- **Case 1 (`OriginOK` in Load Group `filters_0`)**:
  - S-mode Sv39 trains `L1StridePrefetcher` (`stride = 0x8000`) across 6 DTLB-warm pages (`0x101C_0000..0x101E_8000`). On `k = 5`, Stride emits a prefetch to cold `V=0` page `0x1020_8000` (`vpn = 0x10208`, `pt_l1[129]` pointing to untouched cold DRAM `0x8040_0000`), causing `MutiLevelPrefetchFilter` to allocate a `filters_0` slot on **port 3** with `fromHwPrefetch = 1` (cycle `9741`).
  - While the cold DRAM PTW walk is in flight, a demand load `ld t6, 0(0x1020_8000)` misses `dtlb_ld` on **port 0** with `fromHwPrefetch = 0` (cycle `9784`) and merges into the existing `filters_0` slot without clearing `fromHwPrefetch`.
  - On PTW response (cycle `9801`), `PTWFilter` returns `vec=(load=1,store=0,pf=0)` with corrupted **`data.fromHwPrefetch = 1`** and `s1.pf = 1`; on cycle `9802`, `dtlb_ld` (`page_ldtlb_storage_fa`) refills the demand page-fault entry with `entryFromHwPrefetch = 1`, polluting `hwPrefetchPfVec`.
- **Case 2 (`ScopeOK` across Store Group `filters_1` + Prefetch Group `filters_2`)**:
  - S-mode trains SMS PHT on isolated page `0x101D_F000`, then loads `0x101F_FF80` (offset 14 of the last 1 KiB region before `0x1020_0000`), triggering a cross-page SMS prefetch (`paddr_valid = 0`) to `0x1020_0000` (`vpn = 0x10200`) on **port 8** -> `filters_2` (`fromHwPrefetch = 1`, cycle `10465`).
  - While PTW is in flight, a demand store `sd zero, 0(0x1020_0000)` misses `dtlb_st` on **port 4** -> `filters_1` (`fromHwPrefetch = 0`, cycle `10503`).
  - On PTW response (cycle `10525`), `PTWFilter` simultaneously fires `vec=(load=0,store=1,pf=1)` where `filters_1.fromHwPrefetch = 0` and `filters_2.fromHwPrefetch = 1`, yet drives shared **`data.fromHwPrefetch = 1`** to BOTH groups; on cycle `10526`, demand-only `dtlb_st` (`page_sttlb_storage_fa`) refills the store page-fault entry with `entryFromHwPrefetch = 1`!

Observed verbatim output from full-core `./build/emu` + `monitor_bug14.py` (`poc/reproduced.log`):

```text
S=21e3 E=29d4 LP=0001 SP=0001
Core 0: HIT GOOD TRAP at pc = 0x800003ec
Core-0 instrCnt = 886, cycleCnt = 14,697, IPC = 0.060284

=== BUG-14 Full-Core FST Waveform Analysis (9720..10527) ===
[cyc 9741] [Case 1] PTWFilter port=3 (StreamStride) allocates filters_0 vpn=0x10208 fromHwPrefetch=1
[cyc 9742] [Case 1] PTWFilter filters_0 -> L2TLB/PTW fire vpn=0x10208
[cyc 9784] [Case 1] PTWFilter port=0 (DEMAND LOAD) merges into in-flight filters_0 vpn=0x10208 with fromHwPrefetch=0 (slot bit NOT cleared!)
[cyc 9801] [Case 1] *** ORIGIN_OK VIOLATION *** PTWFilter RESP vpn=0x10208 vec=(load=1,store=0,pf=0) data.fromHwPrefetch=1 (expected 0!) s1.pf=1
[cyc 9802] [Case 1] dtlb_ld TLBFA REFILL: entryFromHwPrefetch=1 s1.pf=1 (pollutes hwPrefetchPfVec!)
[cyc 10465] [Case 2] PTWFilter port=8 (SMS Prefetch) allocates filters_2 vpn=0x10200 fromHwPrefetch=1
[cyc 10466] [Case 2] PTWFilter filters_2 -> L2TLB/PTW fire vpn=0x10200
[cyc 10503] [Case 2] PTWFilter port=4 (DEMAND STORE) allocates filters_1 vpn=0x10200 fromHwPrefetch=0
[cyc 10504] [Case 2] PTWFilter filters_1 -> L2TLB/PTW fire vpn=0x10200
[cyc 10525] [Case 2] *** SCOPE_OK VIOLATION *** PTWFilter RESP vpn=0x10200 vec=(load=0,store=1,pf=1) filters_1.fromHwPrefetch=0 filters_2.fromHwPrefetch=1 -> shared data.fromHwPrefetch=1 (overwrites dtlb_st!) s1.pf=1
[cyc 10526] [Case 2] dtlb_st TLBFA REFILL: entryFromHwPrefetch=1 s1.pf=1 (demand-only Store DTLB polluted!)

=== VERIFICATION SUMMARY ===
case1_intragroup_pf_alloc_cyc                     = 9741
case1_intragroup_demand_merge_cyc                 = 9784 (port=0)
case1_intragroup_corrupt_resp_cyc                 = 9801
case1_dtlb_ld_hwPrefetchPfVec_polluted_cyc        = 9802
case2_crossgroup_sms_pf_alloc_cyc                 = 10465
case2_crossgroup_demand_store_alloc_cyc           = 10503 (port=4)
case2_crossgroup_shared_wire_overwrite_cyc        = 10525
case2_dtlb_st_polluted_cyc                        = 10526
case1_intragroup_demand_inherits_fromHwPrefetch   = true
case2_crossgroup_pf_overwrites_demand_fromHwPref  = true
BUG_REPRODUCED=true
```

*(Supporting module-level Verilator RTL PoC covering Cases 1, 2, and `getGpa` Case 3 directly on `PTWFilter_1.sv` is preserved intact in `poc/rtl_unit/`.)*

### Expected behavior

Access-class origin (`fromHwPrefetch`) and request-purpose status (`getGpa`) must preserve demand-wins semantics per waiter and per DTLB group:

```text
Expected invariants on PTWFilter response:
  - Case 1 (HW prefetch slot joined by demand load) => load-group fromHwPrefetch == 0 (demand wins)
  - Case 2 (store/load demand + prefetch group)     => per-group fromHwPrefetch: store/load_group == 0, prefetch_group == 1
  - Case 3 (getGpa=1 merged with normal getGpa=0)   => normal refill eligibility preserved without being masked by getGpa=1
```

### Environment

- Repository: `OpenXiangShan/XiangShan`
- Branch: `kunminghu-v3`
- Commit (`HEAD`): `015c647a026c519a437c7c20937458a62647c5a0`
- Config Reachability: `top.DefaultConfig(1)` -> `BaseConfig` -> `XSCoreParameters` defaults -> `MemBlock.ptwio(9)` -> `PTWFilter(size=32, fenceDelay=2, isITLB=false)` (`PTWFilter_1.sv`) -> load/store/prefetch `PTWFilterEntry(4,16)/(2,8)/(3,16)` -> `L2TLB.tlb(1)`

### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36839875/poc.zip):

1. `poc/poc.S` & `poc/link.ld` — Bare-metal RISC-V assembly program (`_start` at `0x80000000`) triggering both intra-group Stream/Stride + demand-load merge (Case 1) and cross-group SMS + demand-store collision (Case 2) on full-core `DefaultConfig(1)`.
2. `poc/monitor_bug14.py` — `pywellen` FST waveform checker verifying exact `PTWFilter`, `PTWFilterEntry`, `dtlb_ld`, and `dtlb_st` signals.
3. `poc/run_poc.sh` — Compiles `poc.S`, runs full-core `./build/emu` with an 840-cycle FST dump (`-b 9720 -e 10560`), runs `monitor_bug14.py`, cleans up temporary `.fst` files, and exits `0` iff `HIT GOOD TRAP` and `BUG_REPRODUCED=true`.
4. `poc/reproduced.log` — Verbatim output captured on this machine.
5. `poc/rtl_unit/` — Preserved unit-level Verilator 5.054 harness on `PTWFilter_1.sv` (covering Cases 1, 2, and 3 `getGpa`).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Excerpts

1. `src/main/scala/xiangshan/cache/mmu/Repeater.scala:144-146, 173-195, 211-216`:
```scala
  val ptwResp_EntryMatchVec = vpn.zip(v).zip(s2xlate).map{ ... }
  val ptwResp_EntryMatchFirst = firstValidIndex(ptwResp_EntryMatchVec, true.B)
  ...
    enqvalid(i) := io.tlb.req(i).valid && !ptwResp_ReqMatchVec(i) && !entryIsMatchVec(i) && canenq(i)
    ...
    when (enqvalid(i)) {
      ...
      getGpa(enqidx(i)) := io.tlb.req(i).bits.getGpa
      fromHwPrefetch(enqidx(i)) := io.tlb.req(i).bits.fromHwPrefetch
    }
  ...
  when (io.ptw.resp.fire) {
    v.zip(ptwResp_EntryMatchVec).map{ case (vi, mi) => when (mi) { vi := false.B }}
    io.getGpa := getGpa(ptwResp_EntryMatchFirst)
    io.fromHwPrefetch := fromHwPrefetch(ptwResp_EntryMatchFirst)
  }
```

2. `src/main/scala/xiangshan/cache/mmu/Repeater.scala:336-341` & `MemBlock.scala:741-751`:
```scala
  // Repeater.scala:336-341 (single shared wire; prefetch overwrites store/load!)
  io.tlb.resp.bits.data.fromHwPrefetch := false.B
  for (filter <- filters) {
    when (filter.refill) {
      io.tlb.resp.bits.data.fromHwPrefetch := filter.fromHwPrefetch
    }
  }

  // MemBlock.scala:741-751 (shared data.fromHwPrefetch broadcast to all DTLBs)
  dtlb.foreach(_.ptw.resp.bits := ptw_resp_next.data)
```

3. `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:54`:
```scala
  val hwPrefetchPfVec = VecInit(entries.map(e => hasPf(e) && e.entryFromHwPrefetch))
```

#### Recommended RTL Fix

1. Track per-entry whether **any demand waiter** joined the slot (updating on allocation, merge, and same-cycle response): report `fromHwPrefetch = true` if and only if every waiter served by the matching slot(s) is a hardware prefetch.
2. Carry `fromHwPrefetch` **per DTLB group** (mirroring `getGpa`) across `PTWFilter -> MemBlock` and select each group's own bit in `MemBlock.scala:741-752`.
3. Aggregate response status across **all** matching slots (preserving independent normal-refill and GPA-waiter signaling rather than relying solely on `ptwResp_EntryMatchFirst` or adding `getGpa` to the downstream `PtwReq` key).
