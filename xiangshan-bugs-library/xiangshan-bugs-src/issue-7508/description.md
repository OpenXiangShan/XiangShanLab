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

In `OpenIOMMU` (integrated via `CONFIG=DefaultConfig WITH_IOMMU=1` -> `SimMMIO` `IommuLazy` -> `OpenIOMMU/iommu_wrap.f`), a pre-invalidation PTW walk that is still in-flight in `iommu_atd_ptw` or already queued in `iommu_atd_t2c` (`u2_t2c_ptw_wfifo`) can be overtaken by subsequent `IOTINVAL.VMA` and `IOFENCE.C(PR=0, PW=0)` commands, allow both commands to retire and signal completion (`CQH` advance + fence memory writeback) without draining the pre-invalidation PTW result, and then pass through `iommu_acd_ptwackfilter` with its cacheable opcode intact (`3'b000`) to install the **stale pre-invalidation translation** into the IOTLB cache via `iommu_acd_tlb_queue_entry` (`S_UPDATE`). Subsequent post-`IOFENCE.C` DMA transactions then hit the stale cached entry with `0` PTW reads.

This ordering violation arises from the interaction of four RTL behaviors:

1. **T2C Arbiter Strictly Prioritizes CQ Over Queued PTW (`OpenIOMMU/rtl_atd/atd_tc/iommu_atd_t2c.sv:233-236`)**: When both `u2_t2c_ptw_wfifo` (holding an older pre-invalidation PTW result) and `u1_t2c_cq_wfifo` (holding newer `IOTINVAL.VMA` / `IOFENCE.C` commands) are non-empty, `iommu_atd_t2c` always selects `T2C_CQ_RD` ahead of `T2C_PTW_RD`.
2. **ACD Invalidation Engine Disables `qdepend` and Retires `IOFENCE.C(PR=0, PW=0)` Without Draining In-Flight/Queued PTWs (`OpenIOMMU/rtl_acd/cfg_ctrl_wrap/iommu_acd_inv.sv:283-286, 466-560`)**:
   - `iommu_acd_inv` exposes only currently active, non-fence entries (`entry_valid_o[paf] & ~entry_is_fence_o[paf]`) to `iommu_acd_ptwackfilter`.
   - The TLB queue dependency logic (`qdepend_bits` / `S_WAIT_TLBQ`) is commented out at lines 466-537, so `IOTINVAL.VMA` retires immediately upon TLB cache ack even while older TLB queue misses remain active in `S_TRANSLATE` / ATD PTW / `u2_t2c_ptw_wfifo`.
   - `IOFENCE.C` with `PR=0, PW=0` sets `tdepend_bits = 0` and retires as soon as earlier invalidation entries complete (`depend_status == 0`), signaling fence completion before the pre-invalidation PTW finishes.
3. **PTW Ack Filter Checks Only Live (Non-Retired) Invalidation Entries (`OpenIOMMU/rtl_acd/cfg_ctrl_wrap/iommu_acd_ptwackfilter.sv:62-104`)**: Once the matching `IOTINVAL.VMA` entry retires from `iommu_acd_inv`, `inv_ptwackfilter_req_valid_o` drops to `0`. When the delayed pre-invalidation PTW response arrives, `|inv_hit` evaluates to `0`, so `ptwackfilter` forwards the stale response with cacheable `opcode = 3'b000` (rather than non-cacheable `3'b100`).
4. **TLB Queue Entry Installs Stale Translation Post-`IOFENCE.C` (`OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:321-334`)**: Seeing `translate_no_cache == 0` (`opcode[2] == 0`), `S_TRANSLATE` transitions to `S_UPDATE` and installs the stale pre-invalidation `PA_OLD` into the IOTLB cache **after** both `IOTINVAL.VMA` and `IOFENCE.C(PR=0, PW=0)` have completed.

#### Full-Core End-to-End Evidence (`DefaultConfig WITH_IOMMU=1`)

On unmodified full-core `emu-iommu-fst` (`SimMMIO` `AXI4DMAC @ 0x4000_3000` -> `OpenIOMMU @ 0x4020_0000`, nested `Sv48` + `Sv48x4` on `DID=0`):
- `DMA#1` (`SLV_AW 0x4000_0100`, `cyc=25954`) misses the IOTLB and reads the initial non-leaf Stage-1 PDE `S1_L2[1]` (`DS_AR 0x8012_0000`, `cyc=26004`), which traverses the cold OLD subtree (`G_L3[8]`, `G_L3[16]`, `G_L3[24]`, plus `S2_D_AW` @ `26124`) to `PA_OLD = 0x8020_0000` (`MAGIC_OLD = 0x1111_1111_DEAD_BEEF`).
- Strictly after `PTW` reads OLD `S1_L2[1]`, the CPU updates `S1_L2[1]` directly in DRAM via `PBMT=NC` (`CPU_MEM_AW 0x8012_0000`, `cyc=26040`) to point to the NEW subtree (`PA_NEW = 0x8021_0000`, `MAGIC_NEW = 0x2222_2222_CAFE_BABE`), and submits `CQT=2` (`APB_W 0x24 = 2`, `cyc=26074`) containing `CQ[0] = IOTINVAL.VMA(AV=0, GV=1, GSCID=0x12, PSCV=1, PSCID=0x34)` and `CQ[1] = IOFENCE.C(AV=1, PR=0, PW=0, DATA=0x87654321, ADDR=0x8013_1000)`.
- `IOTINVAL.VMA(AV=0)` and `IOFENCE.C(PR=0, PW=0)` retire early: `IOFENCE.C` writes `0x87654321` to `PA_FENCE` (`cyc=26121`) and `CQH == 2` completes (`cyc=26129`).
- **21 cycles later (`cyc=26150`)**, the delayed pre-invalidation PTW completes (`MST_AW 0x8020_0100`), bypasses the already-retired invalidation (`inv_hit == 0`), and caches **stale `PA_OLD = 0x8020_0000`** in the IOTLB.
- Strictly after `IOFENCE.C` completion (`cyc=26572->26586`), `DMA#2` reads `VA_TARGET = 0x4000_0000` -> **hits stale `PA_OLD = 0x8020_0000` in 14 cycles with `0` PTW reads** and copies **`0x1111_1111_DEAD_BEEF`** (`D2=deadbeef`) instead of `0x2222_2222_CAFE_BABE` into DRAM (`PA_DST2`).

Verbatim observed output from `./poc/run_poc.sh` on full-core `emu-iommu-fst` (`poc/reproduced.log`):

```text
B26 CYC=00006528-00006834 W1=55aa55aa D2=deadbeef F=87654321 FQ=00 BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000a80
Core-0 instrCnt = 2,502, cycleCnt = 33,132, IPC = 0.075516

=== BUG-26 FST Waveform Verification (SimTop.cpu.l_simMMIO.iommu.bb + l_memXbar) ===
  DMA#1 SLV_AW(0x40000100)         : cyc=25954
  DMA#1 PTW reads OLD S1_L2[1]     : cyc=26004 (total ptw_reads=16, S2_D_AW=26124)
  CPU   MEM_AW writes NEW S1_L2[1] : cyc=26040
  CPU   APB_W  submits CQT=2       : cyc=26074 (CQ DS_ARs=[26075, 26081])
  CQ    IOFENCE.C AW (0x80131000)  : cyc=26121, CQH==2 @ cyc=26129
  DMA#1 MST_AW (delayed stale PA)  : cyc=26150 (lat=196 cyc) -> PA=0x80200100
  DMA#2 [POST-IOFENCE] SLV_AR->MST : cyc=26572->26586 (lat=14 cyc, ptw_reads=0) IOVA=0x40000000 -> PA=0x80200000

=== BUG-26 Waveform Predicate Summary ===
  step1_ptw_read_old_pde_before_cpu_update_and_cq = true
  step2_iotinval_and_iofence_completed_before_ptw = true
  step3_post_iofence_dma2_stale_tlb_hit_0_ptw     = true
  BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-26 reproduced end-to-end on full-core XiangShan WITH_IOMMU=1 emu.
```

#### Module-Level RTL Unit Evidence (`poc/rtl_unit/reproduced.log`, T2C CQ Priority + Active-Inv Control)

```text
step1_t2c_cq_overtakes_queued_ptw          = true (inv@2, fence@6, ptw@10)
step2_iotinval_and_iofence_retire_early    = true (inv_ack@8, fence_ack@11 < paf_out@16)
step3_stale_ptw_reinstalls_in_S_UPDATE     = true (inv_mask=0x0, opcode=0b000, upd@17, ppn=0xdead0)
control_active_inv_marks_non_cacheable     = true (inv_mask=0x1, opcode=0b100, s_update=-1)
BUG_REPRODUCED=true
```

### Expected behavior

Per the **RISC-V IOMMU Architecture Specification** (`IOTINVAL.VMA` and `IOFENCE.C` command-queue ordering semantics):
- `IOTINVAL.VMA(AV=0, GV=1, GSCID=0x12, PSCV=1, PSCID=0x34)` must invalidate all matching Stage-1 translations and paging-structure caches and ensure that **no translation read prior to the invalidation can populate the IOMMU TLB cache after invalidation completes**.
- `IOFENCE.C` (even with `PR=0, PW=0`) guarantees that all prior CQ commands (including preceding `IOTINVAL.VMA`) have completed and taken effect before fence completion is observed by software.
- Consequently, post-`IOFENCE.C` `DMA#2` (`VA_TARGET = 0x4000_0000`) must miss the IOTLB, walk the updated `S1_L2[1]` subtree to **`PA_NEW = 0x8021_0000`**, and copy `MAGIC_NEW = 0x2222_2222_CAFE_BABE` into `PA_DST2`.

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Submodule `OpenIOMMU`**: `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` -> `SimMMIO.iommu` (`0x4020_0000`) & `SimMMIO.dmac` (`0x4000_3000`) -> `IommuLazy(iommu_wrap)` -> `{u1_iommu_atd.u1_iommu_atd_t2c, u0_iommu_acd.U_cfg_ctrl_wrap.{U_inv, U_ptwackfilter}, u0_iommu_acd.U_trans_unit.U_tlb_queue}`

### To Reproduce

PoC directory (`poc/` [poc.zip](https://github.com/user-attachments/files/36933789/poc.zip)):
1. `poc/poc.S` — Bare-metal RISC-V assembly program (`_start` @ `0x8000_0000`, S-mode Sv39 + Svpbmt `PBMT=NC` alias for `PA_S1_L2`) driving real `OpenIOMMU` (`0x4020_0000`) nested `Sv48` + `Sv48x4` translations and `AXI4DMAC` (`0x4000_3000`) transfers, submitting `IOTINVAL.VMA(AV=0)` + `IOFENCE.C(PR=0, PW=0)` while `DMA#1`'s pre-invalidation PTW is in-flight, and asserting that post-`IOFENCE.C` `DMA#2` reads stale `MAGIC_OLD` (`0x1111_1111_DEAD_BEEF`).
2. `poc/link.ld` — Linker script placing `_start` at `0x8000_0000`.
3. `poc/monitor_bug26.py` — `pywellen` FST waveform checker decoding `SimTop.cpu.l_simMMIO.iommu.bb` and `SimTop.cpu.l_memXbar` across cycles `25500..27200`, verifying exact chronological order (`OLD S1_L2[1] read < CPU_MEM_AW NEW S1_L2[1] < APB_W CQT=2 < IOFENCE_AW < delayed MST_AW PA_OLD < post-IOFENCE DMA#2 0-PTW-read stale PA_OLD hit`).
4. `poc/run_poc.sh` — One-command compile, run, and verification script (`EMU_BIN="${EMU_BIN:-/home/yzh/pjx/xiangshan_emus/emu-iommu-fst}"`, `exit 0` iff both architectural DRAM checks and FST waveform checks confirm reproduction).
5. `poc/reproduced.log` — Verbatim captured log from running `./poc/run_poc.sh` on full-core `emu-iommu-fst`.
6. `poc/rtl_unit/` — Preserved multi-module Verilator 5.054 unit test directly instantiating `iommu_atd_t2c`, `iommu_acd_t2c_if`, `iommu_acd_inv`, `iommu_acd_ptw`, `iommu_acd_ptwackfilter`, and `iommu_acd_tlb_queue_entry` (including the active-invalidation control path showing `opcode = 0b100` non-cacheable).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `OpenIOMMU/rtl_atd/atd_tc/iommu_atd_t2c.sv:229-236`:
```systemverilog
        IDLE:
            if ((!atd_t2c_connected_i) || (atd_t2c_connected_i && !atd_tc_connected))
                t2c_ns = IDLE;
            else if (!cq_wfifo_empty && atd_t2c_tready_i && (cq_req_idx <= atd_c2t_inv_tok_i))
                t2c_ns = T2C_CQ_RD;
            else if (!ptw_wfifo_empty && atd_t2c_tready_i)
                t2c_ns = T2C_PTW_RD;
```
- `OpenIOMMU/rtl_acd/cfg_ctrl_wrap/iommu_acd_inv.sv:283-286, 519-550`:
```systemverilog
    for(paf=0; paf<INV_INFLY_NUM; paf++) begin : paf_req_gen
        assign inv_ptwackfilter_req_valid_o[paf] = entry_valid_o[paf] & ~entry_is_fence_o[paf];
        assign inv_ptwackfilter_req_o      [paf] = entry_content_o[paf];
    end
...
// remove qdepend logic, IOFENCE.C.PR/PW should monitor transaction status but not TLB_queue
...
            if(inv_req_i.pid_pscid[1:0]==2'b11)             // {PW,PR}=={1,1}
                tdepend_bits <= bh2inv_outstanding_list_i;
            else if(inv_req_i.pid_pscid[1:0]==2'b10)        // only PW
                tdepend_bits <= bh2inv_outstanding_list_i & bh2inv_outstanding_rw_list_i;
            else if(inv_req_i.pid_pscid[1:0]==2'b01)        // only PR
                tdepend_bits <= bh2inv_outstanding_list_i & (~bh2inv_outstanding_rw_list_i);
```
- `OpenIOMMU/rtl_acd/cfg_ctrl_wrap/iommu_acd_ptwackfilter.sv:62-104`:
```systemverilog
                    if(|inv_hit) begin
                        ptw_ack_valid_o <= 1'b1;
                        ptw_ack_o.idx       <= ptw_ack_i.idx    ;
                        ptw_ack_o.opcode    <= {1'b1, ptw_ack_i.opcode[1:0]}; // if inv hit, change to NON-CACHE type
                    end
                    else begin
                        ptw_ack_valid_o <= 1'b1;
                        ptw_ack_o       <= ptw_ack_i;
                    end
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:321-334`:
```systemverilog
        S_TRANSLATE  : begin
            if(ptw_ack_valid) begin                         // get ptw_ack
                if(dirty_check_fail_ff)                     // internal invalid not finish 
                    ns = S_TRANSLATE;
                else if(translate_fail | translate_no_cache)// translate_fail and not just permission fail, ack to BUS_HANDLER without update
                    ns = S_OUTPUT;                          // if non-cache hint, do not update
                ...
                else                                        // translate_success or just permission fail, update to CACHE
                    ns = S_UPDATE;
            end
```

#### Recommended RTL Fix

1. Track an invalidation epoch (or per-entry invalidation barrier / `qdepend` drain) across in-flight `S_TRANSLATE` TLB queue entries, ATD PTW walks, and `u2_t2c_ptw_wfifo` queued responses before retiring `IOTINVAL` / `IOFENCE.C`.
2. Mark any pre-invalidation PTW response arriving after a matching invalidation (including after invalidation retirement) as non-cacheable (`opcode[2] = 1`) or force a replay so stale translations cannot enter `S_UPDATE`.
3. Do not signal `IOTINVAL` or subsequent `IOFENCE.C` completion until all older in-flight/queued PTW responses are either drained or permanently prevented from updating the IOTLB cache.
