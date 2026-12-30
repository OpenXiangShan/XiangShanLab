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

On XiangShan Nanhu-V2, executing a non-zeroing cache-block management instruction (`cbo.clean`, `cbo.flush`, or `cbo.inval` following a prior flush) can cause a younger load accessing the same address to return an incorrect architectural value.

The failure was observed on the following revision:

- Repository: `OpenXiangShan/XiangShan`
- Branch: `nanhu`
- Commit: `997cd5b35cfbd26586674aa553d0f04b27914cb2`
- Configuration: `DefaultConfig`

The reduced test cases exhibit a consistent relationship between the CBO operation and the number of corrupted bytes.

| Operation | Expected load value | Observed load value | Affected bytes |
| --- | --- | --- | --- |
| `cbo.clean` | `0x1122334455667788` | `0x1122334455667701` | Lowest 1 byte |
| `cbo.flush` | `0x1122334455667788` | `0x1122334455660000` | Lowest 2 bytes |
| `cbo.inval` | `0x1122334455667788` | `0x1122334400000000` | Lowest 4 bytes |
| `nop` (control) | `0x1122334455667788` | `0x1122334455667788` | None |

The `cbo.inval` experiment includes a preceding `cbo.flush` and `fence rw,rw`, with no intervening software writes to the target cache block.

The failure is observable through both Difftest and an independent self-checking workload.

- With Difftest enabled, the DUT and reference model disagree on the architectural value of `a5`.
- With Difftest disabled (`--no-diff`), the self-checking workload reports `HIT BAD TRAP`.
- Replacing the target CBO instruction with a `nop` produces `HIT GOOD TRAP`.

The reduced binaries are 124 bytes each. The failing self-checking executions reach `HIT BAD TRAP` with `instrCnt=27`.

The same four reduced binaries pass (`HIT GOOD TRAP`) on the tested Kunminghu-V3 revision (`015c647a02`).

### Expected behavior

Under the experimental conditions of ordinary cacheable memory, a single hart, and no concurrent modifications by other agents, the subsequent load should return the previously stored sentinel value.

`cbo.clean` and `cbo.flush` perform cache-block management operations. They do not supply ordinary store-data bytes to subsequent loads.

For `cbo.inval`, the expected result additionally depends on the preceding clean or flush operation having completed according to the architectural specification.

The relevant sections of the RISC-V Unprivileged ISA Specification, CMO Extensions for Base Cache Management Operation ISA, Version 1.0.0, are:

- Section 19.1.4.1.1 — Preserved Program Order
- Section 19.1.4.1.2 — Load Values
- Section 19.1.6.1 — Cache-Block Management Instructions

In particular, the specification establishes ordering requirements between cache-block management operations and subsequent loads accessing overlapping addresses.

References:

- [RISC-V CMO Specification](https://docs.riscv.org/reference/isa/v20260120/unpriv/cmo.html)
- [XiangShan Nanhu Architecture Overview](https://docs.xiangshan.cc/projects/design/zh-cn/nanhu/arch/)

The Nanhu architecture overview lists both Zicbom and Zicboz among the supported ISA extensions.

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
| XiangShan Kunminghu-V3 (`master`) | `015c647a026c519a437c7c20937458a62647c5a0` |
| Difftest (Nanhu-V2) | `4a528c6c0c47097c8b0f7db5977591a5eba78512` |
| NEMU | `OpenXiangShan/NEMU` (`riscv64-nemu-interpreter-so`, non-H profile with `CONFIG_RV_CBO` enabled; SHA-256 `3fbf7b9e593a...`; Kunminghu-V3 tested with `940bf3a2398c`). All three reduced cases also reproduce with `--no-diff`. |

### Build and execution

- Configuration: `DefaultConfig`
- Number of cores: `1` (`NUM_CORES=1`)
- Execution privilege mode: M-mode (`privilegeMode = 3`)
- RTL modifications: None (clean upstream Chisel/Scala tree `src_tree=1c83dd47e35e6ffac39a78768d5e1d5285030f5d`, `difftest_src_tree=43399ff04352187f0e2ccda444bd64f18ead4e7d`)
- Assertion configuration: `firtool 1.135.0` (`-O=release --split-verilog`) emits Chisel `assert()` into separate `rtl/verification/assert/*.sv` layers; standard `make -C difftest emu` enables Verilator `--assert` on top-level `rtl/*.sv` without binding `rtl/verification/assert/*.sv`
- Emulator build commands:
  - Elaboration: `mill --no-server -j 8 xiangshan.test.runMain top.XiangShanSim --config DefaultConfig --num-cores 1 --target systemverilog --firtool-opt "-O=release --disable-annotation-unknown" --split-verilog --enable-difftest`
  - Compilation: `make -C difftest emu CONFIG=DefaultConfig NUM_CORES=1 EMU_TRACE=fst WITH_CONSTANTIN=0 CC=clang CXX=clang++`

The reduced workload includes a write to `menvcfg`. However, the Nanhu revision maps this CSR using `MaskedRegMap.UnwritableMask`. The report therefore does not assume that the CSR write changes its implemented value.

Relevant source:

- [CSR.scala, line 611](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/CSR.scala#L611)

### To Reproduce

The reproduction package is provided as an attachment:

`nanhu-v2-sq-cbo-fwd-corrupt-upstream-repro.zip` (SHA-256: `1435c5e25005954e2a9b7fbe5a8f6e263dcb62582ac2dfda4e7d6f736f59240e`)

The package contains reduced workloads assembled from the same source file, a negative control, the original fuzzing workload, `Makefile`, `repro.sh`, `sha256sums.txt`, and captured Nanhu-V2 / Kunminghu-V3 execution logs under `logs/`.

| Binary | Size | Description |
| --- | --- | --- |
| `a_cbo_clean.bin` | 124 B | Reduced `cbo.clean` workload |
| `b_cbo_flush.bin` | 124 B | Reduced `cbo.flush` workload |
| `c_cbo_inval_clean.bin` | 124 B | Reduced `cbo.inval` workload following a prior flush |
| `d_nop_ctrl.bin` | 124 B | Negative control |
| `fuzz_m10_000004.bin` | 65 KB | Original fuzzing workload |

Extract the archive into an empty directory and run natively:

```bash
sha256sum -c sha256sums.txt
make clean && make   # optional: bit-identical rebuild from minimal_sq_cbo_fwd_corrupt.S
EMU=/path/to/nanhu-v2/emu NEMU_SO=/path/to/riscv64-nemu-interpreter-so bash repro.sh
# Or without Difftest (self-checking binary still catches corruption via HIT BAD TRAP):
EMU=/path/to/nanhu-v2/emu bash repro.sh
```

Please refer to the attached `minimal_sq_cbo_fwd_corrupt.S` and `repro.sh` for the complete workload and execution procedure.

### Observed results

| Binary | Nanhu-V2 (`--diff`) | Nanhu-V2 (`--no-diff`) | Kunminghu-V3 (`015c647a02`) |
| --- | --- | --- | --- |
| `a_cbo_clean.bin` | `DIFFTEST_MISMATCH` (`a5`: `0x1122334455667788` vs `0x1122334455667701`) | `HIT BAD TRAP` (`instrCnt=27`) | `HIT GOOD TRAP` |
| `b_cbo_flush.bin` | `DIFFTEST_MISMATCH` (`a5`: `0x1122334455667788` vs `0x1122334455660000`) | `HIT BAD TRAP` (`instrCnt=27`) | `HIT GOOD TRAP` |
| `c_cbo_inval_clean.bin` | `DIFFTEST_MISMATCH` (`a5`: `0x1122334455667788` vs `0x1122334400000000`) | `HIT BAD TRAP` (`instrCnt=27`) | `HIT GOOD TRAP` |
| `d_nop_ctrl.bin` | `HIT GOOD TRAP` (`instrCnt=119`) | `HIT GOOD TRAP` (`instrCnt=119`) | `HIT GOOD TRAP` |
| `fuzz_m10_000004.bin` | `DIFFTEST_MISMATCH` (`a5`: `0x1ad` vs `0x100`) | Not tested | `HIT GOOD TRAP` |

### Original fuzzing observation

The original workload produced an architectural mismatch on an `LHU` instruction.

| Register | Reference | DUT |
| --- | --- | --- |
| `a5` | `0x1ad` | `0x100` |

The reduced workloads demonstrate the same class of incorrect load results with controlled data values and operation-specific byte patterns.

### Negative control

The negative-control binary differs only in replacing the target CBO instruction with `nop` and preserves the remaining workload structure.

It completes with `HIT GOOD TRAP` and `instrCnt=119` on Nanhu-V2 (both with and without Difftest).

[nanhu-v2-sq-cbo-fwd-corrupt-upstream-repro.zip](https://github.com/user-attachments/files/36977099/nanhu-v2-sq-cbo-fwd-corrupt-upstream-repro.zip)

### Additional context

### 1. Suspected root cause

Our inspection of the Nanhu RTL indicates that non-zeroing CBO entries can participate in StoreQueue data forwarding despite having no architectural store-data payload.

Three implementation details appear to contribute to the observed behavior.

#### 1.1 CBO operation encoding is reused for store-mask generation

The relevant operation encodings are defined in:

- [package.scala, lines 396–405](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/package.scala#L396-L405)

The store-mask generation logic is implemented in:

- [StoreUnit.scala, line 66](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala#L66)
- [MemCommon.scala, lines 29–49](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/MemCommon.scala#L29-L49)

For the aligned addresses used in these experiments, the resulting masks are:

| Operation | `fuOpType` | Low two bits | Generated mask | Observed affected width |
| --- | --- | --- | --- | --- |
| `cbo.clean` | `1100` | `00` | `0x01` | 1 B |
| `cbo.flush` | `1101` | `01` | `0x03` | 2 B |
| `cbo.inval` | `1110` | `10` | `0x0f` | 4 B |

The generated masks correspond exactly to the affected byte ranges in the reduced experiments.

#### 1.2 Architecturally irrelevant data is marked valid

Relevant sources:

- [DecodeUnit.scala, lines 428–434](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala#L428-L434)
- [StoreQueue.scala, lines 300–342](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L300-L342)

The CBO decoder specifies `SrcType.DC` for the second source operand.

The StoreQueue explicitly handles the data payload of `cbo.zero`. Other CBO operations follow the ordinary store-data generation path and can subsequently acquire a valid data status (`datavalid := true.B`).

For non-zeroing cache-block management operations, this payload has no architectural meaning as store data.

#### 1.3 StoreQueue forwarding eligibility does not exclude these operations

Relevant sources:

- [StoreQueue.scala, lines 255–275](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L255-L275)
- [StoreQueue.scala, lines 360–375](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L360-L375)
- [StoreQueueData.scala, lines 228–250](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/lsqueue/StoreQueueData.scala#L228-L250)

The `allValidVec` calculation considers address validity, data validity, and allocation status. It does not explicitly distinguish ordinary data-producing stores from non-zeroing cache-block management operations (and `StoreQueue.scala:258` comments out `!io.storeIn(i).bits.mmio`).

The subsequent load-data merge logic is implemented in:

- [LoadUnit.scala, lines 349–360](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala#L349-L360)
- [MemCommon.scala, lines 186–191](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/MemCommon.scala#L186-L191)

This provides a plausible explanation for the operation-specific byte corruption observed in the experiments.

### 2. Implementation limitations

The Nanhu CBO request path contains unfinished implementation details, including `TODO` annotations and `DontCare` assignments.

Relevant source:

- [StoreQueue.scala, lines 463–477](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L463-L477)

Consequently, the `cbo.inval` result should be interpreted with additional care. The workload executes a preceding flush, but the actual cache cleanliness after that operation requires separate confirmation.

The `cbo.clean` and `cbo.flush` observations independently demonstrate incorrect architectural load results under the stated experimental conditions.

### 3. Related upstream work

We identified the following related upstream discussions and changes:

- [Issue #2625 — Behavior of fence and cbo.flush](https://github.com/OpenXiangShan/XiangShan/issues/2625)
- [PR #5354 — perf(StoreQueue): Cbo no longer flush pipe](https://github.com/OpenXiangShan/XiangShan/pull/5354)
- [PR #5548 — refactor: new LoadUnit and new StoreQueue](https://github.com/OpenXiangShan/XiangShan/pull/5548)

PR #5354 explicitly discusses the distinction between `cbo.zero` and other cache-block management operations with respect to StoreQueue forwarding.

The Kunminghu-V3 StoreQueue subsequently introduced explicit handling of this distinction.

Relevant sources:

- [NewStoreQueue.scala, PR #5548 merge revision, lines 285–287](https://github.com/OpenXiangShan/XiangShan/blob/acaf92a0b4a9bcb15029f816c82dce0af88c6cad/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala#L285-L287)
- [NewStoreQueue.scala, tested V3 revision, lines 350–352](https://github.com/OpenXiangShan/XiangShan/blob/015c647a02/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala#L350-L352)
- [NewStoreQueue.scala, tested V3 revision, line 630](https://github.com/OpenXiangShan/XiangShan/blob/015c647a02/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala#L630)

We could not locate an existing public issue documenting the same operation-specific architectural corruption on the Nanhu revision reported here.

### 4. Potential fix direction

The StoreQueue should distinguish operations that architecturally produce store data from cache-management operations that do not.

In particular:

- Non-zeroing CBO operations should not provide ordinary store-data bytes to younger loads.
- The required memory-ordering behavior of cache-management operations should be preserved.
- The existing data-producing semantics of `cbo.zero` should remain intact.

The corresponding Kunminghu-V3 implementation may provide a useful design reference.

These are proposed correctness requirements. A Nanhu-specific RTL patch has not been validated as part of this report.

### 5. Scope

We understand that the Nanhu branch currently receives limited maintenance.

This report documents a reproducible architectural correctness issue on the published Nanhu revision and provides reduced regression workloads for downstream users and future verification work.

### 6. Attachments

- `nanhu-v2-sq-cbo-fwd-corrupt-upstream-repro.zip` (contains `minimal_sq_cbo_fwd_corrupt.S`, `Makefile`, `repro.sh`, `sha256sums.txt`, all five test binaries under `repro_bins/`, and captured Nanhu-V2 / Kunminghu-V3 execution and Difftest mismatch logs under `logs/`)

### 7. AI assistance disclosure

AI tools (OpenAI ChatGPT / Codex and Google Antigravity) assisted with technical review, public-source cross-checking, and preparation of this report. All RTL citations, reduced assembly workloads, and experimental simulation outputs were manually reviewed and verified on the stated revisions.
