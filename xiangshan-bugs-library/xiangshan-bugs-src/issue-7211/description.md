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

In `NewCSR.scala`, `handlerCanRaiseBreakpoint` (lines 1313–1317) computes the `Sdtrig` native-trigger (`action = 0`) reentrancy check in the **destination handler mode** (allowing RNMI `trapEntryMNEvent` when `mstatus.MIE == 1`), whereas 13 lines earlier `trapTriggerMatcher.in.canRaiseBreakpoint` (line 1300) is wired to `triggerCanRaiseBpExp`, the **pre-trap source-mode** gate used for fetch/memory triggers:

- [`NewCSR.scala#L1283-L1325`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1283-L1325)
- [`TrapTrigger.scala#L38-L42`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/backend/fu/NewCSR/TrapTrigger.scala#L38-L42)

```scala
  val triggerCanRaiseBpExp = !(privState.isModeM && !mstatus.regOut.MIE ||
    medeleg.regOut.EX_BP && privState.isModeHS && !mstatus.sstatus.SIE ||
    medeleg.regOut.EX_BP && hedeleg.regOut.EX_BP && privState.isModeVS && !vsstatus.regOut.SIE)
  ...
  trapTriggerMatcher.in.canRaiseBreakpoint := triggerCanRaiseBpExp   // <-- line 1300: pre-trap source-mode gate
  ...
  // Native triggers also obey reentrancy protection in the handler mode.
  // Trap entry clears that mode's xIE, so action0 is allowed only when the
  // breakpoint goes to a higher privilege. RNMI retains MIE unchanged.
  val handlerCanRaiseBreakpoint = MuxCase(false.B, Seq(
    trapEntryMNEvent.valid -> mstatus.regOut.MIE.asBool,
    trapEntryHSEvent.valid -> !medeleg.regOut.EX_BP.asBool,
    trapEntryVSEvent.valid -> !(medeleg.regOut.EX_BP.asBool && hedeleg.regOut.EX_BP.asBool),
  ))
```

Because `TrapTriggerMatcher` requires `in.canRaiseBreakpoint` for any `action = 0` slot to match (`actionAllowed`), `matchedTrapTriggerAction` is already forced to `TriggerAction.None` before reaching line 1323 whenever `triggerCanRaiseBpExp` is `false` in the interrupted context:
1. **HS-mode with `medeleg.EX_BP = 1`, `sstatus.SIE = 0`, `mstatus.MIE = 1`, `mnstatus.NMIE = 1`**: when an external `Smrnmi` RNMI arrives with `itrigger(TYPE=4, NMI=1, S=1, ACTION=0)` armed, the hart traps to M-mode (`trapEntryMNEvent.valid = true`, `handlerCanRaiseBreakpoint = true`), yet `triggerCanRaiseBpExp` is `false` due to HS-mode `sstatus.SIE = 0`, so `io.toDecode.trapTrigger.bits` outputs `None (0xF)` instead of `OtherTrigger (0xD)`. (By contrast, if `sstatus.SIE = 1` under the exact same M-mode state, `itrigger` fires `0xD`.)
2. **VS-mode with `medeleg.EX_BP = 1`, `hedeleg.EX_BP = 1`, `vsstatus.SIE = 0`, `mstatus.MIE = 1`, `mnstatus.NMIE = 1`**: clearing `vsstatus.SIE = 0` inside VS-mode makes `triggerCanRaiseBpExp = false` and likewise suppresses M-mode RNMI `itrigger(TYPE=4, NMI=1, VS=1, ACTION=0)`.

### Expected behavior

Per RISC-V `Sdtrig` ("Native Triggers" and `itrigger`), `itrigger` mode bits (`m`/`s`/`u`/`vs`/`vu`) match the interrupted privilege mode, while `action = 0` reentrancy protection depends on the privilege mode and interrupt-enable state in which the trap handler executes (as implemented in Spike's `trap_common_t::detect_trap_match` -> `common_match(proc, true)` and in `NewCSR.scala`'s `handlerCanRaiseBreakpoint`). Whether an RNMI `itrigger(NMI=1, action=0)` fires on entry to M-mode must depend on M-mode handler state (`mstatus.MIE`), not on the interrupted HS-mode `sstatus.SIE` or VS-mode `vsstatus.SIE`.

### Environment

- Software: Ubuntu 22.04.5 LTS / 24.04 LTS, gcc 11.4 / 13.3, Verilator 5.020 / 5.052, `riscv64-unknown-elf-gcc` 10.2.0 / 13.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `47611becf66bebe8e48856b1accb5993ba71ff23` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `3c75c53c90` (`TrapTrigger.scala`, `DecodeDebug.scala`, and the `trapTriggerMatcher` / `handlerCanRaiseBreakpoint` logic in `NewCSR.scala` are identical through `47611becf6`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core runs use our standalone Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store monitors, plus an MMIO write hook at `0x40600008` that pulses top-level `XSTop.nmi_0_0` (`NMI_31`) for 16 cycles 40 cycles after the store).
  - Full-core `fix` check wires `handlerCanRaiseBreakpoint` to `trapTriggerMatcher.in.canRaiseBreakpoint` in `NewCSR.sv` (`fix.diff`).

### To Reproduce

Reproducer files (`repro_rnmi_itrigger.S`, `link.ld`, `tb_newcsr_traptrigger.sv`, `mk_newcsr_fix.py`, `xstop_runs.log`, and `fix.diff`): `https://gist.github.com/fireceW/debf754a9dd566b2a4055ba217414d41`

1. **Standalone Verilator `NewCSR + DecodeDebug` check (`tb_newcsr_traptrigger.sv`)**:

```text
[TEST 1: HS-mode + RNMI (medeleg.EX_BP=1, SIE=0, MIE=1)]
  ORIG: csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xD) -> FAIL (MISMATCH)
  FIX : csr.trapTrigger=0xd, DecodeDebug.action0=0xd  (expected 0xD) -> PASS
[TEST 2: VS-mode + RNMI (medeleg.EX_BP=1, hedeleg.EX_BP=1, vsstatus.SIE=0, MIE=1)]
  ORIG: csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xD) -> FAIL (MISMATCH)
  FIX : csr.trapTrigger=0xd, DecodeDebug.action0=0xd  (expected 0xD) -> PASS
[TEST 3: NegCtrl A — HS-mode + RNMI with mstatus.MIE=0 (reentrancy guard active)]
  ORIG: csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xF) -> PASS
  FIX : csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xF) -> PASS
[TEST 4: NegCtrl B — HS-mode + HS-delegated EX_II (medeleg.EX_BP=1, pre-trap SIE=1)]
  ORIG: csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xF) -> PASS
  FIX : csr.trapTrigger=0xf, DecodeDebug.action0=0xf  (expected 0xF) -> PASS
[TEST 5: NegCtrl C — HS-mode + HS-delegated EX_II (medeleg.EX_BP=0, SIE=0)]
  ORIG: csr.trapTrigger=0xd, DecodeDebug.action0=0xd  (expected 0xD) -> PASS
  FIX : csr.trapTrigger=0xd, DecodeDebug.action0=0xd  (expected 0xD) -> PASS
```

2. **Full-core `XSTop` bare-metal test (`repro_rnmi_itrigger.S`, `-DCASE=1..6`)**:
   - Note that under `Smdbltrp` + `Smrnmi` ([`NewCSR.scala#L1742-L1748`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1742-L1748)), when `itrigger(NMI=1, action=0)` marks the first RNMI handler instruction with `OtherTrigger (EX_BP)` while `mnstatus.NMIE = 0` (`dcsr.CETRIG = 0`), retiring that `EX_BP` at ROB head enters `criticalErrorState` before the first RNMI handler instruction executes, whereas when `itrigger` does not fire, the RNMI handler executes normally and returns via `mnret`:
   - `CASE=1` (HS-mode, `medeleg.EX_BP=1, sstatus.SIE=1, mstatus.MIE=1` + `NMI_31`): `itrigger` fires on both `orig` and `fix`.
   - `CASE=2` (HS-mode, `medeleg.EX_BP=1, sstatus.SIE=0, mstatus.MIE=1` + `NMI_31`): **`orig` misses `itrigger`** (RNMI handler executes uninterrupted); `fix` fires `itrigger` (matching `CASE=1`).
   - `CASE=3` (VS-mode, `medeleg.EX_BP=1, hedeleg.EX_BP=1, vsstatus.SIE=0, mstatus.MIE=1` + `NMI_31`): **`orig` misses `itrigger`**; `fix` fires `itrigger`.
   - `CASE=4` (Control 1: HS-mode, `sstatus.SIE=1, mstatus.MIE=0` + `NMI_31`): suppressed on both `orig` and `fix`.
   - `CASE=5, 6` (Controls 2 & 3: HS-mode `etrigger` on delegated `EX_II` with `medeleg.EX_BP=1, SIE=1` vs `medeleg.EX_BP=0, SIE=0`): `Spike`, `XSTop orig`, and `XSTop fix` all match.

### Additional context

- Moving `handlerCanRaiseBreakpoint` above `trapTriggerMatcher` and setting `trapTriggerMatcher.in.canRaiseBreakpoint := handlerCanRaiseBreakpoint` (introduced in PR `#6942`, `kunminghu-v3` only) removes the pre-trap `SIE` dependency while preserving all handler-mode reentrancy checks.
- Also note the architectural interaction between `Sdtrig` (`mstatus.MIE` check) and `Smdbltrp` + `Smrnmi` (`!mnstatus.NMIE && hasTrap` unexpected trap in M-mode): when `dcsr.CETRIG = 0`, raising `EX_BP` before the first RNMI handler instruction enters `criticalErrorState`. With line 1300 fixed to `handlerCanRaiseBreakpoint`, RNMI `itrigger(action=0)` behaves consistently regardless of the interrupted HS/VS `SIE` bit.
