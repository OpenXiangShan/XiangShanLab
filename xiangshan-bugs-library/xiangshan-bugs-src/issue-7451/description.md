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

In `kunminghu-v3` (`DefaultConfig`), `MemBlock` connects delayed `SFENCE`/`HFENCE` and CSR translation-context state to the DTLBs (`MemBlock.scala:612-613, 678-679`), but provides **no** address-context invalidation interface to `PrefetcherWrapper` (`MemBlock.scala:788`). As a result, hardware data prefetch filters that cache translated physical addresses (PAs) keyed only by short virtual-address (VA) hashes continue to reuse stale PAs from an earlier translation/protection epoch *E₀* for brand-new prefetch requests issued in a later epoch *E₁* (after `SFENCE.VMA`, `HFENCE`, `satp`/`vsatp`/`hgatp` ASID/VMID switch, privilege transition, or synchronized PMP/PBMT update) with **zero** TLB, PMP, or PBMT re-verification:

1. **Stream/Stride (`MutiLevelPrefetchFilter`, `L1PrefetchComponent.scala:30, 343, 716, 797, 858, 945` & `PrefetcherMonitor.scala:249`)**:
   - Entries match incoming prefetches using a 15-bit VA-region hash (`region_hash_tag`).
   - After an initial TLB + PMP/PBMT check succeeds, the filter replaces `entry.region` with the translated PA region and clears `is_vaddr := false.B` (`L1PrefetchComponent.scala:716-745`).
   - Subsequent hash hits only OR new cache-line bits into `bit_vec` (`L1PrefetchComponent.scala:343`) and arbitrate new L1/L2/L3 physical prefetches directly from the retained PA (`L1PrefetchComponent.scala:797, 858`) without re-querying TLB or PMP.
   - Its sole flush input (`L1PrefetchComponent.scala:945`) is driven by `PrefetcherMonitor`, whose final assignments unconditionally force `flush := false.B` (`PrefetcherMonitor.scala:249-256`) — in the elaborated `build/rtl/MutiLevelPrefetchFilter.sv`, `io_flush` is completely pruned away by CIRCT.
2. **SMS (`PrefetchFilter`, `SMSPrefetcher.scala:74, 928, 975, 1071, 1085`)**:
   - `PrefetchFilter` has **no** context-flush port at all (`SMSPrefetcher.scala:928`).
   - Entries match incoming requests using an 11-bit VA-region tag (`region_tag`). Once TLB/PMP check sets `paddr_valid := true.B` and overwrites `region_addr` with the translated PA (`SMSPrefetcher.scala:1071-1083`), any later request in epoch *E₁* matching that 11-bit tag (even with a different full VA region) only ORs `region_bits` (`SMSPrefetcher.scala:1085`) and emits a brand-new physical L2 prefetch directly from the stale PA (`SMSPrefetcher.scala:975`) with zero TLB/PMP query.
3. **Berti (`DeltaPrefetchBuffer`, `Berti.scala:774, 855, 979` & `PrefetcherWrapper.scala:161`)**:
   - Instantiated in `DefaultConfig` (gated off by default via `modeStrideBerti = 01`); when enabled, `DeltaPrefetchBuffer` similarly retains translated `pline` (`pvalid = true`) without context invalidation.

#### Full-Core End-to-End Reproduction on `./build/emu` (`DefaultConfig(1)`)

A self-contained bare-metal RISC-V assembly test (`poc/poc.S`, zero custom CSR modifications, 100% default reset prefetchers) reproduces this end-to-end on the full-core XiangShan simulator (`./build/emu`):

1. **Epoch *E₀* (S-mode, Sv39, `ASID = 0`, PMP allows `PA_E0`)**: Maps `VA 0x1000_0000 -> PA_E0 0x8020_0000` and `VA 0x1000_1000 -> 0x8020_1000`. Six strided loads (`stride = 128B`) from a single PC train `L1StridePrefetcher`, causing `MutiLevelPrefetchFilter` to translate `0x1000_0400 -> 0x8020_0400` and `0x1000_1000 -> 0x8020_1000` via DTLB+PMP (cycles `9138-9140`) and emit initial E₀ L1 (`0x8020_0480`) and L2 (`0x8020_1280`) prefetches.
2. **Epoch *E₀* -> *E₁* Transition (M-mode `ecall` handler)**:
   - Remaps `VA 0x1000_0000 -> PA_E1 0x8030_0000` and `VA 0x1000_1000 -> 0x8030_1000`.
   - Tightens PMP entry 1 (cycle `9322`) to TOR `[0x8020_0000, 0x8020_2000)` with `R=0, W=0, X=0` (**forbidding all S/U access to `PA_E0`**).
   - Switches `satp.ASID` `0 -> 1` (cycle `9389`) and executes `SFENCE.VMA zero, zero` (cycle `9418`).
3. **Epoch *E₁* (S-mode, Sv39, `ASID = 1`, PMP denies `PA_E0`)**: Continuing the same stride loop on `VA 0x1000_0300` and `0x1000_0380` (which translate cleanly to `PA_E1 0x8030_0300/0x8030_0380`) causes `MutiLevelPrefetchFilter` to hit the unflushed E₀ entries and issue **zero** TLB/PMP queries (`epoch_e1_tlb_queries = 0`) while directly firing L1 DCache prefetches (`0x8020_0500`, `0x8020_0580` at cycles `9657`, `9712`) and L2 prefetches (`0x8020_1300`, `0x8020_1380` at cycles `9658`, `9713`) to the **revoked, unmapped, PMP-denied `PA_E0`**!
4. **Architectural L1D Cache Refill Witness**: A post-E₁ M-mode `rdcycle` probe confirms the stale E₁ L1 prefetch actually allocated cache line `0x8020_0500` (never demanded, never prefetched in E₀, PMP-denied in E₁) into L1D: `LS = 0x0039` (57 cycles, cache hit) vs untouched sibling line `0x8020_0700` `LC = 0x0055` (85 cycles, DRAM miss, +28 cycles slower).

Observed verbatim output from full-core `./build/emu` + `monitor_bug17.py` (`poc/reproduced.log`):

```text
E0=2199 E1=24e1 LS=0039 LC=0055
Core 0: HIT GOOD TRAP at pc = 0x8000032c
Core-0 instrCnt = 954, cycleCnt = 14,320, IPC = 0.066620

=== BUG-17 Full-Core FST Waveform Analysis (9050..9831) ===
[cyc 9138] [E0] MutiLevelPrefetchFilter TLB_REQ  va=0x10000400 (asid=0)
[cyc 9139] [E0] MutiLevelPrefetchFilter TLB_REQ  va=0x10001000 (asid=0)
[cyc 9139] [E0] MutiLevelPrefetchFilter TLB_RESP miss=0 paddr=0x80200400 pmp_ld=0
[cyc 9140] [E0] MutiLevelPrefetchFilter TLB_RESP miss=0 paddr=0x80201000 pmp_ld=0
[cyc 9142] [E0] MutiLevelPrefetchFilter L1_PF_FIRE paddr=0x80200480 vaddr=0x10000480 (asid=0)
[cyc 9143] [E0] MutiLevelPrefetchFilter L2_PF_VALID paddr=0x80201280 (asid=0)
[cyc 9322] PMP1 tightened: TOR [0x80200000, 0x80202000) RWX=000 (DENY PA_E0)
[cyc 9389] satp.ASID switched: 0 -> 1 (VA 0x1000_0000..0x1000_1FFF remapped -> PA_E1 0x8030_xxxx)
[cyc 9418] SFENCE.VMA executed in Epoch E1 (asid=1, pmp_denies_PA_E0=True)
[cyc 9657] [E1] *** STALE_PA_E0_VIOLATION *** L1_PF_FIRE paddr=0x80200500 vaddr=0x10000500 (asid=1, pmp1_TOR_RWX=000)
[cyc 9658] [E1] *** STALE_PA_E0_VIOLATION *** L2_PF_VALID paddr=0x80201300 (asid=1, pmp1_TOR_RWX=000)
[cyc 9712] [E1] *** STALE_PA_E0_VIOLATION *** L1_PF_FIRE paddr=0x80200580 vaddr=0x10000580 (asid=1, pmp1_TOR_RWX=000)
[cyc 9713] [E1] *** STALE_PA_E0_VIOLATION *** L2_PF_VALID paddr=0x80201380 (asid=1, pmp1_TOR_RWX=000)

=== VERIFICATION SUMMARY ===
epoch_e0_tlb_queries               = 2
epoch_e1_tlb_queries               = 0 (expected 0 on stale filter hit)
epoch_e1_pmp_deny_cycle            = 9322
epoch_e1_sfence_cycle              = 9418
epoch_e1_stale_l1_pfs              = ['0x80200500', '0x80200580']
epoch_e1_stale_l2_pfs              = ['0x80201300', '0x80201380']
predicate_e0_populated_filter      = true
predicate_e1_mmu_pmp_sfence_active = true
predicate_e1_zero_tlb_pmp_recheck  = true
predicate_e1_stale_l1_pa_emitted   = true
predicate_e1_stale_l2_pa_emitted   = true
BUG_REPRODUCED=true
```

*(Supporting module-level Verilator RTL PoCs covering both `MutiLevelPrefetchFilter.sv` and SMS `PrefetchFilter.sv` are preserved intact in `poc/rtl_unit/`.)*


### Expected behavior

Per the RISC-V Privileged Specification (`SFENCE.VMA`, `satp.ASID`, Hypervisor `HFENCE.VVMA`/`HFENCE.GVMA`, and Machine ISA PMP synchronization rules), cached address translations and permission checks must not be reused across context boundaries or invalidating fences.

Expected invariants on every PA-caching prefetch filter (`MutiLevelPrefetchFilter`, `PrefetchFilter`, `DeltaPrefetchBuffer`):
```text
forall emitted physical prefetch req in epoch E1:
  address_epoch(req) == current_epoch(E1)
  && tlb_pmp_pbmt_checked_in_epoch(req, E1) == true
  && retained PA entries from E0 are invalidated on MMU/ASID/VMID/PMP/fence epoch change
```

### Environment

- Hardware / OS: Linux x86_64 (`7.0.0-38-generic #38-Ubuntu`)
- Repo:
  - Branch: `kunminghu-v3`
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0`
- Config reachability:
  - `DefaultConfig(1)` -> `BaseConfig(1)` -> `XSCoreParameters.prefetcher = Seq(StreamStrideParams(), BertiParams(), SMSParams())` -> `MemBlockInlinedImp` -> `PrefetcherWrapper` -> active Stream/Stride (`MutiLevelPrefetchFilter`) and SMS (`PrefetchFilter`); prefetch enable CSR bits reset enabled (`CSRCustom.scala:80`).


### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36840069/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Bare-metal RISC-V assembly program (`_start` at `0x80000000`) that populates `MutiLevelPrefetchFilter` in Epoch E₀, switches to Epoch E₁ (PTE remap + ASID switch + PMP deny on `PA_E0` + `sfence.vma`), triggers stale E₁ L1/L2 prefetches to `PA_E0`, and measures M-mode L1D refill timing.
2. `poc/monitor_bug17.py`: `pywellen` FST waveform checker verifying exact `SFENCE.VMA`, `satp.ASID`, `PMP1` TOR deny, `epoch_e1_tlb_queries == 0`, and post-fence L1/L2 prefetch emissions to `0x8020_0500`/`0x8020_0580` & `0x8020_1300`/`0x8020_1380`.
3. `poc/run_poc.sh`: Compiles `poc.S`, runs full-core `./build/emu` with a tight 800-cycle FST dump (`-b 9050 -e 9850`), runs `monitor_bug17.py`, cleans up temporary `.fst` files on exit, and exits `0` iff `HIT GOOD TRAP` and `BUG_REPRODUCED=true`.
4. `poc/reproduced.log`: Captured verbatim full-core simulation & verification output.
5. `poc/rtl_unit/`: Preserved unit-level Verilator 5.054 testbenches for both `MutiLevelPrefetchFilter.sv` and SMS `PrefetchFilter.sv`.

Commands:
```bash
./run_poc.sh
```

### Additional context

#### Affected RTL Excerpts (`kunminghu-v3@015c647a02`)

1. `src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala:343-348, 735-745, 945-951`:
```scala
    when(alloc) {
      valid := true.B
      entry := req
    }.elsewhen(update) {
      entry.update(update_bit_vec = req.bit_vec)
    }
...
  when(s3_tlb_update_valid && s3_update_l1) {
    l1_array(s3_tlb_update_index).is_vaddr := s3_tlb_resp.miss

    when(!s3_tlb_resp.miss) {
      l1_array(s3_tlb_update_index).region := s3_paddr_region
      when(s3_drop) {
        _invalid(l1_array(s3_tlb_update_index), l1_valids(s3_tlb_update_index))
      }
    }
  }
...
  for(i <- 0 until MLP_L1_SIZE) {
    when(RegNext(io.flush)) {
      l1_valids(i) := false.B
    }
  }
```

2. `src/main/scala/xiangshan/mem/prefetch/PrefetcherMonitor.scala:247-256` (hardwires `flush := false.B` in both branches, causing CIRCT to eliminate `io_flush` from `MutiLevelPrefetchFilter.sv`):
```scala
  when(!enableDynamicPrefetcher) {
    depth := depth_const
    flush := false.B
    enable := true.B
    confidence := 1.U
  }.otherwise {
    // for now, only dynamically disable prefetcher, without depth and flush
    depth := depth_const
    flush := false.B
  }
```

3. `src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala:928-936, 1071-1087` (no flush port; tag hit ORs `region_bits` onto a PA-valid entry):
```scala
class PrefetchFilter()(implicit p: Parameters) extends XSModule with HasSMSModuleHelper {
  val io = IO(new Bundle() {
    val gen_req = Flipped(ValidIO(new PfGenReq()))
    val tlb_req = new TlbRequestIO(2)
    val pmp_resp = Flipped(new PMPRespBundle())
    val l2_pf_addr = DecoupledIO(UInt(PAddrBits.W))
    ...
  })
...
    when(tlb_fired){
      when(s3_drop){
        v := false.B
      }.otherwise{
        ent.paddr_valid := !s3_tlb_resp.miss
        ent.region_addr := region_addr(s3_tlb_resp.paddr.head)
      }
    }
    when(update){
      ent.region_bits := ent.region_bits | s1_gen_req.region_bits
    }
```

#### Recommended RTL Fix

1. Route a comprehensive context-invalidation/epoch signal from `MemBlock` to `PrefetcherWrapper` and all three PA-bearing filters (`MutiLevelPrefetchFilter`, `SMSPrefetcher.PrefetchFilter`, `Berti.DeltaPrefetchBuffer`). Cover matching `SFENCE`/`HFENCE` events, ASID/VMID, translation-mode/privilege changes, and fences synchronizing PMP/PBMT updates (do **not** rely solely on `TlbCsrBundle.isMmuFlush`, since `satp.changed` at `Bundle.scala:448` tracks ASID changes only).
2. On any epoch transition: invalidate all retained PA entries, suppress queued old-epoch outputs, and discard in-flight late TLB/PMP responses from the previous epoch before they can update newly allocated entries.
3. Assert `prefetch_out.fire => address_epoch == current_epoch && checks_valid_for_current_epoch`.
