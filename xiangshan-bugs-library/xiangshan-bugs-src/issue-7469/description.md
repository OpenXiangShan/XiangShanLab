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

In XiangShan (`DefaultConfig(1)`), the Debug Module physical window is `0x3802_0000..0x3802_0FFF` (`PMParameters.scala:62`) with `DebugEntry = 0x3802_0800` (`DebugLevel.scala:518`).

In `PMP.scala:434-436` and `PMA.scala:242-244`, the Debug Module window gate is:

```scala
val is_match = pmp.is_match(addr, size, lgMaxSize, last_pmp) &&
               Mux(addr >= debugStart.U && addr <= debugEnd.U, debug, true.B)
```

This only suppresses PMP/PMA entry matches inside `0x3802_0000..0x3802_0FFF` when `debug = false`, leaving **both PMP and PMA matching active in Debug Mode (`debug = true`)** with no Debug Mode permission override afterward. Consequently, three independent configurations cause `PMPChecker` to deny Debug Mode instruction fetches (`DebugEntry = 0x3802_0800`) and data loads/stores (`DATA = 0x3802_0380`) inside the Debug Module window — completely breaking external JTAG debugging (`dmcontrol.haltreq = 1` fails to halt the hart):

1. **Locked PMP Entry (`L=1, X=0/R=0/W=0`)**: When a matching locked PMP entry covers `0x3802_0000..0x3802_0FFF` with `L=1`, `ignore = passThrough && !pmp.cfg.l` evaluates to `false.B` even in M-mode (`mode=3`), so `PMPChecker` asserts `io_resp_instr=1`, `io_resp_ld=1`, and `io_resp_st=1` (`ICacheMainPipe.scala:388` converts `resp.instr` into an Instruction Access Fault at `DebugEntry = 0x3802_0800`, preventing the Debug ROM from reporting `HALTED` to the Debug Module).
2. **`dcsr.MPRVEN=1`, `mstatus.MPRV=1`, `MPP=S/U`, `NMIE=1` with no matching PMP entry**: `NewCSR.scala:1673` supplies `S` (`1`) or `U` (`0`) effective data privilege to `PMPChecker`; when no PMP entry matches the Debug Module window, `pmpDefault` (`PMP.scala:425`, `passThrough = mode > 1.U = false`) denies Debug Mode loads and stores (`io_resp_ld=1, io_resp_st=1`).
3. **Restrictive Hart-Local PMA CSR (`pmaaddr0=0x7C8`/`pmacfg0=0x7C0`)**: Because `PMA.scala:242-244` keeps PMA matching active when `debug=true` and `PMP.scala:592` ORs PMA faults into the final response (`resp_pmp | resp_pma | resp_keyid`), any restrictive hart-local PMA CSR entry (`R=0/W=0/X=0`) covering `0x3802_0000..0x3802_0FFF` denies Debug Mode fetches at `0x3802_0800` and blocks JTAG halt.

#### Observed Full-Core `./build/emu --enable-jtag` Live JTAG Output (Verbatim from `poc/reproduced.log`)

```text
=== BUG-22 Full-Core E2E JTAG PoC: PMPChecker/PMA Denies Debug Mode Fetch to Debug Module Window (0x3802_0000..0x3802_0FFF) ===
--- [RUN 1 / CONTROL] No locked PMP & default PMA -> Hart halts & executes Debug ROM @ 0x3802_0800 ---
  [GUEST] CTRL
  READY_FOR_JTAG
[CTRL] JTAG IDCODE=0x00000001 DTMCS=0x00005071 (abits=7)
[CTRL] Pre-halt  dmstatus=0x00030ca2 (allrunning=1, allhalted=0)
[CTRL] Post-halt dmstatus=0x000303a2 (anyhalted=1, allhalted=1, polls=1)
[CTRL] Abstract Read s7 (0x1017): abstractcs=0x10000002 (cmderr=0) s7=0x12345678cafebabe
[CTRL] VERDICT: PASS (halted & Debug ROM executed cleanly)
--- [RUN 2 / BUG CASE 1] Locked PMP0 (L=1, R=W=X=0) on 0x3802_0000..0x3802_0FFF -> Hart FAILS to halt ---
  [GUEST] LOCKED_PMP
  READY_FOR_JTAG
[LOCKED_PMP] JTAG IDCODE=0x00000001 DTMCS=0x00005071 (abits=7)
[LOCKED_PMP] Pre-halt  dmstatus=0x00030ca2 (allrunning=1, allhalted=0)
[LOCKED_PMP] Post-halt dmstatus=0x00030ca2 (anyhalted=0, allhalted=0, polls=10)
[LOCKED_PMP] VERDICT: BUG_TRIGGERED (hart FAILED to halt; Debug ROM fetch @ 0x38020800 denied!)
--- [RUN 3 / BUG CASE 2] Restrictive Hart-Local PMA0 (R=W=X=0) on 0x3802_0000..0x3802_0FFF -> Hart FAILS to halt ---
  [GUEST] HART_PMA
  READY_FOR_JTAG
[HART_PMA] JTAG IDCODE=0x00000001 DTMCS=0x00005071 (abits=7)
[HART_PMA] Pre-halt  dmstatus=0x00030ca2 (allrunning=1, allhalted=0)
[HART_PMA] Post-halt dmstatus=0x00030ca2 (anyhalted=0, allhalted=0, polls=10)
[HART_PMA] VERDICT: BUG_TRIGGERED (hart FAILED to halt; Debug ROM fetch @ 0x38020800 denied!)
=== SUMMARY ===
control_debug_halt_and_abstract_read_ok = true
case1_locked_pmp_blocks_debug_halt      = true
case2_hart_pma_blocks_debug_halt        = true
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-22 reproduced end-to-end via live JTAG on full-core XiangShan emu.
```

#### Supporting Module-Level `PMPChecker.sv` Output (All 3 Cases Including `MPRVEN`/`MPRV` S/U Data Denial, `poc/rtl_unit/reproduced.log`)

```text
[CTRL-0] Baseline Debug Mode (debug=1, mode=M, default PMA, no PMP): EXEC/READ/WRITE -> 0/0/0 (permitted)
[CTRL-1] Normal Mode (debug=0, mode=M, default PMA, no PMP):         EXEC/READ/WRITE -> 1/1/1 (denied)
[CASE-1] Locked PMP (L=1, R=W=X=0) on 0x38020000..0x38020fff, debug=1 -> EXEC/READ/WRITE = 1/1/1 (BUG)
[CASE-2] debug=1, mode=S/U (MPRVEN=1/MPRV=1/NMIE=1), no matching PMP  -> READ/WRITE = 1/1 (BUG)
[CASE-3] Restrictive hart-local PMA (R=W=X=0), debug=1                -> EXEC/READ/WRITE = 1/1/1 (BUG)
BUG_REPRODUCED = true
```

### Expected behavior

Per the **Ratified RISC-V Debug Specification, Appendix A.2**, while a hart is in **Debug Mode (`debug = true`)**, instruction fetches, loads, and stores whose entire physical access falls within the Debug Module memory window (`0x3802_0000..0x3802_0FFF`) MUST be permitted regardless of PMP (including locked entries and `MPRVEN`/`MPRV` effective privilege) or PMA configuration, while preserving MMIO attributes (`resp_mmio = 1`) and continuing to deny non-debug (`debug = false`) accesses:

```text
Expected invariants for addr in [0x3802_0000, 0x3802_0FFF] with debug == 1:
  CASE-1 (Locked PMP L=1, R=W=X=0)        : JTAG haltreq -> dmstatus.allhalted == 1, Debug ROM executes cleanly (resp_instr/ld/st == 0)
  CASE-2 (mode = S/U via MPRVEN/MPRV)     : resp_ld == 0 && resp_st == 0
  CASE-3 (Restrictive hart-local PMA CSR) : JTAG haltreq -> dmstatus.allhalted == 1, Debug ROM executes cleanly (resp_instr/ld/st == 0)
  CTRL-1 (debug == 0, normal mode)        : resp_instr == 1 && resp_ld == 1 && resp_st == 1
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Config Reachability**: `top.DefaultConfig(1)` -> `BaseConfig(1)` -> `PMParameters(NumPMPReal=32, NumPMAReal=32)` + `SoCParameters.PMAConfigs` + `DebugModuleKey(baseAddress=0x38020000)` -> Frontend/MemBlock `PMPChecker` + `SimJTAG` / `DebugModule`

### To Reproduce

PoC directory (`poc/` [poc.zip](https://github.com/user-attachments/files/36893297/poc.zip)):
1. `poc/poc.S` & `poc/link.ld` — Bare-metal RISC-V assembly program (`_start` at `0x80000000`) assembled in three variants: `MODE_CONTROL` (default PMP/PMA), `MODE_LOCKED_PMP` (`pmp0` NAPOT `0x3802_0000..0x3802_0FFF`, `L=1, R=W=X=0`), and `MODE_HART_PMA` (`pma0` via `pmaaddr0=0x7C8`/`pmacfg0=0x7C0`, NAPOT `0x3802_0000..0x3802_0FFF`, `R=W=X=0`), loading `s7 = 0x12345678CAFEBABE`, printing `READY_FOR_JTAG`, and spinning for JTAG halt.
2. `poc/jtag_probe.py` — Self-contained pure-Python JTAG Remote Bitbang (DTM/DMI) client connecting to `./build/emu --enable-jtag --remote-jtag-port <port>`, reading `IDCODE`/`DTMCS`, enabling `dmcontrol.dmactive=1`, asserting `dmcontrol.haltreq=1`, polling `dmstatus.allhalted`, and executing an Abstract Register Read of `s7` (`0x1017`).
3. `poc/run_poc.sh` — Compiles all three variants and runs Control, Locked PMP, and Hart-Local PMA live JTAG probes (`exit 0` iff Control halts & reads `s7=0x12345678cafebabe` while both Locked PMP and Hart-Local PMA fail to halt).
4. `poc/reproduced.log` — Verbatim live JTAG simulation output captured on this host.
5. `poc/rtl_unit/` — Preserved Verilator 5.054 module-level `PMPChecker.sv` harness (also covering `CASE-2` `MPRVEN/MPRV` S/U data access denial).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `src/main/scala/xiangshan/PMParameters.scala:62-63`:
```scala
  def debugStart = p(DebugModuleKey).get.baseAddress
  def debugEnd = debugStart + 0xFFF
```

- `src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala:517-518`:
```scala
  def BASE = debugMMIO.baseAddress
  def DebugEntry     = BASE + 0x800
```

- `src/main/scala/xiangshan/backend/fu/PMP.scala:424-447, 592`:
```scala
    val passThrough = if (pmpEntries.isEmpty) true.B else (mode > 1.U)
    val pmpDefault = WireInit(0.U.asTypeOf(new PMPEntry()))
    pmpDefault.cfg.r := passThrough
    pmpDefault.cfg.w := passThrough
    pmpDefault.cfg.x := passThrough
...
    pmpEntries.zip(pmpDefault +: pmpEntries.take(num-1)).zipWithIndex.foreach{ case ((pmp, last_pmp), i) =>
      val is_match = pmp.is_match(addr, size, lgMaxSize, last_pmp) &&
                     Mux(addr >= debugStart.U && addr <= debugEnd.U, debug, true.B)
      val ignore = passThrough && !pmp.cfg.l
```
```scala
  val resp = if (pmpUsed) (resp_pmp | resp_pma | resp_keyid) else (resp_pma | resp_keyid)
```

- `src/main/scala/xiangshan/backend/fu/PMA.scala:242-244`:
```scala
    pmaEntries.zip(pmaDefault +: pmaEntries.take(num-1)).zipWithIndex.foreach{ case ((pma, last_pma), i) =>
      val is_match = pma.is_match(addr, size, lgMaxSize, last_pma) &&
                     Mux(addr >= debugStart.U && addr <= debugEnd.U, debug, true.B)
```

- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1673-1677`:
```scala
  io.tlb.dmode := Mux(
    (debugMode && dcsr.regOut.MPRVEN || !debugMode) && mstatus.regOut.MPRV && mnstatus.regOut.NMIE,
    mstatus.regOut.MPP.asUInt,
    PRVM.asUInt
  )
```

- `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala:388-392`:
```scala
  toPmp.bits.cmd  := TlbCmd.exec
  private val s1_pmpException = ExceptionType.fromPmpResp(fromPmp)
```

#### Recommended RTL Fix

After PMP and PMA priority/default selection in the shared result path of `PMPChecker` (and `PMPCheckerv2`), clear `resp.ld`, `resp.st`, and `resp.instr` whenever `debug = true` and the entire physical access `[addr, addr + (1 << size) - 1]` lies within `[debugStart, debugEnd]` (`0x3802_0000..0x3802_0FFF`), preserving that decision across `leaveHitMux` pipeline latency while keeping `resp.mmio = true` and leaving normal-mode (`debug = false`) denial untouched.
