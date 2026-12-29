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

Under nested two-stage translation (`Sv39` Stage-1 + `Sv39x4` Stage-2), when a Stage-1 superpage (2 MiB or 1 GiB) is backed by 4 KiB Stage-2 pages:

1. `iommu_acd_mtlb_upd_cabin_wrap.sv:509-526` selects **`BANK_4K`** (`upd_in_size = 2'b00`) as the storage bank (because `S2SIZE = 4K` is smaller than `S1SIZE`), while `iommu_acd_mtlb_bank.sv:1366-1378` stores both `S1SIZE` and `S2SIZE` in the tag SRAM.
2. In default OpenIOMMU parameters (`iommu_acd_pkg.sv:498-514`), `BANK_4K` has **8 subbanks × 16 sets = 128 physical `(bank, set)` locations**, indexed by `iommu_acd_mtlb_idx.sv:34` hashing `{va[63:16], 4'b0}` (64 KiB granularity).
   - A single 2 MiB Stage-1 superpage spans **32 distinct `(bank, set)` locations** in `BANK_4K`.
   - A single 1 GiB Stage-1 superpage spans **all 128 physical `(bank, set)` locations** in `BANK_4K`.
3. However, when software submits an address-qualified **`IOTINVAL.VMA` (`itype = 2'b10, AV = 1`)** through the Command Queue (`CQ`), `iommu_acd_mtlb_inv_cabin_wrap.sv:346, 353-358, 419-424` transitions into **`S_TAG`** with `inv_all_cnt_thr[0] = 1` and `bank_idx_val = 1`, dispatching **only one** invalidation probe to the single hashed `(bank, set)` computed from `inv_req_i.addr` (`iommu_acd_mtlb_bank_top.sv:300`, `iommu_acd_mtlb_bank.sv:881-884`).
4. Although the tag matcher (`iommu_acd_micro_tlb_inv_hit.sv:208-221`) masks Stage-1 superpage VPN bits when inspecting a tag, **the other 31 (for 2 MiB) or up to 127 (for 1 GiB) physical `(bank, set)` locations in `BANK_4K` are never read or invalidated**.

End-to-end on full-core `DefaultConfig WITH_IOMMU=1` (`SimMMIO` `AXI4DMAC` @ `0x4000_3000` -> `OpenIOMMU` @ `0x4020_0000`):
- `VA0 = 0x0020_0000` (`BANK_4K` bank 3 / set 6) and `VA1 = 0x0021_0000` (`BANK_4K` bank 7 / set 2) share the **same** 2 MiB Stage-1 leaf PTE `S1_L1[1]`, backed by 4 KiB Stage-2 pages (`OLD0` @ `0x8020_0000` = `0x11110000aaaa0000`, `OLD1` @ `0x8021_0000` = `0x11111111deadbeef`).
- Pre-invalidation `DMA#1` (`VA0`) and `DMA#2` (`VA1`) install both split entries in `BANK_4K`.
- Software updates `S1_L1[1]` in DRAM to point to the new 2 MiB GPA range (`NEW0` @ `0x8022_0000` = `0x22220000cafe0000`, `NEW1` @ `0x8023_0000` = `0x22221111cafebabe`), flushes the cache line (`cbo.flush`), and submits `CQ[0] = IOTINVAL.VMA(AV=1, GV=1, GSCID=0x12, PSCV=0, ADDR=0x0020_0000)` + `CQ[1] = IOFENCE.C(AV=1, PR=1, PW=1, DATA=0x87654321)`.
- Strictly after `IOFENCE.C` completes (`CQH == 2`, `PA_FENCE == 0x87654321`), `DMA#3` (`VA0`) misses the IOTLB (3 PTW reads, 91 cycles) and translates to **`NEW0` (`0x8022_0000`)**, whereas `DMA#4` (`VA1`) **hits the stale `BANK_4K` entry in 14 cycles with 0 PTW reads**, translating to **stale `OLD1` (`0x8021_0000`)** and copying `0x11111111deadbeef` instead of `0x22221111cafebabe` into DRAM.

Verbatim observed output from `./poc/run_poc.sh` on full-core `emu-iommu-fst` (`poc/reproduced.log`):

```text
B25 CYC=00003fb2-00004e3e P0=aaaa0000 P1=deadbeef Q0=cafe0000 Q1=deadbeef F=87654321 FQ=00 BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000720
Core-0 instrCnt = 2,202, cycleCnt = 27,908, IPC = 0.078902

=== BUG-25 FST Waveform Verification (SimTop.cpu.l_simMMIO.iommu.bb) ===
  DMA#1 [PRE-INV ] cyc=17343->17485 (lat=142 cyc, ptw_reads=8): IOVA=0x00200000 -> PA=0x80200000
  DMA#2 [PRE-INV ] cyc=17875->17966 (lat=91 cyc, ptw_reads=3): IOVA=0x00210000 -> PA=0x80210000
  DMA#3 [POST-INV] cyc=19209->19300 (lat=91 cyc, ptw_reads=3): IOVA=0x00200000 -> PA=0x80220000
  DMA#4 [POST-INV] cyc=19665->19679 (lat=14 cyc, ptw_reads=0): IOVA=0x00210000 -> PA=0x80210000
  CQ_SUBMIT(CQT=2) cyc=18777, IOFENCE_AW(0x80131000) cyc=18815, CQH==2 cyc=18832

=== BUG-25 Waveform Predicate Summary ===
  pre_invalidation_split_entries_cached = true
  iotinval_vma_av1_and_iofence_retired  = true
  post_inv_va0_missed_and_walked_new0   = true
  post_inv_va1_stale_bank4k_hit_old1    = true
  BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-25 reproduced end-to-end on full-core XiangShan WITH_IOMMU=1 emu.
```

### Expected behavior

Per the **RISC-V IOMMU Architecture Specification** (`IOTINVAL.VMA` command semantics), an `IOTINVAL.VMA` with `AV = 1` must invalidate **all** cached translations derived from the Stage-1 leaf PTE corresponding to `ADDR` across the entire superpage span before `IOTINVAL.VMA` / `IOFENCE.C` completion is acknowledged:

```text
Expected invariants after IOTINVAL.VMA(AV=1, GV=1, GSCID=0x12, PSCV=0, ADDR=0x0020_0000) + IOFENCE.C:
  DMA#3 (VA0 = 0x0020_0000) -> TLB miss -> translates to PA = 0x8022_0000 (NEW0 = 0x22220000cafe0000)
  DMA#4 (VA1 = 0x0021_0000) -> TLB miss -> translates to PA = 0x8023_0000 (NEW1 = 0x22221111cafebabe)
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Submodule `OpenIOMMU`**: `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` -> `SimMMIO.iommu` (`0x4020_0000`) & `SimMMIO.dmac` (`0x4000_3000`) -> `IommuLazy(iommu_wrap)` -> `u0_iommu_acd.U_trans_unit.U_tlb_cache.U_mtlb.{U_inv_cabin_wrap, U_mtlb_bank_4k}`

### To Reproduce

PoC directory (`poc/` [poc.zip](https://github.com/user-attachments/files/36933700/poc.zip)):
1. `poc/poc.S` — Bare-metal RISC-V assembly program (`_start` @ `0x8000_0000`) configuring `OpenIOMMU` (`0x4020_0000`) for nested `Sv39` (2 MiB) + `Sv39x4` (4 KiB) translation on `DID=0`, issuing real `AXI4DMAC` (`0x4000_3000`) transfers before and after `IOTINVAL.VMA(AV=1)` + `IOFENCE.C`, and asserting full 64-bit DRAM payloads.
2. `poc/link.ld` — Linker script placing `_start` at `0x8000_0000`.
3. `poc/monitor_bug25.py` — `pywellen` FST waveform checker decoding `SimTop.cpu.l_simMMIO.iommu.bb` APB/SLV/MST/DS transactions across the tight capture window (`cycles 17200..19850`).
4. `poc/run_poc.sh` — One-command compile, run, and verification script (`EMU_BIN="${EMU_BIN}"`, `exit 0` iff both architectural DRAM checks and FST waveform checks confirm reproduction).
5. `poc/reproduced.log` — Verbatim captured log from running `./poc/run_poc.sh` on full-core `emu-iommu-fst`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 RTL unit test directly on `iommu_acd_tlb_wrap.sv` (corroborating `BANK_4K` single-set `S_TAG` probe count = 1).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_mtlb_upd_cabin_wrap.sv:509-526`:
```systemverilog
    assign upd_in_size          = is_2m   ? 2'b01 :
                                  is_1g   ? 2'b10 :
                                  is_512g ? 2'b11 :
                                            2'b00;
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_mtlb_inv_cabin_wrap.sv:346, 353-358, 419-424, 480-491`:
```systemverilog
    assign inv_in_is_vma_with_av = (inv_req_i.itype==2'b10) & inv_req_i.av;
...
                if(inv_in_is_vma_with_av) begin // VMA with VA, can cal idx
                    ns = S_TAG;
                end
...
    assign inv_all_cnt_thr[0]    = (cs==S_ALL) ? {1'b1, BANK_4K_SET_IDX_WIDTH'(0)} : 'd1;
...
    assign inv2bank_req[0].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[0][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_4K_SET_IDX_WIDTH){1'b0}}, idx_4k[BANK_4K_SET_IDX_WIDTH-1:0]};
    assign inv2bank_req[0].bank_idx_val = (cs!=S_ALL);
    assign inv2bank_req[0].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_4K_IDX_WIDTH){1'b0}}, idx_4k[BANK_4K_IDX_WIDTH+BANK_4K_SET_IDX_WIDTH-1:BANK_4K_SET_IDX_WIDTH]};
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_mtlb_bank_top.sv:299-302`:
```systemverilog
        assign inv_req_all_valid[ci] = inv_req_valid_i[ci] & ~inv_req_i[ci].bank_idx_val;
        assign inv_req_ded_valid[ci] = inv_req_valid_i[ci] &  inv_req_i[ci].bank_idx_val;
```
- `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_mtlb_idx.sv:34`:
```systemverilog
    assign va_masked = (page_size==2'b00) ? {va[63:16], 4'b0 } : // 4K
```

#### Recommended RTL Fix

Route address-qualified `IOTINVAL.VMA(AV=1)` commands through a full bank/set sweep (`S_ALL`, `bank_idx_val = 0`) across smaller-page banks (`BANK_4K`, `BANK_2M`, and `BANK_1G` when 512 GiB Stage-1 mappings can split into 1 GiB Stage-2 pages) while retaining the command's `ADDR`, `GSCID`, and `PSCID` operands for tag matching, and ensure all accepted bank/set invalidation operations complete before flushing the Micro-TLB and acknowledging invalidation completion (coordinating with the full-sweep completion tracking in `OpenIOMMU #23`).
