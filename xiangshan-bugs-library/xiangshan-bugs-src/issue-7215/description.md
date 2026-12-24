## Before start

- [x] I have reviewed the relevant RISC-V exception behavior and the XiangShan source path, and believe this is a XiangShan RTL simulation-assertion issue.
- [x] I have searched previous issues and PRs and found no matching report. PR #6261 concerns duplicate RegCache-slot allocation, which is a different failure.
- [x] I have reproduced this issue using the latest commit on the target branch. A clean `kunminghu-v2@f2145ad6dd8cd2568711123c28ea5859ef1a60f6` DefaultConfig build reproduces the same assertion with the minimal ELF.
- [x] I used AI to help prepare this report.
- [x] I read the AI-use requirements and manually checked the reproducer, logs, source references, and public-issue search.
- [ ] I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

When an aligned scalar load (`lh` or `ld`) accesses an unmapped physical address (causing a `loadAccessFault` via DCache miss / TileLink denied response) while all or target `MemRegCache` entries are still cold (`v(i) == false` after reset), a downstream dependent integer sequence (`mul` -> `subw`) can trigger the Verilator simulation assertion in `MemRegCache` (`RegCacheDataModule.scala:64`):

```text
[0] %Error: RegCacheDataModule_1.sv:509: Assertion failed in TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.regCache.MemRegCache.assert__assert_4: 'assert' failed.
%Error: .../RegCacheDataModule_1.sv:509: Verilog $stop
Aborting...
```

Depending on which issue port dispatches the consumer instruction, readPort 0 (`assert__assert`), readPort 4 (`assert__assert_4`), or readPort 12 (`assert__assert_12`) fires with `MemRegCache readPorts <k> read a invalid entry`, aborting simulation (`rc = -6`, `SIGABRT`) under both `--diff` and `--no-diff`.

## Expected behavior

A cancelled speculative load consumer (cancelled by `ld2Cancel` at OG0) should not assert a `MemRegCache` read enable (`r.ren`), and simulation should cleanly trap on `lh`/`ld` (`mcause = 5`, `loadAccessFault`) into `trap_handler` without aborting Verilator.

## Environment

- Hardware
  - Memory: 247 GiB
  - Storage: 3.7 TiB filesystem, 203 GiB free when the reproduction campaign ran
- Software
  - Operating system: Debian-based Linux
  - RISC-V GCC: `riscv64-unknown-elf-gcc 14.2.0`
  - Verilator: `5.032`
  - Java: `21`
  - Mill: `0.12.3`
- Repo
  - XiangShan: `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`
  - DiffTest: `3729300ae`
  - ready-to-run: `c5a45bc86`
- Build & Run
  - Configuration: `DefaultConfig`, PIE, local coverage instrumentation. The instrumentation was checked not to touch `backend/regcache/`, `DataPath.scala`, or `BypassNetwork.scala`.
  - Build: Scala compilation, RTL elaboration/FIRRTL, and Verilator/C++ build completed successfully with `-j60` and `EMU_COMPILE_FILTER=-j60`.
  - Compile: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcv_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,linker.ld -Wl,-e,_start -o repro.elf repro.S`
  - Run: `./build/verilator-compile/emu -i repro.elf --no-diff -C 60000`
  - DiffTest control: `./build/verilator-compile/emu -i repro.elf --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 60000`

## To Reproduce

Save the linker script and 3-instruction payload reproducer below:

### `linker.ld`

```ld
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text.init : { KEEP(*(.text.init)) }
  . = ALIGN(0x1000); .text : { *(.text .text.*) }
  . = ALIGN(0x1000); .data : { *(.data .data.* .sdata .sdata.*) }
  .bss (NOLOAD) : { *(.bss .bss.* COMMON) }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
```

### `repro.S`

```asm
.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP rule
    li t0, -1
    .4byte 0x3b029073 # csrw pmpaddr0, t0
    li t0, 0x1f
    .4byte 0x3a029073 # csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0
    la t0, strap_handler
    csrw stvec, t0
payload:
    li x1, 0x2468ace
    li x31, 0x2fc
payload_start:
    lh x31, -0xf0(x1)     # aligned unmapped address 0x024689de -> loadAccessFault
    mul x30, x31, x0
    subw x29, x31, x30
    .4byte 0x0000006b     # GOODTRAP
1:  j 1b
.align 2
trap_handler:
    csrr t0, mepc
    csrr t2, mcause
    la t1, payload_start
    bltu t0, t1, 2f
3:  .4byte 0x0000006b     # GOODTRAP on payload trap
2:  j 2b
.align 2
strap_handler:
    csrr t0, sepc
    csrr t2, scause
    la t1, payload_start
    bltu t0, t1, 4f
5:  .4byte 0x0000006b
4:  j 4b
```

### Compile and Run

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcv_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,linker.ld -Wl,-e,_start -o repro.elf repro.S

./emu -i repro.elf --no-diff -C 60000
```

## Controlled Experiments & Severity Assessment

All runs executed with `-C 60000`:

| Variant / Control | Mode | Outcome | Notes |
| --- | --- | --- | --- |
| Minimal `lh; mul; subw` (`x1=0x2468ace`) | `--no-diff` | **ABORT (`rc=-6`)** | `MemRegCache` readPort 4 invalid-entry assertion |
| Minimal `lh; mul; subw` (`x1=0x2468ace`) | `--diff` | **ABORT (`rc=-6`)** | Same assertion (`assert__assert_4`) |
| Valid RAM base (`x1=0x80010100`) | `--diff` | **PASS (`rc=0`)** | `HIT GOOD TRAP` |
| **Pre-warmed `MemRegCache`**: 20 valid `ld`s into `x10..x25` + `fence` + 4 `nop`s before the exact same `lh; mul; subw` (`x1=0x2468ace`) | `--diff` | **PASS (`rc=0`)** | `HIT GOOD TRAP` (`56` instrs, `8,566` cycles, 0 DiffTest mismatches) |
| Insert 6 `nop`s after `lh` or between `mul` & `subw` | `--no-diff` | **ABORT (`rc=-6`)** | Triggers on readPort 0 or readPort 12 |
| Aligned unmapped `ld` (`x1=0x2468ac8` -> `0x024689d8`) | `--no-diff` | **ABORT (`rc=-6`)** | Same readPort 4 assertion |
| Unaligned unmapped `ld` (`x1=0x2468ace` -> `0x024689de`) | `--no-diff` | **PASS (`rc=0`)** | `HIT GOOD TRAP` (misaligned load follows misalign path) |
| Drop `subw` (`lh; mul` or `lh; addi` or `lh` alone) | `--no-diff` | **PASS (`rc=0`)** | `HIT GOOD TRAP` |

**Impact / Severity**: This is a **simulation assertion / missing OG0 cancel-gating bug** that crashes cold bare-metal RTL simulations, rather than an architectural miscomputation once `MemRegCache` is warmed. In the pre-warmed control (where all 12 `MemRegCache` `v` bits are `true`), DiffTest passes cleanly with zero architectural mismatch because `DataPath.scala` already suppresses execution/commit (`s1_valid`) of the cancelled consumer.

## Root Cause Analysis

1. **Cold valid bits in `RegCacheDataModule.scala:57-88`**:
   `v` resets to all `false`, is set only on writeback (`wenOH.asUInt.orR`), and is checked whenever `r.ren` is asserted (`assert(v(r.addr), s"$name readPorts $i read a invalid entry")`).
2. **Faulting load suppresses `rfWen` and asserts `ld2Cancel` (`LoadUnit.scala:1373,1747,1827`, `BypassNetwork.scala:197`)**:
   Aligned `lh`/`ld` misses DCache/MSHR and encounters `loadAccessFault` (`d_denied`/`mshr_denied`). `LoadUnit` zeroes `io.ldout.bits.uop.rfWen` (`!exceptionVec.asUInt.orR`) and asserts `ld2Cancel`. Consequently, `BypassNetwork` does not write `MemRegCache`, leaving `v(rcIdx)` false.
3. **Ungated `RegCache` read enable in `DataPath.scala:450`**:
   At `DataPath.scala:597-600`, `DataPath` cancels `s1_valid` on load cancel / flush:
   ```scala
   val s0_ldCancel = LoadShouldCancel(s0.bits.common.loadDependency, io.ldCancel)
   when (s0.fire && !s1_flush && !s0_ldCancel) {
     s1_valid := true.B
   }.otherwise {
     s1_valid := false.B
   }
   ```
   However, `IssueBundle2RCReadPort` (`DataPath.scala:450`) drives `r.ren` without gating out `s0_ldCancel` (or `s1_flush` / `s0_cancel`):
   ```scala
   r.ren  := issue.valid && issue.bits.common.dataSources(idx).readRegCache
   ```
   `RegCache.scala:66` registers `mem_ren = GatedValidRegNext(r_in.ren & r_in.addr(RegCacheIdxWidth - 1))`, so on the following cycle `MemRegCache` asserts `v(r.addr)` on an entry whose speculative producer was cancelled and never written.

## Suggested Fix

Gate `regCache.io.readPorts` read enable in `DataPath.scala` (`IssueBundle2RCReadPort` or when connecting `regCacheReadReq` after the `fromIQ` loop computes `s0_ldCancel`, `s1_flush`, and `s0_cancel`) so cancelled/flushed OG0 uops do not assert `r.ren` (matching `s0.fire && !s1_flush && !s0_ldCancel` used for `s1_valid`, or at minimum `!s0_ldCancel && !s1_flush && !s0_cancel` if timing requires avoiding `s0.ready`).

## Additional context

The verified `7a1bbc608` baseline above remains the original discovery evidence. A clean `kunminghu-v2@f2145ad6dd8cd2568711123c28ea5859ef1a60f6` DefaultConfig build was completed without local RTL instrumentation and run with the same ELF using `./build/verilator-compile/emu -i repro.elf --no-diff -C 60000`. It aborts at `RegCacheDataModule_1.sv:509` with `MemRegCache readPorts 4 read a invalid entry` and `assert__assert_4`, matching the baseline failure.
