### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

When a fetch block crosses two 64-byte cache lines (`isCrossLine = true`), `ICacheMainPipe` and `Ifu` lose the per-cacheline fault origin across **both** the TileLink MSHR exception path and the L1 ICache SRAM ECC parity path, collapsing a fault that occurs exclusively on speculative cache line 1 (`port 1`) onto the first aligned instruction in clean cache line 0 (`port 0`):

1. **TileLink `denied` (`Af`) and `corrupt` (`Hwe`) reduction in `ICacheMainPipe.scala:369-376`:**
   - `s1_tlException(reqIdx)` reduces `s1_mshrValid(reqIdx).reduce(_ || _)` across both cacheline ports into a single request-level `ExceptionType`, discarding whether line 0 or line 1 faulted before sending `req.icacheMeta.exception` to `Ifu`.
2. **SRAM ECC parity OR-reduction in `Ifu.scala:244-248`:**
   - Although `ICacheMainPipe.scala:539` sends per-line parity error signals (`io.toIfu.corrupt(reqIdx)(0..1)`), `Ifu.scala:244` merges them via `io.fromICache.corrupt(i).reduce(_ || _)` (explicitly marked `// FIXME: how to distinguish between Ecc failures in different cachelines`).
3. **Block truncation and misattribution in `Ifu.scala:255-263, 300-304, 589-601`:**
   - Whenever `s1_exception(0)` is asserted, `s1_instrCount` truncates the entire fetch block to **`1` instruction**, and `s1_icacheExceptionIdx` / `s2_icacheExceptionMask` attach the exception to the **first aligned instruction** (normally at `startVAddr`, or including a preceding cross-block half-instruction if present).
   - Consequently, valid instructions residing wholly inside clean cache line 0 before the line boundary are discarded, and **if control flow leaves before line 1** (e.g., an unconditional `jal` at `+0x03c` in clean line 0), the processor raises a **spurious architectural `EX_HWE` (`mcause = 19`) or `Af` trap on an instruction in clean line 0 that never consumed line 1**. Even on sequential fall-through, older valid instructions in line 0 are skipped and `mepc` (plus `mtval` for `Af`) blames the wrong instruction.

In our full-core bare-metal reproducer (`poc/poc.S`), each 4 KiB test block places `addi s0, zero, 0x123` at `+0x038` and `jal x0, safe_target` at `+0x03c` (wholly in clean Line 0, unconditionally leaving control flow before Line 1 at `+0x040`). After warming both Line 0 and Line 1 into L1 ICache, we use XiangShan's real `ICacheCtrlUnit` (`0x38022080` / `0x38022088`) to inject a parity error into **Line 1 ONLY** (`+0x040`, testing both DataArray and MetaArray targets), then jump to `+0x038`.

Verbatim observed output from running `./poc/run_poc.sh` on `./build/emu --no-diff -C 100000` (`DefaultConfig`, `NUM_CORES=1`):

```text
=== BUG-09 E2E: Cross-Line Line-1 ECC Misattributed to Clean Line 0 ===
[CTRL clean L1] traps=0x0 s0=0x123
[INJ-A Data L1] pa=0x80002040 st=0x2
[WIT-A Data L1] traps=0x1 mcause=0x13 mepc=0x80002038 s0=0x0
[INJ-B Meta L1] pa=0x80003040 st=0x2
[WIT-B Meta L1] traps=0x1 mcause=0x13 mepc=0x80003038 s0=0x0
predicate_result = icachemainpipe_ifu_crossline_fault_collapse_e2e_reproduced
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000318
Core-0 instrCnt = 5,284, cycleCnt = 37,364, IPC = 0.141420
```

- **Control (clean Line 1)**: executes `0x80001038: addi s0, zero, 0x123` + `0x8000103c: jal x0, safe_target` cleanly (`traps=0x0`, `s0=0x123`).
- **Witness A (DataArray parity error on Line 1 `0x80002040` ONLY, `iStatus=2`)**: raises a **spurious `EX_HWE` (`mcause = 0x13 = 19`)** at **`mepc = 0x80002038`** (clean Line 0!) and suppresses `addi s0, zero, 0x123` (`s0 = 0x0`).
- **Witness B (MetaArray parity error on Line 1 `0x80003040` ONLY, `iStatus=2`)**: raises a **spurious `EX_HWE` (`mcause = 0x13 = 19`)** at **`mepc = 0x80003038`** (clean Line 0!) and suppresses `addi s0, zero, 0x123` (`s0 = 0x0`).


### Expected behavior

Per the RISC-V Privileged Architecture (§1.6 & §3.1.15–3.1.16, precise exceptions), faults on speculative bytes in cache line 1 must never suppress older valid instructions wholly contained in clean cache line 0:
- In the reproducer above, because clean line 0 contains `+0x038: addi s0, zero, 0x123` followed by `+0x03c: jal x0, safe_target` (leaving control flow before cache line 1), **both** instructions must retire with `s0 == 0x123` and **zero traps** (`traps == 0`).
- On sequential execution reaching cache line 1, all earlier valid instructions wholly in clean line 0 must remain intact and any line-1-only `Af`/`Hwe` exception must attach strictly to the earliest valid instruction whose bytes intersect cache line 1 (with `mepc` pointing to that instruction and informative `mtval` for `Af` / straddling RVI).

Expected (fixed) invariant predicates:

```text
// Line-1-only fault must NOT suppress valid older instructions wholly in clean Line 0:
(line0_clean && line1_fault && control_leaves_in_line0) -> (traps == 0 && s0 == 0x123)

// When sequential flow reaches Line 1, exceptionMask must NOT blame an instruction wholly in clean Line 0:
(line0_clean && line1_fault && ibuf.exceptionType != None) -> !(ibuf.exceptionMask[0] && instr0_wholly_in_line0)
```

### Environment

- Branch: `kunminghu-v3`
- XiangShan HEAD: `015c647a026c519a437c7c20937458a62647c5a0`
- Emulator configuration: `top.DefaultConfig` (`NUM_CORES=1`) -> `XSCoreBase.frontend` -> `FrontendInlinedImp` -> `ICacheImp.mainPipe` (`ICacheMainPipe`, `ICacheCtrlUnit` at `0x38022080`, parity enabled at reset) -> `Ifu` (64-byte fetch block, 64-byte cache lines, `PortNumber = 2`).

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839433/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly test (`_start` at `0x80000000`) testing a clean control cross-line block (`+0x038: addi s0, zero, 0x123; +0x03c: jal safe_target`), a DataArray Line-1-only ECC injection witness via `ICacheCtrlUnit` (`0x38022080`), and a MetaArray Line-1-only ECC injection witness, logging trap counts, `mcause`, `mepc`, and `s0` over UARTLite (`0x40600000`).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh` — One-shot build & reproduction script compiling `poc.S` -> `build/poc.bin`, executing `./build/emu --no-diff -C 100000`, saving `poc/reproduced.log`, and exiting `0` iff control succeeds cleanly and both Line-1-only ECC witnesses take spurious `mcause=19` at clean Line 0 with `s0=0`.
4. `poc/reproduced.log` — Verbatim full-core output captured on this machine.
5. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 RTL harness directly wiring `ICacheMainPipe.sv` -> `Ifu.sv`, additionally reproducing TileLink `denied` (`Af`) and `corrupt` (`Hwe`) collapse paths alongside SRAM ECC.

Commands:

```bash
./run_poc.sh
```

Verbatim observed summary from `poc/reproduced.log`:

```text
=== BUG-09 E2E: Cross-Line Line-1 ECC Misattributed to Clean Line 0 ===
[CTRL clean L1] traps=0x0 s0=0x123
[INJ-A Data L1] pa=0x80002040 st=0x2
[WIT-A Data L1] traps=0x1 mcause=0x13 mepc=0x80002038 s0=0x0
[INJ-B Meta L1] pa=0x80003040 st=0x2
[WIT-B Meta L1] traps=0x1 mcause=0x13 mepc=0x80003038 s0=0x0
predicate_result = icachemainpipe_ifu_crossline_fault_collapse_e2e_reproduced
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000318
Core-0 instrCnt = 5,284, cycleCnt = 37,364, IPC = 0.141420
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala:369-376`** (merges port 0 and port 1 TileLink MSHR exceptions):
```scala
  private val s1_tlException = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val reg = Reg(new ExceptionType)
    when(s1_mshrValid(reqIdx).reduce(_ || _)) {
      reg := reg || ExceptionType.fromTileLink(fromMiss.bits.corrupt, fromMiss.bits.denied, canAssert = fromMiss.valid)
    }.elsewhen(s0_fire) {
      reg := ExceptionType.None
    }
    reg
  })
```

2. **`src/main/scala/xiangshan/frontend/ifu/Ifu.scala:241-263, 300-304`** (ORs per-line ECC bits and truncates the entire block to 1 instruction at the first aligned slot):
```scala
  private val s1_icacheMeta = WireDefault(s1_icacheMetaIn)
  s1_icacheMeta.zipWithIndex.foreach { case (meta, i) =>
    meta.exception := s1_icacheMetaIn(i).exception || ExceptionType.fromEcc(
      io.fromICache.corrupt(i).reduce(_ || _), // FIXME: how to distinguish between Ecc failures in different cachelines
      s1_valid
    )
  }
...
  private val s1_instrCount = MuxCase(
    s1_specInstrCount,
    Seq(
      s1_exception(0)    -> 1.U((log2Ceil(FetchBlockInstNum) + 1).W),
      s1_invalidTaken(0) -> s1_firstInstrCount,
      s1_exception(1)    -> (s1_firstInstrCount +& 1.U)
    )
  )
...
  private val s1_icacheExceptionIdx = Mux(
    s1_icacheMeta(0).exception.hasException,
    s1_alignShiftInstrNum,
    s1_alignShiftInstrNum +& s1_firstInstrCount
  )
```

*(Note per independent review: `mepc` attaches to the first **aligned instruction** in `s1_icacheExceptionIdx`, which may include a preceding cross-block half-instruction rather than unconditionally `startVAddr`; for `Hwe`, writing zero to `mtval` is permitted by RISC-V, whereas the misattributed `mepc` and premature trap on clean line 0 remain architectural correctness failures.)*

#### Recommended RTL fix

Carry TileLink `Af`/`Hwe` and SRAM ECC `Hwe` **per request and per cache line** (`Vec(PortNumber, new ExceptionType)`) across the `ICacheMainPipe -> Ifu` interface:
1. In `ICacheMainPipe`, maintain `s1_tlException(reqIdx)(portIdx)` per line instead of reducing `s1_mshrValid(reqIdx).reduce(_ || _)`.
2. In `Ifu`, compute the cacheline boundary offset within the fetch block; if only line 1 faults, retain all complete valid instructions wholly within clean line 0 (and honor any taken control transfer exiting before line 1 with zero exception!). Only if sequential fetch reaches line 1 should the exception truncate at and attach `exceptionMask` to the earliest valid instruction whose bytes intersect line 1 (setting cross-boundary `mtval` adjustment when a 32-bit instruction straddles the 64-byte line boundary).
