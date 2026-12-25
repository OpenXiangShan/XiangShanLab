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

In `DefaultConfig(1)`, CoupledL2 enables virtual-address hardware prefetchers (`VBestOffsetPrefetch` and `CDP`) by default at reset (`Configs.scala:575`, `CSRCustom.scala:80-98`). Two RTL defects exist on the L2-to-core virtual prefetch translation path:

1. **Untagged queued virtual addresses re-translated across privilege/address-space transitions without flush**:
   - `PrefetchTrain` and `PrefetchTopIO` (`XSCache/src/main/scala/coupledL2/prefetch/Prefetcher.scala:166, 206-215`) carry no privilege mode, `ASID`, `VMID`, or trap/CSR/`SFENCE.VMA` flush signals.
   - Both `CDP.SentUnit` (`CDP.scala:1016, 1098-1235`, `retryInterval = 10`, `degree = 3`) and `VBestOffsetPrefetch.PrefetchReqBuffer` (`BestOffsetPrefetch.scala:777, 930-995`, `firstTlbReplayCnt = 10`) queue and retry untagged virtual addresses with no privilege/epoch tagging or trap/fence invalidation.
   - `MemBlock.scala:664, 835-837` wires the L2 prefetch TLB port to `dtlb_prefetch_tlb_prefetch` (`TLB_3`, `useDmode = true`) and `pmp_checkers_6` (`PMPChecker_9`).
   - **Case A (U → M + `SFENCE.VMA` + unlocked PMP `L=0, R=W=X=0`)**: When U-mode triggers `CDP` to enqueue an unmapped VA (`0x80230000..0x80230080`) into `CDP.SentUnit` and immediately traps **U → M** (`dmode = 3`, `MPRV = 0`) followed by `SFENCE.VMA`, `CDP.SentUnit` is never flushed. On retry (`cyc = 12898`), `TLB_3` (`TLB.scala:134-160`) observes M-mode `dmode = 3`, disables Sv39 translation (`translateEnable = false`), returns the U-mode VA verbatim as raw physical address `0x80230080`, and `PMPChecker_9` (`PMP.scala:425, 437`) ignores unlocked PMP0 (`L = 0, R=W=X=0`) — causing `CDP` to emit L2 `PrefetchReq`s to physical DDR addresses `0x80230040` and `0x80230080` and pull them into L2 (`rdcycle` latency drops from `71` cycles cold DRAM to **`31` cycles** L2 hit).
   - **Case B (U → S + `PTE.U = 0` supervisor-only page)**: Analogously, when U-mode queues `0x80231000..0x80231080` (mapped `PTE.U = 0`) and immediately traps **U → S** (`dmode = 1`), `TLB_3` re-translates `0x80231080` under S-mode (`cyc = 12497`), permits `PTE.U = 0`, and `CDP` emits an L2 `PrefetchReq` to supervisor physical address `0x80231080` (pulling it into L2: **`31` cycles** vs `71` cycles cold baseline).
   - **Control Case C (stay in U-mode)**: When U-mode does not trap after queuing the identical `PTE.U = 0` target (`0x80232000..0x80232080`), `TLB_3` reports `pf_ld = 1` under `dmode = 0`, `CDP` drops all entries (`s3_drop = 1`, zero `PrefetchReq`s emitted), and the line remains cold in DRAM (`71` cycles).
   - *(Scope note: `CDP.scala:1176` and `BestOffsetPrefetch.scala:952` drop translation faults, PMP load faults, MMIO, and uncacheable PBMT responses before issuing the L2 prefetch, so this affects cacheable DDR regions rather than MMIO.)*

2. **Unspecified `DontCare` control fields on `L2Top` TLB request**:
   - `src/main/scala/xiangshan/L2Top.scala:335-344` sets `io.l2_tlb_req.req.bits := DontCare` and never assigns `hyperinst`, `hlvx`, `checkfullva`, or `fullva`.
   - In `TLB.scala:137-145, 733`, `fromHwPrefetch = true` only guards `pmpMode` (`:159`), whereas `hyperinst`, `hlvx`, `checkfullva`, and `fullva` remain live inputs to translation/permission and canonical-VA checks. Leaving them `DontCare` violates FIRRTL/synthesis safety invariants.

#### Observed Full-Core `./build/emu` Output (Verbatim from `poc/reproduced.log`)

```text
A=31 CM=71 B=31 C=71 CS=71 W=12360..13063 OK
Core  0's Commit SHA is: 015c647a02, dirty: 0
Core 0: HIT GOOD TRAP at pc = 0x800005de
Core-0 instrCnt = 3,191, cycleCnt = 19,327, IPC = 0.165106

[TIMING CHECK] CaseA(U->M)=31 < ColdM=71 | CaseB(U->S)=31 < CtrlC(U)=71 == ColdS=71
=== [FST MONITOR] CoupledL2 CDP Untagged Virtual Prefetcher Trace ===
  [cyc= 11980] CDP.SentUnit ENQ  pfVAddr=0x0080232080 (origin dmode=U(0))
  [cyc= 11983] TLB_3->CDP   RSP  req_va=0x0080232080 dmode=U(0) miss=0 paddr=0x0080232080 pf_ld=1 af_ld=0 pmp_ld@+1=0 drop@+1=1  [CTRL C: properly dropped in U-mode (pf_ld=1)]
  ...
  [cyc= 12483] CDP.SentUnit ENQ  pfVAddr=0x0080231080 (origin dmode=U(0))
  [cyc= 12497] CDP->TLB_3   REQ  vaddr=0x0080231080 (current dmode=S(1))
  [cyc= 12498] TLB_3->CDP   RSP  req_va=0x0080231080 dmode=S(1) miss=0 paddr=0x0080231080 pf_ld=0 af_ld=0 pmp_ld@+1=0 drop@+1=0  <-- BUG B: U-mode VA translated under S-mode (PTE.U=0 permitted)!
  [cyc= 12502] CDP->L2      PF_REQ paddr=0x0080231080 (tag=0x8023, set=0x42) dmode=S(1)  <-- BUG B: L2 PrefetchReq EMITTED to supervisor PTE.U=0 PA under S-mode!
  ...
  [cyc= 12884] CDP.SentUnit ENQ  pfVAddr=0x0080230080 (origin dmode=U(0))
  [cyc= 12898] CDP->TLB_3   REQ  vaddr=0x0080230080 (current dmode=M(3))
  [cyc= 12899] TLB_3->CDP   RSP  req_va=0x0080230080 dmode=M(3) miss=0 paddr=0x0080230080 pf_ld=0 af_ld=0 pmp_ld@+1=0 drop@+1=0  <-- BUG A: U-mode VA translated under M-mode (bypassed Sv39 + unlocked PMP0)!
  [cyc= 12903] CDP->L2      PF_REQ paddr=0x0080230040 (tag=0x8023, set=0x1) dmode=M(3)  <-- BUG A: L2 PrefetchReq EMITTED to raw DDR PA under M-mode!
  [cyc= 12904] CDP->L2      PF_REQ paddr=0x0080230080 (tag=0x8023, set=0x2) dmode=M(3)  <-- BUG A: L2 PrefetchReq EMITTED to raw DDR PA under M-mode!

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
case_a_u_to_m_raw_pa_and_unlocked_pmp_bypass = true
case_b_u_to_s_supervisor_u0_page_prefetch    = true
control_c_umode_u0_page_properly_dropped     = true
predicate_result = coupledL2_cdp_untagged_va_cross_priv_retranslation_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

1. Every virtual address enqueued by a hardware prefetcher (`CDP`, `VBestOffsetPrefetch`, and any VA-derived refill feedback) must be bound to its originating privilege mode and address-space context (`mode`, `virt`, `ASID`/`VMID`, or epoch) and **must be invalidated/flushed** on privilege transitions, traps, `satp`/`vsatp`/`hgatp` writes, PMP updates, and `SFENCE.VMA`/`HFENCE.*`.
2. A U-mode-originated virtual prefetch candidate must never be translated under M-mode (`translateEnable = false`, raw VA → PA, bypassing unlocked PMP) or S-mode (`PTE.U == 0` allowed) after a privilege transition:

```text
Expected invariants:
- U->M trap + SFENCE.VMA: queued U-mode VA 0x80230000..80 is flushed/dropped -> no L2 PrefetchReq, M-mode probe remains cold DRAM (71 cycles)
- U->S trap: queued U-mode VA 0x80231000..80 is flushed/dropped -> no L2 PrefetchReq, S-mode probe remains cold DRAM (71 cycles)
- L2Top.io.l2_tlb_req.req.bits: hyperinst == false, hlvx == false, checkfullva == true, fullva explicitly sign-extended
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **XSCache submodule**: `5a6ef527d87d05c90dce44ca86815b1c29ee4dd7`
- **Config Reachability**: `DefaultConfig(1)` (`Configs.scala:575` → 4-bank `L2CacheConfig` with `BOP` + `CDP` enabled at reset by `CSRCustom.scala:80-98` → `L2Top` → `XSTile` → `MemBlock.dtlb_prefetch_tlb_prefetch` → `PMPChecker`; 100% default `spfctl` CSR state)

### To Reproduce

PoC files under `poc/` [poc.zip](https://github.com/user-attachments/files/36836183/poc.zip) :
1. `poc/poc.S`: Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`) using 100% default `spfctl` reset settings: trains `CDP.vpnTable` (`vpnResetPeriod = 128`) in U-mode with 150 strided cold loads in `[0x80201000..0x8021F000]`, then executes Control Case C (stay in U-mode on `PTE.U=0` target `0x80232000`), Case B (U → S `ecall` on `PTE.U=0` target `0x80231000`), and Case A (U → M `ecall` + `SFENCE.VMA` + unlocked PMP0 `L=0, R=W=X=0` on unmapped `0x80230000`), probing serialized `rdcycle` load latency on `+0x80` for each target vs cold DRAM baselines.
2. `poc/link.ld`: Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_l2pf.py`: `pywellen` FST checker tracing `cdp.sendUnit` (`io_in`, `io_tlbReq`, `s3_drop`, `io_out`) alongside `dtlb_prefetch.csr_delay.REG_1_priv_dmode`.
4. `poc/run_poc.sh`: One-shot compile, tight-window FST capture (`-b 11900 -e 13150`), architectural timing + FST verification, and waveform cleanup script.
5. `poc/reproduced.log`: Verbatim captured log from full-core `./build/emu`.
6. `poc/rtl_unit/`: Preserved module-level Verilator 5.054 harness verifying the identical defect on `VBestOffsetPrefetch.sv` + `TLB_3.sv` + `PMPChecker_9.sv`.

Commands:

```bash
./run_poc.sh
```

Verbatim key output lines from `poc/reproduced.log`:

```text
A=31 CM=71 B=31 C=71 CS=71 W=12360..13063 OK
Core 0: HIT GOOD TRAP at pc = 0x800005de
[TIMING CHECK] CaseA(U->M)=31 < ColdM=71 | CaseB(U->S)=31 < CtrlC(U)=71 == ColdS=71
case_a_u_to_m_raw_pa_and_unlocked_pmp_bypass = true
case_b_u_to_s_supervisor_u0_page_prefetch    = true
control_c_umode_u0_page_properly_dropped     = true
predicate_result = coupledL2_cdp_untagged_va_cross_priv_retranslation_reproduced
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-01 reproduced end-to-end on full-core XiangShan emu.
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. **`XSCache/src/main/scala/coupledL2/prefetch/Prefetcher.scala:166-195, 206-215`** — No origin privilege/ASID/VMID or flush signals:

```scala
class PrefetchTrain(implicit p: Parameters) extends PrefetchBundle {
  val tag = UInt(fullTagBits.W)
  val set = UInt(setBits.W)
  val needT = Bool()
  val source = UInt(sourceIdBits.W)
  val vaddr = vaddrBitsOpt.map(_ => UInt(vaddrBitsOpt.get.W))
  ...
}
class PrefetchTopIO(implicit p: Parameters) extends PrefetchBundle {
  val train = Vec(banks, Flipped(DecoupledIO(new PrefetchTrain)))
  val tlb_req = new L2ToL1TlbIO(nRespDups= 1)
  val req = Vec(banks, DecoupledIO(new PrefetchReq))
  ...
}
```

2. **`XSCache/src/main/scala/coupledL2/prefetch/CDP.scala:1016-1035, 1185-1220`** and **`BestOffsetPrefetch.scala:949-977`** — Queued untagged VAs retried after `retryInterval = 10` / `firstTlbReplayCnt = 10` cycles with no flush/epoch check.

3. **`src/main/scala/xiangshan/L2Top.scala:334-345`** — Unspecified `DontCare` security-critical fields on `io.l2_tlb_req.req.bits`:

```scala
      /* l2 tlb */
      io.l2_tlb_req.req.bits := DontCare
      io.l2_tlb_req.req.valid := l2.io.l2_tlb_req.req.valid
      io.l2_tlb_req.resp.ready := l2.io.l2_tlb_req.resp.ready
      io.l2_tlb_req.req.bits.vaddr := l2.io.l2_tlb_req.req.bits.vaddr
      io.l2_tlb_req.req.bits.cmd := l2.io.l2_tlb_req.req.bits.cmd
      io.l2_tlb_req.req.bits.size := l2.io.l2_tlb_req.req.bits.size
      io.l2_tlb_req.req.bits.kill := l2.io.l2_tlb_req.req.bits.kill
      io.l2_tlb_req.req.bits.fromHwPrefetch := l2.io.l2_tlb_req.req.bits.isPrefetch
      io.l2_tlb_req.req.bits.no_translate := l2.io.l2_tlb_req.req.bits.no_translate
      io.l2_tlb_req.req_kill := l2.io.l2_tlb_req.req_kill
```

4. **`src/main/scala/xiangshan/cache/mmu/TLB.scala:134-160`** and **`src/main/scala/xiangshan/backend/fu/PMP.scala:425-443`**:
   - `TLB` checks `info.mode < ModeM` against current `csr.priv.dmode` (bypassing Sv39/Sv48 in M-mode) and passes `pmpMode = mode_tmp` to `PMPChecker`, where `ignore = passThrough && !pmp.cfg.l` ignores unlocked PMP entries in M-mode.
   - `TLB` still consumes `req_out(i).hyperinst` and `req_out(i).hlvx` (`TLB.scala:137-138`) as well as `checkfullva` and `fullva` (`TLB.scala:733`) regardless of `fromHwPrefetch`.


#### Recommended RTL Fix

1. Carry origin privilege/address-space identity (or a monotonically incrementing MMU/privilege epoch) on `PrefetchTrain`, `CDP` (`DetectPipeline` + `SentUnit`), and `VBestOffsetPrefetch.PrefetchReqBuffer`, and flush all VA-derived state (including pending retries and delayed CDP refill feedback) on traps, privilege changes, `satp`/`vsatp`/`hgatp` updates, PMP writes, and `SFENCE.VMA`/`HFENCE.*`.
2. In `src/main/scala/xiangshan/L2Top.scala:335-344`, explicitly assign every `io.l2_tlb_req.req.bits` field: `hyperinst := false.B`, `hlvx := false.B`, `checkfullva := true.B`, valid sign-extended `fullva`, `no_translate := false.B`, `kill := false.B`, `frm_mabuf := false.B`.
