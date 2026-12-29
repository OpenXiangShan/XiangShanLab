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

The comment in [`Sbuffer.scala:345-349`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala#L345-L349) states the intended rule (`// insert and merge: cohCount=0; every cycle cohCount+=1`), and the merge path assigns `cohCount(entryIdx) := 0.U` ([`Sbuffer.scala:529-550`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala#L529-L550)).

However, a separate `when` block later in the same module ([`Sbuffer.scala:898-903`](https://github.com/OpenXiangShan/XiangShan/blob/b16357d26a84/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala#L898-L903)) unconditionally increments `cohCount(i)` whenever `activeMask(i) && !cohTimeOutMask(i)`:

```scala
// Sbuffer.scala:898-903 (kunminghu-v3 @ b16357d26a84)
when (activeMask(i) && !cohTimeOutMask(i)) {
  cohCount(i) := cohCount(i) + 1.U
}
```

Due to Chisel last-connect semantics, the generated RTL compiles this as `if (activeMask_0 & ~cohTimeOutMask_0) cohCount_0 <= cohCount_0 + 1; else if (merge...) cohCount_0 <= 0;` — completely inverting the priority:
1. **Before timeout (`!cohTimeOutMask`)**: a same-slot merge **never resets `cohCount`**, causing premature coherence-timeout eviction.
2. **After timeout (`cohTimeOutMask == 1`)**: the increment branch stops matching, so a late merge falls through to the `else if` branch and **resets `cohCount` back to `0`**, retracting `cohTimeOutMask`.

#### Waveform evidence

- **Trigger (`t=111`)**: With `io_csrCtrl_sbufferTimeout = 4`, an initial store allocates slot 0 (`addr = 0xc10000`, `t=105`, `cohCount_0 = 0`) and counts `1 -> 2` (`t=107..109`). At **`t=111`**, a same-line merge arrives (`io_in_req_0_valid = 1, mergeMask_0_0 = 1`), yet `cohCount_0` increments `2 -> 3` instead of resetting to `0`, asserting `cohTimeOutMask_0 = 1` at `t=115` and firing `io_dcache_req_valid = 1` 3 cycles early (`t=117` instead of `t=123`).

![Waveform plot (Issue #7501)](https://raw.githubusercontent.com/Makiras/issue-attachments/main/OpenXiangShan-XiangShan-issue-7501/waveform_plot.png)

<details>
<summary>Decoded Verilator FST cycle-by-cycle waveform trace (15 sampled clock cycles)</summary>

| t | `clock` | `io_csrCtrl_sbufferTimeout` | `io_in_req_0_valid` | `io_in_req_0_bits_addr` | `Sbuffer.stateVec_0_state_valid` | `Sbuffer.mergeMask_0_0` | `Sbuffer.cohCount_0` | `Sbuffer.cohTimeOutMask_0` | `io_dcache_req_valid` | `io_dcache_req_bits_addr` | Note |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 99 | `1` | `0x000000` | `0` | `0x000000000000` | `0` | `0` | `0x000000` | `0` | `0` | `0x000000c00000` |  |
| 101 | `1` | `0x000000` | `0` | `0x000000000000` | `0` | `0` | `0x000000` | `0` | `0` | `0x000000c00000` |  |
| 103 | `1` | `0x000000` | `0` | `0x000000000000` | `0` | `0` | `0x000000` | `0` | `0` | `0x000000c00000` |  |
| 105 | `1` | `0x000004` | `1` | `0x000000c10000` | `1` | `1` | `0x000000` | `0` | `0` | `0x000000c00000` |  |
| 107 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `1` | `0x000001` | `0` | `0` | `0x000000c00000` |  |
| 109 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `1` | `0x000002` | `0` | `0` | `0x000000c00000` |  |
| **111** | `1` | `0x000004` | `1` | `0x000000c10000` | `1` | `1` | `0x000003` | `0` | `0` | `0x000000c00000` | **TRIGGER: merge at timeout=4 increments cohCount_0 (2->3) instead of resetting to 0** |
| 113 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `1` | `0x000004` | `0` | `0` | `0x000000c00000` |  |
| 115 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `1` | `0x000005` | `1` | `0` | `0x000000c00000` |  |
| 117 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `1` | `1` | `0x000000c10000` |  |
| 119 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `0` | `1` | `0x000000c10000` |  |
| 121 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `0` | `1` | `0x000000c10000` |  |
| 123 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `0` | `1` | `0x000000c10000` |  |
| 125 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `0` | `1` | `0x000000c10000` |  |
| 127 | `1` | `0x000004` | `0` | `0x000000c10000` | `1` | `0` | `0x000005` | `0` | `1` | `0x000000c10000` |  |

</details>

#### Full-chip reachability & impact

CSR `smblockctl.SBUFFER_TIMEOUT` (`CSRCustom.scala:111, 141-143`) directly drives `io.csrCtrl.sbufferTimeout`. Under continuous streaming stores merging into a hot cacheline, the slot fails to reset its timeout counter on merges and evicts prematurely, degrading write-combining efficiency; conversely, a late merge after timeout unexpectedly clears `cohTimeOutMask`.

### Expected behavior

A same-slot insert or merge before timeout should take priority over the per-cycle increment and reset `cohCount(i)` to `0` (restarting the `sbufferTimeout` window); the priority between timeout-hold and post-timeout merge should be expressed explicitly in a single `when / .elsewhen` structure.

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

1. Extract `Sbuffer` from `DefaultConfig` RTL on `kunminghu-v3`.
2. Set `io_csrCtrl_sbufferTimeout = 4` and allocate slot 0 with a store to `0xc10000` (`t=105`).
3. Wait 2 idle cycles (`cohCount_0 = 2`), then issue a merging store to the same cacheline `0xc10000` (`t=111`).
4. Observe `cohCount_0` become `3` (expected `0`) and `io_dcache_req_valid` assert 3 cycles early (`t=117`).

**Attachments (`.fst` waveform, `.gtkw`, PNG & logs)**: Download [`github_evidence_bundle.zip`](https://github.com/Makiras/issue-attachments/raw/main/OpenXiangShan-XiangShan-issue-7501/github_evidence_bundle.zip) or browse [`Makiras/issue-attachments/OpenXiangShan-XiangShan-issue-7501`](https://github.com/Makiras/issue-attachments/tree/main/OpenXiangShan-XiangShan-issue-7501).

### Additional context

- **Suggested fix direction**: Consolidate the `cohCount(i)` reset (insert/merge) and increment (`activeMask(i) && !cohTimeOutMask(i)`) into a single explicit `when / .elsewhen` block in `Sbuffer.scala` so last-connect cannot silently override the merge reset.
- **AI assistance disclosure**: Initial module-level UT harness generation used UCAgent (ToffeeUT). All Scala/RTL root causes, full-chip upstream/downstream wiring analysis, upstream HEAD verification (`b16357d26a84`), and waveform traces were manually audited and verified before preparing this report.
