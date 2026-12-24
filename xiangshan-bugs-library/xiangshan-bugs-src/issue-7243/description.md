### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [ ] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

On `kunminghu-v3`, `vsetvl` is decoded with `blockBack = false` and `noSpec = false` (`DecodeChannels.scala`), while `Backend.scala` latches the `vtype` computed by `VSetUnit` into a single global register `vsetvlVType` that carries no `robIdx` tag and no flush qualification.

When a younger `vsetvl` executes in `VSetUnit` before an older `vsetvl` commits, the younger instruction overwrites `vsetvlVType`. When the older `vsetvl` later commits (`hasVsetvl = true`), `Backend.scala` writes the overwritten `vsetvlVType` into the architectural `vtype` CSR (and updates `VTypeGen`'s `vtypeArch`/`vtypeSpec` with it) instead of the older `vsetvl`'s own result.

In `trigger.S`:
- Older committing instruction (`0x800011e4`): `vsetvl s7, s7, s7` with source `s7 = 0x213cffaa3c831bb4` (non-zero reserved bits -> illegal `vtype`, expected `vtype = 0x8000000000000000` with `vill = 1`, and both `vl` and `rd` (`s7`) set to `0`).
- Younger out-of-order instruction (`0x80001210`): `vsetvl ra, t0, a4` with `a4 = 0x0` (legal `e8, m1` -> `vtype = 0x0000000000000000`).
- Before `0x800011e4` reaches commit, `0x80001210` executes in `VSetUnit` and overwrites `vsetvlVType` with `0x0`, causing `0x800011e4` to commit `vtype = 0x0000000000000000` (`vill = 0`) instead of `0x8000000000000000` (`vill = 1`).

Key DiffTest mismatch:

```text
[31] commit pc 00000000800011e4 inst 817bfbd7 wen 1 dst 23 data 0000000000000000 idx 00c vsetvl  s7, s7, s7 <--
  vtype different at pc = 0xfffe113357a9d51c, right = 0x8000000000000000, wrong = 0x0000000000000000
Core 0: ABORT at pc = 0xfffe113357a9d51c
Core-0 instrCnt = 657, cycleCnt = 9273, IPC = 0.070851
```

### Expected behavior

Per the RISC-V Vector 1.0 specification (Section 6, Configuration-Setting Instructions), committing `vsetvl s7, s7, s7` with input `rs2 = s7 = 0x213cffaa3c831bb4` (non-zero reserved upper bits) must set `vtype = 0x8000000000000000` (`vill = 1`, lower bits zeroed) and set both `vl` and `rd` (`s7`) to `0`. Younger instructions after `vsetvl` must not corrupt the committing `vsetvl`'s `vtype`.

Both NEMU and Spike expect `vtype = 0x8000000000000000`, `vl = 0`, and `s7 = 0` at `0x800011e4`.

### Environment

- Hardware
  - CPU: AMD Ryzen 9 9950X 16-Core Processor (32 threads)
  - Memory (GB): 123 GiB
- Software
  - Operating system: Ubuntu 24.04.4 LTS (Linux 6.8.0-149-generic)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - RISC-V GCC version: `riscv64-unknown-elf-gcc 13.2.0`
  - java version: `openjdk version "21.0.11" 2026-04-21`
  - mill version: `0.12.17` (RTL generation)
  - verilator version: `Verilator 5.048 2026-04-26 rev v5.048`
- Repo
  - XiangShan commit id: `6053167b3e76004d7ebf69cdce7eca906e0e73e0`
  - NEMU / ready-to-run submodule commit id: `86874aec87c2528a17bb45de431bed7d4e9ab9ce` (`ready-to-run/riscv64-nemu-interpreter-so`)
  - difftest submodule commit id: `931bfe8edea4b5d1c5742347540d812066bbc7ec`
  - SPIKE: used as offline golden reference (`--isa=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs_zicbom_zicboz_zicbop --priv=msu`)
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NUM_CORES=1 WITH_CHISELDB=0 WITH_CONSTANTIN=0 EMU_TRACE=0 EMU_THREADS=0`
  - Run command: `./build/emu -i code.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`

### To Reproduce

Key instructions in `trigger.S`:

```asm
main:
label_0:
    fcvt.lu.d a4, fs7, dyn      # a4 <- 0 (legal vtype: e8, m1, tu, mu)
    vse64.v v18, (a4)           # older vector store preceding vsetvl
    vsetvl s7, s7, s7           # 0x800011e4: older vsetvl (input s7 has reserved bits -> vill=1, vl=0)
    ...
label_2:
    ...
    vsetvl ra, t0, a4           # 0x80001210: younger vsetvl (a4=0 -> vill=0) executes OoO and overwrites vsetvlVType
```


### Additional context

#### Root cause

1. `vsetvl` sets `flushPipe = true` but leaves `blockBack = false` and `noSpec = false`

`VsetDecoder.scala` marks `flushPipe := isVSETVL`, while `DecodeChannels.scala` hardcodes `uop.noSpec := false.B` and `uop.blockBack := false.B` for all `vset*` uops:

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VsetDecoder.scala#L129-L130

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala#L496-L498

Because `blockBackward` is `false`, dispatch does not stall behind an in-flight `vsetvl`; `flushPipe` only flushes younger instructions when the older `vsetvl` commits. Therefore, a younger `vsetvl` is freely dispatched and issued out of order before the older `vsetvl` reaches ROB head.

2. `VSetUnit` emits `io.vtype` for every executing `vsetvl` without `robIdx` or flush gating

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala#L165-L166

3. `Backend.scala` stores `vsetvl`'s result in a single untagged register `vsetvlVType`

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/Backend.scala#L546-L553

Both `VTypeBuffer.scala` and `VTypeGen.scala` assume that at most one `vsetvl` can execute before committing (`// because vsetvl flush pipe, there is only one vset instruction when vsetvl is committed`):

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/rob/VTypeBuffer.scala#L334-L336

https://github.com/OpenXiangShan/XiangShan/blob/6053167b3e76004d7ebf69cdce7eca906e0e73e0/src/main/scala/xiangshan/backend/decode/VTypeGen.scala#L126-L142

The untagged global `vsetvlVType` path originated in `7e4f0b19` (#2875), became a `RegEnable` latch in `f8ca900c`, and was exposed when `29f48d8a` (`feat(vector): new vector initial commit`) decoded `vsetvl` with `blockBack := false.B` in the rewritten decoder (before this, `VecDecoder` set `blockBack = T` for `VSETVL`).
