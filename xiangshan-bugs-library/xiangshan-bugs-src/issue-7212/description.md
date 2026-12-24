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

When a misaligned scalar load or store crosses a 4 KiB page boundary from an ordinary `PBMT = PMA` page into an `Svpbmt` `PBMT = NC` page, `NewLoadUnit` / `NewStoreUnit` splits the access into an unaligned head (`0x...ffd` / `0x...fff`) and a 4 KiB page-aligned tail (`0x...000`). In Stage 2, the `PMA` head succeeds with no exception (`headHasException = false`), while the `NC` tail raises `loadAddrMisaligned` (cause 4) or `storeAddrMisaligned` (cause 6) (`am = !align && isScalar && isNC && !pmpInaccessible`).

When concatenating the split head and tail in Stage 3, `NewLoadUnit` (`LoadUnitS3`) and `NewStoreUnit` (`StoreUnitS3`) restore `vaddr` from the head (`Mux(s4HeadValid, s4HeadVAddr, in.vaddr)` / `Mux(headValid, head.vaddr, in.vaddr)`), **but select `exceptionFullva` / `wbData.fullva` solely on `s4HeadHasException` / `headHasException`**:

- [`NewLoadUnit.scala#L950-L960`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala#L950-L960) and [`NewLoadUnit.scala#L1431-L1460`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala#L1431-L1460)
- [`NewStoreUnit.scala#L639-L657`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L639-L657) and [`NewStoreUnit.scala#L761-L782`](https://github.com/OpenXiangShan/XiangShan/blob/47611becf66bebe8e48856b1accb5993ba71ff23/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L761-L782)

```scala
  // NewLoadUnit.scala:1431, 1442-1460
  val vaddr = Mux(s4HeadValid, s4HeadVAddr, in.vaddr)
  ...
  val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
```

```scala
  // NewStoreUnit.scala:765-773
  val headHasException = headValid && head.hasException.get

  wbData.vaddr := Mux(headValid, head.vaddr, in.vaddr)
  wbData.mask := Mux(headValid, head.mask, in.mask)
  wbData.fullva := Mux(headHasException, head.fullva, in.fullva)
```

Because `s4HeadHasException` / `headHasException` is `false` in the `PMA -> NC` cross-page case, `exceptionFullva` / `wbData.fullva` selects the split tail's **4 KiB page-aligned virtual address `in.fullva` (`0x...2000`)** instead of the instruction's misaligned virtual address `s4Head.fullva` / `head.fullva` (`0x...1ffd` or `0x...1fff`), writing `0x...2000` into `mtval` / `stval` / `vstval` on a `Load/Store address misaligned` exception (`cause = 4 / 6`).

### Expected behavior

Per the RISC-V Privileged Specification (`Machine Trap Value (mtval) Register`, `#norm:mtval_vaddr_wr_faulting_addr` and `#norm:mtval_vaddr_wr_misaligned_addr`):
- Writing the virtual address of the *portion* of a misaligned access that caused the fault (`0x...2000`) applies only when a misaligned load or store causes an **access-fault, page-fault, or hardware-error** exception.
- When an **address-misaligned** exception (`cause = 4` or `6`) is raised, `*tval` (if nonzero) must contain the faulting misaligned virtual address of the access (`0x...1ffd` / `0x...1fff`), not an aligned page boundary (`0x...2000`). Firmware misaligned-access handlers (such as OpenSBI's `sbi_misaligned_load_handler` / `sbi_misaligned_store_handler`) use `*tval` directly as the effective address to emulate the access; reporting `0x...2000` instead of `0x...1ffd` shifts the emulated load/store by `+3` bytes.

### Environment

- Software: Ubuntu 22.04.5 LTS / 24.04 LTS, gcc 11.4 / 13.3, Verilator 5.020 / 5.052, `riscv64-unknown-elf-gcc` 10.2.0 / 13.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `47611becf66bebe8e48856b1accb5993ba71ff23` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `3c75c53c90` (`NewLoadUnit.scala` and `NewStoreUnit.scala` unaligned head/tail `fullva` concatenation logic is identical through `47611becf6`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core runs use our standalone Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store signature monitors).
  - Standalone LSU + CSR trap verification (`tb_misaligned_pbmt.sv`) instantiates elaborated `NewLoadUnit`, `NewStoreUnit`, `ExceptionInfoGen`, `TrapEntryMEventModule`, and `TrapEntryHSEventModule` (`orig` vs `fix` via `mk_lsu_fix.py`).

### To Reproduce

Reproducer files (`repro_misaligned_pbmt.S`, `link.ld`, `tb_misaligned_pbmt.sv`, `mk_lsu_fix.py`, `xstop_runs.log`, and `fix.diff`): `https://gist.github.com/fireceW/e89e9d51e15a8d9296341ca46cf9e6c3`

1. **Full-core `XSTop` bare-metal test (`repro_misaligned_pbmt.S`)**:
   - Enables `menvcfg.PBMTE = 1` and maps `Sv39` 4 KiB pages: `VA 0x0000` (`PMA`), `VA 0x1000` (`PMA`), `VA 0x2000` (`PBMT = NC`), `VA 0x3000` (`PMA`), and `VA 0x4000` (unmapped).
   - Executes 8 cases in S-mode and records `{mcause, mtval}`:

| Case | Instruction & Pages | Expected `(mcause, mtval)` | `XSTop` `orig` `(mcause, mtval)` |
|---|---|---|---|
| 1 (`PMA -> NC`) | `ld t3, 0(0x1ffd)` | `(4, 0x1ffd)` | **`(4, 0x2000)`** |
| 2 (`PMA -> NC`) | `sd t3, 0(0x1ffd)` | `(6, 0x1ffd)` | **`(6, 0x2000)`** |
| 3 (`PMA -> NC`) | `lh t3, 0(0x1fff)` | `(4, 0x1fff)` | **`(4, 0x2000)`** |
| 4 (`PMA -> NC`) | `sh t3, 0(0x1fff)` | `(6, 0x1fff)` | **`(6, 0x2000)`** |
| 5 (Control 1: `NC -> PMA`) | `ld t3, 0(0x2ffd)` | `(4, 0x2ffd)` | `(4, 0x2ffd)` |
| 6 (Control 2: `PMA -> PF`) | `ld t3, 0(0x3ffd)` | `(13, 0x4000)` | `(13, 0x4000)` |
| 7 (Control 3: `PMA -> PF`) | `sd t3, 0(0x3ffd)` | `(15, 0x4000)` | `(15, 0x4000)` |
| 8 (Control 4: `PMA -> PMA`) | `sd + ld 0(0x0ffd)` | `0` traps (`0xdeadbeefcafebabe`) | `0` traps (`0xdeadbeefcafebabe`) |

2. **Standalone Verilator `NewLoadUnit + NewStoreUnit + ExceptionInfoGen + TrapEntry` check (`tb_misaligned_pbmt.sv`)**:

```text
--- [ORIG] ---
[FAIL] T1_S_LD_PMA_to_NC_mtval: valid=1 cause=4(exp 4) xtval=0xffffffff80001000(exp 0xffffffff80000ffd) xtval2/htval=0x0000000000000000(exp 0x0000000000000000)
[FAIL] T2_S_SD_PMA_to_NC_mtval: valid=1 cause=6(exp 6) xtval=0xffffffff80001000(exp 0xffffffff80000ffd) xtval2/htval=0x0000000000000000(exp 0x0000000000000000)
[FAIL] T3_VS_LD_PMA_to_NC_stval: valid=1 cause=4(exp 4) xtval=0xffffffff80001000(exp 0xffffffff80000ffd) xtval2/htval=0x0000000000000000(exp 0x0000000000000000)
[FAIL] T4_VS_SD_PMA_to_NC_stval: valid=1 cause=6(exp 6) xtval=0xffffffff80001000(exp 0xffffffff80000ffd) xtval2/htval=0x0000000000000000(exp 0x0000000000000000)
[PASS] T5_CTRL_LD_PMA_to_PF_portion_va: valid=1 cause=13 xtval=0xffffffff80001000 xtval2/htval=0x0000000000000000
[PASS] T6_CTRL_SD_PMA_to_PF_portion_va: valid=1 cause=15 xtval=0xffffffff80001000 xtval2/htval=0x0000000000000000
[PASS] T7_CTRL_LD_NC_to_PMA_mtval: valid=1 cause=4 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
SUMMARY: pass=3 fail=4

--- [FIX] ---
[PASS] T1_S_LD_PMA_to_NC_mtval: valid=1 cause=4 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
[PASS] T2_S_SD_PMA_to_NC_mtval: valid=1 cause=6 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
[PASS] T3_VS_LD_PMA_to_NC_stval: valid=1 cause=4 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
[PASS] T4_VS_SD_PMA_to_NC_stval: valid=1 cause=6 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
[PASS] T5_CTRL_LD_PMA_to_PF_portion_va: valid=1 cause=13 xtval=0xffffffff80001000 xtval2/htval=0x0000000000000000
[PASS] T6_CTRL_SD_PMA_to_PF_portion_va: valid=1 cause=15 xtval=0xffffffff80001000 xtval2/htval=0x0000000000000000
[PASS] T7_CTRL_LD_NC_to_PMA_mtval: valid=1 cause=4 xtval=0xffffffff80000ffd xtval2/htval=0x0000000000000000
SUMMARY: pass=7 fail=0
```

### Additional context

- Selecting `s4Head.fullva` (and `s4Head.tlbException.get.vaNeedExt`) in `LoadUnitS3` whenever `s4HeadValid && (s4HeadHasException || exceptionVec(loadAddrMisaligned))`, and selecting `head.fullva` (and `head.tlbException.get.vaNeedExt`) in `StoreUnitS3` whenever `headHasException || (headValid && in.uop.exceptionVec(storeAddrMisaligned))`, reports the misaligned instruction's virtual address on `AddrMisaligned` while keeping the faulting second-page address (`in.fullva`) for page-fault, access-fault, and hardware-error exceptions (`fix.diff`).
- Note: open PR `#6832` adjusts other split load/store fault-reporting paths in `NewLoadUnit` / `NewStoreUnit`, but does not cover `fullva` selection when the split tail raises `loadAddrMisaligned` / `storeAddrMisaligned` on `PBMT = NC`.
