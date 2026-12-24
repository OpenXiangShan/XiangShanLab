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

In `IcountController` (`Icount.scala`, introduced in PR `#6942`), `matched` excludes Debug Mode entries (`!in.trap.bits.toDebug`) when `completeTrap` is true, but does not exclude `!fired`:

- [`Icount.scala#L67-L91`](https://github.com/OpenXiangShan/XiangShan/blob/12360363272542ed6397365dc087d5dfbbd684bd/src/main/scala/xiangshan/backend/fu/NewCSR/Icount.scala#L67-L91)

```scala
  val matched = completeRetirement || completeTrap && !in.trap.bits.toDebug
  val fired = completeTrap && selected && !in.trap.bits.isInterrupt &&
    in.trap.bits.breakpoint && in.trap.bits.trigger === out.response.status.action
  ...
  out.update.valid := enabled && (matched || fired)
  out.update.bits := count.asUInt
  when(fired) {
    out.update.bits.PENDING := 0.U
  }
  when(matched && count.COUNT.asUInt =/= 0.U) {
    out.update.bits.COUNT := count.COUNT.asUInt - 1.U
    when(count.COUNT.asUInt === 1.U) {
      out.update.bits.PENDING := 1.U
    }
  }
```

When an `icount` trigger (`type = 3`) is armed with `action = 0` (`BreakpointExp`) and `pending = 1` (for example, restoring a preempted/pending `icount` context or setting `pending = 1` with `count >= 1`) and fires before the next instruction in an enabled mode executes:

- For `action = 1` (`DebugMode`), `in.trap.bits.toDebug` is `true`, so `matched` is `false`; only `when(fired)` runs, clearing `PENDING` to `0` and preserving `COUNT`.
- For `action = 0` (`BreakpointExp`), `in.trap.bits.toDebug` is `false` while `completeTrap` is `true`, so **`fired` and `matched` both assert in the same cycle**, and `when(matched && count.COUNT.asUInt =/= 0.U)` executes after `when(fired)`:
  1. **`COUNT == 1, PENDING == 1` (duplicate breakpoint trap on the same unexecuted instruction)**: `when(fired)` sets `out.update.bits.PENDING := 0.U`, and the subsequent `when(count.COUNT.asUInt === 1.U)` overwrites `out.update.bits.PENDING := 1.U` while decrementing `COUNT` from `1` to `0`. After the trap handler returns via `mret`/`sret`, `PENDING` is still `1`, raising a second spurious breakpoint trap at the same PC before the instruction executes even once.
  2. **`COUNT > 1, PENDING == 1` (premature decrement of `COUNT`)**: `PENDING` clears to `0`, but `COUNT` is decremented by `1` on the pending-fire breakpoint trap even though no instruction retired and no non-`icount` trap occurred, causing the next `icount` breakpoint to fire one instruction early.

### Expected behavior

Per RISC-V Debug / `Sdtrig` Specification v1.0 (`icount`, Section 5.7.13) and Spike (`riscv/triggers.cc`):
- *"When `pending` is set, the trigger fires just before any further instructions are executed in a mode where the trigger is enabled. As the trigger fires, `pending` is cleared."*
- Because firing a `pending = 1` `icount` trigger happens before the target instruction executes (neither retiring an instruction nor taking a non-`icount` exception in an enabled mode), `PENDING` must be cleared to `0` and `COUNT` must remain unchanged—matching the `action = 1` (`toDebug = true`) path.

### Environment

- Software: Ubuntu 22.04.5 LTS / macOS, Verilator 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `12360363272542ed6397365dc087d5dfbbd684bd` (`DefaultConfig`)
  - Elaborated `IcountController.sv` + `Trigger0_Tdata1Module.sv` + `DecodeDebug.sv` (`DefaultConfig`, identical on `Icount.scala` through `123603632725`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone Verilator closed-loop testbench (`tb_icount_pending_fire.sv` + `mk_icount_dut.py`) connecting `DecodeDebug`, `IcountController`, and `Trigger0_Tdata1Module` (with the 1-cycle `icountResponse` register from `wrapper/CSR.scala#L173`), comparing unmodified RTL (`ORIG`) against patched RTL (`FIX`, matching `fix.diff`) and a Spike `icount` reference model across directed tests, negative controls, and 400 randomized multi-instruction scenarios.

### To Reproduce

Reproducer files (`tb_icount_pending_fire.sv`, `mk_icount_dut.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/fireceW/0b8547b25ccf4f9e6e32178e315d08a9`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
[TEST 1] icount(action=0, u=1, pending=1, count=1) across 2 U-mode instructions:
         SPIKE : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000440) | bp2@(u_ret=1, tdata1=0x3000000000000040)
         ORIG  : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000140) | bp2@(u_ret=0, tdata1=0x3000000000000040) -> FAIL (PENDING stayed 1 -> duplicate trap at u_ret=0!)
         FIX   : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000440) | bp2@(u_ret=1, tdata1=0x3000000000000040) -> PASS
[TEST 2] icount(action=0, u=1, pending=1, count=3) across 4 U-mode instructions:
         SPIKE : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000c40) | bp2@(u_ret=3, tdata1=0x3000000000000040)
         ORIG  : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000840) | bp2@(u_ret=2, tdata1=0x3000000000000040) -> FAIL (COUNT decremented 3->2 on pending fire -> early trap at u_ret=2!)
         FIX   : bp_traps=2 | bp1@(u_ret=0, tdata1=0x3000000000000c40) | bp2@(u_ret=3, tdata1=0x3000000000000040) -> PASS
[CTRL 1] icount(action=0, u=1, pending=0, count=2): ORIG=PASS | FIX=PASS
[CTRL 2] icount(dmode=1, action=1, u=1, pending=1, count=1): ORIG=PASS | FIX=PASS
================================================================================
 SUMMARY: ORIG_DIRECTED_FAILS=2/2 | FIX_DIRECTED_FAILS=0/2 | CTRL_FAILS=0/2
 RANDOM_400_VS_SPIKE: ORIG_MISMATCHES=83/400 | FIX_MISMATCHES=0/400
```

### Additional context

Qualifying `matched` with `&& !fired` in `Icount.scala` (`val matched = (completeRetirement || completeTrap && !in.trap.bits.toDebug) && !fired`) prevents an `icount` trigger's own pending-fire breakpoint trap from also being counted as an `icount` match event (note that simply reordering `when(fired)` after `when(matched ...)` would clear `PENDING` but would still erroneously decrement `COUNT`).
