## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant. *(Issue #7059 concerns comparing internal split addresses against `mcontrol6`; this report documents the distinct bug where `LoadMisalignBuffer` and `StoreMisalignBuffer` drop `uop.trigger` on split trigger hits, writing `trapPC` into `mtval`/`stval` and silently dropping `DebugMode` triggers.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (and verified via git diff against `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` that `LoadMisalignBuffer.scala` is unchanged and `StoreMisalignBuffer.scala` / `Rob.scala` / `TrapEntry*Event.scala` changes do not affect `req.uop.trigger`, `wb.bits.trigger`, or `Rob.io.exception.bits.isPcBkpt`).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

When a misaligned memory instruction is handled by `LoadMisalignBuffer` or `StoreMisalignBuffer` on `kunminghu-v2` and hits an Sdtrig data address-compare trigger (`mcontrol6`) on its split access, the misalign buffer fails to propagate `uop.trigger` back to ROB:

1. **Wrong `mtval`/`stval` (`trapPC` instead of `trapMemVA`) & wrong `GVA` computation**:
   - **Scalar misaligned loads (`LoadMisalignBuffer`)** (`action = 0` breakpoint trigger on the second split): `LoadMisalignBuffer` writes `req.uop` back with stale `trigger === TriggerAction.None` (`15.U`). In `Rob.scala:660-666`, `EX_BP` combined with `trigger === TriggerAction.None` sets `isPcBkpt := true.B` -> `CSR.scala:136` `isFetchBkpt := true.B` -> `TrapEntryMEvent.scala:73-100` / `TrapEntryHSEvent.scala:75-102` / `TrapEntryVSEvent.scala:80-103` selects `tvalFillPc` and writes **`mepc`/`sepc` (`trapPC`)** into `mtval`/`stval` instead of the faulting memory virtual address (`trapMemVA`), and computes `mstatus.GVA`/`hstatus.GVA` from `fetchIsVirt` rather than `memIsVirt || isHlsExcp`.
   - **Vector misaligned loads & stores (`LoadMisalignBuffer.scala:595`, `StoreMisalignBuffer.scala:621`)**: Both `io.vecWriteBack.bits.trigger` and `wb.bits.trigger` explicitly hardcode `TriggerAction.None` (`15.U`), causing both split misaligned vector loads (e.g., `vlse64.v`) and split misaligned vector stores (e.g., `vsse64.v`) hitting an `action = 0` trigger on a valid RAM cross-16B split to write **`trapPC`** into `mtval`.
   - *(Note on scalar `sd`: `StoreUnit.scala:437` enqueues `s1_in`—before `s1_out.uop.trigger := s1_trigger_action` at line 402—where `uop.trigger` happens to be `0.U`, matching `TriggerAction.BreakpointExp = 0.U` (`Bundle.scala:763`). That coincidence masks `mtval` corruption for scalar `sd` with `action = 0`, whereas `StoreMisalignBuffer` still drops `uop.trigger` identically in RTL.)*

2. **DebugMode (`action = 1`, `TriggerAction.DebugMode`) triggers silently dropped as NOPs**:
   Both `LoadMisalignBuffer.scala:192-193` and `StoreMisalignBuffer.scala:220` explicitly check `TriggerAction.isDmode(resp.uop.trigger)` when setting `globalException := hasException` (which clears `rfWen` / suppresses store completion), **yet neither saves `resp.uop.trigger`**. Because `DebugMode` does not set `exceptionVec(breakPoint)`, `exceptionVec` stays all-zero while `trigger` remains `None` (`15.U` on load, `0.U` on scalar store) — so ROB sees neither an exception (`exceptionGenStateIsException` in `Rob.scala:579` is false) nor `TriggerAction.DebugMode`, silently turning the load/store into a NOP instead of entering Debug Mode.

This bug reproduces purely on valid RAM with zero page faults and without DiffTest/NEMU (`--no-diff` standalone self-checks).

## Expected behavior

1. When a misaligned scalar or vector load/store hits an `action = 0` (`BreakpointExp`) Sdtrig trigger on any split access, `LoadMisalignBuffer` and `StoreMisalignBuffer` must write `uop.trigger = TriggerAction.BreakpointExp` back to ROB, so `Rob.io.exception.bits.isPcBkpt` stays `false.B` and `mtval`/`stval`/`vstval` receives `trapMemVA` (e.g., `0x80001010`), not `trapPC`.
2. When any split access hits an `action = 1` (`DebugMode`) trigger, `uop.trigger` must be preserved as `TriggerAction.DebugMode` so ROB enters Debug Mode rather than dropping the trigger.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan commit id: `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`kunminghu-v2`, `DefaultConfig` Verilator build `emu`)
  - Comparison (`kunminghu-v3`): `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (clean `DefaultConfig` build, `dirty: 0`), where scalar cross-16B load/store (`repro_ld_cross16b_eq`, `repro_ld_cross16b_ge`, `repro_ld_smode_deleg`, `repro_sd_cross16b_eq`) and vector store (`repro_vst_cross16b_eq`) all **PASS** (`mtval`/`stval` equal the faulting memory virtual address). *(Note: `repro_vld_cross16b_eq` still fails on `kunminghu-v3` due to the separate V3 vector-load `Exu.scala:499` trigger-zeroing regression reported in #7220.)*
  - DiffTest submodule: `3729300ae` (standalone `--no-diff` reproducers do not depend on DiffTest/NEMU)
- Build & Run
  - Configuration: `DefaultConfig` Verilator `emu`
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,xs.ld -Wl,-e,_start -o repro_ld_cross16b_eq.elf repro_ld_cross16b_eq.S`
  - Run command (`--no-diff`): `./emu -i repro_ld_cross16b_eq.elf --no-diff -C 30000`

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

### Minimal Reproducer 1 — Scalar Misaligned `ld` in M-mode (`repro_ld_cross16b_eq.S`)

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

    # Set trap handler in M-mode
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Configure Sdtrig mcontrol6: type=6, match=0 (EQ), M/S/U=1, load=1, action=0
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 0x10
    csrw tdata2, t0
    li t0, 0x6000000000000059
    csrw tdata1, t0

    # Enable MIE/SIE so trigger raises breakpoint exception
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    la a5, target_buf
    addi a5, a5, 0x0c
test_insn:
    ld t0, 0(a5)
fail_no_trap:
    li a0, 3
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tdata1, x0
    csrr t0, mcause
    li t1, 3
    bne t0, t1, fail_bad_cause_or_epc
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, fail_bad_cause_or_epc

    csrr t2, mtval
    la t3, target_buf
    addi t3, t3, 0x10
    beq t2, t3, pass_trap
    beq t2, t0, bug_mtval_is_pc

fail_other_mtval:
    li a0, 2
    .4byte 0x0000006b

bug_mtval_is_pc:
    li a0, 1
    .4byte 0x0000006b

fail_bad_cause_or_epc:
    li a0, 4
    .4byte 0x0000006b

pass_trap:
    li a0, 0
    .4byte 0x0000006b

.section .data
.align 6
target_buf:
    .dword 0x1111111122222222
    .dword 0x3333333344444444
    .dword 0x5555555566666666
    .dword 0x7777777788888888
    .dword 0x99999999aaaaaaaa
    .dword 0xbbbbbbbbcccccccc
    .dword 0xddddddddeeeeeeee
    .dword 0xffffffff00000000
```

### Minimal Reproducer 2 — Vector Misaligned Store (`repro_vst_cross16b_eq.S`)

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

    vsetivli x0, 1, e64, m1, tu, ma
    csrw vstart, x0

    # Configure Sdtrig mcontrol6: type=6, match=0 (EQ), M/S/U=1, store=1, action=0
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 0x10
    csrw tdata2, t0
    li t0, 0x600000000000005a
    csrw tdata1, t0

    # Enable MIE/SIE so trigger raises breakpoint exception
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    la a5, target_buf
    addi a5, a5, 0x0c
test_insn:
    vsse64.v v24, (a5), x0
fail_no_trap:
    li a0, 3
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tdata1, x0
    csrr t0, mcause
    li t1, 3
    bne t0, t1, fail_bad_cause_or_epc
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, fail_bad_cause_or_epc

    csrr t2, mtval
    la t3, target_buf
    addi t3, t3, 0x10
    beq t2, t3, pass_trap
    beq t2, t0, bug_mtval_is_pc

fail_other_mtval:
    li a0, 2
    .4byte 0x0000006b

bug_mtval_is_pc:
    li a0, 1
    .4byte 0x0000006b

fail_bad_cause_or_epc:
    li a0, 4
    .4byte 0x0000006b

pass_trap:
    li a0, 0
    .4byte 0x0000006b

.section .data
.align 6
target_buf:
    .dword 0x1111111122222222
    .dword 0x3333333344444444
    .dword 0x5555555566666666
    .dword 0x7777777788888888
    .dword 0x99999999aaaaaaaa
    .dword 0xbbbbbbbbcccccccc
    .dword 0xddddddddeeeeeeee
    .dword 0xffffffff00000000
```

### Compile and Run (`--no-diff`)

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,xs.ld -Wl,-e,_start -o repro_ld_cross16b_eq.elf repro_ld_cross16b_eq.S
riscv64-unknown-elf-objdump -d repro_ld_cross16b_eq.elf | grep -A2 -E "<(pass_trap|bug_mtval_is_pc|fail_.*)>:"

./emu -i repro_ld_cross16b_eq.elf --no-diff -C 30000
```

**Observed output on `kunminghu-v2` (`7a1bbc6087`)**:

```text
00000000800000bc <bug_mtval_is_pc>:
    800000bc:   00100513            li      a0,1
    800000c0:   0000006b            .word   0x0000006b
...
00000000800000cc <pass_trap>:
    800000cc:   00000513            li      a0,0
    800000d0:   0000006b            .word   0x0000006b

Core 0: HIT GOOD TRAP at pc = 0x800000c0
Core-0 instrCnt = 49, cycleCnt = 8,551, IPC = 0.005730
```

*(Note: `--no-diff` prints `HIT GOOD TRAP` for any `0x0000006b` trap; `pc = 0x800000c0` is `<bug_mtval_is_pc> + 4`, proving `mtval == mepc == 0x80000070` inside RTL alone. On `kunminghu-v3@04d38fe2ac`, the identical ELF stops at `<pass_trap> + 4` `pc = 0x800000d0` with `mtval == 0x80001010`, `48` instrs, `8,530` cycles.)*

Similarly, for `repro_vst_cross16b_eq.elf` (`vsse64.v`):
- **`kunminghu-v2@7a1bbc6087`**: terminates at `pc = 0x800000d4` (`<bug_mtval_is_pc> + 4`, `54` instrs, `8,554` cycles).
- **`kunminghu-v3@04d38fe2ac`**: terminates at `pc = 0x800000e4` (`<pass_trap> + 4`, `53` instrs, `8,542` cycles).

### Controlled Verification Matrix

| Test Variant | Mode | `kunminghu-v2` (`7a1bbc6087`) | `kunminghu-v3` (`04d38fe2ac`) |
| --- | --- | --- | --- |
| **`repro_ld_cross16b_eq`** (`ld` @ `buf+0x0c`, `mcontrol6 load EQ buf+0x10`) | `--no-diff -C 30000` | **FAIL (`bug_mtval_is_pc`)**: `pc = 0x800000c0` (`mtval == mepc == 0x80000070`; `49` instrs, `8,551` cycles) | **PASS (`pass_trap`)**: `pc = 0x800000d0` (`48` instrs, `8,530` cycles) |
| **`repro_ld_cross16b_eq`** | `--diff -C 30000` | **ABORT (`rc=1`)** at `0xffffec2b768cbc5a`: `mtval right=0x0 vs wrong=0x80000070`, `mcause right=0x0 vs wrong=0x3` (`34` instrs, `8,492` cycles; NEMU checks base only) | — |
| **`repro_ld_cross16b_ge`** (`ld` @ `buf+0x0c`, `mcontrol6 load GE buf+0x0e`) | `--no-diff -C 30000` | **FAIL (`bug_mtval_is_pc`)**: `pc = 0x800000c0` (`mtval == mepc == 0x80000070`; `49` instrs, `8,551` cycles) | **PASS (`pass_trap`)**: `pc = 0x800000d0` (`48` instrs, `8,530` cycles) |
| **`repro_ld_smode_deleg`** (S-mode delegated `EX_BP`, `ld` @ `buf+0x0c`, `EQ buf+0x10`) | `--no-diff -C 30000` | **FAIL (`bug_stval_is_pc`)**: `pc = 0x800000d8` (`stval == sepc == 0x8000008c`; `55` instrs, `8,662` cycles) | **PASS (`pass_trap`)**: `pc = 0x800000f0` (`54` instrs, `8,637` cycles) |
| **`repro_vld_cross16b_eq`** (`vlse64.v v24` @ `buf+0x0c`, `mcontrol6 load EQ buf+0x10`) | `--no-diff -C 30000` | **FAIL (`bug_mtval_is_pc`)**: `pc = 0x800000d4` (`mtval == mepc == 0x80000084`; `54` instrs, `8,614` cycles; `LoadMisalignBuffer.scala:595`) | **FAIL (`bug_mtval_is_pc`)**: `pc = 0x800000d4` (`53` instrs, `8,595` cycles; separate V3 `Exu.scala:499` vector-load issue #7220) |
| **`repro_vst_cross16b_eq`** (`vsse64.v v24` @ `buf+0x0c`, `mcontrol6 store EQ buf+0x10`) | `--no-diff -C 30000` | **FAIL (`bug_mtval_is_pc`)**: `pc = 0x800000d4` (`mtval == mepc == 0x80000084`; `54` instrs, `8,554` cycles; `StoreMisalignBuffer.scala:621`) | **PASS (`pass_trap`)**: `pc = 0x800000e4` (`53` instrs, `8,542` cycles) |
| **`repro_sd_cross16b_eq`** (`sd` @ `buf+0x0c`, `mcontrol6 store EQ buf+0x10`) | `--no-diff -C 30000` | **PASS (`pass_trap`)**: `pc = 0x800000d8` (`50` instrs, `8,485` cycles; masked because `StoreUnit.scala:437` enqueues pre-trigger `0.U == BreakpointExp`) | **PASS (`pass_trap`)**: `pc = 0x800000d8` (`50` instrs, `8,484` cycles) |
| **Control A (`ctrl_ld_base_eq`)**: same `ld` + `mcontrol6 load EQ buf+0x0c` (base addr) | `--no-diff` / `--diff -C 30000` | **PASS (`pass_trap`)**: `--no-diff` `pc = 0x800000d0` (`48` instrs, `8,478` cycles); `--diff` `HIT GOOD TRAP` (`48` instrs, `8,478` cycles) | **PASS (`pass_trap`)**: `pc = 0x800000d0` (`48` instrs, `8,483` cycles) |
| **Control B (`ctrl_sd_base_eq`)**: same `sd` + `mcontrol6 store EQ buf+0x0c` (base addr) | `--no-diff` / `--diff -C 30000` | **PASS (`pass_trap`)**: `--no-diff` `pc = 0x800000d8` (`50` instrs, `8,479` cycles); `--diff` `HIT GOOD TRAP` (`50` instrs, `8,479` cycles) | **PASS (`pass_trap`)**: `pc = 0x800000d8` (`50` instrs, `8,484` cycles) |

## Additional context

### Root Cause Analysis

1. **Enqueue carries stale `uop.trigger = TriggerAction.None` (`15.U`)**:
   - In `LoadUnit.scala:1153,1620`, `s1_out.uop.trigger` is set to `TriggerAction.None` (`15.U`, `Bundle.scala:768`) when the base address does not match, and `s3_in` is enqueued into `LoadMisalignBuffer`.
2. **`LoadMisalignBuffer` checks `trigger` for `hasException` but never latches `req.uop.trigger`**:
   - In `src/main/scala/xiangshan/mem/lsqueue/LoadMisalignBuffer.scala:192-193,214-232`:
     ```scala
     val hasException = io.splitLoadResp.bits.vecActive &&
       ExceptionNO.selectByFu(io.splitLoadResp.bits.uop.exceptionVec, LduCfg).asUInt.orR || TriggerAction.isDmode(io.splitLoadResp.bits.uop.trigger)
     ...
     when (hasException || isUncache) {
       ...
       req.vaddr := io.splitLoadResp.bits.vaddr
       req.fullva := io.splitLoadResp.bits.fullva
       req.vaNeedExt := io.splitLoadResp.bits.vaNeedExt
       req.paddr := io.splitLoadResp.bits.paddr
       req.gpaddr := io.splitLoadResp.bits.gpaddr
       req.isForVSnonLeafPTE := io.splitLoadResp.bits.isForVSnonLeafPTE
       req.isHyper := io.splitLoadResp.bits.isHyper
     }
     ```
     `req.uop.trigger` is **never updated** from `io.splitLoadResp.bits.uop.trigger`.
   - At scalar writeback (`LoadMisalignBuffer.scala:562`), `io.writeBack.bits.uop := req.uop` sends `trigger = TriggerAction.None` (`15.U`) to ROB.
   - At vector writeback (`LoadMisalignBuffer.scala:595`), `io.vecWriteBack.bits.trigger := TriggerAction.None` unconditionally discards it.
3. **`StoreMisalignBuffer` has the exact same missing latch and hardcoded `TriggerAction.None`**:
   - In `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:219-220,264-273,542-569`, `hasException` similarly checks `TriggerAction.isDmode(io.splitStoreResp.bits.uop.trigger)`, copies `vaddr`/`fullva`/`paddr`/`gpaddr` (lines 562-568), and **never updates `req.uop.trigger`**.
   - Vector store writeback (`StoreMisalignBuffer.scala:621`) unconditionally hardcodes `wb.bits.trigger := TriggerAction.None`.
4. **ROB & Trap Entry treat `EX_BP` + `TriggerAction.None` as a fetch/PC breakpoint**:
   - In `src/main/scala/xiangshan/backend/rob/Rob.scala:660-666`:
     ```scala
     io.exception.bits.isPcBkpt := RegEnable(
       exceptionDataRead.bits.exceptionVec(ExceptionNO.EX_BP) && (
         exceptionDataRead.bits.isEnqExcp ||
         exceptionDataRead.bits.trigger === TriggerAction.None
       ),
       exceptionHappen,
     )
     ```
     With `trigger === TriggerAction.None`, `Rob` asserts `isPcBkpt`, `CSR.scala:136` sets `isFetchBkpt := true.B`, and `TrapEntryMEvent.scala:73-100` / `TrapEntryHSEvent.scala:75-102` / `TrapEntryVSEvent.scala:80-103` selects `tvalFillPc` -> writes **`trapPC`** into `mtval`/`stval`/`vstval` (and derives `GVA` from `fetchIsVirt` rather than `memIsVirt || isHlsExcp`).
   - For `TriggerAction.DebugMode` (`1.U`), `globalException` suppresses `rfWen`/store execution while `exceptionVec` is empty and `trigger` is not updated to `DebugMode`, so ROB commits/drops the instruction without entering Debug Mode.

### Suggested Fix

1. In `src/main/scala/xiangshan/mem/lsqueue/LoadMisalignBuffer.scala`:
   - Initialize/reset `req.uop.trigger := TriggerAction.None` when allocating/flushing or taking `isUncache`, and when `hasException` asserts in `s_resp`, latch:
     ```scala
     req.uop.trigger := Mux(io.splitLoadResp.bits.vecActive || TriggerAction.isDmode(io.splitLoadResp.bits.uop.trigger),
                            io.splitLoadResp.bits.uop.trigger, TriggerAction.None)
     ```
   - Propagate `io.vecWriteBack.bits.trigger := Mux(globalException, req.uop.trigger, TriggerAction.None)` at line 595 instead of hardcoding `TriggerAction.None`.
2. In `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala`:
   - Reset `req.uop.trigger := TriggerAction.None` on enqueue/flush/uncache, latch `req.uop.trigger := resp.uop.trigger` inside the `elsewhen (hasException)` branch (lines 558-568), and propagate `wb.bits.trigger := Mux(globalException, req.uop.trigger, TriggerAction.None)` at line 621 instead of hardcoding `TriggerAction.None`.
