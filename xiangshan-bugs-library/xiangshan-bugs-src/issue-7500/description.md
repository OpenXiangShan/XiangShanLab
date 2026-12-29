### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch. *(Note: reproduced via module-level Verilator simulation on `DefaultConfig` RTL extracted from `9b0eeb0a57`, and verified line-by-line that the exact affected logic is unchanged on `kunminghu-v3` HEAD `b16357d26a84`.)*
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

In [`PageTableWalker.scala:218-218`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala#L218-L218), `PTW` declares `val hptw_resp = Reg(new HptwResp)` **without reset** (unlike `hptw_pageFault`/`hptw_accessFault` directly above, which use `RegInit(false.B)` and are cleared on every `io.req.fire`), and [`PageTableWalker.scala:275-275`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala#L275-L275) drives `io.resp.bits.h_resp` without gating by `s2xlate`:

```scala
// PageTableWalker.scala:218, 275 (kunminghu-v3 @ b16357d26a84)
val hptw_resp = Reg(new HptwResp)                                // unreset, never cleared on S1-only req
...
io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)     // not gated by s2xlate!
```

On any `s2xlate == noS2xlate (0)` or `onlyStage1 (1)` walk answered directly by `PTW` (misaligned superpage page fault, root-table PMP access fault, or valid 2MB/1GB superpage hit), HPTW is never invoked, so uninitialized reset state (X in silicon / random in Verilator) or a stale `gaf = 1` / `gpf = 1` from an earlier two-stage walk leaks directly onto `io.tlb(i).resp.bits.s2.gaf`.

#### Waveform evidence

- **Case 1 (Misaligned superpage PF, `t=67`)**: `io_tlb_0_resp_valid = 1`, `s2xlate = 0x0`, `s1_pf = 1`, `s1_af = 0`, yet unreset `ptw.hptw_resp_gaf = 1` leaks directly to `io_tlb_0_resp_bits_s2_gaf = 1`.
- **Case 2 (Root-table PMP AF, `t=51`, second FST in bundle)**: Identical leak — `s2xlate = 0x0`, `s1_af = 1` outputs `io_tlb_0_resp_bits_s2_gaf = 1`.

![Primary waveform plot (Issue #7500)](https://raw.githubusercontent.com/Makiras/issue-attachments/main/OpenXiangShan-XiangShan-issue-7500/waveform_plot.png)

![Secondary waveform plot (Issue #7500, waveform_plot_secondary_pmp_af)](https://raw.githubusercontent.com/Makiras/issue-attachments/main/OpenXiangShan-XiangShan-issue-7500/waveform_plot_secondary_pmp_af.png)

<details>
<summary>Decoded Verilator FST cycle-by-cycle waveform trace (10 sampled clock cycles)</summary>

| t | `clock` | `reset` | `L2TLBWrapper.ptw.ptw.hptw_resp_gaf` | `L2TLBWrapper.ptw.ptw.hptw_resp_gpf` | `L2TLBWrapper.ptw.ptw.io_resp_valid` | `L2TLBWrapper.ptw.ptw.io_resp_bits_s2xlate` | `L2TLBWrapper.ptw.ptw.io_resp_bits_h_resp_gaf` | `io_tlb_0_resp_valid` | `io_tlb_0_resp_bits_s2xlate` | `io_tlb_0_resp_bits_s1_pf` | `io_tlb_0_resp_bits_s1_af` | `io_tlb_0_resp_bits_s2_gaf` | Note |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 51 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 53 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 55 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 57 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 59 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 61 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 63 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| 65 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |
| **67** | `1` | `0` | `1` | `0` | `1` | `0x0` | `1` | `1` | `0x0` | `1` | `0` | `1` | **TRIGGER: s2xlate=0 S1-only response leaks s2_gaf=1 from unreset PTW.hptw_resp** |
| 69 | `1` | `0` | `1` | `0` | `0` | `0x0` | `1` | `0` | `0x0` | `1` | `0` | `0` |  |

</details>

<details>
<summary>Companion Verilator FST cycle-by-cycle waveform trace (Case 2) (10 sampled clock cycles)</summary>

| t | `clock` | `L2TLBWrapper.ptw.ptw.hptw_resp_gaf` | `L2TLBWrapper.ptw.ptw.io_resp_valid` | `L2TLBWrapper.ptw.ptw.io_resp_bits_h_resp_gaf` | `io_tlb_0_resp_valid` | `io_tlb_0_resp_bits_s2xlate` | `io_tlb_0_resp_bits_s1_af` | `io_tlb_0_resp_bits_s2_gaf` | Note |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 35 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 37 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 39 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 41 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 43 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 45 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 47 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| 49 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |
| **51** | `1` | `1` | `1` | `1` | `1` | `0x0` | `1` | `1` | **TRIGGER: s2xlate=0 S1-only response leaks s2_gaf=1 from unreset PTW.hptw_resp** |
| 53 | `1` | `1` | `0` | `1` | `0` | `0x0` | `0` | `0` |  |

</details>

<details>
<summary>Generated DefaultConfig RTL excerpt(s)</summary>

**Generated RTL (`PTW.sv:1918-1938`)**
```systemverilog
 1918 |     _io_resp_bits_resp_T_4 ? stage1_pteidx_7 : _GEN_2[7];
 1919 |   assign io_resp_bits_resp_not_super = _io_resp_bits_resp_T_4 & stage1_not_super;
 1920 |   assign io_resp_bits_h_resp_entry_tag = gvpn_gpf ? gpaddr[49:12] : hptw_resp_entry_tag;
 1921 |   assign io_resp_bits_h_resp_entry_vmid =
 1922 |     gvpn_gpf ? io_csr_hgatp_vmid[13:0] : hptw_resp_entry_vmid;
 1923 |   assign io_resp_bits_h_resp_entry_n = ~gvpn_gpf & hptw_resp_entry_n;
 1924 |   assign io_resp_bits_h_resp_entry_pbmt = gvpn_gpf ? 2'h0 : hptw_resp_entry_pbmt;
 1925 |   assign io_resp_bits_h_resp_entry_ppn = gvpn_gpf ? 38'h0 : hptw_resp_entry_ppn;
 1926 |   assign io_resp_bits_h_resp_entry_perm_d = ~gvpn_gpf & hptw_resp_entry_perm_d;
 1927 |   assign io_resp_bits_h_resp_entry_perm_a = ~gvpn_gpf & hptw_resp_entry_perm_a;
 1928 |   assign io_resp_bits_h_resp_entry_perm_x = ~gvpn_gpf & hptw_resp_entry_perm_x;
 1929 |   assign io_resp_bits_h_resp_entry_perm_w = ~gvpn_gpf & hptw_resp_entry_perm_w;
 1930 |   assign io_resp_bits_h_resp_entry_perm_r = ~gvpn_gpf & hptw_resp_entry_perm_r;
 1931 |   assign io_resp_bits_h_resp_entry_level = gvpn_gpf ? 2'h0 : hptw_resp_entry_level;
 1932 |   assign io_resp_bits_h_resp_gpf = gvpn_gpf | hptw_resp_gpf;
 1933 |   assign io_resp_bits_h_resp_gaf = ~gvpn_gpf & hptw_resp_gaf;
 1934 |   assign io_llptw_valid = io_llptw_valid_0;
 1935 |   assign io_llptw_bits_req_info_vpn = vpn;
 1936 |   assign io_llptw_bits_req_info_s2xlate = req_s2xlate;
 1937 |   assign io_llptw_bits_req_info_source = source;
 1938 |   assign io_hptw_req_valid = io_hptw_req_valid_0;
```

</details>

#### Full-chip reachability & impact

1. While L1 TLB `TlbAccessCheck` (`TLB.scala:585`) masks `g_perm.af` by `s2xlate` (protecting architectural exceptions in `DefaultConfig` with `HasMptCheck = false`), **three consumers inside `L2TLB.scala` do NOT gate `s2.gaf` by `s2xlate`**:
   - `DiffL2TLBEvent` (`L2TLB.scala:726`): `difftest.valid := ... && !s1.af && !s2.gaf` silently drops difftest events on S1 superpage walks;
   - `resp_fault_count` (`L2TLB.scala:1070`): miscounts valid S1 superpages as faults;
   - `MptSwitchBox` (`L2TLB.scala:829`, when `HasMptCheck = true`): misclassifies valid `noS2xlate`/`onlyStage1` superpages as faulting and bypasses MPT checks.
2. Unreset `hptw_resp` also propagates X-state onto the `L2TLBWrapper` output port in post-reset RTL simulation / silicon.

### Expected behavior

For `noS2xlate` / `onlyStage1` responses where Stage-2 translation is inactive, `io.tlb(i).resp.bits.s2.gaf` and `s2.gpf` must be deterministically `0`.

### Environment

- Software
  - Operating system: Ubuntu Linux (kernel 6.8.0-149-generic, x86_64)
  - verilator version: Verilator 5.052 (2026-09-05)
- Repo
  - XiangShan commit id: `9b0eeb0a578200b0cff50e0f03f10d459adef1ab` (verified identical on latest `kunminghu-v3` HEAD `b16357d26a84`)
- Build & Run
  - Config: `DefaultConfig`
  - Flow: Module-level Verilator simulation on RTL extracted from full `XSTop` (`DefaultConfig`), cross-checked against full-chip generated RTL and Scala source.

### To Reproduce

1. Extract `L2TLBWrapper` from `DefaultConfig` RTL on `kunminghu-v3`.
2. After reset (with Verilator seed=1 randomizing unreset regs, or following a prior two-stage HPTW GAF), issue an `s2xlate = 0` (`noS2xlate`) walk hitting a misaligned superpage PF or root-table PMP denial.
3. Observe `io_tlb_0_resp_valid == 1` with `s2xlate == 0` and `io_tlb_0_resp_bits_s2_gaf == 1`.

**Attachments (`.fst` waveform, `.gtkw`, PNG & logs)**: Download [`github_evidence_bundle.zip`](https://github.com/Makiras/issue-attachments/raw/main/OpenXiangShan-XiangShan-issue-7500/github_evidence_bundle.zip) or browse [`Makiras/issue-attachments/OpenXiangShan-XiangShan-issue-7500`](https://github.com/Makiras/issue-attachments/tree/main/OpenXiangShan-XiangShan-issue-7500).

### Additional context

- **Suggested fix direction**: Initialize `hptw_resp` (or its fault bits) with `RegInit(0.U.asTypeOf(new HptwResp))`, clear `hptw_resp.gaf`/`gpf` on `io.req.fire`, and gate `PageTableWalker.scala:275` as `io.resp.bits.h_resp := Mux(!s2xlate, 0.U.asTypeOf(new HptwResp), Mux(gvpn_gpf, fake_h_resp, hptw_resp))`. Also gate `s2.gaf`/`s2.gpf` by `s2xlate` at `L2TLB.scala:726, 829, 1070`.
- **AI assistance disclosure**: Initial module-level UT harness generation used UCAgent (ToffeeUT). All Scala/RTL root causes, full-chip upstream/downstream wiring analysis, upstream HEAD verification (`b16357d26a84`), and waveform traces were manually audited and verified before preparing this report.
