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

In `NewCSR.scala` and `DebugLevel.scala`, two `Sdtrig` `dmode` / `mcontrol6.chain` cross-trigger rules deviate from the RISC-V Debug / `Sdtrig` v1.0 specification and Spike (`riscv/triggers.cc`):

- [`NewCSR.scala#L1265-L1271`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1265-L1271)
- [`NewCSR.scala#L1388-L1408`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1388-L1408)
- [`DebugLevel.scala#L163-L190`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala#L163-L190)
- [`DebugLevel.scala#L318-L340`](https://github.com/OpenXiangShan/XiangShan/blob/ab701884f1d5605f18db29888a8f1bcfaba12080/src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala#L318-L340)

```scala
  for(idx <- 0 until TriggerNum) {
    val tdata1Pre = Wire(new Tdata1Bundle)
    val mcontrol6Pre = Wire(new Mcontrol6)
    tdata1Pre := (if (idx > 0) tdata1RegVec(idx - 1) else tdata1RegVec(idx)).rdata.asUInt
    mcontrol6Pre := tdata1Pre.DATA.asUInt
    val canWriteDmode = WireInit(false.B)
    canWriteDmode := (if (idx > 0) (Mux(tdata1Pre.isMcontrol6 && mcontrol6Pre.CHAIN.asBool, tdata1Pre.DMODE.asBool, true.B)) && debugMode else debugMode).asBool

    val tdata1Next = Wire(new Tdata1Bundle)
    tdata1Next := (if (idx < TriggerNum - 1) tdata1RegVec(idx + 1) else tdata1RegVec(idx)).rdata.asUInt
    val dmodeNextTrigger = WireInit(false.B)
    dmodeNextTrigger := (if (idx < TriggerNum - 1) tdata1Next.TYPE.isLegal && tdata1Next.DMODE.asBool else false.B)
```

1. **`dmodeNextTrigger` excludes `Disabled (type = 15, dmode = 1)` triggers**:
   - Under `Sdtrig` (`tdata1.type = 15`, *disabled*), `tdata1.dmode` remains active (*"The remaining bits in this register, except for `dmode`, are ignored"*), allowing Debug Mode to reserve a disabled slot (`type = 15, dmode = 1`) that M-mode cannot modify.
   - However, `NewCSR.scala#L1399` computes `dmodeNextTrigger` using `tdata1Next.TYPE.isLegal`, where `Tdata1Type.legalValues` (`DebugLevel.scala#L329`) only lists `Seq(Icount, Itrigger, Etrigger, Mcontrol6)` (`3, 4, 5, 6`) and excludes `Disabled (15)`.
   - When `Trigger[idx + 1]` holds `{TYPE = 15, DMODE = 1}`, `dmodeNextTrigger` evaluates to `false`, allowing M-mode to write `mcontrol6` with `{DMODE = 0, CHAIN = 1}` into `Trigger[idx]` instead of zeroing `CHAIN`.

2. **Debug-Mode `tdata1` writes setting `DMODE = 1` behind `{DMODE = 0, CHAIN = 1}` overwrite the slot with `{DMODE = 0, ACTION = 0}` instead of being ignored**:
   - When `Trigger[idx - 1]` has `mcontrol6` with `{DMODE = 0, CHAIN = 1}` and Debug Mode writes `tdata1` on `Trigger[idx]` with `wdata.DMODE = 1` (for example `{TYPE = 6, DMODE = 1, ACTION = 1}`), `NewCSR.scala#L1394` clears `canWriteDmode` to `false`, while `tdata1Update` (`NewCSR.scala#L1269`, `mod1.w.wen`) remains `true`.
   - Instead of ignoring the write and preserving `Trigger[idx]`'s previous `tdata1` value, `writeTdata1` (`DebugLevel.scala#L166, #L174`) commits the write with `res.DMODE = 0` and downgrades `ACTION = 1 (DebugMode)` to `ACTION = 0 (BreakpointExp)`.

### Expected behavior

Per RISC-V Debug / `Sdtrig` Specification v1.0 (`mcontrol6.chain`) and Spike (`riscv/triggers.cc#L568-L573`):
1. *"Because `chain` affects the next trigger, hardware must zero it in writes to `mcontrol6` that set `dmode` to 0 if the next trigger has `dmode` of 1"* — including when the next trigger is `{type = 15 (disabled), dmode = 1}` (`tdata1Next.TYPE =/= Tdata1Type.None && tdata1Next.DMODE.asBool`).
2. *"In addition hardware should ignore writes to `mcontrol6` that set `dmode` to 1 if the previous trigger has both `dmode` of 0 and `chain` of 1"* (matching Spike `triggers.cc:572-573`, which returns without modifying `triggers[index]` whenever `index > 0 && !triggers[index-1]->get_dmode() && triggers[index-1]->get_chain() && get_field(tdata1, CSR_TDATA1_DMODE(xlen))`).

### Environment

- Software: Ubuntu 22.04.5 LTS, gcc / g++, Verilator 5.020 / 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `ab701884f1d5605f18db29888a8f1bcfaba12080` (`DefaultConfig`)
  - Elaborated `NewCSR.sv` + `FrontendTrigger.sv` (`DefaultConfig`, `3c75c53c90`; `tdata1Update`, `canWriteDmode`, `dmodeNextTrigger`, and `DebugLevel.scala` are identical through `ab701884f1d5`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone C++ Verilator testbench (`TriggerSubsysTop.sv` + `tb_newcsr_dmode_chain.cpp`) connecting `NewCSR` and `FrontendTrigger`, comparing unmodified `NewCSR` (`orig`) and `NewCSR` patched via `mk_newcsr_fix.py` (`fix`, matching `fix.diff`) across 3 directed tests, 3 negative controls, and 100,000 random `tselect` / `tdata1` / Debug-Mode transactions against a Spike `triggers.cc` reference model.

### To Reproduce

Reproducer files (`TriggerSubsysTop.sv`, `tb_newcsr_dmode_chain.cpp`, `mk_newcsr_fix.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/ttkxclr/44bf7a4c83c50ccd57ba842cd86bb2f1`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
== orig ==
[ORIG] TEST_1 (DISABLED_DMODE1_FORWARD_CHAIN): FAIL | T0=0x600000000000085c (exp 0x600000000000005c) T1=0x600000000000005c (exp 0x680000000000105c) FT_act=0xf (exp 0x1)
[ORIG] TEST_2 (CHAINED_DMODE_ACTION_PRESERVED): FAIL | FT_act=0x0 (exp 0x1) T1_after_M_write=0xf000000000000000 (exp 0x680000000000105c)
[ORIG] TEST_3 (DEBUG_WRITE_IGNORE_BEHIND_CHAIN): FAIL | T1_after=0x600000000000005c (exp 0x4000000000000200)
[ORIG] CTRL_1 (LEGAL_DMODE1_RANGE_CHAIN): PASS | act_in=0x1 (exp 0x1) act_out=0xf (exp 0xf)
[ORIG] CTRL_2 (LEGAL_MMODE_DMODE0_CHAIN): PASS | act_in=0x0 (exp 0x0) act_out=0xf (exp 0xf)
[ORIG] CTRL_3 (ACTIVE_MC6_FORWARD_CHECK): PASS | T0=0x600000000000005c (exp 0x600000000000005c)
  [ORIG] RAND_MISMATCH #1 at txn 117 (dbg=1 tsel=2 wdata=0x6000000001f12837): DUT=0x6000000001800817 vs SPIKE=0x6000000001800017
  [ORIG] RAND_MISMATCH #2 at txn 176 (dbg=1 tsel=2 wdata=0x600000000305fb9a): DUT=0x600000000100081a vs SPIKE=0x600000000100001a
  [ORIG] RAND_MISMATCH #3 at txn 316 (dbg=1 tsel=1 wdata=0x60000000005239ef): DUT=0x60000000000009cf vs SPIKE=0x60000000000001cf
[ORIG] SUMMARY: directed_fails=3/3 | control_fails=0/3 | random_spike_mismatches=1245/100000
== fix ==
[FIX] TEST_1 (DISABLED_DMODE1_FORWARD_CHAIN): PASS | T0=0x600000000000005c (exp 0x600000000000005c) T1=0x680000000000105c (exp 0x680000000000105c) FT_act=0x1 (exp 0x1)
[FIX] TEST_2 (CHAINED_DMODE_ACTION_PRESERVED): PASS | FT_act=0x1 (exp 0x1) T1_after_M_write=0x680000000000105c (exp 0x680000000000105c)
[FIX] TEST_3 (DEBUG_WRITE_IGNORE_BEHIND_CHAIN): PASS | T1_after=0x4000000000000200 (exp 0x4000000000000200)
[FIX] CTRL_1 (LEGAL_DMODE1_RANGE_CHAIN): PASS | act_in=0x1 (exp 0x1) act_out=0xf (exp 0xf)
[FIX] CTRL_2 (LEGAL_MMODE_DMODE0_CHAIN): PASS | act_in=0x0 (exp 0x0) act_out=0xf (exp 0xf)
[FIX] CTRL_3 (ACTIVE_MC6_FORWARD_CHECK): PASS | T0=0x600000000000005c (exp 0x600000000000005c)
[FIX] SUMMARY: directed_fails=0/3 | control_fails=0/3 | random_spike_mismatches=0/100000
```

### Additional context

1. Changing `dmodeNextTrigger` at `NewCSR.scala#L1399` from `tdata1Next.TYPE.isLegal && tdata1Next.DMODE.asBool` to `(tdata1Next.TYPE =/= Tdata1Type.None) && tdata1Next.DMODE.asBool` protects `Disabled (type = 15, dmode = 1)` slots while still excluding unimplemented `None (type = 0)` slots.
2. Gating `tdata1Update` (`!ignoreTdata1Write` when `debugMode && tdata1Wdata.DMODE.asBool && prevDmode0Chain`, with `canWriteDmode := debugMode`) ignores rejected `DMODE = 1` writes cleanly without mutating the target trigger into `DMODE = 0, ACTION = 0`, achieving 0 mismatches across 100,000 random transactions against Spike `triggers.cc`.
