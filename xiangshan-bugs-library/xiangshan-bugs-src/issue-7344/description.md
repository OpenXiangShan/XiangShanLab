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

A bare-metal RISC-V workload of only **2 instructions** deterministically (5/5 runs, **standalone with `--no-diff`, no NEMU/Spike needed**) trips the `TrapTvalMod` assertion in `src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala:52`:

```text
Assertion failed at /work/XiangShan/build/rtl/TrapTvalMod.sv:107.
Assertion failed at TrapTvalMod.scala:52     # when(io.clear) { assert(valid) }
```

The exact same Scala assertion also reproduces 5/5 standalone on an older `v3.2.2-alpha` (`16ae9ddc`) build (`TrapTvalMod.sv:131`).

**Root cause (verified cycle-by-cycle in FST waveform)**:
`TrapTvalMod` assumes a strict 1-to-1 pairing between its **set path** (`io.trapTargetPc.valid`, driven by CSR `trapEntry*Event` in `NewCSR.scala`) and its **clear path** (`io.clear := csrIn.exception.valid && csrIn.exception.bits.isFetchMalAddr` in `CSR.scala:206-209`).

When software sets `mtvec` to an unfetchable address (`0xffff_ffff_ffff_ffff`) and triggers an illegal-instruction trap:
1. **Trap 1**: `trapEntryMEvent` fires (`t=8451`) → sets `TrapTvalMod.valid = 1` and sets `mstatus.MDT = 1`. The subsequent wild-`mtvec` instruction access fault commits (`isFetchMalAddr = 1`) and pulses `io.clear` 1 (`t=8469`), consuming `valid` (`1 -> 0`).
2. **Trap 2 (Double Trap → RNMI)**: Because `MDT = 1`, `dbltrpToMN` routes the trap to `trapEntryMNEvent` (`t=8470`) → sets `TrapTvalMod.valid = 1` a second time, **and clears `mnstatus.NMIE = 0`**. The second wild fetch fault commits and pulses `io.clear` 2 (`t=8488`), consuming `valid` (`1 -> 0` at `t=8489`).
3. **Trap 3 (Both Trap Entries Masked)**: Now **`mstatus.MDT == 1` AND `mnstatus.NMIE == 0`**. In `NewCSR.scala:836-837` (`NewCSR.scala:846-847` on latest `kunminghu-v3`), `trapEntryMEvent` is gated off by `!dbltrpToMN` and `trapEntryMNEvent` is gated off by `mnstatus.regOut.NMIE`. Consequently, **no trap-entry event fires and `io.trapTargetPc.valid` stalls completely (`valid` stays `0`)**. However, the frontend/ROB continues committing the wild fetch fault (`isFetchMalAddr = 1`), firing `io.clear` 
3 at `t=8507` while `valid == 0`, tripping `when(io.clear) { assert(valid) }`.

Full logs, environment snapshot, minimal 2-instruction workload, and waveform trace JSON are uploaded as an attachment (`issue_2_traptvalmod_clear_attachments.tar.gz`). [issue_2_traptvalmod_clear_attachments.tar.gz](https://github.com/user-attachments/files/36688439/issue_2_traptvalmod_clear_attachments.tar.gz)

### Expected behavior

Even under a software-induced trap-to-unfetchable-`mtvec` storm that enters double-trap + NMIE-masked state, `TrapTvalMod` should not violate an internal RTL assertion or halt/corrupt hardware state.

Specifically, the set/clear contract of `TrapTvalMod` should handle the `dbltrpToMN && !NMIE` corner gracefully—for example:
- On `io.clear && !valid`, fall back to `csrIn.exception.bits.pc` (or keep `tval` valid) rather than asserting; or
- Continue generating the `targetPc` update (or explicitly exempt `io.clear`) when all trap-entry events are masked in the double-trap / `NMIE == 0` state.

### Environment

- Hardware
  - CPU: AMD EPYC 9654 (64 logical CPUs)
  - Memory (GB): 121 GiB total (~102 GiB available)
  - Storage (GB): 1007 GiB total (~610 GiB available)
- Software
  - Operating system: Ubuntu 24.04.5 LTS (Linux kernel 7.0.0-28-generic x86_64); original RTL & `emu` built in official `ghcr.io/openxiangshan/xs-env:latest` container
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - clang version: clang 21 (inside `ghcr.io/openxiangshan/xs-env:latest`)
  - java version: JDK 21 (build container) / OpenJDK 17.0.21 (host)
  - mill version: `0.12.17` (inside `ghcr.io/openxiangshan/xs-env:latest`)
  - verilator version: `5.052` (original `emu` build) / `Verilator 5.055 devel rev v5.054-573-g822dc1e5a` (FST trace rebuild on identical generated RTL)
- Repo
  - XiangShan commit id: `9d4e20172c7ed53b66674e54803204c2c7227d75` (clean working tree; also reproduces on `16ae9ddcda54fc9a2fddffad73174cf793ac7814`; static inspection confirms identical `TrapTvalMod.scala:52` and `NewCSR.scala:846-847` logic remains unchanged on `kunminghu-v3` HEAD `9b0eeb0a578200b0cff50e0f03f10d459adef1ab`)
  - Key submodules: `XSCache` `dfd3edcf42b772e2a21178579b93bafc956f99b8`, `difftest` `45638f5145aa9c7eee85cd9b08eb962ee46b586`, `rocket-chip` `a2df1a42399cfe2b343eeb5293796268dc2bc211`, `utility` `44f500cd2ddd95138d402ae4b580fb84c3289ec`
  - NEMU commit id: N/A — bug reproduces 5/5 **standalone (`--no-diff`)** with no reference model enabled
- Build & Run
  - Build command: `make emu EMU_THREADS=8 IN_XSDEV_DOCKER=y MAKEFLAGS="-j16"` (`CONFIG=DefaultConfig`, `ISSUE=E.b`, `NUM_CORES=1`)
  - Run command: `./build/emu -i trap-tval-2word.bin --max-cycles 30000 -F preset_flash.bin --ram-size=256MB --no-diff`
  - Detailed environment output (`env_info.txt`) and workload are included in the attached archive `issue_2_traptvalmod_clear_attachments.tar.gz`.

### To Reproduce

1. Build `emu` on `kunminghu-v3` with `DefaultConfig` (`ISSUE=E.b`, `NUM_CORES=1`):
   ```bash
   make emu EMU_THREADS=8
   ```
2. Extract the attached archive `issue_2_traptvalmod_clear_attachments.tar.gz` (contains `trap-tval-2word.{bin,elf,asm,json}` and `preset_flash.bin`).
3. Run the 2-instruction minimal workload **standalone (`--no-diff`)**:
   ```bash
   ./build/emu -i trap-tval-2word.bin --max-cycles 30000 \
     -F preset_flash.bin --ram-size=256MB --no-diff
   ```
4. Simulation deterministically aborts 5/5 times at `cycleCnt = 8508` (`instrCnt = 90`) with:
   ```text
   Assertion failed at /work/XiangShan/build/rtl/TrapTvalMod.sv:107.
   Assertion failed at TrapTvalMod.scala:52
   ```

**Minimal workload core instructions (body at `0x80002000`; `x9` initialized to `0xffffffffffffffff`)**:
```asm
0x80002000: 305493f3  csrrw  x7, 0x305, x9   # mtvec := 0xffff_ffff_ffff_ffff
0x80002004: f00ff773  csrrci x14, 0xf00, 31  # write read-only mvendorid -> illegal-instruction trap
```


### Additional context

### Cycle-Accurate Waveform Timeline (`trap-tval-2word.fst`, cycles `8300..8570`)

Observed at `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.trapTvalMod`:

| Cycle (`t`) | Event | Key Signal Values |
|---|---|---|
| `8448` | Exception 1 (`csrrci 0xf00` illegal instr) | `rob_exception_valid=1`, `isFetchMalAddr=0` |
| `8451` | **Set 1** (`trapEntryMEvent`) | `io_targetPc_valid=1`, `pc=0xfffffffffffffffc`, `raiseIAF=1`, **`mstatus.MDT` becomes `1`** |
| `8452` | `TrapTvalMod` latched | `valid=1`, `tval=0xfffffffffffffffc` |
| `8467` | Exception 2 (wild `mtvec` fetch fault) | `rob_exception_valid=1`, `isFetchMalAddr=1` |
| `8469` | **Clear 1** (healthy) | `io_clear=1`, `valid=1`, `MDT=1`, `NMIE=1` |
| `8470` | **Set 2** (`trapEntryMNEvent`, double-trap → RNMI) | `io_targetPc_valid=1`, **`mnstatus.NMIE` cleared to `0`** (`valid` becomes `1` at `8471`) |
| `8486` | Exception 3 (wild fetch fault) | `rob_exception_valid=1`, `isFetchMalAddr=1` |
| `8488` | **Clear 2** (healthy, then set path stalls!) | `io_clear=1`, `valid=1` (`valid -> 0` at `8489`), `MDT=1`, `NMIE=0` → **no Set 3 generated** |
| `8505` | Exception 4 (wild fetch fault) | `rob_exception_valid=1`, `isFetchMalAddr=1` |
| **`8507`** | **Clear 3 → ASSERTION FAILURE** | **`io_clear=1`, `valid=0`, `MDT=1`, `NMIE=0`** → trips `TrapTvalMod.sv:107` (`TrapTvalMod.scala:52`) |

Summary counts in window: `rob_exception_valid` = 4 pulses, `io_clear` = **3 pulses** (`8469/8488/8507`), `io_targetPc_valid` = **2 pulses** (`8451/8470`).

### Exact RTL/Scala References
- Assertion: `src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala:52` (`when(io.clear) { assert(valid) }`)
- Clear driver: `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:206-209` (`io.clear := csrIn.exception.valid && csrIn.exception.bits.isFetchMalAddr`)
- Set driver: `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1191-1208`
- Double-gating root cause: `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:836-837` (on latest `kunminghu-v3` HEAD `9b0eeb0a5782`: `NewCSR.scala:846-847`)

### Related Issues Checked
- Distinct from `#7186` / PR `#7193` (which concern `clearFromFlush` ignoring same-slot `flushItself` redirects).

### AI Assistance Disclosure
- This minimal PoC was found during delta minimization of an LLM-fuzzed crash, and this report was drafted with AI assistance (Antigravity / Claude). All assertions, minimal binaries, FST waveform traces, and Scala/RTL line references were independently verified locally.
