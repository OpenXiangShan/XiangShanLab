### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

nanhu

### Describe the bug


**HuanCun L3 accepts a `GrantData` beat with `corrupt=1, denied=0` and returns its bytes to the client with `corrupt=0, denied=0`.** This happens on the first read and again on a cache hit without a new refill. We consider this an RTL data-integrity defect because L3 presents the original data as valid without correcting it or obtaining a trustworthy replacement.

We reproduced the loss on the first read both in standalone HuanCun and in a single-core Nanhu V2 simulation using the upstream core sources without in-core probes. The standalone test also reproduced the loss on a subsequent cache hit.

#### Component evidence

The [Nanhu V2 source tree at `997cd5b3`](https://github.com/OpenXiangShan/XiangShan/tree/997cd5b35cfbd26586674aa553d0f04b27914cb2) pins [HuanCun `65ef0773`](https://github.com/OpenXiangShan/HuanCun/commit/65ef077373ecf398b4cecdea06b65ef9b8d79044). We reproduced the behavior on that HuanCun revision with only a test patch. The test client sends two `Get` requests for block `0x123455d40`. The memory marks only beat 0 of the first refill.

| Component cycle | D-channel handshake (`valid && ready`) | Refill / beat | `corrupt` | `denied` |
| --- | --- | --- | --- | --- |
| 65786 | Memory → L3, `GrantData` | 3 / 0 | 1 | 0 |
| 65792 | L3 → client, first `AccessAckData` | 3 / 0 | 0 | 0 |
| 65841 | L3 → client, second `AccessAckData`, zero new refills | 3 / 0 | 0 | 0 |

The test issues one `Get` at a time. Each (refill, beat) pair has a distinct payload in this run. The checker identifies the refill by payload and the beat by response order. Refill 3 is a testbench identifier. See `attachments/huancun-unit-test/expected/baseline-nanhu-l3.json`, scenario `stored then hit: corrupted first beat`.

#### Cause

The [Nanhu channel design](https://docs.xiangshan.cc/projects/design/zh-cn/nanhu/huancun/channels/#sinkd) describes the two destinations of a refill. The pinned RTL explains both observations.

1. **Refill input.** [SinkD.scala, lines 65–87](https://github.com/OpenXiangShan/HuanCun/blob/65ef077373ecf398b4cecdea06b65ef9b8d79044/src/main/scala/huancun/SinkD.scala#L65-L87) forwards `denied` to the MSHR and copies the data bytes. Although the incoming flag is high, `io.bs_wdata.corrupt := false.B` clears it on the internal write bundle that also feeds the bypass.
2. **First response.** [SourceD.scala, lines 153–162](https://github.com/OpenXiangShan/HuanCun/blob/65ef077373ecf398b4cecdea06b65ef9b8d79044/src/main/scala/huancun/SourceD.scala#L153-L162) selects the bypass queue's data but computes `s2_d.bits.corrupt := s2_d.bits.denied`. Propagating the flag into the buffer alone would leave this response unchanged.
3. **Later hit.** [DataStorage](https://github.com/OpenXiangShan/HuanCun/blob/65ef077373ecf398b4cecdea06b65ef9b8d79044/src/main/scala/huancun/DataStorage.scala#L94-L130) stores the bytes without the incoming flag. [Its read path](https://github.com/OpenXiangShan/HuanCun/blob/65ef077373ecf398b4cecdea06b65ef9b8d79044/src/main/scala/huancun/DataStorage.scala#L245-L299) derives the flag from local ECC. With `dataECC=None` the error output is zero, so [SourceD stage 3](https://github.com/OpenXiangShan/HuanCun/blob/65ef077373ecf398b4cecdea06b65ef9b8d79044/src/main/scala/huancun/SourceD.scala#L217-L236) has no record of the original error.

In the local whole-chip build, the L3 D-channel input queue in `Slice_4.sv` receives `io_out_d_bits_corrupt`, but the generated RTL marks `io_deq_bits_corrupt` as `/* unused */`. This matches the lack of a consumer in `SinkD`.

Figure 1 illustrates both propagation paths and the corresponding
observations from the standalone component test.

<img width="2240" height="3120" alt="huancun-refill-corrupt-en" src="https://github.com/user-attachments/assets/c03ef9e1-7201-4def-bd58-74f29b19f2c5" />
**Figure 1. Loss of the TileLink corrupt flag in HuanCun L3 during refill bypass and subsequent cache hits.**

The diagram combines RTL source analysis with observations from the
`nanhu-l3` component test on HuanCun commit `65ef0773`.
Cycle numbers refer to the standalone component simulation.

### Expected behavior

For a successful read returning the original, unrecovered beat, we expect `corrupt=1` on that beat on both paths. A clean refetch or successful correction could justify returning valid data.

[TileLink 1.8.1 §4.4](https://www.starfivetech.com/uploads/tilelink_spec_1.8.1.pdf#page=25) defines corruption per beat. An unmarked beat carries valid data. For [GrantData, Table 39](https://www.starfivetech.com/uploads/tilelink_spec_1.8.1.pdf#page=79), `denied=1` implies `corrupt=1`. A granted beat can independently carry `corrupt=1`. [AccessAckData, Table 20](https://www.starfivetech.com/uploads/tilelink_spec_1.8.1.pdf#page=52) also carries beat-level status. We derive the expectation from the meaning of an unmarked beat. These clauses prescribe no specific cache recovery circuit. System-level error reporting is outside their scope.

**Could the maintainers confirm how Nanhu V2 should handle this input?** If the platform excludes flagged cacheable refills or guarantees recovery elsewhere, please point us to that contract. Otherwise, should HuanCun preserve the per-beat status or discard and refetch the affected data?

### Environment


- **Official baseline** — `OpenXiangShan/XiangShan`, `nanhu`, `997cd5b35cfbd26586674aa553d0f04b27914cb2` (branch head checked 2026-12-13).
- **Standalone reproduction** — HuanCun `65ef077373ecf398b4cecdea06b65ef9b8d79044`, Mill 0.11.1, Temurin 17.0.16+8, Scala 2.13.15, Chisel 7.0.0, firtool 1.128.0, ScalaTest 3.2.19, Verilator 5.048. The `nanhu-l3` profile uses [single-core DefaultConfig L3 parameters](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/top/Configs.scala#L260-L320), non-inclusive, 4 banks, 4096 sets per bank, 6 ways, 64 B lines, 32 B beats, `sramClkDivBy2=true` and `dataECC=None`.
- **Whole-chip rerun on 2026-12-13** — Single-core `DefaultConfig`, Mill 0.12.15, firtool 1.135.0, Verilator 5.048 and NEMU. The local build matched XiangShan `src` at `997cd5b3`, Difftest `src` at `4a528c6c` and HuanCun `src/main/scala` at `65ef0773`. We used no in-core probes. External firtool annotations retained 84 native signals for waveform analysis. Of 1,857 generated RTL files, only the testbench memory model `AXI4RAM.sv` outside `XSTop` differed between the frozen build and the test copy.
- **Host and tools** — AMD EPYC 9334, 251 GiB RAM, 1.8 TiB filesystem, Ubuntu 24.04, GCC 13.3.0, Clang 19.1.1. See `attachments/bug-report/` for source comparisons, NEMU digest and recorded build/run commands.

### To Reproduce

Extract `huancun-corrupt-propagation-repro.zip`. Start in the directory containing `attachments/` with JDK 17, Mill 0.11.1 and Verilator on `PATH`. This component test requires no XiangShan build or private analysis tools.

```bash
TEST="$PWD/attachments/huancun-unit-test"
git clone https://github.com/OpenXiangShan/HuanCun.git huancun-repro
cd huancun-repro
git checkout 65ef077373ecf398b4cecdea06b65ef9b8d79044
make init
git apply "$TEST/patches/0001-test-add-corrupt-refill-propagation-reproducer.patch"
git diff --exit-code HEAD -- src/main/scala
mkdir -p repro-results-baseline
HC_CORRUPT_RESULT="$PWD/repro-results-baseline" mill --no-server HuanCun.test.testOnly huancun.corrupt.CorruptPropagationSpec
```

The baseline test exits with code 1. Check that both profiles complete and that the JSON reports the failures below. A build error alone does not reproduce the problem.

| Scenario | `small` | `nanhu-l3` |
| --- | --- | --- |
| Clean refill followed by a hit | PASS | PASS |
| Refill bypass, first / last beat marked separately | FAIL / FAIL | FAIL / FAIL |
| Refill then hit, first / last beat marked separately | FAIL / FAIL | FAIL / FAIL |

We repeated the baseline and optional patch runs on 2026-12-13. All four JSON files matched `attachments/huancun-unit-test/expected/` byte for byte. The test uses an explicit handshake checker with TileLink monitors disabled. See `commands.txt` for the comparison run.

#### Attachments

- `huancun-corrupt-propagation-repro.zip` contains the component tests, patches, logs, results and whole-chip evidence. The workload is in `attachments/wholechip/program/` (`src/main.c`, `src/body.S`, `program.bin` and `program.elf`). The whole-chip scripts record our local environment and depend on local paths and tools. The included README explains how to inspect the waveforms independently.
- `wc-control-run.fst.zip`, `wc-data-slverr-r2-run.fst.zip` and `wc-fetch-slverr-r2-run.fst.zip` contain the original waveforms. See `attachments/wholechip/evidence/fst-sha256.txt`.

[huancun-corrupt-propagation-repro.zip](https://github.com/user-attachments/files/36278911/huancun-corrupt-propagation-repro.zip)

[wc-control-run.fst.zip](https://github.com/user-attachments/files/36278917/wc-control-run.fst.zip)

[wc-data-slverr-r2-run.fst.zip](https://github.com/user-attachments/files/36278923/wc-data-slverr-r2-run.fst.zip)

[wc-fetch-slverr-r2-run.fst.zip](https://github.com/user-attachments/files/36278924/wc-fetch-slverr-r2-run.fst.zip)

### Additional context

#### Nanhu V2 whole-chip observations without in-core probes

All three runs used the same fixed program, seed (`491269120`) and NEMU reference. They ran without mutation or fuzzing feedback. The L3 result can be checked directly at the D-channel handshakes in the FSTs. We used offline dynamic instruction tracking to identify the consumers of the load result.

In each injection run the testbench changed only the AXI response on beat 0 of one cold read to `SLVERR`. The data bits stayed unchanged. [TLToAXI4](https://github.com/OpenXiangShan/rocket-chip/blob/0f09d1ab77adf6e57d42ef9b6ab1cb7c4cc8c654/src/main/scala/tilelink/ToAXI4.scala#L224-L234) mapped the response to `corrupt=1, denied=0`. Both L3 interfaces carried `GrantData`. The table gives FST timestamps in half cycles, sampled before the rising edge. `denied` stayed low.

| Read | L3 input, `corrupt=1` | L3 output, `corrupt=0` | CPU observation |
| --- | --- | --- | --- |
| Data, `0x80005000` | 17713 | 17721 | `ld` at `0x80001014` wrote `0xcafebabe13370042` to `p28` at 17755. Dependent `add` and `xor` used it at 17759 and 17761. All three committed. |
| Fetch, `0x80002000` | 17991 | 17999 | `m_corrupt` and `accessFault` were low for this fetch. All four instructions committed. |

The control and both injection runs each completed 125 instructions in 9,076 cycles and ended in `HIT GOOD TRAP` with no Difftest mismatch. The sampled BEU error inputs, accrued bits and interrupt output stayed low over 9,080 post-reset rising edges per run. Under `attachments/wholechip/`, `evidence/wholechip-hops.csv` lists the sampled transfers, `evidence/cpu-use.json` lists commits and operand uses, and `error-report/SUMMARY.txt` summarizes the monitored error signals.

These runs show CPU use of data from a flagged transfer. They do not demonstrate an incorrect numerical result or a missed mandatory exception. [RISC-V Privileged ISA 1.13](https://docs.riscv.org/reference/isa/v20240411/priv/machine.html) defines exception 19, but we have not established a Nanhu V2 rule mapping this external response to a specific trap. The later hit was tested at component level only.

#### Design intent and related versions

[ICacheMainPipe.scala, lines 824–829](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala#L824-L829) uses `m_corrupt` in the access-fault condition. Its comment concerns duplicate BEU reporting. We found no explanation in [the ECC change](https://github.com/OpenXiangShan/HuanCun/commit/2ce960ef8079d842917d25a93dea5b9eecfd6631) for discarding downstream status.

[Nanhu V3 `abc1c7c1`](https://github.com/OpenXiangShan-Nanhu/Nanhu-V3/blob/abc1c7c1f40177a058100557f6959b8d4a6a35c5/src/main/scala/top/Top.scala#L54-L59) uses a different HuanCun fork, `Siudya/huancun` at `aa8b14e9`. [SinkD](https://github.com/Siudya/huancun/blob/aa8b14e9ad5a5cab9038fa1f81048d3ad00757c6/src/main/scala/huancun/SinkD.scala#L82-L86) and [SourceD](https://github.com/Siudya/huancun/blob/aa8b14e9ad5a5cab9038fa1f81048d3ad00757c6/src/main/scala/huancun/SourceD.scala#L160-L162) have the same bypass logic. We expect the same loss if a flagged, granted beat takes this path. V3 simulation is `NOT_TESTED`.

For completeness, [Kunminghu V2 at `f2145ad6`](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/top/Configs.scala#L346-L375) can use the same HuanCun revision without CHI. The CHI configuration uses OpenLLC. This is a source observation only.

#### Optional reference patch

Patch `0002` preserves the flag through refill, bypass and storage separately from ECC reporting. All 10 targeted scenarios passed. It also changes stage 4 Put-merge writeback in `SourceD`, which these tests do not cover. The `SinkC` ReleaseData and `SourceA` Put paths are unchanged and untested. We have not tested denied responses, enabled data ECC, inclusive mode or the patched whole chip.

In the existing suite, `AllocatorTest` and `DSTest` passed on both revisions. `AcquireTester`, `tlctest.RandomTester` and `tlctest.DirConflictTester` failed on both at cycle 40 with `L2 Release should always hit`.

*AI assistance. ZCode (GLM-5.4) assisted with the report, tests, reference patch and scripts. OpenAI Codex helped revise the report, prepare diagrams and attachments, review evidence and rerun the component and whole-chip tests. The submitter credits GPT 6.3 astra for the final draft of the Issue report.*
