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

In [`MainBtbAlignBank.scala:335-345`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala#L335-L345), the conditional-branch direction counter update checks only `branch.valid && branch.bits.attribute.isConditional && meta.position === branch.bits.cfiPosition`, omitting `meta.rawHit`:

```scala
// MainBtbAlignBank.scala:335-351 (kunminghu-v3 @ b16357d26a84)
t1_meta.zipWithIndex.foreach { case (meta, i) =>
  val hitMask = t1_branches.map { branch =>
    branch.valid && branch.bits.attribute.isConditional && meta.position === branch.bits.cfiPosition // <-- missing meta.rawHit!
  }
  ...
  t1_counterWayMask(i) := entryOverridden || hitMask.reduce(_ || _)
}
private val t1_actualTakenMask = VecInit(t1_meta.map { meta =>
  val hitMask = t1_branches.map(branch =>
    branch.valid && meta.position === branch.bits.cfiPosition && meta.rawHit && branch.bits.taken // <-- checks meta.rawHit
  )
  ...
})
```

By contrast, `t1_actualTakenMask` immediately below (line 348), `MainBtbMetaEntry.hit` (`Bundles.scala:88`), and VBTB counter training all explicitly require `meta.rawHit`.

#### Waveform evidence

- **Trigger (`t=517`)**: A training conditional branch arrives (`io_train_branches_0_valid = 1, taken = 1, cfiPosition = 0x05`) with `io_train_meta_mbtb_entries_0_3_rawHit = 0` and `alignBanks_0.t1_hitMask = 0x0`, yet `alignBanks_0.t1_counterWayMask_3` asserts `1` and enqueues a spurious Way 3 write (`counterWriteBuffer.io_enq_valid = 1, wayMask = 0x8, counter = 0x2`).

![Waveform plot (Issue #7499)](https://raw.githubusercontent.com/Makiras/issue-attachments/main/OpenXiangShan-XiangShan-issue-7499/waveform_plot.png)

<details>
<summary>Decoded Verilator FST cycle-by-cycle waveform trace (15 sampled clock cycles)</summary>

| t | `clock` | `io_train_branches_0_valid` | `io_train_branches_0_bits_taken` | `io_train_branches_0_bits_cfiPosition` | `io_train_meta_mbtb_entries_0_3_rawHit` | `MainBtb.alignBanks_0.t1_hitMask` | `MainBtb.alignBanks_0.t1_counterWayMask_3` | `counterWriteBuffer.io_enq_valid` | `counterWriteBuffer.io_enq_bits_wayMask` | `counterWriteBuffer.io_enq_bits_counters_3_value` | Note |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 505 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| 507 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| 509 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| 511 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| 513 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| 515 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `0` | `0` | `0x0` | `0x0` |  |
| **517** | `1` | `1` | `1` | `0x05` | `0` | `0x0` | `1` | `1` | `0x8` | `0x2` | **TRIGGER: rawHit=0 & t1_hitMask=0x0 yet t1_counterWayMask_3=1 writes counter** |
| 519 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 521 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 523 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 525 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 527 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 529 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 531 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |
| 533 | `1` | `0` | `0` | `0x00` | `0` | `0x0` | `1` | `0` | `0x8` | `0x2` |  |

</details>

<details>
<summary>Generated DefaultConfig RTL excerpt(s)</summary>

**Generated RTL (`MainBtbAlignBank.sv:1305-1322`)**
```systemverilog
 1305 |     & io_write_req_bits_branches_6_bits_taken | hitMask_7
 1306 |     & io_write_req_bits_branches_7_bits_taken;
 1307 |   wire        entryOverridden = t1_entryNeedWrite & t1_entryWayMask[0];
 1308 |   wire        t1_counterWayMask_0 =
 1309 |     entryOverridden | hitMask_0 | hitMask_1 | hitMask_2 | hitMask_3 | hitMask_4
 1310 |     | hitMask_5 | hitMask_6 | hitMask_7;
 1311 |   wire [1:0]  t1_newCounters_0_value =
 1312 |     entryOverridden
 1313 |       ? 2'h2
 1314 |       : (&io_write_req_bits_meta_0_counter_value) & actualTaken
 1315 |         | io_write_req_bits_meta_0_counter_value == 2'h0 & ~actualTaken
 1316 |           ? io_write_req_bits_meta_0_counter_value
 1317 |           : actualTaken
 1318 |               ? 2'(io_write_req_bits_meta_0_counter_value + 2'h1)
 1319 |               : 2'(io_write_req_bits_meta_0_counter_value - 2'h1);
 1320 |   wire        _t1_actualTakenMask_hitMask_T_24 =
 1321 |     io_write_req_bits_meta_1_position == io_write_req_bits_branches_0_bits_cfiPosition;
 1322 |   wire        hitMask_0_1 =
```

</details>

#### Full-chip reachability & impact

During prediction (`MainBtbAlignBank.scala:147-169, 204-210`), `r.resp.metas(i).position` and `.counter` are populated unconditionally regardless of `s2_rawHitMask(i)` and saved into FTQ `resolveMeta`. On any set conflict where a missed conditional branch shares `(alignBank, internalBank, setIdx, cfiPosition)` with a resident branch of a different tag (or on empty ways with `position = 0` when a branch is at offset `0`), FTQ slow training overwrites the foreign branch's 2-bit counter and generates spurious `counterWriteBuffer` traffic.

### Expected behavior

A non-hitting way (`meta.rawHit == 0`) must never have its 2-bit direction counter updated unless that way is being newly allocated/overridden (`entryOverridden`).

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

1. Extract `MainBtb` from `DefaultConfig` RTL on `kunminghu-v3`.
2. Train branch A into a way at `(setIdx, cfiPosition = 0x05)`.
3. Send a slow-training conditional branch B mapped to the same `(alignBank, internalBank, setIdx)` and `cfiPosition = 0x05` with a different tag (`meta.rawHit = 0`).
4. Observe `t1_hitMask == 0x0` while `t1_counterWayMask` asserts and modifies branch A's 2-bit counter via `counterWriteBuffer`.

**Attachments (`.fst` waveform, `.gtkw`, PNG & logs)**: Download [`github_evidence_bundle.zip`](https://github.com/Makiras/issue-attachments/raw/main/OpenXiangShan-XiangShan-issue-7499/github_evidence_bundle.zip) or browse [`Makiras/issue-attachments/OpenXiangShan-XiangShan-issue-7499`](https://github.com/Makiras/issue-attachments/tree/main/OpenXiangShan-XiangShan-issue-7499).

### Additional context

- **Suggested fix direction**: Gate `MainBtbAlignBank.scala:337` with `meta.rawHit` (i.e., `branch.valid && branch.bits.attribute.isConditional && meta.hit(branch.bits)` — and consider also checking `meta.attribute.isConditional` as in VBTB).
- **AI assistance disclosure**: Initial module-level UT harness generation used UCAgent (ToffeeUT). All Scala/RTL root causes, full-chip upstream/downstream wiring analysis, upstream HEAD verification (`b16357d26a84`), and waveform traces were manually audited and verified before preparing this report.
