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

In `kunminghu-v3` (`DefaultConfig(1)`, pinning submodule `ChiselAIA@f500e62b3fa82532b6df49670bd25fbbf180c867`, instantiated via `XSTop.misc: MemMisc` -> `AXI4APLIC` -> `APLIC` -> `domains(0)=M, domains(1)=S`), the parent domain's `sourcecfg` deactivation/delegation path and MSI arbitration contain three tightly coupled specification violations:

1. **Delegation/deactivation does not clear raw `ips`/`ies` (`ChiselAIA/src/main/scala/APLIC.scala:165-171`)**:
   - `sourcecfgs.wI` updates `regs(i).D` and `regs(i).SM` without clearing the underlying `ips.bits(i)` or `ies.bits(i)` registers (local commit `d303eb8` even left this as an unimplemented TODO). While software reads (`rBitUI`) mask inactive/delegated sources to zero, reactivating the source later exposes the stale `ip` and `ie` bits with no new interrupt event. *(Note: retaining `targets.regs(i)` storage alone is NOT a specification violation per AIA §4.5.2, since target fields are unspecified on reactivation.)*
2. **Unmasked `topi` arbitrates raw `ips.bits0` and `ies.bits0` without `sourcecfgs.actives` (`APLIC.scala:285-290, 307-314`)**:
   - `topi` selects the highest-priority source directly from `(ips.bits0 & ies.bits0)` without masking by `sourcecfgs.actives`.
   - Therefore, once `domaincfg.IE = 1`, the parent M-domain initiates MSIs for a source that is **inactive or delegated to S-domain (`D = 1`, `M.active(i) == 0`)**, targeting the retained M-domain `targets.regs(topi)` (M-mode IMSIC address `0x3a800000` with old `EIID = 0x2a`) and trapping directly into M-mode (`mcause = 0x800000000000000b`, `mtopei = 0x002a002a`).
3. **`io.ack` and software `clripnum`/`in_clrip` pending clears are blocked by `sourcecfgs.actives(ui) == 0` (`APLIC.scala:181-189, 316-321`)**:
   - Both software writes (`clripnum`, `in_clrip`) and the MSI completion FSM (`when (io.ack) { ips.wBitUI(topi, false.B) }`) pass through `ips.wBitUI`, which is guarded by `when (sourcecfgs.actives(ui))`.
   - Because `actives(topi) == 0` while `D = 1`, all clear attempts are silently dropped, leaving raw `ips.bits(topi) == 1` permanently stuck. On `APLIC.sv` directly (`poc/rtl_unit/`), returning `io.ack` produces an **infinite, un-clearable MSI storm** (5+ consecutive MSIs across 5 acks + `clripnum=1`).
   - *(Full-SoC integration note: in `DefaultConfig(1)` `XSTop`, `AXIRegIMSIC_WRAP.sv:71,112` independently truncates `AXI4Xbar_5`'s 17-bit AXI ID `[16:0]` to 16 bits and zero-extends `b_bits_id[16] = 0`, preventing `AXI4Xbar_5` from routing `b_valid`/`io.ack` back to `APLIC` after MSI #1. Even so, full-core `./build/emu` directly reproduces stale M-domain MSI delivery into M-mode while `D=1`, silent rejection of `clripnum=1`/`in_clrip0=0x2` while `D=1`, and stale `setip0=0x2, setie0=0x2` leakage upon reactivation; `poc/rtl_unit/` further demonstrates the 5-ack infinite MSI storm directly on `APLIC.sv`.)*

> **Scope note:** A fourth observation regarding level-sensitive active sources failing to clear when rectified input is low (`wBitUI` gating clears on `intSrcsRectified(ui)`) overlaps open [ChiselAIA PR #47](https://github.com/OpenXiangShan/ChiselAIA/pull/47) and is **explicitly excluded** from this report. This report covers strictly the non-duplicate parent-domain delegation/deactivation points 1–3 above.

#### Observed Full-Core `./build/emu` Bare-Metal `.S` Output (Verbatim from `poc/reproduced.log`)

```text
emu compiled at Dec 24 2026, 22:26:19
[INFO] init for constantin: loaded from init.
=== BUG-20 E2E ===
[S1 Active] ip0=0x00000002 ie0=0x00000002 tgt1=0x0000002a
[S2 Deleg D=1] src1=0x00000400 ip0=0x00000000 ie0=0x00000000 tgt1=0x00000000
[S4 IRQ#1 D=1] mcause=0x800000000000000b mtopei=0x002a002a
[S5 Post-clripnum Reactiv] ip0=0x00000002 ie0=0x00000002
predicate_delegated_source_reads_zero   = true
predicate_stale_m_domain_msi_delivered  = true
predicate_clrip_blocked_reactiv_leaks   = true
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000300
Core-0 instrCnt = 4,379, cycleCnt = 40,240, IPC = 0.108822
[run_poc.sh] PASS: BUG-20 reproduced end-to-end on full-core XiangShan emu.
```

#### Supporting Module-Level `APLIC.sv` Output (5-Ack Infinite MSI Storm, `poc/rtl_unit/reproduced.log`)

```text
[STEP 2 - Delegated to S-domain (D=1)] sourcecfg1=0x00000400 setip0=0x00000000 setie0=0x00000000 target1=0x00000000
[STEP 4 - M-domain MSI #1 while sourcecfg[1].D=1] valid=1 addr=0x000000003a800000 data(EIID)=0x0000002a
[STEP 4 - M-domain MSI #2 while sourcecfg[1].D=1] valid=1 addr=0x000000003a800000 data(EIID)=0x0000002a
[STEP 4 - M-domain MSI #3 while sourcecfg[1].D=1] valid=1 addr=0x000000003a800000 data(EIID)=0x0000002a
[STEP 4 - Software wrote clripnum=1 while D=1]
[STEP 4 - M-domain MSI #4 while sourcecfg[1].D=1] valid=1 addr=0x000000003a800000 data(EIID)=0x0000002a
[STEP 4 - M-domain MSI #5 while sourcecfg[1].D=1] valid=1 addr=0x000000003a800000 data(EIID)=0x0000002a
[STEP 5 - Reactivated in M-domain (intSrcs_1=0)] setip0=0x00000002 setie0=0x00000002 (expected 0x00000000)
BUG_REPRODUCED=true
```

### Expected behavior

Per the RISC-V Advanced Interrupt Architecture (AIA) Specification (§4.5.2 and §4.9):
1. Whenever a source becomes inactive or delegated in a domain (`sourcecfg[i].D == 1` or `SM == Inactive`), its pending and enable bits in that domain must be cleared to zero and remain zero upon subsequent reactivation until a permitted new interrupt/software event occurs.
2. Only currently active sources (`sourcecfgs.actives(i) == 1`) may participate in `topi` arbitration and initiate new MSIs in that domain; M-mode must receive zero external interrupts for delegated source 1.

Expected invariants on `APLIC.Domain`:
```text
forall source i in domain d:
  1) write sourcecfg[i] with (D == 1 || SM == Inactive) => next raw ips.bits(i) == 0 && raw ies.bits(i) == 0
  2) topi == i && i != 0 => sourcecfgs.actives(i) == 1
  3) ios_0_msi_valid (non-genmsi) => sourcecfgs.actives(topi) == 1 (zero MSIs delivered for delegated source)
```

### Environment

- Hardware / OS: Linux x86_64 (`7.0.0-38-generic #38-Ubuntu`)
- Repo:
  - Branch: `kunminghu-v3`
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0`
  - ChiselAIA submodule commit id: `f500e62b3fa82532b6df49670bd25fbbf180c867`
- Config reachability:
  - `DefaultConfig(1)` -> `BaseConfig(1)` -> `SoCParameters` -> `XSTop.misc: MemMisc` (`Top.scala:98`, `SoC.scala:463`) -> `AXI4APLIC` -> `APLIC` -> `domains(0)=M`, `domains(1)=S` -> `imsic_bus_top` -> `IMSIC` -> `XSCore`

### To Reproduce

Files in `poc/` [poc.zip](https://github.com/user-attachments/files/36840348/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`) configuring M-mode IMSIC (`eidelivery=1`, `eithreshold=0`, `eie0 = 1 << 0x2a`) and APLIC M-domain (`0x3110_0000`), activating source 1 (`Edge1`, `EIID=0x2a`, `setienum=1`, `setipnum=1`), delegating source 1 (`sourcecfg[1] = 0x400`), verifying delegated MMIO reads return 0, enabling `domaincfg.IE=1` + `mstatus.MIE=1`/`mie.MEIE=1`, trapping and claiming the spurious M-mode external interrupt (`mcause=0x800000000000000b`, `mtopei=0x002a002a`), writing `clripnum=1` and `in_clrip0=0x2` while `D=1`, and reactivating source 1 without a new edge to observe stale `setip0=0x2, setie0=0x2`.
2. `poc/run_poc.sh`: Compiles `poc.S`, executes `./build/emu --no-diff -C 150000 -i build/poc.bin`, and asserts all predicates (`exit 0` = `BUG_REPRODUCED=true`).
3. `poc/reproduced.log`: Captured verbatim full-core `./build/emu` output on commit `015c647a02`.
4. `poc/rtl_unit/`: Preserved Verilator 5.054 unit-level harness directly on `./build/rtl/APLIC.sv` demonstrating the 5-ack infinite MSI storm.

Commands:
```bash
./run_poc.sh
```

### Additional context

#### Affected RTL Excerpts (`ChiselAIA@f500e62b3` pinned by `kunminghu-v3@015c647a02`)

1. `ChiselAIA/src/main/scala/APLIC.scala:165-171` (`sourcecfgs.wI` does not clear `ips`/`ies`):
```scala
      def wI(i:Int, data:UInt): Unit = {
        val D=data(10); val SM=data(2,0)
        regs(i).D := D
        regs(i).SM := Mux(D, 0.U, Mux(SM===reserved2||SM===reserved3, inactive, SM))
      }
      val actives = VecInit(regs.map(reg => ~reg.D && reg.SM=/=inactive))
```

2. `ChiselAIA/src/main/scala/APLIC.scala:180-189` (`ips.wBitUI` rejects clears whenever `sourcecfgs.actives(ui) == 0`):
```scala
    private val ips = new IXs {
      def wBitUI(ui:UInt, bit:Bool): Unit = when (sourcecfgs.actives(ui)) {
        when (sourcecfgs.regs(ui).SM===sourcecfgs.level1 || sourcecfgs.regs(ui).SM===sourcecfgs.level0) {
          when (domaincfg.DM) {
            when (intSrcsRectified(ui)) { bits(ui):=bit }
          }.otherwise {/* Currently not support domaincfg.DM===0 */}
        }.otherwise { bits(ui):=bit }
      }
    }
```

3. `ChiselAIA/src/main/scala/APLIC.scala:285-290, 316-322` (`topi` uses unmasked raw `ips.bits0`/`ies.bits0`; `io.ack` calls `ips.wBitUI(topi, false.B)`):
```scala
    private val topi = Wire(UInt(params.aplicIntSrcWidth.W)); /*for debug*/dontTouch(topi)
    topi := ParallelPriorityMux((
      (ips.bits0:+true.B) zip (ies.bits0:+true.B)
    ).zipWithIndex.map {
      case ((p: Bool, e: Bool), i: Int) => (p & e, i.U)
    })
...
      switch (state) {
        is (idle) { when (io.msi.fire) { state := waiting_ack } }
        is (waiting_ack) { when (io.ack) { state := idle
          when (genmsi.Busy) { genmsi.Busy := false.B }
          .otherwise { ips.wBitUI(topi, false.B) }
      }}}
```

#### Recommended RTL Fix

1. In `APLIC.Domain.sourcecfgs.wI`, whenever a write makes source `i` inactive or delegated (`D === true.B || newSM === inactive`), unconditionally clear raw `ips.bits(i) := false.B` and `ies.bits(i) := false.B` with priority over concurrent set operations.
2. Qualify `topi` arbitration with `sourcecfgs.actives`: use `ips.bits0(i) & ies.bits0(i) & sourcecfgs.actives(i)` so inactive/delegated sources can never win arbitration or initiate a new MSI.
3. Coordinate `io.ack` clearing with [XiangShan #7152](https://github.com/OpenXiangShan/XiangShan/issues/7152) (latching the sent `msiSourceId` rather than re-reading live `topi`) and ensure `io.ack` clears the pending bit of the acknowledged MSI without being silently dropped if the source was deactivated in flight.
