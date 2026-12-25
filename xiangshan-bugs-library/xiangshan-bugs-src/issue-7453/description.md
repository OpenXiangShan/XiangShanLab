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

Two coupled ICache bugs in `kunminghu-v3` (`DefaultConfig(1)`) cause (1) Fetch MSHRs to survive FTQ redirect flushes (`TimeOK` violation) and (2) `ICacheMainPipe` to misattribute a surviving MSHR refill (and/or TileLink bus exception) from an outgoing MMIO/faulting fetch request `A` onto a newly entering cold-miss fetch request `B` across an `s1_fire && s0_fire` pipeline turnover (`OriginOK` violation at the ICache–IFU interface):

1. **Fetch MSHRs ignore `io.flush` (`ICacheImp.scala:155`, `ICacheMissUnit.scala:96-106`, `ICacheMshr.scala:88-96`)**:
   - Although `ICacheImp` connects `io.fromFtq.redirectFlush` to `missUnit.io.flush` (and `fence.i` reaches all MSHRs), `ICacheMissUnit` hardwires `mshr.io.flush := false.B` for all Fetch MSHRs (`id = 0..3`, while Prefetch MSHRs `4..13` receive `io.flush`). In the elaborated `build/rtl/ICacheMshr.sv` (Fetch MSHR), `io_flush` is completely optimized away.
   - Consequently, an unissued Fetch MSHR still launches a TileLink `Get` after a redirect flush, and an issued Fetch MSHR survives arbitrarily many redirect flushes and still broadcasts `io.resp` and asserts `metaWrite`/`dataWrite` post-redirect.

2. **Stage-1 turnover hijacks cold-miss request `B` with outgoing request `A`'s MSHR data and exception (`ICacheMainPipe.scala:290-377`, `ICacheImp.scala:112-119`, `ICacheDataBank.scala:74`)**:
   - In Stage 1, `s1_mshrValid` matches `fromMiss` against `s1_req` `(vSetIdx, pTag)` **without** gating on `!s1_fire`, `!s1_flush`, `s1_exception(i).isNone`, or `!s1_isMmio`.
   - Meanwhile, `s1_tlException` (`ICacheMainPipe.scala:369-377`) checks `when(s1_mshrValid(reqIdx).reduce(_ || _))` with **higher priority** than `.elsewhen(s0_fire) { reg := ExceptionType.None }`.
   - When outgoing request `A` in Stage 1 has `s1_isMmio` (e.g., Svpbmt `PBMT = IO/NC` or PMP MMIO) or a PMP fault, `s1_shouldFetch` is false, so `A` can fire out of Stage 1 (`s1_fire = 1`) on the exact cycle an unrelated cold-miss request `B` enters Stage 1 (`s0_fire = 1`). Whenever `dataArray.io.read.req.ready == 1` on the surviving `missUnit.io.resp.valid == 1` cycle (which occurs naturally in `DefaultConfig(1)` either when `ICacheCtrlUnit.io.injecting == 1` disconnects `missUnit.io.dataWrite` at `ICacheImp.scala:114` or when a TileLink response carries `corrupt = 1` so `writeSramValid = 0` at `ICacheMissUnit.scala:221`), `s1_req` advances to `B` at the clock edge while `s1_mshrValidReg`, `s1_bankMshrValidReg`, `s1_mshrDatasReg`, `s1_mshrAlignedMaybeRvcMapReg`, and `s1_tlException` latch **`A`'s** response!
   - On the very next cycle, cold-miss request `B` (`waymask == 0`, with `B`'s real cache line still unreturned from DRAM) suppresses `io.missReq.valid` (`0`) and immediately fires `io.toIfu.req.valid = 1` returning **`A`'s instruction data and `maybeRvcMap`** (or `A`'s TileLink `Hwe`/`Af` exception) tagged with **`B`'s PC, pAddr, and `ftqIdx`**.

#### Full-Core End-to-End Reproduction on `./build/emu` (`DefaultConfig(1)`)

A self-contained bare-metal RISC-V assembly program (`poc/poc.S`, 100% default reset CSRs with `L1I_PF_ENABLE=1` and `EnableCtrlUnit=true`) triggers **BOTH Part 1 (`TimeOK`) AND Part 2 (`OriginOK` Silent Data Hijack)** live on full-core `./build/emu`:

- **Sv39 + Svpbmt alias setup**: Two virtual pages share identical `(vSetIdx = 0x3F, pTag = 0x80010)` mapping to cold-DRAM line `PA_A = 0x8001_0FC0` (`16x 0x5a500f93`): executable `VA_A_EXEC = 0x8001_0FC0` (`PBMT = 0`) and uncacheable `VA_A_MMIO = 0x8002_0FC0` (`PBMT = 2 (IO)` -> `s1_isMmio = 1`, no `WayLookup` exception stall). Immediately following `VA_A_MMIO` is executable `VA_B = 0x8002_1000 -> PA_B = 0x8001_1000` (`PBMT = 0`, `15x 0x12300f13 + jr s3`). Both `PA_A` and `PA_B` are evicted out of ICache (`fence.i`), 8-way DRRIP L2, and 16-way PLRU OpenLLC back to cold DRAM (~53-cycle fetch latency).
- **Part 1 (`TimeOK` live on full-core)**: Saturating all 10 Prefetch MSHRs (`4..13`) forces speculative branch `beqz a0, target_a_line` (`VA_A_EXEC`) to allocate real **Fetch MSHR `source=0`** (`cyc 11599`, `addr = 0x8001_0FC0`), while Prefetch MSHR `source=5` fetches `PA_B` (`0x8001_1000`, `cyc 11603`). When `beqz` mispredicts (`io.flush = 1` at `cyc 11608`), Prefetch MSHR `source=5` (`PA_B`) is canceled (leaving `PA_B` cold with `waymask = 0`), whereas Fetch MSHR `source=0` ignores **4 consecutive `io.flush = 1` pulses** (`11608, 11620, 11641, 11647`) and still broadcasts `io.resp.valid = 1` with `metaWrite = 1, dataWrite = 1, data[63:0] = 0x5a500f93_5a500f93` at `cyc 11652`!
- **Part 2 (`OriginOK` Silent Data Hijack live on full-core)**: On the post-redirect S-mode path, an MMIO write `0x3 -> 0x3802_2080` (`ICacheCtrlUnit.eccCtrl`, `iTarget = MetaArray`, `eccIAddr = 0`, zero ECC errors injected) asserts `ctrlUnit.io.injecting = 1` across `cyc 11651..11653`, keeping `dataArray.io.read.req.ready = 1` on `cyc 11652` when `PA_A`'s surviving Fetch MSHR `io.resp.valid = 1` arrives. Simultaneously, `jr t5` brings `VA_A_MMIO` (`0x8002_0FC0`, `s1_isMmio = 1`, `ftqIdx = 45`) to `s1_fire = 1 && s0_fire = 1` with `s1_mshrValid_0_0 = 1` at `cyc 11652`. On `cyc 11653`, cold-miss `VA_B` (`0x8002_1000`, `PA_B = 0x8001_1000`, `waymask = 0x0`, `ftqIdx = 46`) latches `s1_mshrValidReg_0_0 = 1`, suppresses `io.missReq.valid = 0`, and emits **`io.toIfu.req.valid = 1`** with `ifuPC = 0x8002_1000`, `ifuPA = 0x8001_1000`, `excp = 0`, `maybeRvcMap = 0xaaaaaaaa`, and **`PA_A`'s hijacked instruction data `0x5a500f93_5a500f93`** — **40 cycles BEFORE `PA_B`'s actual DRAM data (`0x12300f13_12300f13`) even arrives at `cyc 11693`!**

Observed verbatim output from full-core `./build/emu` + `monitor_bug19.py` (`poc/reproduced.log`):

```text
S=2d12 E=312a C=0000 V=00000123
Core 0: HIT GOOD TRAP at pc = 0x800003c4
Core-0 instrCnt = 2,823, cycleCnt = 16,838, IPC = 0.167656

=== BUG-19 Full-Core FST Waveform Analysis (11580..11694) ===
[cyc 11599] [Part 1] ICacheMissUnit TileLink Acquire: FETCH_MSHR source=0 addr=0x80010fc0 (PA_A)
[cyc 11603] [Part 1] ICacheMissUnit TileLink Acquire: PREFETCH_MSHR source=5 addr=0x80011000 (PA_B)
[cyc 11608] [Part 1] ICacheMissUnit io.flush=1 (FTQ redirect #1 while FETCH_MSHR source=0 is in-flight)
[cyc 11620] [Part 1] ICacheMissUnit io.flush=1 (FTQ redirect #2 while FETCH_MSHR source=0 is in-flight)
[cyc 11641] [Part 1] ICacheMissUnit io.flush=1 (FTQ redirect #3 while FETCH_MSHR source=0 is in-flight)
[cyc 11647] [Part 1] ICacheMissUnit io.flush=1 (FTQ redirect #4 while FETCH_MSHR source=0 is in-flight)
[cyc 11652] [Part 1] *** TIME_OK VIOLATION *** Surviving FETCH_MSHR source=0 broadcasts io.resp.valid=1 after 4 redirect flushes: pa=0x80010fc0 metaWrite=1 dataWrite=1 data[63:0]=0x5a500f935a500f93
[cyc 11652] [Part 2] S1 TURNOVER (s1_fire=1 && s0_fire=1): outgoing VA_A_MMIO=0x80020fc0 (PA_A=0x80010fc0, pbmt=2, s1_isMmio=1, ftqIdx=45) matches surviving MSHR (s1_mshrValid_0_0=1) while ctrlUnit.io_injecting=1 keeps dataRead.ready=1
[cyc 11653] [Part 2] *** ORIGIN_OK VIOLATION (SILENT DATA HIJACK) *** Incoming cold-miss VA_B=0x80021000 (PA_B=0x80011000, waymask=0x0, pbmt=0): s1_mshrValidReg_0_0=1 missReq_valid=0 (expected 1!) toIfu_req_valid=1 (expected 0!) ftqIdx=46 ifuPC=0x80021000 ifuPA=0x80011000 excp=0 data[63:0]=0x5a500f935a500f93 (PA_A's 0x5a500f935a500f93, expected PA_B's 0x12300f1312300f13!) maybeRvcMap=0xaaaaaaaa
[cyc 11693] [Reference] Real PA_B DRAM refill arrives 40 cycles later: pa=0x80011000 data[63:0]=0x12300f1312300f13

=== VERIFICATION SUMMARY ===
fetch_mshr_acquire_cyc                    = 11599 (source=0, pa=0x80010fc0)
prefetch_mshr_b_canceled_acquire_cyc      = 11603 (source=5, pa=0x80011000)
redirect_flush_cycles_survived            = [11608, 11620, 11641, 11647]
fetch_mshr_post_flush_resp_cyc            = 11652 (metaWr=1, dataWr=1)
mainpipe_s1_turnover_cyc                  = 11652 (VA_A_MMIO ftqIdx=45)
mainpipe_va_b_hijacked_cyc                = 11653 (VA_B ftqIdx=46, waymask=0x0, missReq=0)
hijacked_ifu_data64                       = 0x5a500f935a500f93 (PA_A=0x5a500f935a500f93, PA_B=0x12300f1312300f13)
pa_b_actual_dram_refill_cyc               = 11693
PART1_REPRODUCED=true
PART2_REPRODUCED=true
BUG_REPRODUCED=true
```

*(Supporting module-level Verilator RTL PoCs directly driving `ICacheMissUnit.sv` and `ICacheMainPipe.sv` — additionally covering unissued Fetch MSHR post-flush Acquire and `TL_CORRUPT` (`Hwe`) / `TL_DENIED` (`Af`) exception hijack — are preserved intact in `poc/rtl_unit/`.)*

### Expected behavior

1. On `io.flush`, unissued Fetch MSHRs must be invalidated before issuing TileLink `Get`, and already-issued Fetch MSHRs must latch cancellation until their TileLink D responses drain, suppressing `io.resp`, `metaWrite`, and `dataWrite`.
2. During an `s1_fire && s0_fire` turnover (or whenever Stage-1 request `A` has an exception, is MMIO, or is flushed), `ICacheMainPipe` must **never** latch `A`'s MSHR hit/data/`maybeRvcMap`/`s1_tlException` into incoming request `B`. Cold-miss request `B` (`waymask == 0`) must issue `io.missReq.valid = 1` and must not emit `io.toIfu.req.valid` with `A`'s cache line or exception.

Expected invariants:
```text
1) ICacheMissUnit: post-flush canceled Fetch MSHR => !memAcquire.fire && !resp.valid && !metaWrite.valid && !dataWrite.valid
2) ICacheMainPipe: (s1_fire && s0_fire) => next-cycle s1_mshrValidReg == 0 && next-cycle s1_tlException == ExceptionType.None
```

### Environment

- Hardware / OS: Linux x86_64 (`7.0.0-38-generic #38-Ubuntu`)
- Repo:
  - Branch: `kunminghu-v3`
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0`
- Config reachability:
  - `DefaultConfig(1)` -> `BaseConfig`/`XSTileKey` -> `XSCoreParameters.frontendParameters` -> `FrontendInlined.icache` -> `ICacheImp.{mainPipe, missUnit, dataArray, ctrlUnitOpt}` (`NumFetchMshr=4`, `NumPrefetchMshr=10`, `EnableCtrlUnit=true`, `EnableSimFrontend=false`)

### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36840227/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Bare-metal RISC-V Sv39+Svpbmt full-core reproducer triggering Fetch MSHR `source=0` survival across 4 redirect flushes (`Part 1`) and `VA_A_MMIO -> VA_B` `s1_fire && s0_fire` silent data hijack (`Part 2`).
2. `poc/monitor_bug19.py`: `pywellen` FST waveform analyzer checking both `TimeOK` and `OriginOK` invariants across `missUnit`, `mainPipe`, and `ctrlUnitOpt`.
3. `poc/run_poc.sh`: Compiles `poc.S`, runs `./build/emu` over a tight 125-cycle FST window (`-b 11580 -e 11705`), verifies `HIT GOOD TRAP` + `BUG_REPRODUCED=true`, and automatically deletes temporary `.fst` files on exit (unless `KEEP_WAVE=1`).
4. `poc/reproduced.log`: Captured verbatim full-core execution and waveform analysis log on commit `015c647a02`.
5. `poc/rtl_unit/`: Preserved unit-level Verilator harnesses (`ICacheMissUnit.sv` + `ICacheMainPipe.sv`) additionally verifying unissued Fetch MSHR post-flush Acquire and `TL_CORRUPT`/`TL_DENIED` exception hijack.

Commands:
```bash
./run_poc.sh
```

### Additional context

#### Affected RTL Excerpts (`kunminghu-v3@015c647a02`)

1. `src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala:96-106` (`mshr.io.flush := false.B` for Fetch MSHRs):
```scala
    if (mshr.isFetch) {
      mshr.io.flush := false.B
      mshr.io.req <> fetchDemux.io.out(i)
      acquireArb.io.in(i) <> mshr.io.acquire
    } else {
      mshr.io.flush := io.flush
      mshr.io.req <> prefetchDemux.io.out(i - NumFetchMshr)
      prefetchArb.io.in(i - NumFetchMshr) <> mshr.io.acquire
    }
```

2. `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala:290-300, 326-377` (ungated `s1_mshrValid` capture into `s1_mshrValidReg`/`s1_mshrDatasReg` and MSHR priority over `s0_fire` on `s1_tlException`):
```scala
  // mshr: valid when fromMiss.valid
  private val s1_mshrValid = VecInit((0 until MaxFetchReqNum).map { i =>
    checkMshrHitVec(
      fromMiss,
      s1_req(i).vSetIdx,
      s1_pTag,
      VecInit(s1_lineValid(i).map(s1_valid && _)),
      allowCorrupt = true // we also need to update registers when fromMiss.bits.corrupt
    )
  })
...
  private val s1_mshrValidReg              = RegNext(s1_mshrValid)
  private val s1_bankMshrValidReg          = RegNext(s1_bankMshrValid)
  private val s1_mshrDatasReg              = RegNext(s1_mshrDatas)
  private val s1_mshrAlignedMaybeRvcMapReg = RegNext(s1_mshrAlignedMaybeRvcMap)
...
  private val s1_tlException = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val reg = Reg(new ExceptionType)
    when(s1_mshrValid(reqIdx).reduce(_ || _)) {
      reg := reg || ExceptionType.fromTileLink(fromMiss.bits.corrupt, fromMiss.bits.denied, canAssert = fromMiss.valid)
    }.elsewhen(s0_fire) {
      reg := ExceptionType.None
    }
    reg
  })
```

#### Recommended RTL Fix

1. Wire `io.flush` into Fetch MSHRs (`0..3`) in `ICacheMissUnit` just like Prefetch MSHRs: invalidate unissued entries immediately, retain issued TileLink source IDs until their D responses drain, and suppress `io.resp` broadcast and SRAM writes once canceled (verifying forward progress when all 4 Fetch MSHRs are draining canceled responses).
2. In `ICacheMainPipe`, compute PMP/exception/MMIO signals before qualifying `s1_mshrValid`, and gate `s1_mshrValid` with `!s1_fire && !s1_flush && s1_exception(i).isNone && !s1_isMmio` prior to latching `s1_mshrValidReg`, `s1_bankMshrValidReg`, `s1_mshrDatasReg`, and `s1_mshrAlignedMaybeRvcMapReg`.
3. Give `s0_fire` priority when clearing `s1_tlException` (`when(s0_fire) { reg := ExceptionType.None }.elsewhen(s1_mshrValidQualified) { ... }`) so incoming request `B` never inherits `A`'s TileLink exception.
