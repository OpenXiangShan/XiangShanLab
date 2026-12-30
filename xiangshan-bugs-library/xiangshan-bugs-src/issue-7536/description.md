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

On XiangShan Nanhu-V2, a legally bracketed RISC-V Svinval sequence can cause a deterministic loss of forward progress.

The failure was observed on the following revision:

- Repository: `OpenXiangShan/XiangShan`
- Branch: `nanhu`
- Commit: `997cd5b35cfbd26586674aa553d0f04b27914cb2`
- Configuration: `DefaultConfig`

The affected workload executes a `SINVAL.VMA` instruction between `SFENCE.W.INVAL` and `SFENCE.INVAL.IR`, with ordinary integer instructions interleaved within the sequence.

With Difftest enabled, the emulator reports:

```text
No instruction of core 0 commits for 15000 cycles
```

The execution subsequently terminates with `ABORT` at `pc = 0x80000048`, with the committed instruction count remaining at `16`.

With Difftest disabled (`--no-diff -C 30000`), the execution stalls at the exact same instruction (`pc = 0x80000048`, `instrCnt = 16`) until hitting the simulator cycle limit (`EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000048, instrCnt = 16, cycleCnt = 30000`).

A controlled comparison using the same 152-byte workload, with only the target `SINVAL.VMA` instruction replaced by `SFENCE.VMA`, completes successfully with `HIT GOOD TRAP` and `instrCnt=1487` (both with and without Difftest).

| Workload | Size | Result on Nanhu-V2 (`--diff`) | Result on Nanhu-V2 (`--no-diff -C 30000`) |
| --- | --- | --- | --- |
| Bracketed `SINVAL.VMA` | 152 B | No commit for 15,000 cycles, `ABORT` (`instrCnt=16`) | `EXCEEDING CYCLE/INSTR LIMIT` (`pc=0x80000048`, `instrCnt=16`) |
| `SFENCE.VMA` control | 152 B | `HIT GOOD TRAP` (`instrCnt=1487`) | `HIT GOOD TRAP` (`instrCnt=1487`, `cycleCnt=15153`) |

Both reduced workloads complete successfully (`HIT GOOD TRAP`) on the tested Kunminghu-V2 and Kunminghu-V3 revisions.

Our RTL inspection and native FST waveform checks indicate that the stall results from a lost `Fence` completion event when writeback arbitration does not accept the output.

### Expected behavior

The processor should execute the legal Svinval sequence and continue making architectural progress.

The RISC-V Supervisor-Level ISA Specification, Section 11.1.9, explicitly permits the Svinval instructions to execute in order without requiring them to be consecutive.

Consequently, ordinary integer instructions may appear between `SFENCE.W.INVAL` and `SFENCE.INVAL.IR`, subject to the architectural ordering and privilege requirements.

A legal `SINVAL.VMA` instruction should eventually complete or raise an architecturally defined exception. Contention for an internal writeback resource should not permanently discard its completion event.

The specification also permits implementations to execute `SINVAL.VMA` with semantics equivalent to `SFENCE.VMA`.

References:

- [RISC-V Supervisor-Level ISA — Svinval Extension](https://docs.riscv.org/reference/isa/v20260120/priv/supervisor.html)
- [RISC-V Unprivileged ISA — Execution Environments and Forward Progress](https://docs.riscv.org/reference/isa/v20260120/unpriv/intro)
- [RISC-V ISA Manual Issue #1936](https://github.com/riscv/riscv-isa-manual/issues/1936)
- [XiangShan Nanhu Architecture Overview](https://docs.xiangshan.cc/projects/design/zh-cn/nanhu/arch/)

### Environment

### Hardware

- CPU: Dual-socket AMD EPYC 9334 32-Core Processor (128 logical threads)
- Memory: 251 GiB RAM
- Storage: NVMe SSD

### Software

- Operating system: Ubuntu 24.04.4 LTS (x86_64)
- GCC version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
- RISC-V GCC version: `riscv64-linux-gnu-gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
- Clang version: `Ubuntu clang version 19.1.1 (1ubuntu1~24.04.2)`
- Java version: OpenJDK 17 (used for Chisel elaboration; runtime environment also has OpenJDK 21.0.11)
- Mill version: `0.12.15`
- Firtool version: `1.135.0`
- Verilator version: `5.048` (`2026-04-26 rev v5.048`)

### Repository

| Repository | Revision |
| --- | --- |
| XiangShan Nanhu-V2 (`nanhu`) | `997cd5b35cfbd26586674aa553d0f04b27914cb2` |
| XiangShan Kunminghu-V2 | `e1a63206ec` |
| XiangShan Kunminghu-V3 (`master`) | `015c647a026c519a437c7c20937458a62647c5a0` |
| Difftest (Nanhu-V2) | `4a528c6c0c47097c8b0f7db5977591a5eba78512` |
| NEMU | `OpenXiangShan/NEMU` (`riscv64-nemu-interpreter-so`, non-H profile with `CONFIG_RV_SVINVAL` enabled; SHA-256 `3fbf7b9e593a...`; Kunminghu-V3 tested with `940bf3a2398c`). The deadlock also reproduces with `--no-diff`. |

### Build and execution

- Configuration: `DefaultConfig`
- Number of cores: `1` (`NUM_CORES=1`)
- Execution privilege mode: M-mode (`privilegeMode = 3`)
- RTL modifications: None (clean upstream Chisel/Scala tree `src_tree=1c83dd47e35e6ffac39a78768d5e1d5285030f5d`, `difftest_src_tree=43399ff04352187f0e2ccda444bd64f18ead4e7d`)
- RTL assertion configuration: `firtool 1.135.0` (`-O=release --split-verilog`) emits Chisel `assert()` statements into separate SystemVerilog verification-layer files (`rtl/verification/assert/*.sv`), not inline in `rtl/Rob.sv` or `rtl/Fence.sv`. Standard `make -C difftest emu` compiles top-level `rtl/*.sv` without binding `rtl/verification/assert/*.sv`.
- Verilator assertion configuration: Verilator `--assert` is enabled via `difftest/verilator.mk:90` on the compiled top-level `rtl/*.sv`.
- Emulator build commands:
  - Elaboration: `mill --no-server -j 8 xiangshan.test.runMain top.XiangShanSim --config DefaultConfig --num-cores 1 --target systemverilog --firtool-opt "-O=release --disable-annotation-unknown" --split-verilog --enable-difftest`
  - Compilation: `make -C difftest emu CONFIG=DefaultConfig NUM_CORES=1 EMU_TRACE=fst WITH_CONSTANTIN=0 CC=clang CXX=clang++`
- No-commit timeout: 15,000 cycles (Difftest watchdog; `--no-diff` tested up to `-C 30000`)

### Svinval-related ROB assertion

The tested Nanhu revision contains a `doingSvinval` assertion in `Rob.scala:435`.

In the tested emulator build:

- `firtool 1.135.0` emitted the `Rob.scala:435` assertion into the separate verification-layer file `rtl/verification/assert/Rob_Verification_Assert.sv` (line 390), leaving `rtl/Rob.sv` with zero inline `assert` statements.
- Because standard `make -C difftest emu` does not compile or bind `rtl/verification/assert/*.sv`, `Rob.scala:435` is not compiled into the `emu` binary (`strings emu` confirms its absence) and did not trigger during these runs.
- Independently, we verified an unbracketed variant (omitting `sfence.w.inval` so `doingSvinval` remains `false` throughout, preventing `Rob.scala:435` from firing even if verification layers are bound): under `--no-diff -C 40000`, Nanhu-V2 still deadlocks permanently at `instrCnt = 15, cycleCnt = 40000`. This confirms the writeback-drop deadlock is independent of the historical `doingSvinval` ROB assertion.

### To Reproduce

The reproduction package is provided as an attachment:

`nanhu-v2-sinval-arbiter-wbdrop-upstream-repro.zip` (SHA-256: `055e7593a33067b5a9ac606c723f84386647aece9fee4332d7285d2aba833696`)

The package contains the reduced workload, the single-instruction replacement control, the original fuzzing workload and its single-word control, `Makefile`, `repro.sh`, `sha256sums.txt`, and captured Nanhu-V2 / Kunminghu-V2 / Kunminghu-V3 execution logs under `logs/`.

| Binary | Size | Description |
| --- | --- | --- |
| `a_bracketed_sinval.bin` | 152 B | Reduced, legally bracketed Svinval workload |
| `b_sfence_vma_ctrl.bin` | 152 B | Single-instruction replacement control (`SINVAL.VMA` → `SFENCE.VMA`) |
| `fuzz_m11_000822_orig.bin` | 53 KB | Original fuzzing workload |
| `fuzz_m11_000822_sfence_ctrl.bin` | 53 KB | Single-word control for the original workload |

Extract the archive into an empty directory and run natively:

```bash
sha256sum -c sha256sums.txt
make clean && make   # optional: bit-identical rebuild from minimal_sinval_wb_deadlock.S
EMU=/path/to/nanhu-v2/emu NEMU_SO=/path/to/riscv64-nemu-interpreter-so bash repro.sh
# Or without Difftest (stalls identically at pc=0x80000048, instrCnt=16):
EMU=/path/to/nanhu-v2/emu bash repro.sh
```

Please refer to the attached `minimal_sinval_wb_deadlock.S` and `repro.sh` for the complete workload and execution procedure.

### Controlled comparison

The two reduced binaries are assembled from the same source file.

The only intended instruction difference is the replacement of `SINVAL.VMA` (`0x16058073`) with `SFENCE.VMA` (`0x12058073`).

The surrounding instructions, register operands, and workload layout are preserved.

### Observed results across revisions

| Binary | Nanhu-V2 (`997cd5b35c`) | Kunminghu-V2 (`e1a63206ec`) | Kunminghu-V3 (`015c647a02`) |
| --- | --- | --- | --- |
| `a_bracketed_sinval.bin` | `ABORT`, no commit for 15,000 cycles (`instrCnt=16`) | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `b_sfence_vma_ctrl.bin` | `HIT GOOD TRAP` (`instrCnt=1487`) | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `fuzz_m11_000822_orig.bin` | `ABORT`, no commit for 15,000 cycles (`instrCnt=826`) | Not tested | Not tested |
| `fuzz_m11_000822_sfence_ctrl.bin` | `HIT GOOD TRAP` (`instrCnt=1053`) | Not tested | Not tested |

### Difftest-independent observation

| Workload | Difftest enabled (`--diff`) | Difftest disabled (`--no-diff -C 30000`) |
| --- | --- | --- |
| `a_bracketed_sinval.bin` | No-commit timeout (`15,000` cycles, `ABORT`, `pc=0x80000048`, `instrCnt=16`) | Permanent stall until cycle limit (`EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000048`, `instrCnt=16`, `cycleCnt=30000`) |
| `b_sfence_vma_ctrl.bin` | `HIT GOOD TRAP` (`instrCnt=1487`) | `HIT GOOD TRAP` (`instrCnt=1487`, `cycleCnt=15153`) |

The persistence of the stall at the exact same instruction (`instrCnt=16`) without differential execution indicates that reference-model comparison does not account for the observed loss of progress.

The 15,000-cycle threshold is the Difftest no-commit watchdog limit. It is not an architectural timeout specified by RISC-V.

[nanhu-v2-sinval-arbiter-wbdrop-upstream-repro.zip](https://github.com/user-attachments/files/36977191/nanhu-v2-sinval-arbiter-wbdrop-upstream-repro.zip)

### Additional context

### 1. Suspected root cause

The Nanhu `Fence` implementation appears to assume that every valid completion is accepted immediately.

However, the surrounding execution-unit logic contains writeback arbitration that can prevent a completion from being accepted.

The relevant implementation details are described below.

#### 1.1 `SINVAL.VMA` permits concurrent execution

Relevant source:

- [DecodeUnit.scala, lines 396–413](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala#L396-L413)

The decode behavior differs between `SINVAL.VMA` and `SFENCE.VMA`.

| Instruction | `noSpecExec` | `blockBackward` | `flushPipe` |
| --- | --- | --- | --- |
| `SINVAL.VMA` | 0 | 0 | 0 |
| `SFENCE.VMA` | 1 | 1 | 1 |
| `SFENCE.W.INVAL` | 1 | 1 | 0 |
| `SFENCE.INVAL.IR` | 1 | 1 | 1 |

The non-serial implementation of `SINVAL.VMA` is architecturally permissible.

It allows the instruction to coexist with other in-flight operations, making reliable completion handling necessary.

#### 1.2 `Fence` shares writeback arbitration resources

Relevant sources:

- [package.scala, lines 778–785](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/package.scala#L778-L785)
- [Exu.scala, lines 165–194](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/exu/Exu.scala#L165-L194)
- [WbArbiter.scala, lines 83–120](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/exu/WbArbiter.scala#L83-L120)

The `JumpCSRExeUnitCfg` combines several functional units through a shared output arbiter.

| Arbiter input | Functional unit |
| --- | --- |
| 0 | Jump |
| 1 | CSR |
| 2 | Fence |
| 3 | I2F |

The implementation uses a Chisel `Arbiter`, which gives higher priority to lower-numbered inputs.

The execution-unit output also participates in downstream writeback arbitration (`wbArbiter.intArbiter`).

These arbitration stages mean that immediate acceptance of an arbitrary `Fence` completion is not guaranteed by the surrounding interface structure.

#### 1.3 `Fence` output readiness is forced high

Relevant source:

- [ExeUnit.scala, lines 64–73](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/exu/ExeUnit.scala#L64-L73)

The implementation contains the following assignment:

```scala
fence.io.out.ready := true.B
```

The parent `Exu` implementation otherwise connects functional-unit readiness to the corresponding arbiter input readiness.

The explicit assignment allows the `Fence` unit to observe unconditional readiness independently of whether its output is actually accepted by the arbiter.

It also prevents the local readiness assertion in `Fence.scala` (line 89) from detecting a disagreement between the assumed acceptance and the downstream arbitration result.

#### 1.4 `Fence` completion is not retained until acceptance

Relevant source:

- [Fence.scala, lines 60–89](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/Fence.scala#L60-L89)

The `Fence` state machine returns to `s_idle` unconditionally after a completion state (and `io_out_ready` is eliminated in generated `Fence.sv`).

The completion output is therefore valid for a single cycle, with no explicit mechanism in this state machine to retain an unaccepted completion.

The combination of unconditional local readiness and unconditional state retirement appears inconsistent with the possibility of downstream writeback contention.

#### 1.5 Impact on ROB completion tracking and waveform observations

Relevant sources:

- [WbArbiter.scala, lines 364–370](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/exu/WbArbiter.scala#L364-L370)
- [Rob.scala, lines 772–799](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/rob/Rob.scala#L772-L799)

A completion that is discarded before reaching the appropriate writeback path leaves the corresponding ROB entry without its required completion record (`valid = 1, writebacked = 0`).

Once such an entry reaches the ROB head (`rob.deqPtr`), subsequent retirement is permanently blocked.

On the original fuzzing captures, native FST waveform inspection confirmed both arbitration loss paths—inner `arbSel_arb` port-0 (`jmp`, e.g., `AUIPC`) preemption over port-2 (`fence`) on the same cycle, and outer `wbArbiter.intArbiter` backpressure (`exeUnits_6.io.out.ready = 0`)—followed immediately by `fence.state` returning unconditionally to `s_idle (0)` and a permanently un-writebacked ROB head entry. For the reduced `152 B` binary, the exact competing port on a given build can likewise be inspected from an FST dump.

### 2. Legality of interleaved instructions and the historical ROB assertion

The Nanhu revision contains a `doingSvinval` assertion that restricts the instructions permitted between `SFENCE.W.INVAL` and `SFENCE.INVAL.IR`.

Relevant source:

- [Rob.scala, lines 424–436](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/rob/Rob.scala#L424-L436)

This restriction is stronger than the architectural requirements of the Svinval extension.

The RISC-V specification explicitly permits the instructions comprising an Svinval sequence to be non-consecutive.

The corresponding upstream assertion was subsequently removed in:

- [PR #4519 — fix(Svinval): remove assert related to Svinval extension in ROB](https://github.com/OpenXiangShan/XiangShan/pull/4519)

That PR also references the relevant ISA discussion:

- [riscv-isa-manual Issue #1936](https://github.com/riscv/riscv-isa-manual/issues/1936)

The historical assertion restriction and the completion-handling defect are separate implementation concerns. As documented in the Environment section, `Rob.scala:435` is not bound in the tested build, and removing `SFENCE.W.INVAL` (keeping `doingSvinval = false`) still reproduces the permanent deadlock.

### 3. Related upstream work

The following upstream changes are relevant:

| PR | Description | Relationship to this report |
| --- | --- | --- |
| [#1055](https://github.com/OpenXiangShan/XiangShan/pull/1055) | Introduce Svinval support | Historical implementation background |
| [#3534](https://github.com/OpenXiangShan/XiangShan/pull/3534) | Serialize Svinval-related instructions | Restricts concurrent execution |
| [#4519](https://github.com/OpenXiangShan/XiangShan/pull/4519) | Remove the overly restrictive ROB assertion | Clarifies legal instruction interleaving |

PR #3534 was merged on September 13, 2024, as commit `ecdd929532c94642d028a7fcdbe2f84acc4e5fb4`.

It introduced additional serialization constraints for `SINVAL.VMA` and related instructions.

The PR description discusses software usage and instruction ordering. Its changes do not directly address the `Fence` output-readiness assignment or the completion-retention behavior described above.

We could not locate a public issue explicitly attributing the reported Nanhu no-commit behavior to this `Fence` writeback-handling mechanism.

### 4. Potential fix direction

The implementation should guarantee that a required `Fence` completion is accepted by the appropriate downstream writeback path or otherwise retained until it can be handled correctly.

Potential design directions include:

- Ensuring that `Fence` completion handling reflects actual downstream acceptance (`io.out.fire` instead of forcing `fence.io.out.ready := true.B`).
- Preserving pending completion events during writeback contention.
- Ensuring that TLB and instruction-cache maintenance side effects occur once with the required architectural semantics.
- Evaluating serialization of Svinval operations, as adopted in the later upstream implementation (PR #3534).

Any implementation change should also account for instruction cancellation, exceptions, redirects, and maintenance side effects.

A Nanhu-specific RTL patch has not been validated as part of this report.

### 5. Scope

We understand that the Nanhu branch currently receives limited maintenance.

The purpose of this report is to document the observed loss of forward progress, its suspected RTL cause, and the associated regression workloads for downstream Nanhu users and future verification work.

### 6. Attachments

- `nanhu-v2-sinval-arbiter-wbdrop-upstream-repro.zip` (contains `minimal_sinval_wb_deadlock.S`, `Makefile`, `repro.sh`, `sha256sums.txt`, all four test binaries under `repro_bins/`, and captured Nanhu-V2 / Kunminghu-V2 / Kunminghu-V3 execution and no-commit timeout logs under `logs/`)

### 7. AI assistance disclosure

AI tools (OpenAI ChatGPT / Codex and Google Antigravity) assisted with technical review, public-source cross-checking, and preparation of this report. All RTL citations, reduced assembly workloads, and experimental simulation outputs were manually reviewed and verified on the stated revisions.
