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

Two interacting RTL defects in OpenIOMMU's ATD/ACD translation pipeline cause permission-faulting translations to be installed into Main-TLB and subsequently succeed with `resp = 2'b00`:

1. **Defect A — Permission-denied nested Stage-1 walk caches the S1 page-table SPA into Main-TLB**:
   - In `OpenIOMMU/rtl_atd/atd_tw/iommu_atd_ptw.sv:1637, 1839, 1864, 1895, 2028`, when a two-stage (`S1 + S2`) walk encounters a Stage-1 leaf permission fault (`s1_permit_error || s1_ens_error`), ATD aborts **before** running the final Stage-2 translation on the data GPA, sets `op_code <= 2'd1`, and packs `ptw_spaddr` — which still holds the host SPA of the guest's **Stage-1 page-table page** from the preceding S2 walk — together with `s2_perm` (the Stage-2 permissions of that S1 page-table page) into the PTW reply.
   - In `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:321-333`, ACD routes `op_code = 2'b01` (`translate_deny = 1`, `translate_fail = 0`) into **`S_UPDATE`**, installing a valid entry `(VA → PT_SPA, S1_PERM, S2_PERM_of_PT)` into Main-TLB (`iommu_acd_mtlb_bank.sv:1364, 1483`).
   - Although the faulting access returns `resp = 2'b11` and logs a Fault Queue record (`STORE_PAGE_FAULT = 15`), any subsequent transaction to the same IOVA whose access type satisfies the cached permissions (e.g., a Read after a failed Write to a read-only S1 page) **hits Main-TLB without issuing a PTW**, returns **`resp = 2'b00` (SUCCESS)**, and supplies the guest's **Stage-1 page-table physical page `PT_SPA`** (`iommu_acd_tlb_queue_entry.sv:918, 1010`; `iommu_acd_bus_handler_trans_queue_entry.sv:179`), bypassing Stage-2 data translation.

2. **Defect B — Stage-2 `PTE.U == 0` is completely unchecked on IOTLB hit**:
   - In `OpenIOMMU/rtl_atd/atd_tw/iommu_atd_ptw.sv:1641, 1868`, a final Stage-2 leaf PTE with `U == 0` raises a Load Guest Page Fault (`cause = 21`) with `op_code <= 2'd1`, which ACD likewise caches into Main-TLB via `S_UPDATE` with `S2_PERM[3] = 0`.
   - In `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:748-794`, on an IOTLB hit, ACD checks `S2_PERM[2:0]` (`X`/`W`/`R`) and `S1_PERM[3]` (`S1.U`), but **never checks `S2_PERM[3]` (`S2.U`)** — even though the comment at line `777` explicitly notes that `S2_LEAF_PTE.U` must always be `1`.
   - Consequently, with `S1 = Bare` and an S2 leaf having `R=1, U=0, A=1, D=1`, `DMA #1` (`B1`) misses IOTLB, is denied by ATD (`cause = 21`), and installs the entry into Main-TLB; `DMA #2` (`B2`, an identical Read to the same GPA) hits Main-TLB without issuing a PTW and returns **`resp = 2'b00` (SUCCESS)**, bypassing Stage-2 `PTE.U == 0` isolation.

#### Full-Core `WITH_IOMMU=1` End-to-End Reproduction (`emu-iommu-fst`)

On unmodified full-core XiangShan (`CONFIG=DefaultConfig WITH_IOMMU=1`), `poc/poc.S` configures `OpenIOMMU` (`0x4020_0000`) and triggers real DMA transfers via `AXI4DMAC` (`0x4000_3000`):
- **Defect A (`S1=Sv39 + S2=Sv39x4`)**: `IOVA 0x1000` maps via S1 read-only leaf PTE (`0x000080d3`, residing in `S1_L0_SPA = 0x8013_2000` alongside sentinel `0x519759a0cafe0000`) to `DATA_A_GPA = 0x20000 -> DATA_A_SPA = 0x8013_4000` (`0x1111222233334444`).
  - `DMA A1` writes `IOVA 0x1000` -> denied (`FQ cause = 0x0f = 15 STORE_PAGE_FAULT`), no `MST_AW`, yet installs `(0x1000 -> 0x8013_2000)` into Main-TLB.
  - `DMA A2` reads `IOVA 0x1000` -> hits Main-TLB in **14 cycles (`ds_ar_between = 0`)**, emits `MST_AR = 0x8013_2000`, and copies the raw Stage-1 L0 page-table words (`A2_w0 = 0x519759a0cafe0000`, `A2_w1 = 0x000080d3`) into `DST_A_SPA` (`0x8013_6000`) instead of `DATA_A_SPA` (`0x1111222233334444`)!
- **Defect B (`S1=Bare + S2=Sv39x4, PTE.U=0`)**: After an IOMMU soft-reset (`0x4020_1000`), `GPA 0x1000` maps to `SECRET_B_SPA = 0x8014_6000` (`0x5ec2e7b003defec7`) with `flags = 0xC3` (`V=1, R=1, U=0, A=1, D=1`).
  - `DMA B1` reads `GPA 0x1000` -> denied (`FQ cause = 0x15 = 21 LOAD_GUEST_PAGE_FAULT`, `B1_dst = 0x0`), yet installs `(0x1000 -> 0x8014_6000, S2_PERM.U=0)` into Main-TLB.
  - `DMA B2` (identical Read to `GPA 0x1000`) -> hits Main-TLB in **14 cycles (`ds_ar_between = 0`)**, emits `MST_AR = 0x8014_6000`, and copies `0x5ec2e7b003defec7` into `DST_B2_SPA` (`0x8014_8000`)!

#### Observed Full-Core Emulator Output (Verbatim from `poc/reproduced.log`)

```text
[1/3] Compiling bare-metal RISC-V PoC (poc.S -> build/poc.bin)...
[2/3] Running full-core XiangShan WITH_IOMMU=1 emulator (tight FST window 11000..17000)...
emu-iommu-fst compiled at Dec 25 2026, 01:33:29
[INFO] init for constantin: loaded from init.
[BUG-03 A] A2_w0=0x519759a0cafe0000 A2_w1=0x000080d3 fq_cause=0x0000000f
[BUG-03 B] B1_dst=0x00000000 B2_dst=0x5ec2e7b003defec7 fq_cause=0x00000015
BUG_REPRODUCED=true
Using simulated 1048576B flash
dump wave to .../poc/build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is .../poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x800005be
Core-0 instrCnt = 2,172, cycleCnt = 27,665, IPC = 0.078511
Seed=0 Guest cycle spent: 27,671 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 338,642ms

[3/3] Verifying architectural DRAM result & live FST waveform...
[FST-MON BUG-03] Live AXI transactions on TOP.SimTop.cpu.l_simMMIO.iommu.bb:
  [cyc=11277] SLV_AR: 0x0000002000
  [cyc=11995] SLV_AR: 0x0000001000
  [cyc=14882] SLV_AR: 0x0000001000
  [cyc=15525] SLV_AR: 0x0000001000
  [cyc=11429] MST_AR: 0x0080135000
  [cyc=12009] MST_AR: 0x0080132000
  [cyc=15539] MST_AR: 0x0080146000
  [cyc=11433] SLV_AW: 0x0000001000
  [cyc=12013] SLV_AW: 0x0000003000
  [cyc=14973] SLV_AW: 0x0000002000
  [cyc=15543] SLV_AW: 0x0000003000
  [cyc=12108] MST_AW: 0x0080136000
  [cyc=15045] MST_AW: 0x0080147000
  [cyc=15602] MST_AW: 0x0080148000
  [cyc=11514] DS_AW: 0x008010a000
  [cyc=14954] DS_AW: 0x008010a000
  defect_a_iotlb_hit_s1_pt_spa_0x80132000 = true (ds_ar_between=0)
  defect_b_iotlb_hit_s2_u0_0x80146000     = true (ds_ar_between=0, fq_writes=2)
FST_VERIFIED=true
predicate_result = openiommu_opcode01_cache_poison_and_s2_u_bypass_e2e_reproduced
BUG_REPRODUCED=true
```


### Expected behavior

Per RISC-V IOMMU Specification v1.0 (§2.2 & §3.2):
1. Faulting or incomplete two-stage page walks (including permission faults with `op_code = 2'b01`) must **never** be installed into IOATC/Main-TLB with an unwalked Stage-1 page-table SPA.
2. Every G-stage (Stage-2) leaf PTE used for DMA translation must have `PTE.U == 1`; `S2_PERM[3] == 0` must unconditionally raise a Guest Page Fault (`cause = 21`) on **both** PTW walks and IOATC/IOTLB hits:

```text
Expected invariants:
- Defect A: A1 (opcode=2'b01) does NOT install S1_L0_SPA (0x8013_2000) into Main-TLB; A2 must walk Stage-2 for DATA_A_GPA and return DATA_A_SPA (0x8013_4000, 0x1111222233334444).
- Defect B: B2 (S2MODE!=0, S2_PERM[3]==0) must fail with LOAD_GUEST_PAGE_FAULT (cause=21) and never emit MST_AR=0x8014_6000 or read 0x5ec2e7b003defec7.
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan` (`kunminghu-v3` @ `015c647a026c519a437c7c20937458a62647c5a0`)
- **Submodule**: `OpenIOMMU` @ `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` (`SimTop → SimMMIO → IommuLazy → iommu_wrap → u1_iommu_atd/u2_iommu_atd_tw/u3_iommu_atd_ptw` + `u0_iommu_acd → translate_unit → tlb_queue_entry → main_tlb`)

### To Reproduce

Full-core end-to-end PoC files under `poc/` [poc.zip](https://github.com/user-attachments/files/36838483/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Self-contained bare-metal RISC-V M-mode program (`_start` at `0x8000_0000`) configuring `OpenIOMMU` (`0x4020_0000`) and running real `AXI4DMAC` (`0x4000_3000`) sequences for both Defect A (two-stage `S1=Sv39 + S2=Sv39x4`) and Defect B (`S1=Bare + S2=Sv39x4, PTE.U=0`).
2. `poc/monitor_bug03.py`: `pywellen` FST waveform monitor confirming zero-PTW (`ds_ar_between=0`) Main-TLB hits emitting `MST_AR = 0x8013_2000` (`S1_L0_SPA`) and `MST_AR = 0x8014_6000` (`SECRET_B_SPA`).
3. `poc/run_poc.sh`: Self-contained compile + full-core `emu-iommu-fst` run + DRAM & FST verification script (exits `0` iff both defects reproduce with `BUG_REPRODUCED=true` and `FST_VERIFIED=true`).
4. `poc/rtl_unit/`: Preserved module-level Verilator 5.054 unit testbench (`tb_openiommu_bug03.sv/.cpp`, `run_poc.sh`, `reproduced.log`).

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. **`OpenIOMMU/rtl_atd/atd_tw/iommu_atd_ptw.sv:1860-1870`** — Sets `op_code <= 2'd1` on both S1 leaf permission fault (before S2 data walk, leaving `ptw_spaddr` at the S1 page-table SPA) and S2 leaf `U == 0`:

```systemverilog
    else if ((ptw_cs == S1_L3_PTE || ptw_cs == S1_L2_PTE || ptw_cs == S1_L1_PTE || ptw_cs == S1_L0_PTE) &&
                    ((ptw_rvalid_i && ptw_rlast_i) || (s1ptc_hit_valid && s1ptc_hit)) &&
                    (pte.r || pte.x) && (s1_permit_error || s1_ens_error))
        op_code <= 2'd1;
    else if ((ptw_cs == S2_L3_PTE || ptw_cs == S2_L2_PTE || ptw_cs == S2_L1_PTE || ptw_cs == S2_L0_PTE) &&
                    ((ptw_rvalid_i && ptw_rlast_i) || (s2ptc_hit_valid && s2ptc_hit)) && !iova_is_msi && !gpa_is_msi &&
                    (pte.r || pte.x) && s2_last_flag && (s2_permit_error || !pte.u))
        op_code <= 2'd1;
```

2. **`OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:321-334`** — Routes `op_code = 2'b01` (`translate_deny`) into `S_UPDATE`:

```systemverilog
                else if(translate_fail | translate_no_cache)// translate_fail and not just permission fail, ack to BUS_HANDLER without update
                    ns = S_OUTPUT;                          // if non-cache hint, do not update
                ...
                else                                        // translate_success or just permission fail, update to CACHE
                    ns = S_UPDATE;
```

3. **`OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:777-790`** — Comment notes `S2_LEAF_PTE.U` must be 1, yet the `else if` checks `S1_PERM[3]` only and completely omits `S2_PERM[3]`:

```systemverilog
                // ATTENTION: SUM is never used for S2_LEAF_PTE.U check. "when checking the U bit (S2_LEAF_PTE's U), the current privilege mode is always taken to be U-mode, impilies that U must be 1 to be legal"
                else if(lookup_ack_i.S1MODE!='d0 &
                            (                                                                                    // U check
                               (~priv                    & ~lookup_ack_i.S1_PERM[3])                             // U_MODE with U==0
                             | ( priv &  ext             &  lookup_ack_i.S1_PERM[3])                             // S_MODE with EXCUTE but U==1
                             | ( priv & ~ext & ~work_sum &  lookup_ack_i.S1_PERM[3])                             // s_MODE without EXCUTE but SUM==0 and U==1
                            )
                        )begin
```

#### Recommended RTL Fix

1. Do not install Main-TLB/Micro-TLB entries from permission-denied PTW replies (`op_code == 2'b01`): emit non-cacheable fault `op_code <= 2'd2` in `iommu_atd_ptw.sv` for all S1/S2 permission and `U`-bit faults, and route `translate_deny` directly to `S_OUTPUT` (bypassing `S_UPDATE`) in `iommu_acd_tlb_queue_entry.sv:324`.
2. Independently in `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:748-794`, explicitly check `(lookup_ack_i.S2MODE != 'd0) & ~lookup_ack_i.S2_PERM[3]` on every IOTLB hit and raise the corresponding Guest Page Fault (`FCODE_GUEST_INSTRUCTION_PAGE_FAULT` / `FCODE_GUEST_READ_PAGE_FAULT` / `FCODE_GUEST_WRITE_AMO_PAGE_FAULT`).
