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

When a successful PTW ACK (`opcode = 2'b00`) passes through `iommu_acd_ptwackfilter` while a matching invalidation is active (`|inv_hit`), `iommu_acd_ptwackfilter.sv:65-72` preserves the current translation's `PPN`/`PBMT`/`S1SIZE` but rewrites `ptw_ack_o.opcode <= {1'b1, ptw_ack_i.opcode[1:0]}` = `3'b100` (non-cacheable success per `iommu_acd_pkg.sv:341`).

In `iommu_acd_tlb_queue_entry.sv`:
- Lines `320-325` and `557-560` decode `3'b100` as `translate_no_cache = 1`, `translate_fail = 0`, `translate_deny = 0`, transitioning the FSM directly **`S_TRANSLATE → S_OUTPUT`** (bypassing `S_UPDATE`/`S_UPACK`).
- Line `822-826` explicitly clears `fault_detect <= 1'b0` on `(cs == S_TRANSLATE) & (ns == S_OUTPUT)`.
- However, **`work_ppn` (`:1005-1055`), `work_range` (`:1057-1102`), and `work_pbmt` (`:1104-1118`) have NO `(cs == S_TRANSLATE) & (ns == S_OUTPUT)` update branch and are never cleared on `S_IDLE`** — they only update on `(S_LOOKUP|S_RELOOK) → S_OUTPUT`, `S_UPACK → S_OUTPUT`, and `S_MRIF → S_OUTPUT`.
- Consequently, `translate_ack_o` (`:917-925`) outputs **`resp = 2'b00` (SUCCESS)** paired with the **stale `work_ppn`, `work_range`, and `work_pbmt` retained from the previous occupant of TLB queue slot `i`**. The bus handler (`iommu_acd_bus_handler_trans_queue_entry.sv:179, 260`) copies `pa` directly into the outgoing AXI4 transaction address and issues DMA memory access to the prior occupant's physical address `P_old` instead of `P_new`.

#### Full-Core `WITH_IOMMU=1` End-to-End Reproduction (`emu-iommu-fst`)

On unmodified full-core XiangShan (`CONFIG=DefaultConfig WITH_IOMMU=1`), `poc/poc.S` programs `OpenIOMMU` (`0x4020_0000`, 1-level DDT + Sv39 page table) and drives real `AXI4DMAC` (`0x4000_3000`):
1. **Phase 1 (`T1`)**: `DMA #1` transfers `IOVA_1 (0x1000 -> PA_SRC1 0x8011_0000, data=0xaaaa5555aaaa5555)` to `IOVA_STALE (0x2000 -> PA_STALE 0x8011_1000)`. After completion, `PA_STALE` holds `0xaaaa5555aaaa5555` and TLB queue slot 0 returns to `S_IDLE` retaining `work_ppn = 0x80111`.
2. **Phase 2 (`T2`)**: Software enqueues 60 back-to-back `IOTINVAL.VMA(AV=0, PSCV=1, PSCID=1)` commands in the Command Queue (`CQ`) to saturate `iommu_acd_inv` (keeping `inv_ptwackfilter_req_valid_o` continuously asserted while `atd_t2c` dispatches `PTW_ACK`), and triggers `DMA #2`: `src = IOVA_2 (0x3000 -> PA_B 0x8011_2000, G=0, data=0xbbbbbbbbbbbbbbbb)` to `dst = IOVA_OUT (0x4000 -> PA_OUT 0x8011_3000, G=1, immune to PSCV=1 invalidation)`.
3. **Observed Architectural & Waveform Result**:
   - `IOVA_2`'s `PTW_ACK` hits `inv_hit` in `iommu_acd_ptwackfilter`, is rewritten to `3'b100`, and `tlb_queue_entry[0]` emits **`MST_AR = 0x8011_1000` (`PA_STALE`)** instead of `0x8011_2000` (`PA_B`)!
   - `AXI4DMAC` reads `0xaaaa5555aaaa5555` from `PA_STALE` and writes it into `PA_OUT` (`0x8011_3000`) instead of `0xbbbbbbbbbbbbbbbb` from `PA_B`!

#### Observed Full-Core Emulator Output (Verbatim from `poc/reproduced.log`)

```text
[1/3] Compiling bare-metal RISC-V PoC (poc.S -> build/poc.bin)...
[2/3] Running full-core XiangShan WITH_IOMMU=1 emulator (tight FST window 12000..14500)...
emu-iommu-fst compiled at Dec 25 2026, 01:33:29
[INFO] init for constantin: loaded from init.
[BUG-02] PA_STALE=0xaaaa5555aaaa5555 PA_OUT=0xaaaa5555aaaa5555 CQH=0x0000003c
BUG_REPRODUCED=true
Using simulated 1048576B flash
dump wave to .../poc/build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is .../poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000336
Core-0 instrCnt = 1,603, cycleCnt = 21,240, IPC = 0.075471
Seed=0 Guest cycle spent: 21,246 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 249,771ms

[3/3] Verifying architectural DRAM result & live FST waveform...
[FST-MON BUG-02] Live AXI transactions on TOP.SimTop.cpu.l_simMMIO.iommu.bb:
  [cyc=12356] SLV_AR: 0x0000001000
  [cyc=13090] SLV_AR: 0x0000003000
  [cyc=12445] MST_AR: 0x0080110000
  [cyc=13932] MST_AR: 0x0080111000
  [cyc=12449] SLV_AW: 0x0000002000
  [cyc=13936] SLV_AW: 0x0000004000
  [cyc=12514] MST_AW: 0x0080111000
  [cyc=13994] MST_AW: 0x0080113000
  t1_populated_stale_pa_0x80111000 = true
  t2_iova_0x3000_emitted_stale_pa  = true (expected 0x80112000, actual 0x80111000)
  t2_iova_0x4000_wrote_pa_0x80113000 = true
FST_VERIFIED=true
predicate_result = openiommu_nocache_ptwack_stale_work_ppn_e2e_reproduced
BUG_REPRODUCED=true
```

*(Preserved module-level Verilator 5.054 unit trace under `poc/rtl_unit/reproduced.log` additionally observes the internal `iommu_acd_ptwackfilter` `3'b000 -> 3'b100` rewrite and stale `work_ppn`/`work_range`/`work_pbmt` latching inside `iommu_acd_tlb_queue_entry`, which `iommu_wrap.sv:255` excludes from top-level FST via `/* verilator tracing_off */`.)*

### Expected behavior

Per the RISC-V IOMMU Specification v1.0, when `iommu_acd_tlb_queue_entry` completes a non-cacheable successful PTW ACK (`S_TRANSLATE → S_OUTPUT` with `opcode = 3'b100`, `~translate_fail & ~translate_deny`), it must derive and latch `work_ppn`, `work_range`, and `work_pbmt` from the **current** `ptw_ack_i` (or retry translation if invalidated), and must never emit a previous slot occupant's physical address, page range, or PBMT:

```text
Expected for T2 (DMA #2, IOVA_2 = 0x3000 -> PA_B = 0x8011_2000):
- TOP.SimTop.cpu.l_simMMIO.iommu.bb.iommu_mst_araddr == 0x8011_2000 (MUST NOT equal T1's stale 0x8011_1000)
- DRAM[PA_OUT = 0x8011_3000] == 0xbbbbbbbbbbbbbbbb (MUST NOT equal T1's stale 0xaaaa5555aaaa5555)
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan` (`kunminghu-v3` @ `015c647a026c519a437c7c20937458a62647c5a0`)
- **Submodule**: `OpenIOMMU` @ `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` (`SimMMIO.scala:141-165` → `IommuLazy` → `iommu_wrap.u0_iommu_acd` → `U_cfg_ctrl.U_paf` → `U_trans_unit.U_tlb_queue.queue_entry_gen[i].U_entry` → `U_bus_handler.U_trans_queue`)

### To Reproduce

Full-core end-to-end PoC files under `poc/`[poc.zip](https://github.com/user-attachments/files/36838243/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Self-contained bare-metal RISC-V M-mode program (`_start` at `0x8000_0000`) configuring `OpenIOMMU` (`0x4020_0000`), `CQ` (`IOTINVAL.VMA`), and `AXI4DMAC` (`0x4000_3000`), verifying the stale-PA DMA data transfer in DRAM.
2. `poc/monitor_bug02.py`: `pywellen` FST waveform monitor verifying `TOP.SimTop.cpu.l_simMMIO.iommu.bb.iommu_mst_araddr == 0x8011_1000` (stale T1 PA) for `iommu_slv_araddr == 0x3000`.
3. `poc/run_poc.sh`: Self-contained compile + full-core `emu-iommu-fst` run + DRAM & FST verification script (exits `0` iff `BUG_REPRODUCED=true` and `FST_VERIFIED=true`).
4. `poc/rtl_unit/`: Preserved module-level Verilator 5.054 unit testbench (`tb_openiommu_bug02.sv/.cpp`, `run_poc.sh`, `reproduced.log`).

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. **`OpenIOMMU/rtl_acd/cfg_ctrl_wrap/iommu_acd_ptwackfilter.sv:65-72`**:

```systemverilog
                    if(|inv_hit) begin
                        ptw_ack_valid_o <= 1'b1;
                        ptw_ack_o.idx       <= ptw_ack_i.idx    ;
                        ptw_ack_o.opcode    <= {1'b1, ptw_ack_i.opcode[1:0]}; // if inv hit, change to NON-CACHE type
```

2. **`OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:320-334, 557-560, 822-826`**:

```systemverilog
        S_TRANSLATE  : begin
            if(ptw_ack_valid) begin                         // get ptw_ack
                if(dirty_check_fail_ff)                     // internal invalid not finish
                    ns = S_TRANSLATE;
                else if(translate_fail | translate_no_cache)// translate_fail and not just permission fail, ack to BUS_HANDLER without update
                    ns = S_OUTPUT;                          // if non-cache hint, do not update
...
    assign translate_fail       = ptw_ack_valid_i ? (ptw_ack_i.opcode[1:0] == 'b10) : (ptw_ack_ff.opcode[1:0] == 'b10);
    assign translate_deny       = ptw_ack_valid_i ? (ptw_ack_i.opcode[1:0] == 'b01) : (ptw_ack_ff.opcode[1:0] == 'b01);
    assign translate_no_cache   = ptw_ack_valid_i ? ptw_ack_i.opcode[2] : ptw_ack_ff.opcode[2];
...
            else if((cs == S_TRANSLATE) & (ns == S_OUTPUT)) begin   // this only happens with translate_fail, no fault rpt
                fault_detect<= 1'b0;
```

3. **`OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv:1005-1118`**:
   `work_ppn`, `work_range`, and `work_pbmt` only update under `(ns == S_OUTPUT) & ((cs == S_LOOKUP) | (cs == S_RELOOK))`, `(ns == S_OUTPUT) & (cs == S_UPACK)`, and `(ns == S_OUTPUT) & (cs == S_MRIF)` — completely omitting `(ns == S_OUTPUT) & (cs == S_TRANSLATE)` and never clearing on `S_IDLE`.

4. **`OpenIOMMU/rtl_acd/bus_handler/iommu_acd_bus_handler_trans_queue_entry.sv:179, 260`**:

```systemverilog
                transaction_info.axpayld.axaddr[BUS_ADDR_WIDTH-1:12] <= ptw_ack_i.pa;
...
    assign translate_is_fail = (ptw_ack_i.resp != 'd0);
```

#### Recommended RTL Fix

1. In `OpenIOMMU/rtl_acd/translate_unit/iommu_acd_tlb_queue_entry.sv`, add an `else if ((ns == S_OUTPUT) & (cs == S_TRANSLATE) & ~translate_fail & ~translate_deny)` branch to latch `work_ppn`, `work_range`, and `work_pbmt` directly from `ptw_ack_i` using the same page-size masking logic as `S_UPACK → S_OUTPUT`, and clear `work_ppn <= '0`, `work_range <= '0`, `work_pbmt <= '0` on `S_IDLE`.
2. Independently review invalidation ordering semantics for `translate_no_cache` (whether a PTW ACK overlapping an invalidation should trigger a retry rather than completing with potentially pre-invalidation PTE data).
