## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything covering these root causes. (Issue #6576 reports `mtval = 0` on a `vlse32.v` Load Access Fault `mcause = 5`; this report documents the distinct `Exu.scala:499` `toRob.trigger := 0.U` collision with `TriggerAction.FetchTrigger` causing `mtval = trapPC` on Sdtrig load triggers, and the `vd` clobber + permanent vector `BusyTable` deadlock.)
- [x] I have reproduced the issue using a recent clean commit on the target branch (`kunminghu-v3@04d38fe2acf604921bc3fe74b34e39a93a0115bc`, and verified that the 3 subsequent commits up to `75f9818d1a` do not modify `Exu.scala:499`, `Rob.scala:1240-1251`, or `BusyTable.scala`).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3`

## Describe the bug

When a vector load instruction (`vlse32.v`, `vle32.v`, or `vl1r.v`) traps synchronously—specifically when hitting an Sdtrig `mcontrol6` load address-compare trigger (`mcause = 3`, breakpoint exception), and also observed on a PMP Load Access Fault (`mcause = 5`)—`kunminghu-v3` exhibits two (coupled) architectural bugs at trap entry:

1. **Wrong `mtval` (`trapPC` instead of `trapMemVA` on triggers; `0` on `mcause = 5`)**:
   On an Sdtrig load trigger (`mcontrol6` `load=1`, `match=lt` or `match=eq`, `action=0`), `Exu.ToRob.toWriteBackRobBundle` (`Exu.scala:499`) overwrites `toRob.trigger` with `0.U`. Because commit `5aa220d2e7` defines `TriggerAction.FetchTrigger = 0.U` (`Bundle.scala:763-789`), `TrapEntryMEvent` treats the vector load breakpoint as an instruction-fetch breakpoint and writes `trapPC` (`0x80000090` / `0x80000088`) into `mtval` instead of the faulting memory virtual address (`0x80001040`).
   *(On a PMP Load Access Fault `mcause = 5` on `vl1r.v`, `kunminghu-v3` writes `mtval = 0x0` instead of `0x80001000`.)*

2. **Destination vector register `vd` clobbered + permanent `BusyTable` deadlock**:
   The trapping vector load suppresses its register-file writeback/wakeup (`NewLoadUnit.scala:1156,1561`), leaving newly allocated physical vector register `P_new` uninitialized. Nevertheless, `Rob` commits `v24 -> P_new` into `RenameTable`/`RAB` via `deqVlsExcpNeedCommit` (`Rob.scala:579-597,1151,2231`), while hardcoding `isVecLoad := false.B` and `vstartEn := false.B` (`Rob.scala:1240-1251`, `// Todo[Vector]: support vector ls exception`), which prevents `VecExcpDataMergeModule` from copying `P_old` into `P_new`. Consequently:
   - At trap entry, DiffTest immediately aborts because `v24` exposes uninitialized garbage in `P_new` instead of its prior architectural value.
   - Because `toVecRf.valid` (`shouldWakeup`) never fired for `P_new`, the vector `BusyTable` (`backend/vector/BusyTable.scala:34`) leaves `table(P_new) == 1` permanently. Any subsequent instruction in `trap_handler` (or after `mret`) that reads `v24` (e.g., `vs1r.v v24, (t0)`) stalls indefinitely.

Both bugs are reproducible without DiffTest/NEMU using `--no-diff` standalone self-check binaries. All reproducers and controls below **PASS (`HIT GOOD TRAP`)** on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`, confirming this is a **`kunminghu-v3` regression**.

## Expected behavior

1. On a trapping vector load (`mcause = 3` Sdtrig load trigger or `mcause = 5` access fault), `mtval` must contain the faulting memory virtual address (`0x80001040` in the minimal reproducer).
2. Architectural destination register `v24` must retain its pre-exception value (`0x0123456789abcdef_fedcba9876543210`) at trap entry, and its physical register in `BusyTable` must be ready/recoverable so trap-handler instructions reading `v24` complete without deadlocking.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem (203 GiB free)
- Software
  - Operating system: Ubuntu 26.04.1 LTS (Linux 7.0.0-44-generic)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032 2025-01-01 rev (Debian 5.032-1)`
- Repo
  - XiangShan commit id: `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (`kunminghu-v3`, clean `DefaultConfig` Verilator build `emu`, `dirty: 0`)
  - Baseline comparison: `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`DefaultConfig` build)
  - DiffTest reference: `riscv64-nemu-interpreter-so` (also verified independently with `--no-diff`)
- Build & Run
  - Configuration: `DefaultConfig` Verilator `emu`
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,xs.ld -Wl,-e,_start -o min_vlse32_lt.elf min_vlse32_lt.S`
  - Run command (`--diff`): `./emu -i min_vlse32_lt.elf --diff ./riscv64-nemu-interpreter-so -C 30000`
  - Run command (`--no-diff` self-checks): `./emu -i selfcheck_mtval.elf --no-diff -C 30000` and `./emu -i selfcheck_vd.elf --no-diff -C 12000`

## To Reproduce

### Linker script (`xs.ld`)

```ld
OUTPUT_ARCH("riscv")
ENTRY(_start)

SECTIONS {
  . = 0x80000000;
  .text.init : { KEEP(*(.text.init)) }
  . = ALIGN(0x1000);
  .text : { *(.text .text.*) }
  . = ALIGN(0x1000);
  .data : { *(.data .data.*) *(.sdata .sdata.*) }
  .bss (NOLOAD) : { *(.bss .bss.* COMMON) }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
```

### Minimal DiffTest Reproducer (`min_vlse32_lt.S`)

```asm
.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP (allow RWX across all physical memory)
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector state (FS=Dirty, VS=Dirty) and set trap vector
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Initialize v24 to recognizable non-zero pattern before enabling trigger
    vsetivli x0, 4, e32, m1, tu, ma
    csrw vstart, x0
    la t0, vec_init
    vl1r.v v24, (t0)

    # Configure Sdtrig mcontrol6 (match=3 lt, M/S/U=1, load=1, action=0)
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 16
    csrw tdata2, t0
    li t0, 0x60000000000001d9
    csrw tdata1, t0

    # Enable MIE/SIE so trigger can raise breakpoint exception in M-mode
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    la a5, target_buf
    li a1, 8
test_load:
    vlse32.v v24, (a5), a1
    li a0, 1
    .4byte 0x0000006b

.align 2
trap_handler:
    li a0, 0
    .4byte 0x0000006b

.section .data
.align 4
vec_init:
    .dword 0xfedcba9876543210
    .dword 0x0123456789abcdef
.align 6
target_buf:
    .dword 0x1111111122222222
    .dword 0x3333333344444444
    .dword 0x5555555566666666
    .dword 0x7777777788888888
```

### Compile and Run (`--diff`)

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,xs.ld -Wl,-e,_start -o min_vlse32_lt.elf min_vlse32_lt.S

./emu -i min_vlse32_lt.elf --diff ./riscv64-nemu-interpreter-so -C 30000
```

**Observed output on `kunminghu-v3` (`04d38fe2ac`)**:

```text
  mtval different at pc = ..., right = 0x0000000080001040, wrong = 0x0000000080000090
v24_low different at pc = ..., right = 0xfedcba9876543210, wrong = 0x9e9535a60705f166
v24_high different at pc = ..., right = 0x0123456789abcdef, wrong = 0xf8fd563df9a1c563
Core 0: ABORT at pc = ...
Core-0 instrCnt = 42, cycleCnt = 8,563, IPC = 0.004905
```

*(On `kunminghu-v2@7a1bbc6087`, the exact same ELF finishes with `Core 0: HIT GOOD TRAP at pc = 0x800000a0`, `instrCnt = 43`, `cycleCnt = 8,640`.)*

### Standalone `--no-diff` Self-Checks (Proving DiffTest Independence)

Replace `trap_handler` in `min_vlse32_lt.S` with:

1. **`selfcheck_mtval.S`** (checks `mcause == 3`, `mepc == test_load`, and `mtval == target_buf`):
   - `trap_handler` reaches pass trap `.word 0x0005006b` at `pc = 0x800000cc` only if `mtval == target_buf`, and otherwise branches to `fail_mtval` (`pc = 0x800000e4`).
   - Run `./emu -i selfcheck_mtval.elf --no-diff -C 30000`:
     - **`kunminghu-v2`**: terminates at pass PC `0x800000cc` (`54` instrs, `8,654` cycles).
     - **`kunminghu-v3`**: branches to `fail_mtval` and terminates at fail PC `0x800000e4` (`54` instrs, `8,603` cycles). *(Note: `--no-diff` prints `HIT GOOD TRAP` for any `XSTrap`; the trap PC `0x800000e4` vs `0x800000cc` verified via `objdump -d` confirms `mtval != target_buf` inside RTL alone.)*

2. **`selfcheck_vd.S`** (reads `v24` in `trap_handler` after disabling `tdata1`):
   ```asm
   trap_handler:
       csrr t0, mcause
       li t1, 3
       bne t0, t1, fail_cause
       csrw tdata1, x0
       la t0, readback_buf
       vs1r.v v24, (t0)       # reads v24 -> stalls forever on V3 BusyTable
       ...
   ```
   - **`kunminghu-v2`** (`--no-diff -C 30000`): terminates at pass PC `0x800000dc` (`HIT GOOD TRAP`, `58` instrs, `8,708` cycles).
   - **`kunminghu-v3`** (`--no-diff -C 30000`, `timeout=450s`): times out without retiring. Running `./emu -i selfcheck_vd.elf --no-diff -C 12000` reaches cycle `12005` with `rob: commitInstr = 48` and `commitInstrBranch = 1`, permanently stalled at `vs1r.v v24, (t0)` right after `addi t0, t0, -76` (`48` = `42` pre-trap + `6` trap-handler instructions before `vs1r.v`), demonstrating the `BusyTable` deadlock.

### Controlled Verification Matrix

| Test Variant | Mode | `kunminghu-v3` (`04d38fe2ac`) | `kunminghu-v2` (`7a1bbc6087`) |
| --- | --- | --- | --- |
| **`min_vlse32_lt`** (`vlse32.v v24`, `mcontrol6 load lt`) | `--diff -C 30000` | **ABORT (`rc=1`)**: `mtval` `right=0x80001040` vs `wrong=0x80000090`; `v24` `right=0x0123456789abcdef_fedcba9876543210` vs `wrong=0xf8fd563df9a1c563_9e9535a60705f166` (`42` instrs, `8,563` cycles) | **PASS (`rc=0`)**: `HIT GOOD TRAP at 0x800000a0` (`43` instrs, `8,640` cycles) |
| **`selfcheck_mtval`** (isolates Bug 1 without DiffTest) | `--no-diff -C 30000` | **FAIL (`mtval != target_buf`)**: enters `fail_mtval` at `pc=0x800000e4` (`54` instrs, `8,603` cycles) | **PASS**: enters pass trap at `pc=0x800000cc` (`54` instrs, `8,654` cycles) |
| **`selfcheck_vd`** (reads `v24` via `vs1r.v` in handler) | `--no-diff -C 30000` / `-C 12000` | **DEADLOCK**: `450s` timeout at `-C 30000`; `-C 12000` stalls at `commitInstr=48` (`vs1r.v v24`) through cycle `12,005` | **PASS (`rc=0`)**: `HIT GOOD TRAP at 0x800000dc` (`58` instrs, `8,708` cycles) |
| **Control B (`ctrlB_scalar_lw_lt`)**: scalar `lw a2, 0(a5)` + same `mcontrol6 load lt` | `--diff -C 30000` | **PASS (`rc=0`)**: `HIT GOOD TRAP at 0x80000090` (`39` instrs, `8,479` cycles) | — |
| **Control D (`ctrlD_vle32_eq`)**: unit-stride `vle32.v v24, (a5)` + `mcontrol6 load eq` (`match=0`) | `--diff -C 30000` | **ABORT (`rc=1`)**: `mtval` `right=0x80001040` vs `wrong=0x80000088`; `v24` `right=0x0123456789abcdef_fedcba9876543210` vs `wrong=0xf8fd563df9a1c563_9e9535a60705f166` (`40` instrs, `8,561` cycles) | — |
| **Control E (`ctrlE_vle32_pmp_laf`)**: non-trigger PMP Load Access Fault (`mcause=5`) on `vl1r.v v24, (0x80001000)` | `--diff -C 30000` | **ABORT (`rc=1`)**: `mtval` `right=0x80001000` vs `wrong=0x0`; `v24` `right=0xe2c64f1900f5ef5b_bfe564657a37b8aa` vs `wrong=0x6c4f86bae1d62ccc_c0bbc2731271ce60` (`28` instrs, `8,439` cycles) | **PASS (`rc=0`)**: `HIT GOOD TRAP at 0x80000080` (`32` instrs, `8,482` cycles) |

## Additional context

### Root Cause Analysis

#### Bug 1: `mtval` filled with `trapPC` instead of `trapMemVA`

1. **`NewLoadUnit` detects the trigger**: `NewLoadUnit.scala:648,710,1545` sets `ldout.toRob.bits.trigger.get := triggerAction` (`TriggerAction.MemTrigger = 10.U`), which propagates into `vldout` (`fromOldExuOutput` in `Exu.scala:519`) and through 3 pipeline stages in `VecRegionModule.scala:276`.
2. **`Exu.scala:499` zeroes `toRob.trigger`**: When converting `NewExuOutput` back to `WriteBackRobBundle`, `ToRob.toWriteBackRobBundle` (`src/main/scala/xiangshan/backend/vector/Exu.scala:496-500`) unconditionally overwrites `trigger` with zero:
   ```scala
   toRob.exceptionVec  := this.exceptionVec
   toRob.lqIdx         .foreach(x => x := 0.U.asTypeOf(x))
   toRob.sqIdx         .foreach(x => x := 0.U.asTypeOf(x))
   toRob.trigger       .foreach(x => x := 0.U.asTypeOf(x))
   ```
3. **`0.U` collides with `TriggerAction.FetchTrigger`**: In `src/main/scala/xiangshan/Bundle.scala:763-789` (redefined in commit `5aa220d2e7`), `TriggerAction.FetchTrigger` is encoded as `0.U` (while `TriggerAction.None = 1.U` and `TriggerAction.MemTrigger = 10.U`).
4. **`TrapEntryMEvent` fills `trapPC` into `mtval`**: In `TrapEntryMEvent.scala:73-74,87,89,97,99`:
   ```scala
   private val isFetchBkpt = isBpExcp && (TriggerAction.isFetch(in.trigger) || in.trigger === TriggerAction.Ebreak)
   private val isMemBkpt   = isBpExcp && TriggerAction.isMem(in.trigger)
   private val tvalFillPc       = (isFetchExcp || isFetchGuestExcp) && !fetchCrossPage || isFetchBkpt
   private val tvalFillMemVaddr = isMemExcp || isMemBkpt
   ```
   With `in.trigger == 0.U == FetchTrigger`, `isFetchBkpt` asserts and selects `trapPC` (`0x80000090` / `0x80000088`) for `mtval`.

*(Additionally, Control E shows that for a non-trigger vector load access fault `mcause = 5`, where `tvalFillMemVaddr` selects `trapMemVA`, `kunminghu-v3` still produces `mtval = 0x0` rather than `0x80001000`, consistent with #6576.)*

#### Bug 2: Architectural `vd` clobbered + permanent `BusyTable` deadlock

1. **Vector RF writeback/wakeup suppressed on exception**: In `NewLoadUnit.scala:1156,1561`, `shouldWakeup` requires `!exception`, so `vldout.toVecRf.valid` is `false` on a trapping vector load (`P_new` is never written and never woken up in the vector `BusyTable`).
2. **`Rob` commits the failing vector load's rename entries anyway**: `Rob.scala:579-597,1151,2231` raises `deqVlsExcpNeedCommit` for `excpUopInfo.isVectorMemory`, causing `Rab.scala` and `RenameTable` to commit `v24 -> P_new`.
3. **`VecExcpDataMergeModule` recovery is disabled (`Todo[Vector]`)**: In `Rob.scala:1240-1251`:
   ```scala
   exc_wb.bits.vstartEn  := false.B // Todo[Vector]: support vector ls exception
   ...
   exc_wb.bits.isVecLoad := false.B // Todo[Vector]: support vector ls exception
   ```
   Because `isVecLoad` is hardcoded `false.B`, `rab.in.fromRob.vecLoadExcp.valid` never asserts and `VecExcpDataMergeModule` never copies `P_old` into `P_new` (or rolls back `P_new -> P_old`).
4. **Result**: `v24` is mapped to uninitialized `P_new` (immediate DiffTest mismatch on `v24_low`/`v24_high` across both `mcause = 3` and `mcause = 5`), and `backend/vector/BusyTable.scala:34` keeps `table(P_new) == 1` forever, deadlocking any later reader of `v24`.

### Suggested Fix

1. **Preserve `trigger` in `ToRob.toWriteBackRobBundle` (`Exu.scala:499`)**: Forward `this.trigger` to `toRob.trigger` (`toRob.trigger.zip(this.trigger).foreach { case (d, s) => d := s }`) instead of zeroing it (and/or ensure unused/default trigger fields default to `TriggerAction.None` rather than `0.U.asTypeOf` / `FetchTrigger`). Also ensure vector load exception virtual addresses propagate to `trapMemVA` for non-trigger memory exceptions such as `mcause = 5`.
2. **Complete `Todo[Vector]: support vector ls exception` (`Rob.scala:1240-1251` & vector load/BusyTable recovery)**: Wire `vstartEn`, `isVecLoad`, `nf`, `vsew`, `veew`, `vlmul`, etc. from vector LSU exception metadata into `excpGen`, and either wake/copy `P_old -> P_new` via `VecExcpDataMergeModule` (and clear `BusyTable` for `P_new`) on vector load exception commit or avoid committing unwritten `P_new` in RAB/RenameTable.
