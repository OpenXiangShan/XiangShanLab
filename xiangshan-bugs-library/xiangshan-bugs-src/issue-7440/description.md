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

In `DefaultConfig(1)` (`EnableCtrlUnit = true`), `ICacheMissUnit` broadcasts refill completion (`io.resp.valid`) and releases its MSHR (`mshr.io.finish`) **without checking `io.metaWrite.req.ready` or `io.dataWrite.req.ready`** (CIRCT dead-code-eliminates both `ready` ports from the elaborated `ICacheMissUnit.sv`). When `ICacheCtrlUnit` performs a single legal ECC injection (even targeting a completely unrelated cache set), both SRAM write ports are muxed away from `ICacheMissUnit`, causing both metadata and data SRAM writes for a clean refill to be silently dropped while `ICacheWayLookup` is updated to a clean HIT on the victim way:

1. While `ICacheCtrlUnit` is in `Working` (`ctrlUnit.io.injecting = true`), `ICacheImp.scala:110-136` routes `dataArray.io.write` and `metaArray.io.write` to `ctrlUnit` and forces `missUnit.io.dataWrite.req.ready := false.B` and `missUnit.io.metaWrite.req.ready := false.B`, while `ICacheMainPipe`'s `dataArray.io.read` connection remains active.
2. On `lastFireNext && mshrValid` with `!corruptReg && !io.flush && !io.fencei`, `ICacheMissUnit.scala:183-243` unconditionally asserts `io.metaWrite.req.valid`, `io.dataWrite.req.valid`, `io.resp.valid`, and `mshr.io.finish` without gating on either write `ready` signal. Both SRAM writes fail to reach `ICacheMetaArray` and `ICacheDataArray`, yet the MSHR is freed and `io.resp.valid` announces a clean refill to `victimWay`.
3. `ICacheWayLookup.scala:120-140` & `Helpers.scala:192-215` receive `io.update.valid` for a queued miss entry matching `(vSetIdx, pTag_NEW)`, install `waymask := UIntToOH(victimWay)`, and synthesize fresh `metaCodes := encodeMetaEccByPort(ICacheMetadata(pTag_NEW, maybeRvcMap_NEW))`.
4. When `ICacheMainPipe` subsequently consumes that queued `WayLookup` entry (`ICacheMainPipe.scala:213`), the nonzero `waymask` counts as an SRAM HIT (suppressing a new miss), reads `victimWay` from `ICacheDataArray`, and delivers **the old victim line's stale instruction bytes from a different physical tag `pTag_OLD`** to `Ifu` — which the CPU architecturally executes with `traps = 0`, `toIfu.corrupt = 0` (both old victim data parity and synthesized meta parity pass cleanly), and `io_error_valid = 0`. Meanwhile `ICacheMetaArray` still holds the old victim tag, so a subsequent fetch of `line_T` misses in `ICacheMetaArray` and re-emits a TileLink `Acquire`.

#### Observed Full-Core `./build/emu` Bare-Metal `.S` + FST Waveform Output (Verbatim from `poc/reproduced.log`)

The bare-metal regression test (`poc/poc.S`) populates all 4 ways of ICache `vSetIdx = 16` with valid victim lines `V0..V5` (`0x8002_0400 + 0x4000*i`, returning `0x1111..0x7777`), warms unrelated `vSetIdx = 17` (`line_X = 0x8002_0440`) as `ICacheCtrlUnit`'s target, stalls `ICacheMainPipe` on cold DRAM lines (`0x8004_0380`/`0x8004_03c0`) so `line_T` (`0x8004_0400`, `vSetIdx = 16`, `li a0, 0x5555; ret`, warm in L2) queues in `ICacheWayLookup`, and aligns an MMIO write (`0x3802_2080 <- 0x0b`) with `line_T`'s `lastFireNext`. At `K = 0x0002` (cycle `10164`), the CPU architecturally executes stale victim `line_V4` (`0x8003_0400`, returning `got = 0x6666` instead of `0x5555`) with `traps = 0x0000`, `ctrl = 0x0029` (`iStatus = 2 Injected`, `iError = 0`), and `refetch = 0x5555` after missing in `ICacheMetaArray`:

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
BUG06: base=0x5555 K=0x0002 got=0x6666 ctrl=0x0029 traps=0x0000 refetch=0x5555
BUG_REPRODUCED=true
dump wave to ./build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x8000026c
Core-0 instrCnt = 1,437, cycleCnt = 17,244, IPC = 0.083333
Seed=0 Guest cycle spent: 17,250 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 155,496ms
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.metaArray: refill,                   90
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.metaArray: flushAll,                    2
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.missUnit: enqFetchReq,                    1
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.missUnit: enqPrefetchReq,                  342
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.missUnit: sentFetchReq,                    1
[PERF ][time=               17249] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.icache.missUnit: sentPrefetchReq,                  306
[FST][cyc=10164] DROPPED REFILL: pa=0x80040400 missUnit(metaWrite.valid=1 set=16, dataWrite.valid=1 set=16, resp.valid=1 waymask=0x1 corrupt=0, mshr_5.finish=1) while ctrlUnit(injecting=1 iState=4 set=17) muxed metaArray(v=0,set=17) dataArray(v=1,set=17)!
[FST][cyc=10165] ICacheCtrlUnit finished injection cleanly (iStatus=2 Injected, io_injecting=0)
[FST][cyc=10203] ICacheWayLookup dequeued va=0x80040400 to MainPipe with FALSE HIT waymask=0x1 (reads stale victim from DataArray[set=16])!
[FST][cyc=10208] Subsequent fetch of va=0x80040400 MISSED in ICacheMetaArray (WayLookup enqueued with waymask=0x0)!
[FST][cyc=10210] ICacheMissUnit re-emitted TileLink Acquire for pa=0x80040400 (source=4), confirming metaWrite was dropped!
fst_missunit_sram_writes_dropped_with_mshr_finish = True
fst_ctrlunit_injection_completed_cleanly          = True
fst_waylookup_false_hit_delivered_to_mainpipe     = True
fst_zero_icache_ecc_and_corrupt_errors            = True
fst_refetch_missed_in_metaarray_and_reacquired    = True
FST_BUG06_CONFIRMED=true
[run_poc.sh] PASS: BUG-06 reproduced end-to-end (architectural stale-victim execution + FST waveform).
```

#### Supporting Module-Level RTL Simulation (`poc/rtl_unit/reproduced.log`)

The preserved Verilator 5.054 testbench driving `./build/rtl/ICache.sv` directly confirms the same dropped-refill sequence at the `ICache` boundary:

```text
ctrlunit_injection_completed_on_set1 = true (iStatus=2)
false_waylookup_hit_no_reissue_miss  = true
stale_victim_bytes_delivered_to_ifu  = true (got=0x1113000311130003 from 0x80000000, expected=0x5557000355570003 from 0x80010000)
silent_zero_exception_and_clean_ecc  = true (excp=0, corrupt=0, error=0)
meta_array_never_written_confirmed   = true
predicate_result = icache_missunit_drops_sram_write_and_delivers_stale_victim_cleanly
BUG_REPRODUCED=true
```

### Expected behavior

A clean refill must never become visible to `ICacheWayLookup` (via `io.resp.valid`) nor release its MSHR (`mshr.io.finish`) before **both** `metaArray` and `dataArray` write handshakes have been accepted (`io.metaWrite.req.fire && io.dataWrite.req.fire`). Because no instruction-memory store is involved, the RISC-V `FENCE.I` rule (Unprivileged ISA, `Zifencei`) does not excuse executing stale instruction bytes belonging to a different physical tag `0x8003_0400` when fetching `0x8004_0400`.

Expected (fixed) invariant predicates:

```text
// Every non-canceled clean refill response and MSHR release must follow accepted meta+data SRAM writes:
(missUnit.io.resp.valid && !corrupt && !flush && !fencei) -> (metaWrite_accepted && dataWrite_accepted)

// Executing line_T (0x8004_0400) must return 0x5555, never stale victim 0x6666 (from 0x8003_0400):
a0 == 0x5555
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Reachable configuration**: `DefaultConfig(1)` -> `BaseConfig(1)` -> `XSCoreParameters.frontendParameters.icacheParameters.EnableCtrlUnit = true` -> `XSTop` -> `XSTile` -> `XSCore` -> `Frontend` -> `FrontendInlined` -> `ICache` (`ICacheImp` instantiating `ICacheCtrlUnit`, `ICacheMissUnit`, `ICacheWayLookup`, `ICacheMetaArray`, `ICacheDataArray`, `ICacheMainPipe`).

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839272/poc.zip):
1. `poc/poc.S` & `poc/link.ld` — Self-contained bare-metal RISC-V assembly test (`_start` at `0x80000000`) populating set 16 victims `V0..V5` (`0x1111..0x7777`), warming set 17 `line_X`, aligning an `ICacheCtrlUnit` MMIO write (`0x3802_2080 <- 0x0b`) with `line_T` (`0x8004_0400`, set 16, `0x5555`) refill while `MainPipe` stalls on cold DRAM lines, and verifying both stale victim execution (`got = 0x6666`, `traps = 0`) and subsequent `refetch = 0x5555`.
2. `poc/monitor_bug06.py` — `pywellen` FST waveform monitor verifying dropped `ICacheMissUnit` SRAM writes + MSHR release during `ICacheCtrlUnit.io_injecting = 1`, false `WayLookup` HIT dequeue, zero ECC/corrupt errors, and subsequent `MetaArray` miss on refetch across tight cycle window `[9900, 10500]`.
3. `poc/run_poc.sh` — One-shot build, full-core `emu` execution, FST verification, and temporary waveform cleanup script (exits `0` iff both architectural stale-victim execution and FST waveform predicates confirm the bug).
4. `poc/reproduced.log` — Verbatim observed log on `./build/emu`.
5. `poc/rtl_unit/` — Preserved Verilator 5.054 module-level `ICache.sv` reproducer.

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`src/main/scala/xiangshan/frontend/icache/ICacheImp.scala:110-136`** (CtrlUnit steals both SRAM write ports during `Working` and forces `missUnit` write `ready := false.B`):
```scala
    when(ctrlUnit.io.injecting) {
      dataArray.io.write <> ctrlUnit.io.dataWrite
      missUnit.io.dataWrite.req.ready := false.B
    }.otherwise { ... }
...
    when(ctrlUnit.io.injecting) {
      metaArray.io.write <> ctrlUnit.io.metaWrite
      metaArray.io.read <> ctrlUnit.io.metaRead
      missUnit.io.metaWrite.req.ready  := false.B
      ...
    }
```

2. **`src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala:183, 217-243`** (never checks `metaWrite.req.ready` or `dataWrite.req.ready`):
```scala
  allMshr.foreach(mshr => mshr.io.finish := lastFireNext && idNext === mshr.id.U)
...
  private val respValid = mshrValid && lastFireNext
  private val writeSramValid = respValid && !corruptReg && !io.flush && !io.fencei
...
  io.metaWrite.req.valid := writeSramValid
  io.dataWrite.req.valid := writeSramValid

  io.resp.valid            := respValid
```

3. **Elaborated RTL evidence (`build/rtl/ICache.sv:1052-1064` & `ICacheMissUnit.sv:95-115`):**
   `ICacheMissUnit.sv` does not even contain `io_metaWrite_req_ready` or `io_dataWrite_req_ready` input ports (dead-code-eliminated by CIRCT), while `ICache.sv` gates `dataArray.io_write_req_valid` on `_ctrlUnitOpt_io_injecting ? _ctrlUnitOpt_io_dataWrite_req_valid : _missUnit_io_dataWrite_req_valid`.


#### Recommended RTL fix

Arbitrate a clean refill's metadata and data SRAM writes as a single atomic commit in `ICacheMissUnit` / `ICacheImp`:
1. Retain the refill payload (`respDataReg`, `mshrInfo`) and MSHR ownership (`mshr.io.finish`) — and hold off asserting `io.resp.valid` for clean refills — until **both** `io.metaWrite.req.fire` and `io.dataWrite.req.fire` succeed (or stall `ICacheCtrlUnit` entry into `Working` / backpressure `io.memGrant.ready` while a writeback is pending), preventing any partial or dropped tag/data write from becoming visible to fetch. Preserve separate completion paths for corrupt and flushed/canceled refills.
2. Add formal assertions that every non-canceled clean `io.resp.valid` and MSHR release follows accepted `metaWrite` and `dataWrite` handshakes.
