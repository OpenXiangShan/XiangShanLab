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

Scalar `Zacas` instructions (`amocas.{b,h,w,d,q}`) are decoded through `VectorDecodeChannel` (`IsVecIntInstField = true`). Two coupled issues across `VectorDecodeChannel`, `Dispatch`, and `Backend` cause scalar `amocas.{w,d,q}` with `rl = 0` (as well as masked instructions following a flushed speculative `v0` writer) to stall indefinitely in `IssueQueueStaMou`:

- [`VectorDecodeChannel.scala#L252`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala#L252) & [`VectorDecodeChannel.scala#L290-L294`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala#L290-L294)
- [`Dispatch.scala#L279-L293`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala#L279-L293), [`Dispatch.scala#L378`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala#L378) & [`Dispatch.scala#L565-L567`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala#L565-L567)
- [`Backend.scala#L305-L306`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/Backend.scala#L305-L306) & [`Backend.scala#L365`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/backend/Backend.scala#L365)

```scala
  // VectorDecodeChannel.scala#L252, #L290-L294
  out.uop(i).bits.v0Ren := !instFields.VM
  ...
  out.uop(i).bits.exceptionII := Mux(
    instBundle(IsVecIntInstField),
    false.B,
    vecException,
  )

  // Dispatch.scala#L289-L292, #L378
  for (i <- in.allocPregs.indices) {
    in.allocPregs(i).valid := fromRename(i).valid && fromRename(i).bits.v0Wen
    in.allocPregs(i).bits := fromRename(i).bits.pdestV0
  }
  ...
  allSrcStateV0(i) := v0BusyTable.io.read(i).resp || !fromRename(i).bits.v0Ren
```

1. **`VectorDecodeChannel` decodes bit 25 (`rl`) of scalar `amocas.*` as `!VM` (`v0Ren = 1`)**:
   - While `VectorDecodeChannel.scala#L290` guards `vecException` with `!instBundle(IsVecIntInstField)`, line 252 drives `out.uop(i).bits.v0Ren := !instFields.VM` (`~rawInst[25]`) unconditionally.
   - For RISC-V `Zacas` (`amocas.{b,h,w,d,q}`), instruction bit 25 is the scalar release ordering bit `rl` rather than the RVV mask bit `vm`. Every `amocas` with `rl = 0` (`amocas.d`, `amocas.d.aq`, etc.) is therefore marked `v0Ren = 1` on its micro-ops.
2. **Unrenamed `v0BusyTable` (`V0PhyRegs = 1`, tag `0`) sets busy without `.fire`, `!hasException`, or `redirect` flush recovery**:
   - Because `v0` is unrenamed (`pdestV0 = 0`, `psrcV0 = 0`), `v0BusyTable` holds a single physical busy bit. `Dispatch.scala#L290` sets `allocPregs(i).valid := fromRename(i).valid && fromRename(i).bits.v0Wen`:
     - If a `v0`-writing uop carries a decode exception (`hasException = true`, e.g., `vill = 1` or `mstatus.VS = Off`), `Dispatch.scala#L566` drops it from issue-queue enqueue (`fromRenameUpdate(i).valid = false`), so no `wbPregsV0` writeback ever occurs, leaving `v0BusyTable(0)` permanently busy.
     - The same permanent busy state occurs if `fromRename(i)` is stalled (`valid && !ready`) and flushed, or if a non-faulting wrong-path speculative `v0`-writing uop dispatches (`fire && !hasException`) and is subsequently flushed by a branch misprediction `io.redirect` before `wbPregsV0` fires.
3. **Permanent stall in `IssueQueueStaMou` (`intRegion.io.fromV0Wb := 0.U`)**:
   - `Backend.scala#L306` forwards `srcStateV0` (`allSrcStateV0`) into `intRegion` (`IssueQueueStaMou`), while `Backend.scala#L365` hardwires `intRegion.io.fromV0Wb := 0.U`.
   - Once `v0BusyTable(0)` is stuck busy (or while an older `v0` write is in flight without `fromV0Wb` wakeup to `intRegion`), a scalar `amocas.{w,d,q}` with `rl = 0` enters `IssueQueueStaMou` with `srcStateV0 = 0`; when placed into `othersEntriesSimp` (`OthersEntry`) waiting on its base address register `rs1`, `canIssue` requires `srcStatusV0.srcState == 1` even after `rs1` wakes up, so the `amocas` micro-op never issues.

### Expected behavior

- Per RISC-V `Zacas` Specification (`amocas.{b,h,w,d,q}`), `amocas` is a scalar integer atomic instruction independent of `v0` and vector state (`mstatus.VS` / `vtype.vill`); bit 25 is `rl`, so `v0Ren` must be `false` whenever `instBundle(IsVecIntInstField)` is true.
- `v0BusyTable` should only mark tag `0` busy on `fromRename(i).fire && !fromRename(i).bits.hasException && !io.redirect.valid`, and should restore tag `0` to ready if the in-flight `v0`-writing micro-op is flushed by `io.redirect` before `wbPregsV0` writes back.

### Environment

- Software: Ubuntu 22.04.5 LTS / macOS, Verilator 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `03e7d62e9596882d9937e88454f0f40fabbcb8a9` (`DefaultConfig`)
  - Elaborated 14-module `VectorDecodeChannel.sv` + `BusyTable_3.sv` + `IssueQueueStaMou.sv` (`EntriesStaMou.sv` / `OthersEntry_156.sv`, `DefaultConfig`, identical on the cited lines through `03e7d62e9596`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone Verilator testbench (`tb_zacas_v0busy_deadlock.sv` + `mk_zacas_dut.py`) instantiating the unmodified 14-module `VectorDecodeChannel` + `v0BusyTable` + `IssueQueueStaMou` subsystem (`ORIG`) side-by-side with the patched subsystem (`FIX`, matching `fix.diff`) across 50 scalar `amocas.{w,d,q}` (`rl = 0`) cases, 50 redirect-flushed speculative `v0Wen` cases, and 50 surviving-older-`v0Wen` negative controls.

### To Reproduce

Reproducer files (`tb_zacas_v0busy_deadlock.sv`, `mk_zacas_dut.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/ttkxclr/563a3d500db8082e4dc72a4fdc6eeed1`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
[TEST 1] Scalar amocas.w (rl=0, VS=Off) after stalled/faulting v0Wen uop: v0Ren(ORIG=1, FIX=0) | issued(ORIG=0 -> DEADLOCK/FAIL, FIX=1 -> PASS)
[TEST 2] Masked consumer (v0Ren=1) after redirect-flushed speculative v0Wen uop: issued(ORIG=0 -> DEADLOCK/FAIL, FIX=1 -> PASS)
[CTRL 3] Surviving older v0Wen uop across younger redirect (50 cases): ORIG=PASS | FIX=PASS
================================================================================
 SUMMARY: G1_AMOCAS_DEADLOCKS  ORIG=50/50 | FIX=0/50
          G2_REDIRECT_DEADLOCKS ORIG=50/50 | FIX=0/50
          G3_NEGATIVE_CONTROLS  CTRL_FAILS=0/50
```

### Additional context

Gating `v0Ren` in `VectorDecodeChannel.scala` with `&& !instBundle(IsVecIntInstField)` prevents scalar `Zacas` instructions from depending on `v0`. In `Dispatch.scala`, qualifying `v0BusyTable` allocation with `fromRename(i).fire && !fromRename(i).bits.hasException && !io.redirect.valid` and tracking the youngest in-flight `v0Wen` `robIdx` so `v0BusyTable` is cleared when `v0InflightRobIdx.needFlush(io.redirect)` recovers the unrenamed `v0` busy bit across decode faults, dispatch stalls, and branch redirects without releasing surviving older `v0` writers.
