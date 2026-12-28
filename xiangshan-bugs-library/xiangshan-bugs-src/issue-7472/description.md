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

When an uncached 32-bit RVI instruction (`s2_useUncacheFetch = true`, covering executable MMIO PMA regions as well as `Svpbmt` `PBMT=IO` / `PBMT=NC` mappings) starts at `PC[2:1] == 2'b11` without crossing a 4 KiB page boundary (`PC[11:1] != 11'h7ff`), `InstrUncacheEntry` splits the fetch across two 8-byte TileLink `Get` transactions: Beat 0 (`alignedAddr`, covering `[PC, PC + 1]`) and Beat 1 (`resendAddr = alignedAddr + 1`, covering `[PC + 2, PC + 3]`). If Beat 0 succeeds (`OK`) and reveals a non-RVC lower parcel (`bits[1:0] == 2'b11`), `InstrUncacheEntry` internally issues Beat 1 (`resending = true`). When Beat 1 returns TileLink `denied = true, corrupt = true` (e.g., CHI `RespErr = NDERR`), `InstrUncacheEntry` collapses the two-beat response into a single `InstrUncacheResp` without recording that the fault occurred on Beat 1, causing `Ifu` to leave `io.toIBuffer.bits.exceptionCrossPage = false` and causing the trap handler to observe `mtval` / `stval` = `PC` instead of the faulting address `PC + 2`.

In `kunminghu-v3` (`869d375d119a645b0dbb314fb1c9d2403f14053a`):

- [`InstrUncacheEntry.scala#L72-L76`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/instruncache/InstrUncacheEntry.scala#L72-L76) and [`InstrUncacheEntry.scala#L139-L158`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/instruncache/InstrUncacheEntry.scala#L139-L158)
- [`Bundles.scala#L28-L34`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/instruncache/Bundles.scala#L28-L34) and [`IfuUncacheUnit.scala#L35-L39`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/ifu/IfuUncacheUnit.scala#L35-L39)
- [`Ifu.scala#L714-L717`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L714-L717)

```scala
  // InstrUncacheEntry.scala:145-158
  val needResend = crossBusBoundary && !crossPageBoundary && !respCorrupt && !respIsRvc && !resending

  state     := Mux(needResend, State.RefillReq, State.SendResp)
  resending := needResend
  ...
  respCorruptReg := io.mmioGrant.bits.corrupt
  respDeniedReg  := io.mmioGrant.bits.denied
```

```scala
  // Ifu.scala:714-717 (under when(s2_useUncacheFetch))
  io.toIBuffer.bits.exceptionType := s2_icacheMeta(0).exception || uncacheException || uncacheRvcException
  // execption can happen in next page only when cross page.
  io.toIBuffer.bits.exceptionCrossPage :=
    s2_prevEndIsHalfRviInfo.valid && (s2_icacheMeta(0).exception.hasException || uncacheException.hasException)
```

1. **Cross-4KiB-page uncached fetch (`crossPageBoundary = true`)**: `InstrUncacheEntry` does not resend internally; instead it returns `io.resp.bits.needResend = true` to `Ifu`, which redirects FTQ with `s2_prevEndIsHalfRviInfo.valid = true`. When the second page fetch faults at `PC + 2`, `s2_prevEndIsHalfRviInfo.valid` is `true`, so `exceptionCrossPage` is asserted and `xtval` correctly reports `PC + 2`.
2. **Intra-page cross-8B-bus-boundary uncached fetch (`crossBusBoundary && !crossPageBoundary`)**: `InstrUncacheEntry` handles Beat 1 internally (`resending = true`) without a frontend redirect (`s2_prevEndIsHalfRviInfo.valid = false`). When Beat 1 faults, `InstrUncacheResp` carries `corrupt` and `denied` but drops `resending`, so `Ifu.scala#L716` computes `exceptionCrossPage = false` and `TrapEntry` writes `PC` instead of `PC + 2` to `mtval` / `stval`.
3. **Why `Ifu` cannot infer Beat-1 faults from `uncachePc[2:1]` and `uncacheData[1:0]` alone**: If Beat 0 itself (`PC[2:1] == 2'b11`) faults and returns an all-ones error data payload (`0xffff_ffff_ffff_ffff`, `data[1:0] == 2'b11`), `InstrUncacheEntry` stops at Beat 0 (`!respCorrupt` is `false`) and the faulting address is `PC`. Inferring upper-half faults purely in `Ifu` from `uncachePc[2:1] == 2'b11 && uncacheData[1:0] == 2'b11` misattributes that Beat-0 fault to `PC + 2`.

### Expected behavior

Per the RISC-V Privileged Specification (Section 3.1.17 `mtval` / Section 12.1.8 `stval`):
> *"If `mtval` is written with a nonzero value when a breakpoint, address-misaligned, access-fault, or page-fault exception occurs on an instruction fetch, load, or store, then `mtval` will contain the faulting virtual address."*
> *"For instruction access-fault or page-fault exceptions on systems with variable-length instructions, `mtval` will record the virtual address of the portion of the instruction that caused the fault, while `mepc` will point to the beginning of the instruction."*

When Beat 0 (`[PC, PC + 1]`) succeeds and Beat 1 (`[PC + 2, PC + 3]`) raises `InstrAccessFault` (`mcause` / `scause` = `1`), `mepc` / `sepc` must equal `PC` while `mtval` / `stval` must equal `PC + 2` (matching Spike and XiangShan's cross-page uncached fetch behavior).

### Environment

- Software: Ubuntu 24.04 LTS, Verilator 5.020, `riscv64-unknown-elf-gcc` 13.2.0 / 16.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `869d375d119a645b0dbb314fb1c9d2403f14053a` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): standalone Verilator C++ AXI4 testbench around `XSTop` (`InstrUncacheEntry.scala`, `IfuUncacheUnit.scala`, and `Ifu.scala#L714-L717` are unchanged through `869d375d119a645b0dbb314fb1c9d2403f14053a`). Note that in `XSTop`, `Top.scala` currently instantiates `chi_mmioBridge_opt` (`OpenNCB`) with `writeNoError = true` (which masks AXI `RRESP` errors to CHI `OK`, tracked in `#6657` / `#6838`); enabling CHI `NDERR` propagation on the faulted 8-byte MMIO windows (`[0x1002_0008, 0x1002_0017]` and `[0x1003_0000, 0x1003_000f]`, matching `writeNoError = false` or `XSNoCTop` / external CHI error responders) delivers `RespErr = NDERR` -> `MMIOBridgeEntry` `denied = 1, corrupt = 1` to `InstrUncacheEntry`.

### To Reproduce

Reproducer files (`repro_uncache_crossbus_mtval.S`, `link.ld`, `tb_uncache_tval.cpp`, `tb_mon.sv`, `fix.diff`, and `xstop_spike.log`): `https://gist.github.com/fireceW/2303a68085725ba82ff1ff3a224cd16a`

1. Build the no-error control binary and the 6-case fault binary (located in executable uncached MMIO PMA `[0x1002_0000, 0x1003_ffff]`, mapped in `Sv39` both as `PBMT = PMA` at `VA 0x4000_0000` and as `Svpbmt` `PBMT = IO` at `VA 0x4000_2000` and `VA 0x4000_f000..0x4001_0fff`):
   ```bash
   riscv64-unknown-elf-gcc -march=rv64gch_zicbop -mabi=lp64d -mno-relax -Wl,--no-relax,-N \
     -nostdlib -nostartfiles -static -T link.ld -DNO_ERR_CTRL \
     repro_uncache_crossbus_mtval.S -o repro_uncache_noerr.elf
   riscv64-unknown-elf-objcopy -O binary repro_uncache_noerr.elf repro_uncache_noerr.bin

   riscv64-unknown-elf-gcc -march=rv64gch_zicbop -mabi=lp64d -mno-relax -Wl,--no-relax,-N \
     -nostdlib -nostartfiles -static -T link.ld \
     repro_uncache_crossbus_mtval.S -o repro_uncache_err.elf
   riscv64-unknown-elf-objcopy -O binary repro_uncache_err.elf repro_uncache_err.bin
   ```

2. Full-core `XSTop` (`DefaultConfig`) vs. Spike comparison across all cases:

| Case | Scenario & Uncached PC | Spike Reference (`mepc` / `mtval`) | Unmodified `XSTop` (`mepc` / `mtval`) | Naive `Ifu`-Only Check | `XSTop` with `fix.diff` |
|---|---|---|---|---|---|
| `NO_ERR_CTRL` | No bus error: retires `0x4000_0000` (RVI), `+0x4` (RVC), `+0x6` (cross-8B RVI), `+0xa` (`jalr`) | **PASS** (`s4=2, s5=1`, `tohost=0x1`) | **PASS** (`s4=2, s5=1`, `tohost=0x1`) | **PASS** (`tohost=0x1`) | **PASS** (`tohost=0x1`) |
| `Case 0` (Bug) | M-mode bare intra-page cross-8B 32-bit RVI at `PA 0x1002_0006` (Beat 1 `0x1002_0008` `NDERR`) | `0x1002_0006` / `0x1002_0008` (`PC + 2`) | `0x1002_0006` / **`0x1002_0006`** (`-2` B) | `0x1002_0006` / `0x1002_0008` | **PASS** (`0x1002_0008`) |
| `Case 1` (Control) | S-mode `Sv39` cross-4KiB-page 32-bit RVI at `VA 0x4000_fffe` (Beat 1 `0x4001_0000` `NDERR`) | `0x4000_fffe` / `0x4001_0000` (`PC + 2`) | **PASS** (`0x4000_fffe` / `0x4001_0000`) | **PASS** (`0x4001_0000`) | **PASS** (`0x4001_0000`) |
| `Case 2` (Control) | S-mode `Sv39` aligned Beat-0 fault at `VA 0x4000_0008` (`PA 0x1002_0008` `NDERR`) | `0x4000_0008` / `0x4000_0008` (`PC`) | **PASS** (`0x4000_0008` / `0x4000_0008`) | **PASS** (`0x4000_0008`) | **PASS** (`0x4000_0008`) |
| `Case 3` (Bug) | S-mode `Sv39` PMA MMIO (`PBMT=PMA`) cross-8B RVI at `VA 0x4000_0006` (after retiring `+0x0`, `+0x4`) | `0x4000_0006` / `0x4000_0008` (`PC + 2`) | `0x4000_0006` / **`0x4000_0006`** (`-2` B) | `0x4000_0006` / `0x4000_0008` | **PASS** (`0x4000_0008`) |
| `Case 4` (Bug) | S-mode `Sv39` `Svpbmt` `PBMT=IO` cross-8B RVI at `VA 0x4000_2006` (Beat 1 `0x1002_0008` `NDERR`) | `0x4000_2006` / `0x4000_2008` (`PC + 2`) | `0x4000_2006` / **`0x4000_2006`** (`-2` B) | `0x4000_2006` / `0x4000_2008` | **PASS** (`0x4000_2008`) |
| `Case 5` (Control) | S-mode `Sv39` Beat-0 fault at `VA 0x4000_000e` (`PC[2:1]==2'b11`, `0xffff...ffff` error payload) | `0x4000_000e` / `0x4000_000e` (`PC`) | **PASS** (`0x4000_000e` / `0x4000_000e`) | **FAIL** (**`0x4000_0010`**, `+2` B) | **PASS** (`0x4000_000e`) |

### Additional context

Latching `respUpperHalfFaultReg := resending && (io.mmioGrant.bits.corrupt || io.mmioGrant.bits.denied)` in `InstrUncacheEntry`, carrying `upperHalfFault` through `InstrUncacheResp` and `IfuUncacheUnit`, and OR-ing `!s2_icacheMeta(0).exception.hasException && uncacheException.hasException && uncacheUpperHalfFault` into `io.toIBuffer.bits.exceptionCrossPage` under `when(s2_useUncacheFetch)` (`fix.diff`) attributes Beat-1 faults to `PC + 2` without disturbing Beat-0 faults or the critical cacheable `ICacheMainPipe` / `Ifu` path.
