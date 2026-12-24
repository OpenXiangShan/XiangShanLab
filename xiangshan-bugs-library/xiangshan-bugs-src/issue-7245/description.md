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

In `Unprivileged.scala`, `time` (`reg.time`) and its `updated` strobe (which clocks `SstcInterruptGen` for `STIP` and `VSTIP`) are gated solely by the 1-cycle RTC tick pulse `mHPM.time.valid && !debugModeStopTime` (plus `virtModeChanged` for `reg.time` only):

- [`Unprivileged.scala#L149-L165`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/Unprivileged.scala#L149-L165)
- [`SstcInterruptGen.scala#L34-L35`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/SstcInterruptGen.scala#L34-L35)
- [`NewCSR.scala#L570-L573`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L570-L573)
- [`Backend.scala#L531-L532`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/Backend.scala#L531-L532)

```scala
    val virtModeChanged = RegNext(nextV =/= v, false.B)
    when(mHPM.time.valid && !debugModeStopTime || virtModeChanged) {
      reg.time := Mux(v, vstimeTmp, stimeTmp)
    }.otherwise {
      reg := reg
    }

    updated := GatedValidRegNext(mHPM.time.valid && !debugModeStopTime)
```

In `Backend.scala` (`lines 531–532`), `csrin.clintTime.bits` (`mHPM.time.bits`) continuously holds the latest `mtime` value via `RegEnable(io.fromTop.clintTime.bits, io.fromTop.clintTime.valid)`, whereas `csrin.clintTime.valid` (`mHPM.time.valid`) is a 1-cycle pulse asserted only on slow `rtc_clock` edges (hundreds to tens of thousands of core clock cycles apart).

While the hart is halted in Debug Mode with `dcsr.STOPTIME = 1` (`debugModeStopTime = true`), any `rtc_clock` ticks update `mHPM.time.bits` while `reg.time` and `time.updated` remain suppressed. However, when `debugModeStopTime` transitions from `1` to `0` (either on `dret` exiting Debug Mode or on clearing `dcsr.STOPTIME = 0` in Debug Mode), there is no falling-edge resynchronization pulse:

1. **Returning via `dret` to M / HS / U mode (`V: 0 -> 0`)**: `virtModeChanged` is `false` and `mHPM.time.valid` is `0`, so `reg.time` stays frozen at the pre-Debug-Mode `time` value across subsequent instructions until the next slow `rtc_clock` pulse (unlike `cycle` / `instret` with `dcsr.STOPCOUNT = 1`, which unfreeze immediately on `dret` via `Mux(debugModeStopCount, ...)` / `unprivCountUpdate`). Under `dcsr.STEP = 1` single-stepping where each `dret` executes one instruction and re-enters Debug Mode between slow RTC edges, `rdtime` remains permanently stuck at the initial pre-halt value.
2. **Dropped `Sstc` `STIP` and `VSTIP` timer interrupts**: `SstcInterruptGen` latches `o.STIP` and `o.VSTIP` via `RegEnable(..., i.stime.valid || ...)` where `i.stime.valid := time.updated`. When `mtime` crosses `stimecmp` (or `mtime + htimedelta` crosses `vstimecmp`) while halted with `dcsr.STOPTIME = 1`, exiting Debug Mode via `dret` does not pulse `time.updated`:
   - On `dret` to HS-mode (`V = 0`), `sip.STIP` remains `0` even though `mtime >= stimecmp`.
   - On `dret` to VS/VU-mode (`V: 0 -> 1`), `virtModeChanged` updates `reg.time` so guest `rdtime` already observes `time >= vstimecmp`, yet `time.updated` still does not pulse, leaving `vsip.STIP` (`VSTIP`) at `0` until the next slow RTC tick.

### Expected behavior

- Per RISC-V Debug Specification v1.0 (`dcsr.stoptime`, Section 4.9.1): when `stoptime = 1`, *"`time` is frozen at the time that Debug Mode was entered. When leaving Debug Mode, `time` will reflect the latest value of `mtime` again."*
- Per RISC-V `Sstc` (`stimecmp` / `vstimecmp`), `STIP` (and `VSTIP`) must reflect `time >= stimecmp` (and `time + htimedelta >= vstimecmp`) as soon as `time` unfreezes upon leaving Debug Mode (or clearing `dcsr.STOPTIME`).

### Environment

- Software: Ubuntu 22.04.5 LTS, Verilator 5.020 / 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `ab701884f1d5605f18db29888a8f1bcfaba12080` (`DefaultConfig`)
  - Elaborated `NewCSR.sv` / `timeModule.sv` / `SstcInterruptGen.sv` (`DefaultConfig`, `3c75c53c90`; `Unprivileged.scala#L142-L166` and `SstcInterruptGen.scala` are identical through `ab701884f1d5`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone Verilator testbench (`tb_newcsr_stoptime.sv`) instantiating unmodified `NewCSR` (`u_orig`) side-by-side with `NewCSR_fix` (`u_fix`, generated by `mk_newcsr_fix.py` + `timeModule_fix.sv` corresponding to `fix.diff`) under identical CSR, `dret`, and `clintTime` inputs.

### To Reproduce

Reproducer files (`tb_newcsr_stoptime.sv`, `timeModule_fix.sv`, `mk_newcsr_fix.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/ttkxclr/867fe80ab3778991600666294bff9b57`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
[TEST 1] DRET -> M-mode (mtime advanced 1000 -> 1050 during STOPTIME=1 halt):
         cycle CSR: pre-DRET=49 -> post-DRET=72 (unfrozen immediately)
         time  CSR: ORIG=1000 (expected 1050) | FIX=1050 (expected 1050)
         -> ORIG = FAIL (stale frozen time=1000 returned outside Debug Mode!)
         -> FIX  = PASS
[TEST 2a] DRET -> VS-mode (mtime=2250, htimedelta=3000 => vstime=5250 >= vstimecmp=5200):
          VS time CSR: ORIG=5250 | FIX=5250
          vsip.STIP  : ORIG=0 (status.interrupt=0) | FIX=1 (status.interrupt=1)
          -> ORIG = FAIL (VS time=5250 >= vstimecmp=5200, yet vsip.STIP=0 & interrupt=0!)
          -> FIX  = PASS (VS timer interrupt immediately asserted!)
[TEST 2b] DRET -> HS-mode (mtime advanced 2500 -> 2700 >= stimecmp=2600):
          HS time CSR: ORIG=2500 | FIX=2700
          sip.STIP   : ORIG=0 (status.interrupt=0) | FIX=1 (status.interrupt=1)
          -> ORIG = FAIL (HS time stuck at 2500 AND sip.STIP=0, interrupt=0!)
          -> FIX  = PASS (HS time=2700 & STIP interrupt immediately asserted!)
[TEST 3] After 5 GDB single-steps (mtime=3000 -> 3500, stimecmp=3300):
         HS time CSR: ORIG=3000 (expected 3500) | FIX=3500 (expected 3500)
         HS irq     : ORIG=0 (expected 1)    | FIX=1 (expected 1)
         -> ORIG = FAIL (time permanently frozen at 3000 across all 5 steps; STIP never fired!)
         -> FIX  = PASS
[TEST 4] csrw dcsr clearing STOPTIME 1->0 inside Debug Mode (mtime=4200 >= stimecmp=4150):
         time CSR: ORIG=4000 | FIX=4200
         mip.STIP: ORIG=0 | FIX=1
         -> ORIG = FAIL (time=4000 & mip.STIP=0 failed to unfreeze when STOPTIME cleared!)
         -> FIX  = PASS
[TEST 5] NEGATIVE CONTROL 1 — Freeze preservation during Debug Mode (STOPTIME=1):
         time CSR (must stay 5000): ORIG=5000 | FIX=5000
         mip.STIP (must stay 0)   : ORIG=0 | FIX=0
         -> NEGATIVE CONTROL 1 = PASS (both ORIG and FIX stay strictly frozen in Debug Mode)
[TEST 6] NEGATIVE CONTROL 2 — Normal operation with dcsr.STOPTIME=0:
         time CSR (must be 6200): ORIG=6200 | FIX=6200
         mip.STIP (must be 1)   : ORIG=1 | FIX=1
         -> NEGATIVE CONTROL 2 = PASS (ORIG == FIX bit-for-bit)
================================================================================
 SUMMARY: ORIG_BUG_FAILURES=5 (expected 5) | FIX_FAILURES=0 (expected 0) | NEG_CTRL_FAILURES=0 (expected 0)
 VERDICT: ORIG=FAIL (5/5 reproducers triggered), FIX=PASS (0 failures, 2/2 negative controls PASS)
```

### Additional context

Adding a 1-cycle falling-edge resynchronization enable in `Unprivileged.scala` (`val stopTimeLast = RegNext(debugModeStopTime, false.B)` and `val timeTickEn = !debugModeStopTime && (mHPM.time.valid || stopTimeLast)`) and driving both `when(timeTickEn || virtModeChanged)` and `updated := GatedValidRegNext(timeTickEn)` immediately resynchronizes `reg.time` and `SstcInterruptGen` (`STIP`/`VSTIP`) whenever `debugModeStopTime` clears, while keeping `time` and `STIP`/`VSTIP` frozen throughout Debug Mode when `dcsr.STOPTIME = 1`.
