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

This is a **DiffTest event-ordering/synchronization defect**, not an ISA violation in the STIP generation path.

Official ACT4 `priv/Zawrs/Zawrs_S-00` fails with a DiffTest abort at the wait loop polling `sip.STIP`:

- DUT `csrr sip` reads 0 (PC `0x8000141c`, commit trace cycle 30103).
- NEMU REF executes the same CSR read after receiving a synchronized `platform_irp_stip = 1` and reads `0x20`.
- DiffTest aborts on the register/state mismatch.

Cycle-level evidence from the captured FST (`Zawrs_S-00` / `Zawrs_S-00_detail.txt`):

- `stimecmp = 0x12a`; `sstcIRGen.i_stime_bits` reaches `0x12a` at cycle 30103.
- DUT's `csrr sip` actual CSR sample occurs at cycle 30100, before `time >= stimecmp`; `sstcIRGen.o_STIP` rises `0 -> 1` at cycle 30105 (registered output, 2 cycles after `time` reaches the compare value). Vol II §12.1.12 only requires STIP to be reflected eventually, not immediately, so the DUT behavior is legal.
- In the RTL, `NewCSR.scala:1696` instantiates `DifftestModule(new DiffNonRegInterruptPendingEvent)` with the default `delay = 0`. The endpoint delivers the STIP update to REF at cycle 30106.
- `Rob.scala:1588` instantiates `DiffInstrCommit(diffMaxPhyRegs, delay = 3, ...)`. The commit event for the `csrr sip` at PC `0x8000141c` (cycle 30103) reaches REF at cycle 30107 -- one cycle **after** the STIP update.
- Therefore REF updates `platform_irp_stip=1` (NEMU `get_mip()`/`get_sip()` merges `cpu.non_reg_interrupt_pending.platform_irp_stip`), then executes the older `csrr sip` and returns `0x20`; DUT sampled it before the STIP transition and returned 0.

The same root cause can affect other `DiffNonRegInterruptPendingEvent` sources (platform IRP changes, AIA pending changes, LCOFIP) whenever one changes around an older CSR/instruction commit.

### Expected behavior

- The non-register interrupt pending event must not be delivered to REF before an older instruction commit event that was generated/sampled earlier in architectural order. Align the event delay/pipeline (e.g. account for the `DiffInstrCommit` delay or otherwise order the event relative to the commit stream), so REF sees STIP changes at the same architectural point as the DUT.
- `priv/Zawrs/Zawrs_S-00` completes without a false DiffTest abort (DUT read 0 according to its sample time; spike/self-check pass).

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
  - difftest submodule commit: `9c8bd2b004ffeb1dd914fd204191ad11bf132a08`
  - NEMU commit id (if difftest failed with NEMU): `940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401` (`riscv64-xs-kmhv2-ref_defconfig`)
  - SPIKE commit id: official ACT4 Spike result passes `Zawrs_S-00`
- Build & Run
  - Build command: `NOOP_HOME=~/act4-xs/src/XiangShan make emu CONFIG=KunminghuV2Config EMU_THREADS=0 EMU_TRACE=fst CXX=clang++ LINK=clang++ -j128`
  - Run command: `emu -i Zawrs_S-00.elf --diff riscv64-nemu-interpreter-so -C 20000000`

### To Reproduce

Official ACT4 test case files (public static artifacts):

- [source.S.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Zawrs__Zawrs_S-00/source.S.gz)
- [disasm.txt.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Zawrs__Zawrs_S-00/disasm.txt.gz)
- [program.elf.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Zawrs__Zawrs_S-00/program.elf.gz)
- [program.bin.gz](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Zawrs__Zawrs_S-00/program.bin.gz)
- [repro.sh](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/tests/priv__Zawrs__Zawrs_S-00/repro.sh)
- [wave report with cycle timeline](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/reports/Zawrs_S-00_detail.txt)

Run with difftest enabled; the test aborts at the first `csrr sip` mismatch. Relevant disassembly around the loop:

```text
8000140c: ...        (loop head / reload)
8000141c: 144024f3   csrr s1, sip
80001420: 0204f493   andi s1, s1, 0x20
80001424: 00049863   bnez s1, ...
...
```

ELF SHA-256: `b2f372f96caa7c8e272bd4020b9c4c1db309e44c73cd7bc11093f90477c29808` (see `repro.sh`).

### Additional context

- Waveform report confirms `sstcIRGen.o_STIP` transition at cycle 30105, `csrr sip` at 30103, and REF/commit event timing; see also [Zawrs_S-00.txt](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/reports/Zawrs_S-00.txt) and [wave/REPORT.md](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/wave/REPORT.md).
- Full analysis: [ACT4 analysis JSON](https://openxiangshan.github.io/XiangShanLab/act4-artifacts/act4-analysis.json) (category `zawrs`).
- Suggested root-cause direction: align non-register interrupt pending event delivery with `DiffInstrCommit` (`delay=3`), or update NEMU's synchronized IRP at the same architectural point as the commit that should observe it. DUT STIP generation itself complies with Vol II §12.1.12 (`eventually reflected`).
