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

## Summary

The `mip` register shows which interrupts are pending, and `sip` is the supervisor's view of `mip`. M-mode decides which interrupts belong to S-mode by setting bits in `mideleg`. The privileged spec says that only delegated interrupts are visible in `sip`. The bits of all other interrupts read as zero in `sip`, and writes to them are ignored.

SSIP, bit 1, is the supervisor software interrupt. Software raises it by writing 1 and withdraws it by writing 0. When `mideleg.SSIP` is 0, M-mode owns this interrupt, so a write to `sip` must leave `mip.SSIP` unchanged.

However, on the affected cores a write to `sip` still sets or clears `mip.SSIP` when SSIP is not delegated. Code that only has access to `sip` can therefore raise or cancel an interrupt that M-mode kept for itself.

## Affected

Branch: `yanqihu`, `#f633dc231`, latest commit;
Branch: `nanhu`, `#997cd5b35`, latest commit, Nanhu V2 with DefaultConfig;
Branch: `kunminghu`, `#533652847`, latest commit, Kunminghu V1;

### Expected behavior

Not delegated interrupts should read and write SIP.

### Environment

- Hardware
  - Memory (GB): Ubuntu 24.04
- Software
  - Operating system: Ubuntu 24.04.4 LTS (WSL2, kernel 6.18.58.1-microsoft-standard-WSL2)
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "17.0.20" 2026-07-21 (Temurin)
  - mill version: Mill Build Tool version 0.12.15
  - verilator version: Verilator 5.040 2025-08-30 rev v5.040
  - gsim version: not used
- Repo
  - XiangShan commit id:
    - yanqihu: `f633dc23114ade05a22afe9cfff151e413b15bed`
    - nanhu: `997cd5b35cfbd26586674aa553d0f04b27914cb2`
    - kunminghu: `533652847a40` (Kunminghu V1)
  - NEMU commit id (if difftest failed with NEMU): `` (not used, run with --no-diff)
  - SPIKE commit id (if difftest failed with SPIKE): `` (not used for difftest; Spike 1.1.1-dev run standalone as the reference)
- Build & Run
  - Build command:
    - yanqihu: `make init && make sim-verilog WITH_CHISELDB=0 WITH_CONSTANTIN=0 && make emu EMU_THREADS=0 WITH_CHISELDB=1 WITH_CONSTANTIN=0 CXX=clang++ LINK=clang++ -j6`
    - nanhu: the same with `CONFIG=DefaultConfig`
    - kunminghu: the same with `CONFIG=MinimalConfig`
  - Run command (if applicable): `./build/your-simulator -i sipdeleg.bin --no-diff`


### To Reproduce

## Reproduction

Both cases run in M-mode with `mideleg = 0`, so SSIP is not delegated, and with `mie = 0`, so no interrupt is taken.

| Case | Instructions | Correct behavior (Spike) | Yanqihu, Nanhu, Kunminghu V1 |
| :--- | :--- | :--- | :--- |
| Set through `sip` | `mip.SSIP` is 0; `csrs sip, t0` with `t0 = 2`; `csrr t1, mip` | The write is ignored: `mip.SSIP` stays 0 | `mip.SSIP` becomes 1 |
| Clear through `sip` | `mip.SSIP` is 1; `csrc sip, t0` with `t0 = 2`; `csrr t1, mip` | The write is ignored: `mip.SSIP` stays 1 | `mip.SSIP` becomes 0 |

[xiangshan-sip-ssip-write-not-delegated.zip](https://github.com/user-attachments/files/36150863/xiangshan-sip-ssip-write-not-delegated.zip)

### Additional context

## Potential root cause

In `src/main/scala/xiangshan/backend/fu/CSR.scala`, the masks for `sip` and `sie` are:

```scala
val sieMask = "h222".U & mideleg
val sipMask = "h222".U & mideleg
val sipWMask = "h2".U(XLEN.W) // ssip is writeable in smode
...
MaskedRegMap(Sip, mipReg.asUInt, sipWMask, MaskedRegMap.NoSideEffect, sipMask)
```

The read mask of `sip` and both masks of `sie` are limited to the delegated bits by `& mideleg`, but the write mask of `sip` is always `0x2`.

## Additional Info

I found this by our fuzzing framework. I used AI (Opus 5.5) as agent to do the dirty works: organizing the fuzzing workload and build the simulator. I also used AI for polishing my language and help me write the reproduction script so simplify reproduction process.

Since you may not maintain Nanhu v2, Kunminghu V1, and Yanqihu, feel free to label it as "bug-won't fix".
