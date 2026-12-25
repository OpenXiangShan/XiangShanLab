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

In `kunminghu-v3` (`DefaultConfig`, where ICache parity checking is enabled at reset and L1 ICache is 64 KiB, 4-way, `nSets = 256` VIPT with `vSetIdx = addr[13:6]`), a valid uncacheable instruction fetch (`Svpbmt` `PBMT.NC` or `PBMT.IO`) that aliases a previously cached L1 ICache line (`waymask != 0`) still reads the L1 data SRAM and runs Stage-2 metadata/data ECC checks unconditionally:

1. `ICachePrefetchPipe` (`ICachePrefetchPipe.scala:231`) derives `waymask` from the physical tag comparison and enqueues it into `ICacheWayLookup` without zeroing `waymask` when the fetch is uncacheable (`s1_isMmio`) or already carries a prior exception.
2. `ICacheMainPipe` Stage 0 (`ICacheMainPipe.scala:213`) passes `s0_wayMask` directly into `ICacheDataArray`, physically reading a matching cached way even when `isMmio = 1` / `itlbPbmt ∈ {NC, IO}`.
3. Although Stage 1 suppresses miss requests (`s1_shouldFetch` checks `!s1_isMmio`), Stage-2 ECC check enables (`ICacheMainPipe.scala:509-525`) check only `eccEnable && s2_reqValid(reqIdx)` and omit any memory-type (`!s2_isMmio`) or prior-exception gate.
4. When the matching cached line has a metadata or data parity mismatch, `ICacheMainPipe` asserts both `io.toIfu.corrupt` (`ICacheMainPipe.scala:547`) and RERI `io.error.valid` (`ICacheMainPipe.scala:580`, which also lacks an `s2_flush` gate). Downstream in `Ifu` (`Ifu.scala:241, 383, 496`), `corrupt` is merged as `ExceptionType.Hwe`, making `s1_useUncacheFetch` false and suppressing the architectural `InstrUncache` fetch:
   - **MetaArray parity error (`PBMT.NC` and `PBMT.IO`)**: raises a **spurious `EX_HWE` (`mcause = 19`) trap** on the uncacheable fetch.
   - **DataArray parity error via `ICacheCtrlUnit` (`data = 0.U, poison = true`, `PBMT.NC`)**: `dataCorrupt = 1` suppresses `s1_useUncacheFetch`, and the poisoned `0x00000000` L1 DataArray word reaches Decode with `EX_HWE` attached, raising a **spurious `EX_II` (`mcause = 2`, which outranks `EX_HWE` in `ExceptionNO.priorities` at `package.scala:789-801`)** instead of fetching the valid `addi s0, zero, 0x5a5; ret` via `InstrUncache`. Once `fence.i` evicts the L1 line (`waymask == 0`), the exact same `PBMT.NC` fetch succeeds cleanly via `InstrUncache` (`s0 = 0x5a5`).

Verbatim observed output from running the bare-metal RISC-V PoC (`poc/poc.S`) on the full-core XiangShan emulator (`./build/emu --no-diff -C 100000`, `DefaultConfig(1)`):

```text
=== BUG-16 E2E: Ungated ICache ECC Check on PBMT.NC Fetch ===
[CTRL  NC clean]     mcause=0x9 mepc=0x80000584 s0=0x5a5
[INJ-A Meta -> p1]   pa=0x80005000 st=0x2
[WIT-A NC Meta ECC]  mcause=0x13 mepc=0x10005000 s0=0x0
[WIT-IO IO Meta ECC] mcause=0x13 mepc=0x10009000 s0=0x0
[INJ-B Data -> p2]   pa=0x80006000 st=0x2
[WIT-B NC Data ECC]  mcause=0x2 mepc=0x10006000 s0=0x0
[CTRL  NC post-fi]   mcause=0x9 mepc=0x80000584 s0=0x5a5
predicate_result = icachemainpipe_pbmt_nc_ungated_ecc_e2e_reproduced
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x800004d8
Core-0 instrCnt = 7,109, cycleCnt = 47,043, IPC = 0.151117
```

Note on narrowing (verified against RTL):
- A pre-existing translation or PMP fault retains priority over Stage-2 `corrupt` via `ExceptionType.||` (`Bundles.scala:164`), though Stage-2 ECC can still assert a request-associated `io.error.valid` report.
- An uncacheable fetch with `waymask == 0` does not read a per-way data SRAM; a matching cached line (`waymask != 0`, matching VIPT page color `addr[13:12]` for `nSets = 256`) is required to trigger the SRAM read and parity check.

### Expected behavior

Per the RISC-V Privileged Specification (`Svpbmt`), fetches with `PBMT.NC` or `PBMT.IO` are non-cacheable and must bypass L1 ICache SRAM lookup and cache-line ECC consumption, forwarding directly to `InstrUncache` when no translation or PMP fault occurred. All four uncacheable fetches (`VA_NC_CLEAN`, `VA_NC_1`, `VA_IO_1`, `VA_NC_2`) must execute `addi s0, zero, 0x5a5; ret` cleanly with `s0 == 0x5a5` and zero `EX_HWE`/`EX_II` traps.

Expected RTL invariants on `ICacheMainPipe`:
```text
forall fetch req with (isMmio == 1 || itlbPbmt in {PBMT.NC, PBMT.IO} || !s1_exceptionOut.isNone):
  S0: io.dataRead.req.bits(i).bits.waymask == 0
  S2: io.toIfu.corrupt(i) == 0
  S2: request-associated io.error.valid == 0 (no spurious EX_HWE suppressing s1_useUncacheFetch)
```

### Environment

- Hardware / OS: Linux x86_64 (`7.0.0-38-generic #38-Ubuntu`)
- Repo:
  - Branch: `kunminghu-v3`
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0`
- Config reachability:
  - `DefaultConfig(1)` -> `XSTop` -> `XSTile` -> `XSCore.frontend` -> `Frontend.inner(FrontendInlinedImp)` -> `ICacheImp` (`ICachePrefetchPipe` -> `ICacheWayLookup` -> `ICacheMainPipe` -> `ICacheDataArray`, `ICacheCtrlUnit` @ `0x38022080`) -> `Ifu` (parity checking enabled at reset)


### To Reproduce

Files in `poc/` [poc.zip](https://github.com/user-attachments/files/36840000/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly test (`_start` at `0x80000000`) enabling `menvcfg.PBMTE=1` and Sv39, placing three physical code pages (`target_page_1`, `target_page_2`, `clean_page`) with matching VIPT colors (`addr[13:12]` = 1, 2, 3), warming `target_page_1`/`target_page_2` via cacheable (`PBMT=PMA`) S-mode calls, injecting real MetaArray and DataArray parity errors via `ICacheCtrlUnit` (`0x38022080`), then calling the `PBMT=NC` and `PBMT=IO` virtual aliases in S-mode (plus clean and post-`fence.i` controls).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh` — Compiles `poc.S` -> `build/poc.bin`, runs `./build/emu --no-diff -C 100000`, saves `poc/reproduced.log`, and exits `0` iff all controls succeed (`s0=0x5a5`) and all three uncacheable ECC witnesses fault spuriously (`mcause=19` on Meta ECC for `PBMT.NC` & `PBMT.IO`, `mcause=2` on Data ECC for `PBMT.NC`).
4. `poc/reproduced.log` — Verbatim full-core simulation log captured on commit `015c647a02`.
5. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness directly driving `ICacheMainPipe.sv` as signal-level supporting evidence (confirming S0 `waymask=0x1`, S2 `toIfu_corrupt=1`, and RERI `io_error_valid=1`).

Commands:
```bash
./run_poc.sh
```

Verbatim observed full-core output (`poc/reproduced.log`):
```text
=== BUG-16 E2E: Ungated ICache ECC Check on PBMT.NC Fetch ===
[CTRL  NC clean]     mcause=0x9 mepc=0x80000584 s0=0x5a5
[INJ-A Meta -> p1]   pa=0x80005000 st=0x2
[WIT-A NC Meta ECC]  mcause=0x13 mepc=0x10005000 s0=0x0
[WIT-IO IO Meta ECC] mcause=0x13 mepc=0x10009000 s0=0x0
[INJ-B Data -> p2]   pa=0x80006000 st=0x2
[WIT-B NC Data ECC]  mcause=0x2 mepc=0x10006000 s0=0x0
[CTRL  NC post-fi]   mcause=0x9 mepc=0x80000584 s0=0x5a5
predicate_result = icachemainpipe_pbmt_nc_ungated_ecc_e2e_reproduced
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x800004d8
Core-0 instrCnt = 7,109, cycleCnt = 47,043, IPC = 0.151117
```

### Additional context

#### Affected RTL Excerpts (`kunminghu-v3@015c647a02`)

1. `src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala:231-237` (`waymask` computed without uncacheable/fault gate):
```scala
  private val s1_sramMetaInfo = VecInit(fromMeta.entries.map { portEntries =>
    val waymask       = getWaymask(s1_pTag, portEntries)
    val selectedEntry = Mux1H(waymask, portEntries)

    val info = Wire(new MetaInfo)
    info.waymask     := waymask
```

2. `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala:208-216` (Stage 0 forwards `s0_wayMask` to DataArray without checking `isMmio` or iTLB fault):
```scala
  toData.valid := s0_valid && s1_ready && !s0_flush
  toData.bits.zipWithIndex.foreach { case (readReq, i) =>
    readReq.valid        := s0_req(i).valid
    readReq.bits.bankSel := s0_req(i).bankSel
    readReq.bits.waymask := s0_wayMask(i)
    readReq.bits.vSetIdx := s0_req(i).vSetIdx
  }
```

3. `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala:509-525, 547, 580-584` (Stage-2 ECC checks and RERI report omit cacheability/prior-exception gates):
```scala
  private val s2_corruptInfo = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val metaCorrupt = checkMetaEcc(
      VecInit(s2_wayLookupEntry(reqIdx).maybeRvcMap.map(rvc => ICacheMetadata(s2_pTag, rvc))),
      s2_wayLookupEntry(reqIdx).metaCodes,
      s2_wayMask(reqIdx),
      eccEnable && s2_reqValid(reqIdx),
      s2_isCrossLine(reqIdx)
    )

    val dataCorrupt = checkDataEcc(
      s2_sramDatas(reqIdx),
      s2_sramCodes(reqIdx),
      eccEnable && s2_reqValid(reqIdx),
      getBankSel(s2_offset(reqIdx), s2_blkEndOffset(reqIdx), s2_isCrossLine(reqIdx)),
      s2_bankSramValid(reqIdx),
      s2_sramHits(reqIdx)
    )
...
      io.toIfu.corrupt(reqIdx)(portIdx) := DataHoldBypass(metaCorrupt(portIdx) || dataCorrupt(portIdx), s2_fire)
...
  io.error.valid           := s2_firstCorruptPortInfo.valid && s2_fire
```

4. `src/main/scala/xiangshan/frontend/ifu/Ifu.scala:239-245, 383, 496` (Stage-2 `corrupt` converts the uncacheable fetch into `EX_HWE` and suppresses `uncacheUnit.io.req.valid`):
```scala
  s1_icacheMeta.zipWithIndex.foreach { case (meta, i) =>
    meta.exception := s1_icacheMetaIn(i).exception || ExceptionType.fromEcc(
      io.fromICache.corrupt(i).reduce(_ || _),
      s1_valid
    )
  }
...
  private val s1_useUncacheFetch = s1_valid && s1_icacheMeta(0).isUncache && s1_icacheMeta(0).exception.isNone
...
  uncacheUnit.io.req.valid       := s2_valid && s2_useUncacheFetch && !uncacheBusy
```

#### Recommended RTL Fix

1. In `ICachePrefetchPipe`, compute `cacheEligible = s1_exceptionOut.isNone && !s1_isMmio` prior to writing `ICacheWayLookup` and force `waymask := 0.U` whenever `!cacheEligible`. Also mask `ICacheMainPipe` Stage-0 `toData` `waymask` using the `WayLookup` uncacheable (`isMmio` / `itlbPbmt`) and iTLB-exception fields.
2. In `ICacheMainPipe`, latch a per-request `s2_cacheEligible = RegEnable(s1_req(i).valid && s1_exceptionOut(i).isNone && !s1_isMmio, s1_fire)` aligned with `s2_fire` and require it for **both** Stage-2 `checkMetaEcc`/`checkDataEcc` and their `toIfu.corrupt` / RERI `io.error.valid` outputs (covering cases where Stage-1 PMP reclassifies a fetch differently from `WayLookup`).
3. Add SVA/Chisel assertions verifying that no ineligible (`PBMT.NC`/`IO`, PMP-MMIO, or pre-faulted) fetch generates a request-associated ECC `corrupt` signal or suppresses `InstrUncache`.
