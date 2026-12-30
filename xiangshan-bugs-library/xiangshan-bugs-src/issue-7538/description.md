### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch. 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report. （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy. （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用) 并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue. （可选）我计划提交 PR 解决此问题。

*Prepared with AI assistance (OpenCode / deepseek-flash); I manually reviewed and verified the analysis, waveforms, and reproduction results.*

### Branch

`kunminghu-v2` (tested on `b9764a813920b83b3e93794ea1b592835b3adad9`, 2026-12-25).

### Describe the bug

Official ACT4 (`riscv/riscv-arch-test` `act4`, commit `5cea4c08876c1844c827a878987c8d2f8b8cd305`) has two `Sscofpmf` failures caused by HPM event/CSR visibility:

- `priv/Sscofpmf/Sscofpmf_Sm_inhibit_lo-00`
  - `mhpmevent11` selects event 55 (`rob_commitInstrLoad`) with `MINH=0`; the test executes `lw` and immediately reads `mhpmcounter11`.
  - Expected: `mhpmcounter11` includes the committed load (ACT4 expects `1`); DUT reads `0`. The counter only starts incrementing a few cycles after the load commits.
- `priv/Sscofpmf/Sscofpmf_Sm_overflow-00`
  - `mhpmevent11` selects event 55; `mhpmcounter11` is preset to all ones so the next counted event overflows and hardware must set `mhpmevent11.OF` (bit 63). The test executes `lw` and immediately reads `mhpmevent11`.
  - Expected: `0x8000000000000000` (OF=1); DUT reads `0`. The overflow eventually happens, but too late to be observed by the CSR read.

There are two related causes:

1. **HPM events reach `mhpmcounter` through a 12-cycle register pipeline.** For `Sscofpmf_Sm_inhibit_lo-00`, waveform timestamps show:
   - `lw` commits at cycle 7541;
   - event 55 pulse at cycle 7546;
   - `csrr mhpmcounter11` actually reads at cycle 7547 (sees 0) and commits at cycle 7550;
   - `mhpmcounters_11.perf_value` arrives at cycle 7552;
   - `mhpmcounters_11.rdata` changes 0 -> 1 at cycle 7553.

   The path includes `RegNext`/`generatePerfEvent` stages through ROB/`HardwarePerfMonitor` (`utility/src/main/scala/utility/HardwarePerfMonitor.scala:35-58`) and the counter update/overflow latch in `MachineLevel.scala:375-390,203-211`. The ACT4 `config/cores/xiangshan/ci.yaml` comment also notes this residual latency after #6852 added the HPM counters to `CSROoORead.waitForwardInOrderCsrReadList`.

2. **`mhpmevent3..31` is not ordered with older instructions on reads.** `CSROoORead.waitForwardInOrderCsrReadList` (`src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala:10-44`) contains `mhpmcounter3..31` and `hpmcounter3..31` (from #6852) but not `mhpmevent3..31`; `Rename.scala:290-307` therefore allows a read-only `csrr mhpmeventN` to execute early. In `Sscofpmf_Sm_overflow-00`:
   - `mhpmevent11` is actually read at cycle 7521 (returns OF=0), **59 cycles before** the counted `lw` commits at cycle 7580;
   - `lw` and `csrr mhpmevent11` commit in the same commit group at cycle 7580;
   - event 55 = 2 at cycle 7585, `perf_value` at cycle 7591, counter wrap/OF 0->1/LCOFIP at cycle 7592 (too late for the CSR read).

Relevant spec text (Vol I §6.1.1 CSR Access Ordering): a CSR access must be performed after older instructions whose behavior modifies/is modified by that CSR state, and an explicit CSR read returns the CSR state after those older instructions. ACT4's official `config/cores/xiangshan/ci.yaml` lists both cases as known failures under `norm:csr_access_order`; #6852 fixed `instret`/`cycle` ordering but not the residual HPM event pipeline latency / `mhpmevent` read ordering.

### Expected behavior

- A `csrr mhpmcounterN` immediately after an instruction counting a defined event must observe that older instruction's contribution (or at minimum wait until the event update is architecturally visible before performing the read).
- A `csrr mhpmeventN` immediately after an older instruction that may set that event's OF bit must not be performed before the older instruction; it must return the updated OF state.
- Both `Sscofpmf_Sm_inhibit_lo-00` and `Sscofpmf_Sm_overflow-00` should pass, matching the ACT4/Sail reference results.

### Environment

- Hardware
  - Memory (GB): 1024
  - Storage (GB): 900 (NFS workspace)
- Software
  - Operating system: Linux `open07` 7.0.0-44-generic x86_64 (Ubuntu 24.04)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0`
  - clang version: `Ubuntu clang version 22.1.8`
  - java version: `openjdk version "21.0.2" 2024-01-16`
  - verilator version: `Verilator 5.052 2026-09-05 rev v5.052`
- Repo
  - XiangShan commit id: `b9764a813920b83b3e93794ea1b592835b3adad9` (`kunminghu-v2`)
  - NEMU commit id (if difftest failed with NEMU): `940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401` (`riscv64-xs-kmhv2-ref_defconfig`, difftest enabled; note NEMU also matches DUT on these ACT4 self-check failures)
  - SPIKE commit id: official ACT4 Spike result passes both tests
- Build & Run
  - Build command: `NOOP_HOME=~/act4-xs/src/XiangShan make emu CONFIG=KunminghuV2Config EMU_THREADS=0 EMU_TRACE=fst CXX=clang++ LINK=clang++ -j128`
  - Run command: `emu -i Sscofpmf_Sm_overflow-00.elf --diff riscv64-nemu-interpreter-so -C 20000000`

### To Reproduce

Official ACT4 ELF/source/disassembly/bin/repro script and full logs (public static files, direct links):

- `Sscofpmf_Sm_inhibit_lo-00`:
  - [source.S.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_inhibit_lo-00/source.S.gz)
  - [program.elf.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_inhibit_lo-00/program.elf.gz)
  - [program.bin.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_inhibit_lo-00/program.bin.gz)
  - [repro.sh](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_inhibit_lo-00/repro.sh)
  - [wave report](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/reports/Sscofpmf_Sm_inhibit_lo-00_counters.txt)
- `Sscofpmf_Sm_overflow-00`:
  - [source.S.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_overflow-00/source.S.gz)
  - [program.elf.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_overflow-00/program.elf.gz)
  - [program.bin.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_overflow-00/program.bin.gz)
  - [repro.sh](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Sscofpmf__Sscofpmf_Sm_overflow-00/repro.sh)
  - [wave report](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/reports/Sscofpmf_Sm_overflow-00_deep.txt)

The self-check failures are:

```text
Sscofpmf_Sm_inhibit_lo-00:
  cp: cp_minh_inhibits_mmode; Instruction: 0xb0b02373 (csrr mhpmcounter11)
  Bad Value: 0x0000000000000000    Expected: 0x0000000000000001

Sscofpmf_Sm_overflow-00:
  cp: cp_of_set_on_overflow; Instruction: 0x32b026f3 (csrr mhpmevent11)
  Bad Value: 0x0000000000000000    Expected: 0x8000000000000000
```

The ELF SHA-256 values are:
- `priv/Sscofpmf/Sscofpmf_Sm_inhibit_lo-00.elf`: see `repro.sh`
- `priv/Sscofpmf/Sscofpmf_Sm_overflow-00.elf`: `ce90d2b1de15f1e9c72a8cb44363a2d4be1952a4b9b3ff1978a4b9180c1a6b3a`

### Additional context

- Full analysis and evidence index: [ACT4 analysis JSON](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/act4-analysis.json) (category `sscofpmf`, 2 cases).
- ACT4 official `config/cores/xiangshan/ci.yaml:30-38` already lists these two cases as known XiangShan failures with `norm:csr_access_order` and references #6852; this report is for the residual issue after the #6852 ordering fix (`mhpmevent` still not in `waitForwardInOrderCsrReadList`, and HPM event updates still take 12 cycles after commit).
- Waveform timestamps above are from FST captures on the same KMHv2 RTL commit; raw FST files stay on the capture host, reports/manifest are public at [wave/REPORT.md](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/REPORT.md).
