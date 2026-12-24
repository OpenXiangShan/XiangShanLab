### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`, every CSR output signal for non-xret instructions is passed through a **3-cycle delay pipeline** (`DelayNWithValid(..., csrModOutValid, 3)`) to match the latency of pipelined `CSROoORead` instructions:

- `io.out.valid` (`CSR.scala:350-358`, `outDelayValid(3)`)
- `io.out.bits.ctrl.exceptionVec` (`CSR.scala:359-363`)
- `io.out.bits.ctrl.flushPipe` / `satpFlush` (`CSR.scala:364-365`)
- `io.out.bits.res.data` (`CSR.scala:366`)
- `io.out.bits.ctrl.robIdx`, `pdest`, `rfWen`, `isRVC`, `perfDebugInfo`, `debug_seqNum` (`CSR.scala:392-400`)

**However, `csrOut.isPerfCnt` at `CSR.scala:406` is NOT delayed by 3 cycles:**

```scala
// src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:405-406
// Todo: summerize all difftest skip condition
csrOut.isPerfCnt := io.out.valid && csrMod.io.out.bits.isPerfCnt && RegEnable(func =/= CSROpType.jmp, false.B, io.in.fire)
```

Meanwhile, inside `NewCSR` (`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1178`), `io.out.bits.isPerfCnt` is held only until the next `io.in.fire`:

```scala
io.out.bits.isPerfCnt := DataHoldBypass(addrInPerfCnt, false.B, io.in.fire)
```

Because `NewCSR` accepts a new pipelined `CSROoORead` instruction (`io.in.ready := (state === s_idle)`) before the previous instruction exits the 3-cycle `DelayNWithValid` pipeline, a younger pipelined CSR read firing 1–3 cycles later overwrites `csrMod.io.out.bits.isPerfCnt` (and `RegEnable(func =/= CSROpType.jmp, false.B, io.in.fire)`) before the older CSR instruction reaches `io.out.valid` and writes `dt_exuDebug.isPerfCnt` into the ROB (`Rob.scala:2341`).

This causes **two symmetric failures**:

1. **False negative (`difftest.skip` dropped on counter read → DiffTest abort):**
   A pipelined performance-counter read (`csrrs rd, mcycle/minstret, x0`, `isPerfCnt = true`) followed 1–3 cycles later by a pipelined non-counter read (e.g., `csrrci x0, frm, 0`, `isPerfCnt = false`) gets `csrMod.io.out.bits.isPerfCnt` overwritten to `false` before writeback, dropping `difftest.skip` (`(S)`) and aborting DiffTest.
2. **False positive (`difftest.skip` spuriously set on non-counter CSR → silent DiffTest bypass):**
   A pipelined non-counter CSR read (e.g., `csrrs t0, misa, x0`, `isPerfCnt = false`) followed 1–3 cycles later by a counter read (`csrrs a7, minstret/mcycle, x0`, `isPerfCnt = true`) gets `csrMod.io.out.bits.isPerfCnt` overwritten to `true`, erroneously tagging `csrrs t0, misa, x0` with `(S)` (`difftest.skip = 1`) and silently skipping DiffTest verification on a normal CSR instruction.

### Expected behavior

`csrOut.isPerfCnt` should remain strictly cycle-aligned with the corresponding CSR uop exiting the 3-cycle delay pipeline (`io.out.valid`, `robIdx`, `rData`), so:
- `csrrs rd, mcycle/minstret, x0` always commits with `difftest.skip = 1`, even when followed by a pipelined non-counter CSR read;
- `csrrs rd, misa, x0` (and other non-counter CSR reads) always commit with `difftest.skip = 0`, even when followed by a counter CSR read.

### Environment

- **XiangShan branch / commit id**: `kunminghu-v3` @ `206f5c4dfee1c3b14eae5285952a686af4b2d1ef` (`scripts: rewrite get_free_cores (#7277)`)
- **difftest submodule commit id**: `ffc83021e3b3ea18139b93717468c96689ff1ff2`
- **NEMU reference**: Bundled `ready-to-run/riscv64-nemu-interpreter-so` (SHA-256: `dda75984fa4ad0116b9e8bc7f012c7fe98ec1383449f91f2f3e15f71de2967ff`)
- **Config / Build command**: `DefaultConfig` (`NUM_CORES=1`, `EMU_THREADS=8`, `NO_ZSTD_COMPRESSION=1`, `make emu EMU_THREADS=8 NO_ZSTD_COMPRESSION=1`)
- **Simulator / Toolchain**:
  - Verilator: `Verilator 5.055 devel rev v5.054-573-g822dc1e5a (mod)`
  - Host C++ compiler: `g++ (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - Mill / JDK: `mill 0.12.17`, `OpenJDK 17.0.21.0.3`
- **OS / Kernel**: `Ubuntu 24.04.5 LTS`, Linux `7.0.0-28-generic` (`x86_64`)
- **Reproducibility**: 100% deterministic (reproduces identically on both plain `build/emu` and `--coverage-line` instrumented `emu`).

### To Reproduce

### Environment
- XiangShan branch / commit: `kunminghu-v3` @ `206f5c4` (DefaultConfig, 1-core `emu`)
- Reference model: `ready-to-run/riscv64-nemu-interpreter-so` (bundled in `XiangShan`)
- Command:
  ```bash
  ./build/emu -i poc13_csr_isPerfCnt_mcycle.bin -F preset_flash.bin \
    --diff ready-to-run/riscv64-nemu-interpreter-so --ram-size=256MB \
    --max-cycles 30000 -b 8300 -e 9000 --dump-commit-trace
  ```

### Minimal 13-instruction PoC (Direction 1: `mcycle` loses `(S)` and fails DiffTest)

```asm
csrrci x0, frm, 4        # 0x00227073  serialize/align issue window
csrrs  t0, mcycle, x0    # 0xb00022f3  1st mcycle read -> gets (S)
aes64es    s2, sp, gp    # 0x32310933  \
aes64ks1i  t0, t1, 7     # 0x31731293   |
sha256sum0 t2, s0        # 0x10041393   | 6 multi-cycle crypto ops
sha512sig1 s1, a0        # 0x10751493   |
aes64ks2   t2, s0, s1    # 0x7e9403b3   |
aes64esm   s2, sp, gp    # 0x36310933  /
csrrs  t0, mcycle, x0    # 0xb00022f3  2nd mcycle read -> enters 3-cycle delay
csrrs  a7, mcycle, x0    # 0xb00028f3  3rd mcycle read
csrrci x0, frm, 0        # 0x00207073  pipelined non-perf CSR read -> clobbers isPerfCnt to false!
nop                      # 0x00000013
nop                      # 0x00000013
```

Observed commit trace & DiffTest failure:
```text
[27] commit pc 0000000080002000 inst 00227073 wen 0 dst 00 data 0000000000007fff idx 02e
[28] commit pc 0000000080002004 inst b00022f3 wen 1 dst 05 data 00000000000020f9 idx 02f (S)
[29] commit pc 0000000080002008 inst 32310933 wen 1 dst 18 data cd63306363636363 idx 030
[30] commit pc 0000000080002014 inst 10751493 wen 1 dst 09 data c37900040270f62e idx 031
[31] commit pc 0000000080002020 inst b00022f3 wen 1 dst 05 data 00000000000020fc idx 032 <-- MISSING (S)!
t0 different at pc = ..., right = 0x0000000000000060, wrong = 0x00000000000020fc
Core 0: ABORT
```

*(Note: Replacing `mcycle` (`0xb00`) with `minstret` (`0xb02`) reproduces the exact same missing `(S)` on `[31]`, additionally exposing the stale `minstret` read already tracked in #6852 / PR #6854.)*

### Minimal Reverse PoC (Direction 2: non-counter `misa` falsely receives `(S)`)

Replacing the last three CSRs above with:
```asm
csrrs  t0, misa, x0      # 0x301022f3  non-perf CSR read
csrrs  a7, minstret, x0  # 0xb02028f3  perf CSR read -> clobbers isPerfCnt to true!
csrrs  a6, minstret, x0  # 0xb0202873
```

Observed commit trace:
```text
[67] commit pc 0000000080002020 inst 301022f3 wen 1 dst 05 data 80000000003411af idx 032 (S)
```
`csrrs t0, misa, x0` (`0x301022f3`) is erroneously marked `(S)` (`difftest.skip = 1`).

[poc13_csr_isPerfCnt_mcycle.zip](https://github.com/user-attachments/files/36739934/poc13_csr_isPerfCnt_mcycle.zip)

### Additional context

 Suggested Fix:

Delay the per-uop `isPerfCnt` qualification through the same 3-cycle pipeline (`DelayNWithValid(..., csrModOutValid, 3)`) as `rData`, `robIdx`, and `pdest` in `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:406`:

```scala
val isPerfCntRaw = csrMod.io.out.bits.isPerfCnt && RegEnable(func =/= CSROpType.jmp, false.B, io.in.fire)
csrOut.isPerfCnt := io.out.valid && Mux(isXRetReg, false.B, DelayNWithValid(isPerfCntRaw, csrModOutValid, 3)._2)
```
*(If `isPerfCnt` can only be true for non-xret CSR accesses, gating with `!isXRetReg` is equivalent and keeps `isPerfCnt` strictly aligned with `outDelayValid(3)` and `io.out.bits.ctrl.robIdx`.)*
