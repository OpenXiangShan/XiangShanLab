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

In `ChiselAIA`'s `APLIC` (instantiated in `MemMisc` via `AXI4APLIC` at [`SoC.scala#L464`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/system/SoC.scala#L464), pinned at `c8be865e4fa60d40831ff29e0a30d4269f5ff5b9` on `kunminghu-v3` and identical at `ChiselAIA` `main` `f500e62b3fa8`), the MSI sender FSM transitions from `idle` to `waiting_ack` on `io.msi.fire` and waits for the bus write acknowledgment (`io.ack`), without latching whether the in-flight MSI came from `genmsi` or which source index (`topi`) was sent:

- [`ChiselAIA/.../APLIC.scala#L193-L201`](https://github.com/OpenXiangShan/ChiselAIA/blob/c8be865e4fa60d40831ff29e0a30d4269f5ff5b9/src/main/scala/APLIC.scala#L193-L201)
- [`ChiselAIA/.../APLIC.scala#L285-L290`](https://github.com/OpenXiangShan/ChiselAIA/blob/c8be865e4fa60d40831ff29e0a30d4269f5ff5b9/src/main/scala/APLIC.scala#L285-L290)
- [`ChiselAIA/.../APLIC.scala#L313-L321`](https://github.com/OpenXiangShan/ChiselAIA/blob/c8be865e4fa60d40831ff29e0a30d4269f5ff5b9/src/main/scala/APLIC.scala#L313-L321)

```scala
io.msi.bits := Mux(genmsi.Busy, genmsiBits, topiBits)
io.msi.valid := (state===idle) && (genmsi.Busy || (domaincfg.IE && topi=/=0.U))

switch (state) {
  is (idle) { when (io.msi.fire) { state := waiting_ack } }
  is (waiting_ack) { when (io.ack) { state := idle
    when (genmsi.Busy) { genmsi.Busy := false.B }
    .otherwise { ips.wBitUI(topi, false.B) }
}}}
```

Because `topi` is a combinational `ParallelPriorityMux` (lowest active pending+enabled source number wins) and `genmsi.w` sets `genmsi.Busy := true.B` whenever `~Busy` regardless of `state`, two races occur during the `waiting_ack` window of an in-flight MSI for a lower-priority source `S_low` (e.g. source `10`):

1. **Permanent loss of a higher-priority wired interrupt (`A1`)**:
   - If a higher-priority source `S_high` (lower source number, e.g. source `3`) becomes pending while `S_low`'s MSI is awaiting `io.ack`, `topi` immediately changes from `10` to `3`.
   - When `S_low`'s `io.ack` arrives, line 320 executes `ips.wBitUI(topi, false.B)`, clearing `ip[3]` (whose MSI was never sent) and leaving `ip[10]` set.
   - `S_low` (`10`) sends a duplicate MSI, while `S_high` (`3`) is never forwarded. Even for a level-sensitive source (`Level1`) whose wire stays continuously asserted HIGH (`rectified[3] = 1`, `ip[3] = 0`), no new edge occurs to re-pend `ip[3]`, so the interrupt is permanently lost.
2. **Dropped `genmsi` extempore MSI and premature `Busy = 0` (`A2`)**:
   - If software writes `genmsi` (e.g. `EIID = 20`) while `S_low`'s MSI is awaiting `io.ack`, `genmsi.Busy` becomes `true`.
   - When `S_low`'s `io.ack` arrives, line 319 takes the `when (genmsi.Busy)` branch, clears `genmsi.Busy` to `false` without ever sending `EIID = 20` (breaking the RISC-V AIA §4.5.3 `genmsi.Busy` synchronization guarantee), and leaves `ip[10]` set so `S_low` sends a duplicate MSI.

#### Standalone `APLIC` observation (`AplicTop`)

Elaborating `new aia.APLIC(p(SoCParamsKey).APLICParams, 4)` (`DefaultConfig`) with an 8-cycle MSI `ack` latency (`tb.cpp`):

```text
===== ORIG run =====
A1_ctrl_level gap=30: cnt10=1 cnt3=1 [ok]
A1_bug_level  gap=3 : cnt10=2 cnt3=0 rect=0x408 ip=0x0 [FAIL]
A1_bug_edge   gap=3 : cnt10=2 cnt3=0 [FAIL]
A2_genmsi_race      : cnt10=2 cnt20=0 c20_at_busy0=0 [FAIL]
errors=3

===== FIX run =====
A1_ctrl_level gap=30: cnt10=1 cnt3=1 [ok]
A1_bug_level  gap=3 : cnt10=1 cnt3=1 rect=0x408 ip=0x0 [ok]
A1_bug_edge   gap=3 : cnt10=1 cnt3=1 [ok]
A2_genmsi_race      : cnt10=1 cnt20=1 c20_at_busy0=1 [ok]
errors=0
```

### Expected behavior

Per RISC-V AIA Specification §4.7 (*MSI delivery*) and §4.5.3 (*Extempore MSI generation by `genmsi`*):
- Completing the MSI delivery of source `10` must clear `ip[10]` (the source whose MSI was sent), and any higher-priority source `3` pended in the meantime must retain `ip[3] = 1` and have its MSI sent next (`cnt10 = 1, cnt3 = 1`).
- Writing `genmsi` while `Busy = 0` must keep `Busy = 1` until that extempore MSI itself has been sent and acknowledged (`cnt10 = 1, cnt20 = 1, c20_at_busy0 = 1`).

### Environment

- Software: Ubuntu 22.04.5 LTS, gcc 11.4.0, OpenJDK 21, Verilator 5
- Repo: `OpenXiangShan/XiangShan` `dde6d7c99e3ae8eb03349b02d345090bc9079923` (`kunminghu-v3`, `DefaultConfig`), `ChiselAIA` submodule `c8be865e4fa60d40831ff29e0a30d4269f5ff5b9` (`APLIC.scala` identical at `ChiselAIA` `main` `f500e62b3fa8`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`): standalone Chisel/Verilator harness (`AplicTop.scala`, `AuditCfg.scala`, `tb.cpp`) elaborating `aia.APLIC` with `SoCParamsKey.APLICParams` and driving its register-map, interrupt wires, and MSI/ack ports directly.

### To Reproduce

Reproducer files (`AplicTop.scala`, `AuditCfg.scala`, `tb.cpp`, `aplic_runs.log`, and `aplic-waiting-ack-latch.patch`): https://gist.github.com/ttkxclr/43cacf96f687a5b4d85f85d7ce634e87

1. Elaborate `audit.Main` (`AplicTop.scala` + `AuditCfg.scala`) against the `XiangShan` / `ChiselAIA` classpath (`ORIG`, and `FIX` with `aplic-waiting-ack-latch.patch` applied to `ChiselAIA/src/main/scala/APLIC.scala`).
2. Compile the generated `AplicTop.sv` with `tb.cpp` under Verilator and run `./VAplicTop`.

### Additional context

- Minimal change verified in `FIX` (latch whether the sent MSI was `genmsi` and the sent `topi` source ID on `io.msi.fire`; distinct from open `ChiselAIA` PR #47, which addresses `wBitUI` low-rectified clears):

```diff
diff --git a/src/main/scala/APLIC.scala b/src/main/scala/APLIC.scala
--- a/src/main/scala/APLIC.scala
+++ b/src/main/scala/APLIC.scala
@@ -313,11 +313,13 @@ class APLIC(
       io.msi.bits := Mux(genmsi.Busy, genmsiBits, topiBits)
       io.msi.valid := (state===idle) && (genmsi.Busy || (domaincfg.IE && topi=/=0.U))
 
+      val sentGen = RegInit(false.B)
+      val sentId  = RegInit(0.U(params.aplicIntSrcWidth.W))
       switch (state) {
-        is (idle) { when (io.msi.fire) { state := waiting_ack } }
+        is (idle) { when (io.msi.fire) { state := waiting_ack; sentGen := genmsi.Busy; sentId := topi } }
         is (waiting_ack) { when (io.ack) { state := idle
-          when (genmsi.Busy) { genmsi.Busy := false.B }
-          .otherwise { ips.wBitUI(topi, false.B) }
+          when (sentGen) { genmsi.Busy := false.B }
+          .otherwise { ips.wBitUI(sentId, false.B) }
       }}}
     }
```
