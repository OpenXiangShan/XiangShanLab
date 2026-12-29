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

Commit `d7fb6da326` (`sms: fix evict condition (#2288)`) disabled AGT active-page prefetch emission by hardcoding `io.s2_pf_gen_req.valid := false.B` at [`SMSPrefetcher.scala:548-548`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala#L548-L548), but left the suppression term `!s1_pf_gen_valid` intact on `s1_pht_lookup_valid` at [`SMSPrefetcher.scala:507-510`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala#L507-L510):

```scala
// SMSPrefetcher.scala:484-490, 510, 548 (kunminghu-v3 @ b16357d26a84)
// s1_pf_gen_valid asserts when (access_cnt > io.act_threshold) && io.agt_en ...
s1_pht_lookup_valid := !s1_pf_gen_valid && prev_lookup_valid  // <-- still suppresses PHT lookup!
...
io.s2_pf_gen_req.valid := false.B                             // <-- AGT prefetch output hardcoded dead!
```

Consequently, whenever `io_agt_en = 1` and a region reaches `access_cnt > io_act_threshold`, AGT emits **no** prefetch AND suppresses the PHT lookup, silently blackholing **both** AGT and PHT prefetches.

#### Waveform evidence

- **Left half (`io_act_threshold = 0`, `t=89..115`, marked at `t=97`)**: With `io_agt_en = 1, io_pht_en = 1`, `io_s0_lookup_valid` pulses continuously across 32 training accesses, but `s1_pht_lookup_valid` stays `0` throughout and **0** L2 prefetch requests are emitted.
- **Right half (`io_act_threshold = 15`, `t=361..393`)**: With identical training and `io_agt_en = 1, io_pht_en = 1`, `access_cnt > 15` is never true (`s1_pf_gen_valid = 0`), so `s1_pht_lookup_valid` pulses normally and **28** L2 prefetch requests are emitted.

![Waveform plot (Issue #7502)](https://raw.githubusercontent.com/Makiras/issue-attachments/main/OpenXiangShan-XiangShan-issue-7502/waveform_plot.png)

<details>
<summary>Decoded Verilator FST cycle-by-cycle waveform trace (16 sampled clock cycles)</summary>

| t | `clock` | `io_agt_en` | `io_pht_en` | `io_act_threshold` | `active_gen_table.io_s0_lookup_valid` | `active_gen_table.s1_pht_lookup_valid` | `io_l2_req_valid` | `io_l2_req_bits_addr` | Note |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 89 | `1` | `1` | `1` | `0x0` | `1` | `0` | `0` | `0x000000000000` |  |
| 91 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| 93 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| 95 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| **97** | `1` | `1` | `1` | `0x0` | `1` | `0` | `0` | `0x000000000000` | **TRIGGER: threshold=0 suppresses s1_pht_lookup_valid=0 (0 L2 reqs vs 28 at threshold=15)** |
| 99 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| 101 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| 103 | `1` | `1` | `1` | `0x0` | `0` | `0` | `0` | `0x000000000000` |  |
| 379 | `1` | `1` | `1` | `0xf` | `0` | `0` | `0` | `0x000000000000` |  |
| 381 | `1` | `1` | `1` | `0xf` | `0` | `0` | `0` | `0x000000000000` |  |
| 383 | `1` | `1` | `1` | `0xf` | `1` | `0` | `1` | `0x000080000300` |  |
| 385 | `1` | `1` | `1` | `0xf` | `0` | `1` | `1` | `0x000080000340` |  |
| 387 | `1` | `1` | `1` | `0xf` | `0` | `0` | `0` | `0x000000000000` |  |
| 389 | `1` | `1` | `1` | `0xf` | `0` | `0` | `0` | `0x000000000000` |  |
| 391 | `1` | `1` | `1` | `0xf` | `1` | `0` | `1` | `0x000080000380` |  |
| 393 | `1` | `1` | `1` | `0xf` | `0` | `1` | `1` | `0x0000800003c0` |  |

</details>

<details>
<summary>Generated DefaultConfig RTL excerpt(s)</summary>

**Generated RTL (`ActiveGenerationTable.sv:474-510`)**
```systemverilog
  474 |   wire [15:0] _s1_pf_gen_vaddr_inc_T_2 = 16'(_GEN + _GEN_0);
  475 |   wire [15:0] _s1_pf_gen_vaddr_dec_T_2 = 16'(_GEN - _GEN_0);
  476 |   wire        s1_pht_lookup_valid =
  477 |     ~(prev_lookup_valid_last_REG
  478 |       & (s1_alloc_last_REG & s1_cross_region_match | s1_update_last_REG)
  479 |       & ((s1_update_last_REG
  480 |             ? _s1_hited_entry_decr_T | _s1_hited_entry_decr_T_1 | _s1_hited_entry_decr_T_2
  481 |               | _s1_hited_entry_decr_T_3 | _s1_hited_entry_decr_T_4
  482 |               | _s1_hited_entry_decr_T_5 | _s1_hited_entry_decr_T_6
  483 |               | _s1_hited_entry_decr_T_7 | _s1_hited_entry_decr_T_8
  484 |               | _s1_hited_entry_decr_T_9 | _s1_hited_entry_decr_T_10
  485 |               | _s1_hited_entry_decr_T_11 | _s1_hited_entry_decr_T_12
  486 |               | _s1_hited_entry_decr_T_13 | _s1_hited_entry_decr_T_14
  487 |               | _s1_hited_entry_decr_T_15
  488 |             : s1_agt_entry_decr_mode)
  489 |            ? ~(_s1_pf_gen_vaddr_dec_T_2[15])
  490 |            : ~(_s1_pf_gen_vaddr_inc_T_2[15]))
  491 |       & ((s1_pf_gen_match_vec_0 ? entries_0_access_cnt : 4'h0)
  492 |          | (s1_pf_gen_match_vec_1 ? entries_1_access_cnt : 4'h0)
  493 |          | (s1_pf_gen_match_vec_2 ? entries_2_access_cnt : 4'h0)
  494 |          | (s1_pf_gen_match_vec_3 ? entries_3_access_cnt : 4'h0)
  495 |          | (s1_pf_gen_match_vec_4 ? entries_4_access_cnt : 4'h0)
  496 |          | (s1_pf_gen_match_vec_5 ? entries_5_access_cnt : 4'h0)
  497 |          | (s1_pf_gen_match_vec_6 ? entries_6_access_cnt : 4'h0)
  498 |          | (s1_pf_gen_match_vec_7 ? entries_7_access_cnt : 4'h0)
  499 |          | (s1_pf_gen_match_vec_8 ? entries_8_access_cnt : 4'h0)
  500 |          | (s1_pf_gen_match_vec_9 ? entries_9_access_cnt : 4'h0)
  501 |          | (s1_pf_gen_match_vec_10 ? entries_10_access_cnt : 4'h0)
```

</details>

#### Full-chip reachability & impact

CSR `spfctl` resets to `L1D_PF_ENABLE_AGT = 1`, `L1D_PF_ENABLE_PHT = 1`, and `L1D_PF_ACTIVE_THRESHOLD = 12` (`CSRCustom.scala:90-94`, `PrefetcherWrapper.scala:175-178`). Thus under default reset CSRs, any hot region with `access_cnt > 12` loses all SMS PHT prefetches, and enabling `L1D_PF_ENABLE_AGT` or lowering `L1D_PF_ACTIVE_THRESHOLD` counter-intuitively reduces prefetching to zero.

### Expected behavior

Either PHT lookup must not be suppressed by a disabled AGT prefetch path (`s1_pht_lookup_valid := prev_lookup_valid`), or AGT active-page prefetch generation (`io.s2_pf_gen_req.valid`) must be re-connected if `L1D_PF_ENABLE_AGT` is intended to function.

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

1. Extract `SMSPrefetcher` from `DefaultConfig` RTL on `kunminghu-v3`.
2. Configure `io_enable = 1, io_agt_en = 1, io_pht_en = 1, io_fdbkDegree = 2, io_act_stride = 1`.
3. Run 32 sequential-offset training accesses to the same 1KB region (`vaddr = 0x101000 + (i % 16) << 6`, 3-cycle gap) + 12 idle cycles under `io_act_threshold = 0`, then repeat under `io_act_threshold = 15`.
4. Observe `0` L2 prefetch requests for `threshold = 0` vs `28` L2 prefetch requests for `threshold = 15`.

**Attachments (`.fst` waveform, `.gtkw`, PNG & logs)**: Download [`github_evidence_bundle.zip`](https://github.com/Makiras/issue-attachments/raw/main/OpenXiangShan-XiangShan-issue-7502/github_evidence_bundle.zip) or browse [`Makiras/issue-attachments/OpenXiangShan-XiangShan-issue-7502`](https://github.com/Makiras/issue-attachments/tree/main/OpenXiangShan-XiangShan-issue-7502).

### Additional context

- **Suggested fix direction**: In `SMSPrefetcher.scala:510, 548`, either: (A) if AGT active-page prefetching is meant to stay disabled, set `s1_pht_lookup_valid := prev_lookup_valid` and remove the dead suppression/AGT-gen logic; or (B) if `spfctl.L1D_PF_ENABLE_AGT` is meant to work, restore `io.s2_pf_gen_req.valid := s2_pf_gen_valid`.
- **AI assistance disclosure**: Initial module-level UT harness generation used UCAgent (ToffeeUT). All Scala/RTL root causes, full-chip upstream/downstream wiring analysis, upstream HEAD verification (`b16357d26a84`), and waveform traces were manually audited and verified before preparing this report.
