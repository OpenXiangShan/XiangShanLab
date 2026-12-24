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

In `ICacheMainPipe`, the SRAM read response for an `s0` fetch request arrives only in the first `s1` cycle (`s1_sramRespValid = RegNext(s0_fire)`):

- [`ICacheMainPipe.scala#L274-L286`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala#L274-L286): `s1_sramDatas` and `s1_sramCodes` read `fromData` directly, and `s1_bankSramValid` is gated by `s1_sramRespValid`.
- [`ICacheMainPipe.scala#L340-L351`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala#L340-L351): `s1_data` (the instruction bytes sent to `Ifu`) holds the SRAM output across `s1` stalls with `DataHoldBypass`.
- [`ICacheMainPipe.scala#L486-L491`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala#L486-L491) and [`#L512-L519`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala#L512-L519): `s2_sramDatas`, `s2_sramCodes`, and `s2_bankSramValid` are latched with `RegEnable(..., s1_fire)` without holding the first-cycle SRAM response.

Whenever `s1` is held for one or more extra cycles before `s1_fire` — for example because `io.toIfu.req.ready` is low (IBuffer/IFU backpressure) or because the other cache line of a cross-line fetch misses and waits for `fromMiss` — `s1_sramRespValid` has already fallen to `0` by the cycle `s1_fire` asserts. `s2_bankSramValid` is therefore latched as all-zero, `checkDataEcc` masks every bank (`Helpers.scala#L102-L104`), and neither `io.toIfu.corrupt` (hardware-error exception, `mcause = 19`) nor `io.error` (BEU `I_ECC`) is raised, while `s1_data` still forwards the held SRAM data to the IFU.

(Meta-array ECC is unaffected because `s2_wayLookupEntry` is registered on `s0_fire`.)

#### 1. Full-core `XSTop` observation (`f1.S`)

`f1.S` warms cache line 1 (`0x80010040`), injects a `DataArray` ECC error on `0x80010040` via `ICacheCtrlUnit` (`0x38022088 = 0x80010040`, `0x38022080 = 0xb`), clears BEU (`0x38010000`), and jumps to `0x80010038` (`0x80010038: addi a0, a0, 1; 0x8001003c: jr t6`), which forms a cross-line fetch block `[0x80010038, 0x80010048)` spanning line 0 (`0x80010000`) and line 1 (`0x80010040`):

| Variant | Line 0 (`0x80010000`) state | `s1` stall | `a0` committed | `mcause` | `mepc` | BEU `accrued` (`0x38010020`) |
|---|---|---|---|---|---|---|
| `VAR=0` | warm in ICache (hit) | no | `0` | `0x13` (19) | `0x80010038` | `1` (`I_ECC`) |
| `VAR=1` | cold (miss, waits for MSHR) | yes | `1` | `0x0` (no trap) | `0x0` | `0` |
| `VAR=2` | warm, no ECC injection (control) | no | `1` | `0x0` | `0x0` | `0` |

#### 2. Standalone `ICacheMainPipe` observation at `3c75c53c90` (`F1Top`)

Driving `ICacheMainPipe` directly at `3c75c53c90d86bcff671db46bfe981d3d2845c6f` (`DefaultConfig`) with a poisoned `DataArray` bank:

```
ORIG:
ifu_stall=0 poison=0 : corrupt=0 beu=0 exp=0 [ok]
ifu_stall=0 poison=1 : corrupt=1 beu=1 exp=1 [ok]
ifu_stall=1 poison=1 : corrupt=0 beu=0 exp=1 [FAIL]
ifu_stall=3 poison=1 : corrupt=0 beu=0 exp=1 [FAIL]
ifu_stall=3 poison=0 : corrupt=0 beu=0 exp=0 [ok]
cross_miss_hit poison=0 : corrupt=0 beu=0 exp=0 [ok]
cross_miss_hit poison=1 : corrupt=0 beu=0 exp=1 [FAIL]
errors=3

FIX:
ifu_stall=0 poison=0 : corrupt=0 beu=0 exp=0 [ok]
ifu_stall=0 poison=1 : corrupt=1 beu=1 exp=1 [ok]
ifu_stall=1 poison=1 : corrupt=1 beu=1 exp=1 [ok]
ifu_stall=3 poison=1 : corrupt=1 beu=1 exp=1 [ok]
ifu_stall=3 poison=0 : corrupt=0 beu=0 exp=0 [ok]
cross_miss_hit poison=0 : corrupt=0 beu=0 exp=0 [ok]
cross_miss_hit poison=1 : corrupt=1 beu=1 exp=1 [ok]
errors=0
```

### Expected behavior

When `eccEnable` is active and a fetched bank read from the ICache `DataArray` has a parity error, `ICacheMainPipe` should assert `io.toIfu.corrupt` (raising a hardware-error exception, `mcause = 19`, before the block retires) and report `I_ECC` to the BusErrorUnit regardless of whether `s1` was held by IFU/IBuffer backpressure or a companion cache-line miss.

### Environment

- Software: Ubuntu 22.04.5 LTS, gcc 11.4.0, OpenJDK 21, Verilator 5, `riscv64-unknown-elf-gcc` 10.2.0
- Repo:
  - Standalone `ICacheMainPipe` Chisel/Verilator build (`ORIG` and `FIX`): `3c75c53c90d86bcff671db46bfe981d3d2845c6f` (`DefaultConfig`)
  - Full-core `XSTop` build (`DefaultConfig`, 1 core): `120f25407b34454154b8ef8a5605784ceac908b0` (`ICacheMainPipe.scala` functional logic is identical to `3c75c53c90d8`; only `TopDownPipeline` counters were added in `d2bf6e0481`)
- Simulation setup (not `emu`/`difftest`):
  - Full-core run uses our own Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only monitors, and an unused DCache SRAM flip hook left disabled).
  - Module-level run elaborates `ICacheMainPipe` directly from `3c75c53c90d8` via `ChiselStage` and drives its ports in Verilator.

### To Reproduce

Reproducer files (`f1.S`, linker script, and standalone `F1Top.scala` / `tb.cpp` harness): `https://gist.github.com/ttkxclr/c9e91e6886f35e582ac932b5156ef849`

Build the bare-metal test program (`VAR=0`, `1`, `2`):

```sh
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
  -nostdlib -nostartfiles -static -T link.ld -DVAR=1 f1.S -o f1_v1.elf
riscv64-unknown-elf-objcopy -O binary f1_v1.elf f1_v1.bin
```

In `VAR=1`, after `ICacheCtrlUnit` reports `iStatus = Injected (2)` on `0x80010040`, jumping to `0x80010038` retires `addi a0, a0, 1` (`a0 = 1`, `mcause = 0`) and leaves BEU `accrued` (`0x38010020`) at `0`.

### Additional context

- Related PRs: #5733 moved the data/meta ECC check from `s1` to `s2`; #6871 adjusted the same `checkDataEcc` enable for empty fetch slots; #6941/#6948 fixed `ICacheMissUnit` corrupt-flag carry-over.
- Change tested in the `FIX` run above (hold `s1_sramDatas`, `s1_sramCodes`, and `s1_bankSramValid` from `s1_sramRespValid`, clearing banks overwritten by an MSHR refill):

```diff
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
@@ -483,11 +483,24 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
   private val s2_reqValid       = RegEnable(VecInit(s1_req.map(_.valid)), s1_fire)
   private val s2_wayMask        = RegEnable(s1_wayMask, s1_fire)
   private val s2_vAddr          = RegEnable(VecInit(s1_req.map(_.vAddr)), s1_fire)
-  private val s2_sramDatas      = RegEnable(s1_sramDatas, s1_fire)
-  private val s2_sramCodes      = RegEnable(s1_sramCodes, s1_fire)
+  private val s1_sramDatasHold     = DataHoldBypass(s1_sramDatas, s1_sramRespValid)
+  private val s1_sramCodesHold     = DataHoldBypass(s1_sramCodes, s1_sramRespValid)
+  private val s1_bankSramValidHold = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
+    VecInit((0 until DataBanks).map { bankIdx =>
+      val held = RegInit(false.B)
+      when(s1_sramRespValid) {
+        held := s1_bankSramValid(reqIdx)(bankIdx)
+      }.elsewhen(s1_bankMshrValidReg(reqIdx)(bankIdx)) {
+        held := false.B
+      }
+      Mux(s1_sramRespValid, s1_bankSramValid(reqIdx)(bankIdx), held && !s1_bankMshrValidReg(reqIdx)(bankIdx))
+    })
+  })
+  private val s2_sramDatas      = RegEnable(s1_sramDatasHold, s1_fire)
+  private val s2_sramCodes      = RegEnable(s1_sramCodesHold, s1_fire)
   private val s2_offset         = RegEnable(s1_offset, s1_fire)
   private val s2_blkEndOffset   = RegEnable(s1_blkEndOffset, s1_fire)
-  private val s2_bankSramValid  = RegEnable(s1_bankSramValid, s1_fire)
+  private val s2_bankSramValid  = RegEnable(s1_bankSramValidHold, s1_fire)
   private val s2_sramHits       = RegEnable(s1_sramHits, s1_fire)
   private val s2_isCrossLine    = RegEnable(s1_isCrossLine, s1_fire)
```
