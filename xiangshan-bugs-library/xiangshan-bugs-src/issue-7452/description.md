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

In `kunminghu-v3` (`DefaultConfig`, where PMP checking is active, `mbmc.BME` resets to `0`, and `HasMptCheck = false`), `L2TLB` maintains a per-LLPTW-slot sector register `resp_pte_sector(k)` (`L2TLB.scala:629-635`) that is updated **only** when a buffered memory response arrives and is never cleared on slot allocation or MMU flush (`SFENCE.VMA`).

When an `LLPTW` slot `k` is reused by a subsequent page-table walk whose leaf PTE physical address fails PMP checking:
1. `LLPTW` (`PageTableWalker.scala:1036-1044`) sets `entries(ptr).af := true.B` and transitions straight to `state_mem_out` **without** issuing a memory read for the leaf PTE.
2. Because no leaf memory response occurs, `resp_pte_sector(k)` still holds the 512-bit PTE line from the **previous** walk that occupied slot `k` (surviving even a global `SFENCE.VMA`).
3. When `L2TLB` constructs the `LLPTW` response (`L2TLB.scala:803-813`) with `first_s2xlate_fault = 0`, it passes the stale `resp_pte_sector(k)` into `contiguous_pte_to_merge_ptwResp` (`L2TLB.scala:944-970`).
4. `contiguous_pte_to_merge_ptwResp` attaches the current walk's `vpn` and `asid`, sets `af = 1` and `pf = 0` (since `af_first = true`), but extracts `G` (`perm.g`) and Svnapot `N` (`entry.n`) directly from the stale PTE. Because the prior walk's PTE had `V = 1`, it passes `pm.g := perm.g && perm.v` (`MMUBundle.scala:833`), and `af = 1` does **not** clear `G` or `N`.
5. Downstream L1 `TLBFA` (`TLB.scala:167`, `TLBStorage.scala:47, 134, 166`) installs this `af = 1` fault entry with the leaked `G = 1` and `N = 1` (expanding the fault entry to a **64 KiB NAPOT match**). Because `TLBFA` matches on `ASID match || G`, refresh-clear targets `pf` (not `af`), and `SFENCE.VMA x0, asid` skips `G = 1` entries, a **different ASID** with a 100% valid, PMP-permitted, non-global mapping at the same VPN — and even on **sibling 4 KiB pages** inside the leaked 64 KiB NAPOT range — hits the poisoned fault entry and takes a **spurious Load Access Fault (`mcause = 5`)**.

Verbatim observed output from running the bare-metal RISC-V PoC (`poc/poc.S`) on the full-core XiangShan emulator (`./build/emu --no-diff -C 100000`, `DefaultConfig(1)`):

```text
=== BUG-18 E2E: LLPTW PMP AF Leaks Stale G=1, N=1 ===
[S1 ASID1 G=1,N=1]     mcause=0x9 val=0x1111222233334444
[S2 ASID2 PMP AF]      mcause=0x5 mtval=0x20000000
[S4 ASID3 VA2 G=1!]    mcause=0x5 mtval=0x20000000
[S5 ASID3 +4K N=1!]    mcause=0x5 mtval=0x20001000
[CTRL ASID3 VA2 post]  mcause=0x9 val=0x1122334455667788
[CTRL ASID3 +4K post]  mcause=0x9 val=0xcafebabedeadbeef
predicate_result = llptw_pmp_af_stale_gn_cross_asid_napot_e2e_reproduced
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x8000059c
Core-0 instrCnt = 5,888, cycleCnt = 43,110, IPC = 0.136581
```

Trace of observed full-core architectural execution:
- **Step 1 (`ASID=1`, `VA1=0x10000000`)**: valid 64 KiB Svnapot Global (`V=1, G=1, N=1`) leaf load succeeds (`mcause=9` S-mode `ecall`, `val=0x1111222233334444`), populating `LLPTW` slot 0's `resp_pte_sector(0)`.
- **Global `sfence.vma x0, x0`**: does NOT clear `resp_pte_sector(0)`.
- **Step 2 (`ASID=2`, `VA2=0x20000000`)**: leaf PTE table resides in PMP-denied physical page -> `LLPTW` slot 0 hits PMP AF without reading memory -> expected `mcause=5` (`mtval=0x20000000`), refilling L1 Load DTLB with `af=1` AND leaked `G=1, N=1`.
- **Step 3 (`sfence.vma x0, ASID=2`)**: ASID-specific fence skips the leaked `G=1` fault entry.
- **Step 4 (`ASID=3`, `VA2=0x20000000`, valid non-global 4 KiB mapping)**: takes a **SPURIOUS Load Access Fault (`mcause=5`, `mtval=0x20000000`)** due to leaked `G=1`.
- **Step 5 (`ASID=3`, `VA2+4K=0x20001000`, valid non-global sibling 4 KiB page)**: ALSO takes a **SPURIOUS Load Access Fault (`mcause=5`, `mtval=0x20001000`)** due to leaked `N=1` (64 KiB NAPOT expansion).
- **Control (after global `sfence.vma x0, x0`)**: the exact same loads in `ASID=3` both succeed cleanly (`mcause=9` `ecall`) and read `0x1122334455667788` and `0xcafebabedeadbeef`.

### Expected behavior

Per the RISC-V Privileged Specification (Supervisor ISA virtual-address translation algorithm), when a leaf PTE physical address fails PMP checking, an Access Fault is raised before any PTE is read; no leaf `G`, `N`, permission, or PPN attributes may be fabricated or inherited from a prior translation occupying the same hardware slot. Therefore:
- After `sfence.vma x0, ASID=2` and switching to `ASID=3`, both `0x20000000` and `0x20001000` must succeed cleanly and return `0x1122334455667788` and `0xcafebabedeadbeef` with **zero Access Faults**.

Expected RTL invariant on `L2TLB`:
```text
forall LLPTW response where leaf PTE read failed PMP/MPT prior to memory access:
  resp.s1.af == 1 && resp.s1.pf == 0
  && resp.s1.entry.perm.g == 0
  && resp.s1.entry.n == 0
  && no stale PTE metadata from prior walks is exposed
```

### Environment

- Hardware / OS: Linux x86_64 (`7.0.0-38-generic #38-Ubuntu`)
- Repo:
  - Branch: `kunminghu-v3`
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0`
- Config reachability:
  - `DefaultConfig(1)` -> `BaseConfig` -> `XSCoreParameters(HasBitmapCheck=true, HasMptCheck=false, softPTW=false, softTLB=false, llptwsize=6, blockBytes=64, ptwWidth=2)` -> `MemBlock.ptw: L2TLBWrapper` -> `L2TLBImp.llptw: LLPTW` -> `L2TLB io.tlb(0/1)` -> `DTLB` -> `TLBFA` (`mbmc.BME=0` at reset).

### To Reproduce

Files in `poc/` [poc.zip](https://github.com/user-attachments/files/36840282/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`) configuring PMP to deny `pt_deny_l0`, setting up Sv39 page tables for `ASID=1` (`V=1, G=1, N=1` 64 KiB NAPOT leaf), `ASID=2` (L0 table at `pt_deny_l0`), and `ASID=3` (valid non-global 4 KiB leaves at `0x20000000` and `0x20001000`, with 1 GiB global code gigapage so ITLB never touches `LLPTW`), executing Steps 1–6 in S-mode, and reporting results over UARTLite (`0x40600000`).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh` — Compiles `poc.S` -> `build/poc.bin`, runs `./build/emu --no-diff -C 100000`, saves `poc/reproduced.log`, and exits `0` iff `ASID=3` takes spurious `mcause=5` on both `VA2` and `VA2+4K` before global `sfence.vma` and succeeds with exact magic values afterward.
4. `poc/reproduced.log` — Verbatim full-core simulation log captured on commit `015c647a02`.
5. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness directly driving `L2TLB.sv` as signal-level supporting evidence.

Commands:
```bash
./run_poc.sh
```

Verbatim observed output (`poc/reproduced.log`):
```text
=== BUG-18 E2E: LLPTW PMP AF Leaks Stale G=1, N=1 ===
[S1 ASID1 G=1,N=1]     mcause=0x9 val=0x1111222233334444
[S2 ASID2 PMP AF]      mcause=0x5 mtval=0x20000000
[S4 ASID3 VA2 G=1!]    mcause=0x5 mtval=0x20000000
[S5 ASID3 +4K N=1!]    mcause=0x5 mtval=0x20001000
[CTRL ASID3 VA2 post]  mcause=0x9 val=0x1122334455667788
[CTRL ASID3 +4K post]  mcause=0x9 val=0xcafebabedeadbeef
predicate_result = llptw_pmp_af_stale_gn_cross_asid_napot_e2e_reproduced
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x8000059c
Core-0 instrCnt = 5,888, cycleCnt = 43,110, IPC = 0.136581
```

### Additional context

#### Affected RTL Excerpts (`kunminghu-v3@015c647a02`)

1. `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:1036-1044` (`LLPTW` PMP check faults directly to `state_mem_out` without a leaf read):
```scala
  io.pmp(0).req.valid := need_addr_check
  io.pmp(0).req.bits.addr := addr
  io.pmp(0).req.bits.cmd := TlbCmd.read
  io.pmp(0).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(0).req.valid) {  // same cycle
    val ptr = enq_ptr_reg
    val accessFault = io.pmp(0).resp.ld || io.pmp(0).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, (if (HasMptCheck) Mux(mptEn && checkIntermediateNode, stage_mpt_req, state_mem_req) else state_mem_req))
  }
```

2. `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:629-635, 803-813, 944-969` (`resp_pte_sector` is only written on memory response and passed unfiltered to `contiguous_pte_to_merge_ptwResp`):
```scala
  val resp_pte_sector = VecInit((0 until (if (HasBitmapCheck) MemReqWidth / 2 else if (HasMptCheck) MemReqWidth - 1 else MemReqWidth)).map(i =>
    if (i == l2tlbParams.llptwsize + 1) {RegEnable(refill_data_tmp, 0.U.asTypeOf(refill_data_tmp), mem_resp_done && mem_resp_from_hptw) }
    else if (i == l2tlbParams.llptwsize) {RegEnable(refill_data_tmp, 0.U.asTypeOf(refill_data_tmp), mem_resp_done && mem_resp_from_ptw) }
    else { Mux(llptw_mem.buffer_it(i), refill_data, RegEnable(refill_data, 0.U.asTypeOf(refill_data), llptw_mem.buffer_it(i))) }
  ))
...
    mergeArb(i).in(outArbMqPort).bits.s1 := Mux(
      llptw_out.bits.first_s2xlate_fault, llptw_stage1(llptw_out.bits.id),
      contiguous_pte_to_merge_ptwResp(
        if (HasBitmapCheck) Mux(llptw_out.bits.bitmapCheck.get.jmp_bitmap_check, llptw_out.bits.bitmapCheck.get.ptes.asUInt, resp_pte_sector(llptw_out.bits.id).asUInt) else resp_pte_sector(llptw_out.bits.id).asUInt, llptw_out.bits.req_info.vpn, llptw_out.bits.af,
        true, s2xlate = llptw_out.bits.req_info.s2xlate, mPBMTE = mPBMTE, hPBMTE = hPBMTE, gpf = llptw_out.bits.h_resp.gpf,
        cfs = cfsValue.getOrElse(VecInit(Seq.fill(tlbcontiguous)(false.B)))
      )
    )
...
      ptw_resp.n.map(_ := pte_in.n === true.B && pte_in.getPPN()(3, 0) === 8.U)
      ptw_resp.perm.map(_ := pte_in.getPerm())
      ...
      ptw_resp.pf := (if (af_first) !af else true.B) && isPf
      ptw_resp.af := (if (af_first) true.B else !isPf) && (af || isAf)
```

3. `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:829-838` (`pm.g := perm.g && perm.v` passes when the stale PTE had `V=1`):
```scala
  def getPerm() = {
    val pm = Wire(new PtePermBundle)
    pm.d := perm.d
    pm.a := perm.a
    // V = 0 makes G a don't-care; it does not create a global mapping.
    pm.g := perm.g && perm.v
```

#### Recommended RTL Fix

1. Add a per-slot `faultBeforeRead` bit in `LLPTW`: clear it on slot allocation, set it when PMP (or MPT) denies access prior to issuing the leaf PTE read, and carry it on `LLPTW.io.out`.
2. In `L2TLB`, substitute an all-zero 512-bit PTE sector whenever `faultBeforeRead` is asserted **before** calling `contiguous_pte_to_merge_ptwResp` (preserving current VPN/ASID and `af=1, pf=0` while forcing `G=0`, `N=0`, zeroed permissions/PPN, and base 4 KiB scope; keep distinct from general `af` so post-read PPN/bitmap faults preserve real PTE metadata).
3. Add formal assertions verifying `faultBeforeRead => af && !pf && !G && !N`.
