### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

`TrapTvalMod` latches the full 64-bit faulting target address (`tval`) and ROB slot (`robIdx`) of a backend jump/`xret` redirect (`updateFromFlush`) or trap vector (`io.targetPc`), so that `NewCSR` can populate `*epc` and `*tval` when the truncated frontend PC subsequently commits an instruction fetch fault (`isFetchMalAddr`). However, when `valid` is already set, line 39 clears `valid` on a non-faulting redirect (`clearFromFlush`) only when `flush.bits.robIdx.isBeforeSlot(robIdx)` is strictly true, ignoring `flush.bits.level` (`RedirectLevel.flush` / `flushItself()`):

- [`TrapTvalMod.scala#L27-L52`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala#L27-L52)
- [`Rob.scala#L543`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/rob/Rob.scala#L543), [`#L610-L664`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/rob/Rob.scala#L610-L664)
- [`CSR.scala#L216-L219`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala#L216-L219)

```scala
  }.elsewhen(valid) {
    when(updateFromFlush && io.fromCtrlBlock.flush.bits.robIdx.isBeforeSlot(robIdx)) {
      valid := true.B
      tval := io.fromCtrlBlock.flush.bits.fullTarget
      robIdx := io.fromCtrlBlock.flush.bits.robIdx
    }.elsewhen(clearFromFlush && io.fromCtrlBlock.flush.bits.robIdx.isBeforeSlot(robIdx) || io.clear) {
      valid := false.B
    }
  }
```

When an instruction `I1` (e.g. `jalr` to a non-canonical `Sv39` address `T_spec = 0xDEAD_BEEF_0000_1000` at ROB slot `R1`, which has `interruptSafe = true`) executes speculatively out-of-order while older instructions (such as loads with `interruptSafe = false`) are still completing:
1. `JumpUnit` emits `updateFromFlush = true` (`level = flushAfter, robIdx = R1, backendIPF = 1`), latching `valid = true, tval = T_spec, robIdx = R1` in `TrapTvalMod`.
2. When the older loads commit and `deqPtr` reaches `R1`, a pending interrupt (e.g. `Sstc` `STIP`) is taken on `R1` before `R1` commits. `Rob` emits `flushOut` with `robIdx = R1`, `level = RedirectLevel.flush` (`flushItself`), and `hasBackendFault = false`, while `io.clear` (`exception.valid && isFetchMalAddr`) is `false`.
3. Because `R1.isBeforeSlot(R1)` is `false`, `TrapTvalMod` fails to clear `valid`, and `Rename` rolls ROB allocation back to `R1`.
4. Across the next 160-entry ROB window (`!R_new.isBeforeSlot(R1)`), any real architectural jump/`xret` to a faulting 64-bit target `T_arch` (e.g. `0xCAFE_BABE_0000_2000`) cannot overwrite `TrapTvalMod` (`R_new.isBeforeSlot(R1)` is `false`), so when the target fetch faults with `isFetchMalAddr = true`, `NewCSR` writes the stale, never-committed `T_spec` (`0xDEAD_BEEF_0000_1000`) into **both** `*epc` and `*tval`.

### Expected behavior

When the instruction at `robIdx` that populated `TrapTvalMod` via `updateFromFlush` is itself flushed before retirement (`flushItself` at the same `robIdx`), `TrapTvalMod` must invalidate the speculative entry so subsequent architectural fetch faults report their own 64-bit faulting address in `*epc` and `*tval`.

### Environment

- Software: Ubuntu 22.04.5 LTS / 24.04 LTS, gcc 11.4 / 13.3, Verilator 5.052, `riscv64-unknown-elf-gcc` 10.2.0 / 13.2.0, Spike 1.1.1-dev
- Repo:
  - Standalone `TrapTvalMod` verification (`tb_traptval_flush.sv`): matches `266718a739ffcc3472c3ecf0d9852ec35aa636aa` (`kunminghu-v3` HEAD, `DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `3c75c53c90` (`TrapTvalMod.scala`, `Rob.scala`, and `CompressUnit.scala` have zero changes affecting this path through `266718a739ff`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core runs use our standalone Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store signature monitors; no testbench stimulus changes needed for this reproducer).
  - Full-core `fix` check applies `fix.diff` to `TrapTvalMod.sv` and connects `io_flush_bits_level` in `CSR.sv`.

### To Reproduce

Reproducer files (`repro_traptval.S`, `link.ld`, `tb_traptval_flush.sv`, `TrapTvalModNaiveFix.sv`, `TrapTvalModFix.sv`, `xstop_vs_spike.log`, and `fix.diff`): https://gist.github.com/fireceW/06b81b2d6e0e5e1ed3e3349bd0fcc107

1. **Full-core `XSTop` vs `Spike` bare-metal test (`repro_traptval.S`)**:
   - Runs in `Sv39` S-mode with `STIP` and `EX_IPF` delegated to S-mode and `Sstc` (`menvcfg.STCE = 1`) enabled:
     - **Case 1 (Control 1)**: clean architectural `jalr` to `0xCAFE_BABE_0000_2000` -> both `Spike` and `XSTop` report `scause = 12, sepc = stval = 0xCAFE_BABE_0000_2000`.
     - **Case 2 (Control 2)**: speculative `jalr` to `0xDEAD_BEEF_0000_1000` squashed by an *older* taken branch (`R_br < R_jalr`), followed by architectural `jalr` to `0xCAFE_BABE_0000_2000` -> both `Spike` and `XSTop` report `sepc = stval = 0xCAFE_BABE_0000_2000`.
     - **Case 3 (Same-slot `flushItself`)**: arms `stimecmp = 0` (`STIP` pending), enables `sstatus.SIE = 1` via `csrrs`, executes dependent cache-miss loads (`R0..R1`, `interruptSafe = false`) followed immediately by `spec_jalr: jalr x0, s1, 0` (`R2`, `s1 = 0xDEAD_BEEF_0000_1000`, `interruptSafe = true`). `spec_jalr` executes out-of-order in `JumpUnit` while the loads wait on memory; once the loads commit, `Rob` takes `STIP` right at `spec_jalr` (`sepc = 0x8000_01b4`), the `STIP` handler redirects to `case3_arch_jalr` (`jalr x0, s2, 0` with `s2 = 0xCAFE_BABE_0000_2000`), and `EX_IPF` is taken:

| Case | `Spike` (`sepc` / `stval`) | `XSTop` `orig` (`sepc` / `stval`) | `XSTop` `fix` |
|---|---|---|---|
| Case 1 (clean `jalr`) | `0xcafebabe00002000` / `0xcafebabe00002000` | `0xcafebabe00002000` / `0xcafebabe00002000` | matches `Spike` |
| Case 2 (older branch flush) | `0xcafebabe00002000` / `0xcafebabe00002000` | `0xcafebabe00002000` / `0xcafebabe00002000` | matches `Spike` |
| Case 3 (same-slot `flushItself` at `0x800001b4`) | `0xcafebabe00002000` / `0xcafebabe00002000` | **`0xdeadbeef00001000` / `0xdeadbeef00001000`** | matches `Spike` |

2. **Standalone Verilator check (`tb_traptval_flush.sv`, directed + 200,000 random pipeline transactions)**:

```text
[Test1 Same-Slot flushItself] EXP=0xCAFEBABE00002000 | ORIG=0xdeadbeef00001000 (ok=1) | NAIVE=0xcafebabe00002000 (ok=1) | FIX=0xcafebabe00002000 (ok=1)
[Test2 xtvec T2->T3 Gate] EXP=0xBAD07EC000000000 (ok=1) | ORIG=0xbad07ec000000000 (ok=1) | NAIVE=0xbad07ec000000000 (ok=0) | FIX=0xbad07ec000000000 (ok=1)
[Test3 Wrap Commit Gate ] EXP=0xABCDEF0123456780 (ok=1) | ORIG=0xabcdef0123456780 (ok=1) | NAIVE=0xabcdef0123456780 (ok=1) | FIX=0xabcdef0123456780 (ok=1)
=====================================================================
[200,000-Tx Fuzz Summary]
  ORIG  (Upstream HEAD) : tval_mismatches=6159  assert_failures=0
  NAIVE (needFlush only): tval_mismatches=0  assert_failures=26786
  FIX   (fromTargetPc)  : tval_mismatches=0  assert_failures=0
=====================================================================
```

### Additional context

- **Pipeline timing note when fixing line 39 (`T2 -> T3` `xtvec` fault offset)**: in `CtrlBlock` ([`CtrlBlock.scala#L395-L398`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/CtrlBlock.scala#L395-L398)), `csr.redirect` (`io.fromCtrlBlock.flush`) arrives at `T2` while `csr.exception` (`io.clear`) arrives one cycle later at `T3`. When `TrapTvalMod` was populated by a faulting `xtvec` (`io.targetPc.valid && raiseFault`), `robIdx` was set to `robDeqPtr = R0`, and the faulting instruction fetched from `xtvec` also traps at `R0` (`level = flushItself`). Replacing `isBeforeSlot` unconditionally with `robIdx.needFlush(io.fromCtrlBlock.flush)` (`NAIVE` above) clears `valid` at `T2` and trips `when(io.clear) { assert(valid) }` ([`TrapTvalMod.scala#L52`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala#L52)) at `T3`. Tracking a 1-bit `fromTargetPc` register (applying `robIdx.needFlush(flush)` to jump/`xret` entries while keeping `isBeforeSlot` + `io.clear` for `targetPc` entries, as in `fix.diff`) avoids the `T2 -> T3` assertion failure.
- Open PR #6895 (`refactor(redirect): precompute redirect flush boundaries`) does not modify `TrapTvalMod.scala`. Note that `kunminghu-v2` (`be04022a0137`, `TrapTvalMod.scala#L39`) also uses strict `isBefore(...)` without checking `flushItself()`.
