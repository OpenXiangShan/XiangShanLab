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

In `OpenIOMMU`'s ACD translation unit (`OpenIOMMU/rtl_acd/translate_unit/`), when a DMA write hits a cached TLB entry whose Dirty (`D`) bit is `0` with hardware A/D updates enabled (`SADE=1` or `GADE=1`), `iommu_acd_tlb_queue_entry.sv` asserts `dirty_check_fail`, emits an internal self-invalidation request (`invalid_req_o`) to evict the stale `D=0` entry, and transitions to `S_TRANSLATE` to perform a PTW walk. Three defects break this flow:

1. **Defect 1 — S2-Only Dirty-Hit Self-Invalidation Misses (`ScopeOK`) (`iommu_acd_tlb_queue_entry.sv:1125-1150`, `iommu_acd_micro_tlb_inv_hit.sv:252`)**:
   - `iommu_acd_tlb_queue_entry.sv:1141` hardcodes `invalid_req_o.itype <= 2'b10` (`INVTYPE_VMA`) even when Stage-1 is `Bare` (`S1MODE == 0`) and Stage-2 is active (`S2MODE != 0, S2_D == 0, GADE == 1`).
   - Both Main-TLB (`iommu_acd_mtlb_tag_hit.sv:495`) and Micro-TLB (`iommu_acd_micro_tlb.sv:801`) use `iommu_acd_micro_tlb_inv_hit.sv:252`, where `VMA` matching requires `~s1_bare`. Thus `inv_hit == 0`, and the stale `S2_D=0` entry is never evicted.
2. **Defect 2 — Global (`G=1`) S1 Dirty-Hit Self-Invalidation Misses (`ScopeOK`) (`iommu_acd_tlb_queue_entry.sv:1144`, `iommu_acd_micro_tlb_inv_hit.sv:165, 252`)**:
   - Whenever `S1MODE != 0`, `iommu_acd_tlb_queue_entry.sv:1144` unconditionally sets `invalid_req_o.pscv <= 1'b1`.
   - In `iommu_acd_micro_tlb_inv_hit.sv:165`, `pscid_inv_hit` with `inv_pscv_i == 1` requires `~content_G` (matching RISC-V `IOTINVAL.VMA` with `PSCV=1`, which excludes global mappings). Thus for a global mapping (`S1_PERM[4] == 1, S1_D == 0, SADE == 1`), `inv_hit == 0` and the entry is never evicted.
   - Compounding Defects 1 & 2, subsequent PTW refills cannot overwrite the stale `D=0` entry because both Main-TLB (`iommu_acd_mtlb_bank.sv:1290`: `req_is_upd & ~(|tag_hit)`) and Micro-TLB (`iommu_acd_micro_tlb_entry_update.sv:310`: `update_req_valid_i & ~(|update_req_hit_list_i)`) suppress cache updates whenever a matching tag already exists. Consequently, the stale `D=0` entry remains permanently pinned: subsequent reads hit the stale pre-update translation in 7 cycles with 0 PTW reads, and every subsequent write re-triggers `dirty_check_fail` and repeats a full PTW walk.
3. **Defect 3 — `S_TRANSLATE` Permanently Strands `ptw_ack` Arriving Before or Coincident With `inv_ack` (`TimeOK` Deadlock) (`iommu_acd_ptw.sv:282`, `iommu_acd_ptwackfilter.sv:56`, `iommu_acd_tlb_queue_entry.sv:321-335, 501, 540-560, 580`)**:
   - Both `iommu_acd_ptw` and `iommu_acd_ptwackfilter` emit a single-cycle `ptw_ack_valid` pulse.
   - Although `iommu_acd_tlb_queue_entry.sv:540-553` latches `ptw_ack_valid_ff <= 1'b1` and `ptw_ack_ff <= ptw_ack_i`, line 559 assigns `ptw_ack_valid = ptw_ack_valid_i` (only the live input pulse).
   - If the 1-cycle `ptw_ack_valid_i` pulse arrives while `dirty_check_fail_ff == 1` (either strictly before `invalid_ack_valid_i` **or** on the exact same cycle as `invalid_ack_valid_i`), `S_TRANSLATE` holds in `S_TRANSLATE`. Once `invalid_ack_valid_i` clears `dirty_check_fail_ff -> 0`, the live pulse is gone, `S_TRANSLATE` never checks `ptw_ack_valid_ff`, and `ptw_req_valid_o` is only asserted on entry to `S_TRANSLATE` (line 501) so no retry occurs — permanently deadlocking the TLB queue entry in `S_TRANSLATE`.
   - *SoC reachability note on Defect 3*: In XiangShan's `SimMMIO` test harness (`AXI4DMAC` is single-outstanding with `CABIN_INV_NUM = 2` round-robin cabins in `iommu_acd_tlb_wrap.sv:509`), even back-to-back CQ `S_ALL` sweeps yield to the internal `S_TAG` self-invalidation within <=20 cycles, whereas a single-master PTW round-trip across `C2T`/`T2C` takes ~40 cycles. Triggering Defect 3 in a full SoC requires multi-master bank/invalidation contention that stalls `invalid_ack_valid_i` past the PTW round-trip; Defect 3 is deterministically proven in `poc/rtl_unit/`.

#### Full-Core End-to-End Evidence (`DefaultConfig WITH_IOMMU=1`, Defects 1 & 2 + Control)

Verbatim observed output from `./poc/run_poc.sh` on full-core `emu-iommu-fst` (`poc/reproduced.log`):

```text
B30 CYC=00009677-0000adaf S2=aaa11111 G1=ccc33333 G0=fff66666 FQ=00 BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000a54
Core-0 instrCnt = 3,228, cycleCnt = 50,934, IPC = 0.063376

=== BUG-30 FST Waveform Verification (SimTop.cpu.l_simMMIO.iommu.bb) ===
  Phase transitions: CQT=3 @ cyc=40297, CQT=6 @ cyc=42138
  Defect1[S2-only] W#1    : cyc=38911->38975 (lat=64 cyc, ptw_reads=1): W IOVA=0x40200100 -> PA=0xc0200100
  Defect1[S2-only] R#2    : cyc=39259->39266 (lat= 7 cyc, ptw_reads=0): R IOVA=0x40200000 -> PA=0x80200000
  Defect1[S2-only] W#2    : cyc=39630->39687 (lat=57 cyc, ptw_reads=1): W IOVA=0x40200100 -> PA=0xc0200100
  Defect2[G=1 S1 ] W#1    : cyc=42579->42671 (lat=92 cyc, ptw_reads=3): W IOVA=0x00210100 -> PA=0x80220100
  Defect2[G=1 S1 ] R#2    : cyc=43284->43291 (lat= 7 cyc, ptw_reads=0): R IOVA=0x00210000 -> PA=0x80210000
  Defect2[G=1 S1 ] W#2    : cyc=44012->44091 (lat=79 cyc, ptw_reads=2): W IOVA=0x00210100 -> PA=0x80220100
  Control[G=0 S1 ] W#1    : cyc=42939->43033 (lat=94 cyc, ptw_reads=3): W IOVA=0x00410100 -> PA=0x80240100
  Control[G=0 S1 ] R#2    : cyc=43643->43657 (lat=14 cyc, ptw_reads=0): R IOVA=0x00410000 -> PA=0x80240000
  Control[G=0 S1 ] W#2    : cyc=44370->44378 (lat= 8 cyc, ptw_reads=0): W IOVA=0x00410100 -> PA=0x80240100

=== BUG-30 Waveform Predicate Summary ===
  defect1_s2_only_stale_d0_persists_and_rewalks = true
  defect2_global_s1_stale_d0_persists_and_rewalks = true
  control_nonglobal_s1_evicts_and_caches_d1     = true
  BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-30 (Defects 1 & 2 + Control) reproduced end-to-end on full-core XiangShan WITH_IOMMU=1 emu.
```

#### Module-Level RTL Unit Evidence (`poc/rtl_unit/reproduced.log`, Defects 1, 2 & 3)

```text
[Defect1_S2Only_GADE   ] S1MODE=0 S2MODE=8 G=0 S1_D=0 S2_D=0 SADE=0 GADE=1 | inv_valid=1 itype=VMA(10)  GV=1 PSCV=0 AV=1 -> micro_tlb_inv_hit=0 (fsm=S_TRANSLATE)
[Defect2_S1Global_SADE ] S1MODE=8 S2MODE=0 G=1 S1_D=0 S2_D=0 SADE=1 GADE=0 | inv_valid=1 itype=VMA(10)  GV=0 PSCV=1 AV=1 -> micro_tlb_inv_hit=0 (fsm=S_TRANSLATE)
[Control_S1NonGlobal   ] S1MODE=8 S2MODE=0 G=0 S1_D=0 S2_D=0 SADE=1 GADE=0 | inv_valid=1 itype=VMA(10)  GV=0 PSCV=1 AV=1 -> micro_tlb_inv_hit=1 (fsm=S_TRANSLATE)
[Defect3a_PTW_Before_InvAck] completed=0 update_seen=0 ack_seen=0 retry_ptw=0 cycles_in_S_TRANSLATE=64 final_fsm=S_TRANSLATE(3)
[Defect3b_PTW_SameCyc_InvAck] completed=0 update_seen=0 ack_seen=0 retry_ptw=0 cycles_in_S_TRANSLATE=64 final_fsm=S_TRANSLATE(3)
[Control_InvAck_Before_PTW ] completed=1 update_seen=1 ack_seen=1 retry_ptw=0 cycles_in_S_TRANSLATE=0 final_fsm=S_IDLE(0)
BUG_REPRODUCED=true
```

### Expected behavior

Per the **RISC-V IOMMU Architecture Specification** (`IOTINVAL.VMA`/`GVMA` invalidation scopes and hardware A/D update visibility):
- Internal dirty-hit self-invalidation must evict the exact cached mapping class that triggered `dirty_check_fail`, allowing the subsequent `D=1` PTW result to replace it cleanly in both Micro-TLB and Main-TLB:
  - S2-only (`S1=Bare, S2 active`) must emit `INVTYPE_GVMA` (`GV=1, AV=1, PSCV=0`) so `inv_hit == 1`, subsequent `R#2` sees the updated `D=1` translation (`0xC020_0000`), and subsequent `W#2` hits the cached `D=1` entry with 0 PTW reads.
  - Global S1 (`G=1`) must emit `INVTYPE_VMA` with `PSCV=0` so `inv_hit == 1`, subsequent `R#2` sees the updated `D=1` translation (`0x8022_0000`), and subsequent `W#2` hits the cached `D=1` entry with 0 PTW reads (matching the `G=0` control).
- `S_TRANSLATE` must consume a latched `ptw_ack` and transition to `S_UPDATE -> S_UPACK -> S_OUTPUT -> S_IDLE` regardless of whether `ptw_ack_valid_i` arrives before, on the same cycle as, or after `invalid_ack_valid_i`.

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Submodule `OpenIOMMU`**: `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` -> `SimMMIO.iommu` (`0x4020_0000`) & `SimMMIO.dmac` (`0x4000_3000`) -> `IommuLazy(iommu_wrap)` -> `u0_iommu_acd.U_trans_unit.{U_tlb_queue, U_tlb_cache}`

### To Reproduce

PoC directory (`poc/` [poc.zip](https://github.com/user-attachments/files/36972808/poc.zip)):
1. `poc/poc.S` — Bare-metal RISC-V assembly program (`_start` @ `0x8000_0000`) exercising Defect 1 (S2-only `S1=Bare, S2=Sv39x4 1 GiB, GADE=1`), Defect 2 (nested `Sv39` Global `G=1, SADE=1`), and Control (nested `Sv39` Non-Global `G=0, SADE=1`) through real `OpenIOMMU` APB (`0x4020_0000`) and `AXI4DMAC` (`0x4000_3000`) transfers, checking 64-bit DRAM payloads.
2. `poc/link.ld` — Linker script placing `_start` at `0x8000_0000`.
3. `poc/monitor_bug30.py` — `pywellen` FST waveform checker decoding `SimTop.cpu.l_simMMIO.iommu.bb` across cycles `38800..44600`, proving stale 0-PTW-read `R#2` hits AND repeated dirty-hit PTW re-walks on `W#2` for Defects 1 & 2 vs 0-PTW-read cached `D=1` hit on `W#2` for the `G=0` control.
4. `poc/run_poc.sh` — One-command compile, run, and verification script (`EMU_BIN="${EMU_BIN}"`, `exit 0` iff both architectural DRAM checks and FST waveform checks pass).
5. `poc/reproduced.log` — Verbatim captured log from running `./poc/run_poc.sh` on full-core `emu-iommu-fst`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 RTL unit test directly on `iommu_acd_tlb_queue_entry.sv` and `iommu_acd_micro_tlb_inv_hit.sv`, verifying Defects 1, 2, and 3 (both `ptw_ack` before `inv_ack` and `ptw_ack` coincident with `inv_ack` permanent `S_TRANSLATE` deadlocks).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:1125-1150`:
```systemverilog
    assign dirty_check_fail =   (cs == S_LOOKUP) &
                                lookup_ack_valid_i &
                                ((lookup_ack_i.S1MODE!='d0 & ~lookup_ack_i_S1_D & wr & lookup_ack_i.SADE) |
                                 (lookup_ack_i.S2MODE!='d0 & ~lookup_ack_i_S2_D & wr & lookup_ack_i.GADE)) &
                                 1'b1;
...
            else if(dirty_check_fail) begin
                    dirty_check_fail_ff     <= 1'b1;
                    invalid_req_o.idx       <= {1'b1, (INTERNAL_INV_IDX_WIDTH)'(idx)};
                    invalid_req_o.itype     <= 2'b10;   // vma with av
                    invalid_req_o.dv_gv     <= (lookup_ack_i.S2MODE != 'd0) ? 1'b1 : 1'b0;
                    invalid_req_o.did_gscid <= {8'd0, lookup_ack_i.GSCID};
                    invalid_req_o.pscv      <= (lookup_ack_i.S1MODE != 'd0) ? 1'b1 : 1'b0;
                    invalid_req_o.pid_pscid <= lookup_ack_i.PSCID;
                    invalid_req_o.av        <= 1'b1;
                    invalid_req_o.addr      <= va;
            end
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_micro_tlb_inv_hit.sv:164-165, 251-256`:
```systemverilog
    assign pscid_inv_hit      =  ~inv_pscv_i
                               | (~content_G & ~s1_bare & (inv_pscid_i == inv_tag_PSCID));
...
    assign inv_hit      = inv_req_valid_i & (
                              (vma_i       & gscid_inv_hit     & pscid_inv_hit & addr_inv_hit & ~s1_bare)
                            | (gvma_i      & gscid_inv_hit                     & addr_inv_hit & ~s2_bare)
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:321-335, 559, 580`:
```systemverilog
        S_TRANSLATE  : begin
            if(ptw_ack_valid) begin                         // get ptw_ack
                if(dirty_check_fail_ff)                     // internal invalid not finish 
                    ns = S_TRANSLATE;
...
    assign ptw_ack_valid        = ptw_ack_valid_i;
...
                update_req_o.PBMT               <= (cs==S_TRANSLATE) ? ptw_ack_i.PBMT       : ptw_ack_ff.PBMT       ;
```

#### Recommended RTL Fix

1. Select internal self-invalidation scope accurately in `iommu_acd_tlb_queue_entry.sv`:
   - For S2-only (`S1MODE == 0 && S2MODE != 0`): emit `INVTYPE_GVMA` (`2'b11`), `dv_gv = 1`, `pscv = 0`, `av = 1`, with entry `GSCID` and GPA.
   - For Global S1 (`S1MODE != 0 && S1_PERM[4] == 1`): emit `INVTYPE_VMA` (`2'b10`) with `pscv = 0` so global mappings are matched.
   - For nested S1+S2 dirty hits, ensure the invalidation covers both cached stage scopes.
2. Retain `ptw_ack_valid_ff` until `S_TRANSLATE` consumes it after `dirty_check_fail_ff` clears: drive `ptw_ack_valid = ptw_ack_valid_i | ptw_ack_valid_ff` **and** mux the `update_req_o` payload (`line 580+`) using `ptw_ack_valid_i ? ptw_ack_i : ptw_ack_ff` (not `cs == S_TRANSLATE`), clearing `ptw_ack_valid_ff` on consumption or return to `S_IDLE`.
