## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant. *(Related open issue `#7234` covers unit-stride triggers on non-zero elements in valid RAM dropping/corrupting element 0 upon `mret` resume. This report documents a distinct cross-element exception priority inversion inside the same unit-stride beat path when an earlier active element suffers a Page Fault or PMP Access Fault.)*
- [x] I have reproduced the issue using the latest commit on the target branch (`kunminghu-v2@f2145ad6dd8cd2568711123c28ea5859ef1a60f6`).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

On `kunminghu-v2`, when a 16-byte unit-stride vector load or store beat (`vle32.v` / `vse32.v`) encounters:
1. a synchronous **Page Fault or PMP Access Fault** on an earlier active element `e_fault` within that beat, **and**
2. a single Sdtrig `mcontrol6` data-address trigger (`action = 0`, `match = EQ`, `chain = 0`) matching a **later** active element `e_trig > e_fault` within the same 16-byte beat,

`kunminghu-v2` lets the later element's `Breakpoint` (`mcause = 3`) override the earlier element's fault (`mcause = 5/7/13/15`), reports the later element's address in `mtval`, and **advances `vstart` to `e_trig` instead of `e_fault`**.

Two minimal trigger mechanisms demonstrate the same bug:

1. **Pure M-mode PMP Access Fault (`vse32_pmp_af_elem0_trig_elem1` / `vle32_pmp_af_elem0_trig_elem1`)**:
   - Locked PMP entry 0 (`L = 1, A = NAPOT, RWX = 0`) denies `[0x80201000, 0x80202000)`.
   - `vse32.v` / `vle32.v` (`e32, m1, vl = 4`) at `0x80201000` accesses elements `0..3`, while single `mcontrol6` `EQ(0x80201004)` matches element 1.
   - Element 0 (`0x80201000`) faults before element 1 is reached (`mcause = 7` or `5`, `mtval = 0x80201000`, `vstart = 0`), yet DUT raises `mcause = 3`, `mtval = 0x80201004`, `vstart = 1` (and for `vle32.v`, also exposes corrupted `v8_low` from the killed read beat).
2. **Sv39 S-mode Cross-Page Fault (`vse32_sv39_pf_elem1_trig_elem2` / `vle32_sv39_pf_elem1_trig_elem2`)**:
   - `0x80200000` is mapped RW; `0x80201000` is unmapped (`PTE = 0`).
   - `vse32.v` / `vle32.v` (`e32, m1, vl = 4`) at `0x80200ffc` executes Beat 0 (`0x80200ffc..0x80200fff`, element 0 valid) and Beat 1 (`0x80201000..0x8020100b`, elements `1..3` on unmapped page `0x80201000`), while `mcontrol6` `EQ(0x80201004)` matches element 2.
   - Element 1 (`0x80201000`) faults first (`mcause = 15` or `13`, `mtval = 0x80201000`, `vstart = 1`), yet DUT raises `mcause = 3`, `mtval = 0x80201004`, `vstart = 2` (and for `vle32.v`, writes garbage into element 1 of `v8_low`).

**Architectural consequence**: By reporting `vstart = e_trig > e_fault`, the hardware asserts that all elements `< e_trig` (including `e_fault`) have already completed. If software clears/disables the trigger in the trap handler and resumes via `mret`, execution restarts at `vstart = e_trig`, **permanently skipping the Page Fault / Access Fault on `e_fault`** (e.g., breaking demand paging or silently bypassing a locked PMP violation).

### Relationship to `#7234`

While `#7234` and this bug share the `StoreUnit`/`LoadUnit`/`VMergeBuffer` unit-stride beat trigger path, they are distinct failure modes with independent fix requirements:
- `#7234` occurs on **valid RAM** when `vstart > 0` skips committing an earlier non-faulting element (e.g., element 0).
- Fixing `#7234` by committing elements `< vstart` cannot fix this issue, because `e_fault` (`0x80201000`) is on an unmapped page or locked PMP region and cannot commit. Conversely, merely clamping `vstart` down to the faulting element without suppressing the later-element trigger would produce an inconsistent trap (`mcause = 3`, `mtval = 0x80201004`, `vstart = e_fault`).

## Expected behavior

Per the RISC-V Vector 1.0 specification (precise traps on vector memory operations, mirrored in `sail-riscv/model/extensions/V/vext_mem_insts.sail:210-224`) and RISC-V Debug 1.0:
- Elements are architecturally ordered `0, 1, ..., vl - 1`. Breakpoint priority over page/access faults applies **within the same element** (verified by `ctrl_vse32_same_elem0`, where `mcause = 3`, `mtval = 0x80201000`, `vstart = 0` passes on both DUT and NEMU).
- When an earlier active element `e_fault` raises a Page Fault or Access Fault before a later element `e_trig > e_fault` triggers, the instruction must trap on `e_fault` with `mcause = 7/5/15/13`, `mtval = 0x80201000`, and `vstart = e_fault` (`0` for the PMP cases, `1` for the Sv39 cross-page cases), without corrupting `vd` on loads.
- Non-unit-stride `vsse32.v` (`ctrl_vsse32_strided_elem0_af`) already matches this behavior (`HIT GOOD TRAP`).

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcv -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` (`kunminghu-v2`, `DefaultConfig` Verilator build `emu`)
  - DiffTest reference: `ready-to-run/riscv64-nemu-interpreter-so` (also verified independently with `--no-diff`)
- Build & Run
  - Compile command: `riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -O2 -nostdlib -nostartfiles -T link.ld <case>.S -o <case>.elf`
  - Run command (`--no-diff`): `./build/emu --no-diff -i <case>.elf -C 20000`
  - Run command (`--diff`): `./build/emu --diff ready-to-run/riscv64-nemu-interpreter-so -i <case>.elf -C 20000`

## To Reproduce

### Linker Script (`link.ld`)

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

### Minimal Reproducer 1 — Pure M-mode Store (`vse32_pmp_af_elem0_trig_elem1.S`)

```asm
# Minimal M-mode reproducer: unit-stride vse32.v later-element trigger overrides earlier-element PMP Store Access Fault
.option norvc
.section .text.init
.globl _start
_start:
    # PMP entry 0: locked 4KB NAPOT [0x80201000, 0x80202000) with RWX=0 (L=1, A=NAPOT)
    li t0, 0x200805ff
    csrw 0x3b0, t0          # pmpaddr0
    # PMP entry 1: catch-all NAPOT with RWX=1
    li t0, -1
    csrw 0x3b1, t0          # pmpaddr1
    li t0, 0x1f98
    csrw 0x3a0, t0          # pmpcfg0
    sfence.vma

    li t0, 0x608            # mstatus.VS = Dirty (3), MIE = 1
    csrw mstatus, t0
    csrw mie, zero
    la t0, trap_handler
    csrw mtvec, t0

    vsetivli x0, 4, e32, m1, ta, ma
    csrw vstart, zero

    # Trigger slot 0: Store EQ(0x80201004) = element 1 of [0x80201000, 0x80201010)
    csrw tselect, zero
    li t0, 0x80201004
    csrw tdata2, t0
    li t0, 0x600000000000005a # mcontrol6: m=1, s=1, u=1, store=1, match=EQ(0), chain=0, action=0
    csrw tdata1, t0
    nop
    nop
    nop
    nop

    li s0, 0x80201000
test_insn:
    # Element 0 (0x80201000) hits locked PMP -> must raise mcause=7, mtval=0x80201000, vstart=0
    # Bug: DUT reports mcause=3, mtval=0x80201004, vstart=1 from element 1's trigger
    vse32.v v8, (s0)

bad:
    li a0, 1
    .4byte 0x0005006b       # HIT BAD TRAP
1:  j 1b

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 7                # Store Access Fault
    bne t0, t1, bad
    csrr t0, mtval
    li t1, 0x80201000
    bne t0, t1, bad
    csrr t0, vstart
    bne t0, zero, bad
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bad
    li a0, 0
    .4byte 0x0005006b       # HIT GOOD TRAP
2:  j 2b
```

### Minimal Reproducer 2 — Pure M-mode Load (`vle32_pmp_af_elem0_trig_elem1.S`)

```asm
# Minimal M-mode reproducer: unit-stride vle32.v later-element trigger overrides earlier-element PMP Load Access Fault
.option norvc
.section .text.init
.globl _start
_start:
    # PMP entry 0: locked 4KB NAPOT [0x80201000, 0x80202000) with RWX=0 (L=1, A=NAPOT)
    li t0, 0x200805ff
    csrw 0x3b0, t0          # pmpaddr0
    # PMP entry 1: catch-all NAPOT with RWX=1
    li t0, -1
    csrw 0x3b1, t0          # pmpaddr1
    li t0, 0x1f98
    csrw 0x3a0, t0          # pmpcfg0
    sfence.vma

    li t0, 0x608            # mstatus.VS = Dirty (3), MIE = 1
    csrw mstatus, t0
    csrw mie, zero
    la t0, trap_handler
    csrw mtvec, t0

    vsetivli x0, 4, e32, m1, ta, ma
    csrw vstart, zero

    # Trigger slot 0: Load EQ(0x80201004) = element 1 of [0x80201000, 0x80201010)
    csrw tselect, zero
    li t0, 0x80201004
    csrw tdata2, t0
    li t0, 0x6000000000000059 # mcontrol6: m=1, s=1, u=1, load=1, match=EQ(0), chain=0, action=0
    csrw tdata1, t0
    nop
    nop
    nop
    nop

    li s0, 0x80201000
test_insn:
    # Element 0 (0x80201000) hits locked PMP -> must raise mcause=5, mtval=0x80201000, vstart=0
    # Bug: DUT reports mcause=3, mtval=0x80201004, vstart=1 from element 1's trigger
    vle32.v v8, (s0)

bad:
    li a0, 1
    .4byte 0x0005006b       # HIT BAD TRAP
1:  j 1b

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 5                # Load Access Fault
    bne t0, t1, bad
    csrr t0, mtval
    li t1, 0x80201000
    bne t0, t1, bad
    csrr t0, vstart
    bne t0, zero, bad
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bad
    li a0, 0
    .4byte 0x0005006b       # HIT GOOD TRAP
2:  j 2b
```

### Minimal Reproducer 3 — Sv39 Cross-Page Store (`vse32_sv39_pf_elem1_trig_elem2.S`)

<details>
<summary>Full assembly for <code>vse32_sv39_pf_elem1_trig_elem2.S</code> (S-mode Sv39 <code>vstart=1</code> vs <code>vstart=2</code>)</summary>

```asm
# Minimal Sv39 S-mode cross-page reproducer:
# vse32.v at 0x80200ffc (elem 0 mapped, elem 1 @ 0x80201000 unmapped -> Store Page Fault, elem 2 @ 0x80201004 hits EQ trigger)
.option norvc
.section .text.init
.globl _start
_start:
    li t0, -1
    csrw 0x3b0, t0          # pmpaddr0
    li t0, 0x1f
    csrw 0x3a0, t0          # pmpcfg0

    li t0, 0x6600           # FS=Dirty, VS=Dirty
    csrw mstatus, t0
    csrw medeleg, zero
    csrw mie, zero
    csrw sie, zero
    la t0, trap_handler
    csrw mtvec, t0

    # Static 3-level Sv39 page tables at 0x80080000 / 0x80081000 / 0x80082000
    li t0, 0x80080000
    li t1, 0x20020401       # L2[2] -> 0x80081000
    sd t1, 16(t0)

    li t0, 0x80081000
    li t1, 0x200000cf       # L1[0] -> 2MB RWX leaf PA 0x80000000 (code/S-mode)
    sd t1, 0(t0)
    li t1, 0x20020801       # L1[1] -> 0x80082000
    sd t1, 8(t0)

    li t0, 0x80082000
    li t1, 0x200800c7       # L0[0] -> 4KB RW leaf PA 0x80200000 (elem 0 @ 0x80200ffc valid)
    sd t1, 0(t0)
    sd zero, 8(t0)          # L0[1] -> 0 (0x80201000 unmapped -> Store Page Fault)

    li t0, 0x8000000000080080 # Sv39 mode=8, PPN=0x80080
    csrw satp, t0
    sfence.vma

    vsetivli x0, 4, e32, m1, ta, ma
    csrw vstart, zero

    # Trigger slot 0: Store EQ(0x80201004) = element 2
    csrw tselect, zero
    li t0, 0x80201004
    csrw tdata2, t0
    li t0, 0x600000000000005a # mcontrol6: m=1, s=1, u=1, store=1, match=EQ(0), action=0
    csrw tdata1, t0

    # Enter S-mode at s_payload with MIE/MPIE=1, SIE=1, VS=Dirty
    la t0, s_payload
    csrw mepc, t0
    csrr t0, mstatus
    li t1, -6145
    and t0, t0, t1          # clear MPP[12:11]
    li t1, 0x88a            # MPP=1 (S-mode), MPIE=1, MIE=1, SIE=1
    or t0, t0, t1
    csrw mstatus, t0
    nop
    nop
    nop
    nop
    mret

s_payload:
    li s0, 0x80200ffc
test_insn:
    # Element 0 valid, Element 1 (0x80201000) page-faults before Element 2 (0x80201004) trigger
    # Expected: mcause=15 (Store Page Fault), mtval=0x80201000, vstart=1
    vse32.v v8, (s0)

bad:
    li a0, 1
    .4byte 0x0005006b       # HIT BAD TRAP
1:  j 1b

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 15               # Store Page Fault
    bne t0, t1, bad
    csrr t0, mtval
    li t1, 0x80201000
    bne t0, t1, bad
    csrr t0, vstart
    li t1, 1
    bne t0, t1, bad
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bad
    li a0, 0
    .4byte 0x0005006b       # HIT GOOD TRAP
2:  j 2b
```

</details>

### Build & Run

```bash
riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -O2 -nostdlib -nostartfiles -T link.ld <case>.S -o <case>.elf
./build/emu --no-diff -i <case>.elf -C 20000
./build/emu --diff ready-to-run/riscv64-nemu-interpreter-so -i <case>.elf -C 20000
```

### Observed Results (`kunminghu-v2 @ f2145ad6dd`)

| Case | `--no-diff -C 20000` | `--diff ... -C 20000` |
| --- | --- | --- |
| `ctrl_vse32_same_elem0` (same elem 0 AF + EQ trigger) | `rc=0`: `HIT GOOD TRAP` (`pc=0x800000d0`, `instrCnt=54`, `cycleCnt=8,537`) | `rc=0`: `HIT GOOD TRAP` (`pc=0x800000d0`, `instrCnt=54`, `cycleCnt=8,537`) |
| `ctrl_vsse32_strided_elem0_af` (`vsse32.v`, elem 0 AF + elem 1 EQ trigger) | `rc=0`: `HIT GOOD TRAP` (`pc=0x800000d8`, `instrCnt=56`, `cycleCnt=8,542`) | `rc=0`: `HIT GOOD TRAP` (`pc=0x800000d8`, `instrCnt=56`, `cycleCnt=8,542`) |
| `vse32_pmp_af_elem0_trig_elem1` | `rc=1`: `HIT BAD TRAP` (`pc=0x80000090`, `instrCnt=44`, `cycleCnt=8,537`) | `rc=1`: `ABORT` (`instrCnt=40`, `cycleCnt=8,492`): `mtval right=0x80201000 vs wrong=0x80201004`, `mcause right=0x7 vs wrong=0x3`, `vstart right=0x0 vs wrong=0x1` |
| `vle32_pmp_af_elem0_trig_elem1` | `rc=1`: `HIT BAD TRAP` (`pc=0x80000090`, `instrCnt=44`, `cycleCnt=8,537`) | `rc=1`: `ABORT` (`instrCnt=40`, `cycleCnt=8,500`): `mtval right=0x80201000 vs wrong=0x80201004`, `mcause right=0x5 vs wrong=0x3`, `v8_low right=0x1e02383b5c7174f9 vs wrong=0x1e02383bfe6ed6dd`, `vstart right=0x0 vs wrong=0x1` |
| `vse32_sv39_pf_elem1_trig_elem2` | `rc=1`: `HIT BAD TRAP` (`pc=0x80000130`, `instrCnt=84`, `cycleCnt=8,874`) | `rc=1`: `ABORT` (`instrCnt=80`, `cycleCnt=8,829`): `mtval right=0x80201000 vs wrong=0x80201004`, `mcause right=0xf vs wrong=0x3`, `vstart right=0x1 vs wrong=0x2` |
| `vle32_sv39_pf_elem1_trig_elem2` | `rc=1`: `HIT BAD TRAP` (`pc=0x80000130`, `instrCnt=84`, `cycleCnt=8,918`) | `rc=1`: `ABORT` (`instrCnt=80`, `cycleCnt=8,881`): `mtval right=0x80201000 vs wrong=0x80201004`, `mcause right=0xd vs wrong=0x3`, `v8_low right=0x1e02383b00000000 vs wrong=0x200000cf00000000`, `vstart right=0x1 vs wrong=0x2` |

*(Note: in both `vle32` cases, `v8_low` is also corrupted before trapping, consistent with `#7234`.)*

## Additional context

### Root Cause Analysis (`kunminghu-v2 @ f2145ad6dd`)

1. A single 16-byte unit-stride split beat carries `vaddr` (base of the beat) and `mask` covering multiple elements at once (e.g., Beat 1 at `0x80201000` covers elements `1, 2, 3`, or Beat 0 at `0x80201000` covers elements `0..3`).
2. **`StoreUnit.scala`** (lines `400-402, 405-413, 497-505`) and **`LoadUnit.scala`** (lines `1052-1054, 1165-1175, 1452`):
   - Set TLB/PMP exception bits (`storePageFault`/`storeAccessFault`/`storeGuestPageFault` or `loadPageFault`/`loadAccessFault`/`loadGuestPageFault`) for the beat's first active byte (`vaddr + genVFirstUnmask(mask)`).
   - Independently compute `storeTrigger` / `loadTrigger` over all active bytes of the beat, setting `uop.trigger` and `exceptionVec(breakPoint)`.
   - Unconditionally select `triggerVaddr - vecBaseVaddr` for `vecVaddrOffset` (`vstart := vecVaddrOffset >> veew`) and `triggerMask` for `vecTriggerMask` whenever a trigger fires, **without checking whether an earlier active element in the same beat already faulted** (`triggerFirstOffset > genVFirstUnmask(mask)`).
3. **`VMergeBuffer.scala`** (lines `285-291`): selects `excpMask := Mux(isTrigger, selPort(0).vecTriggerMask, selPort(0).mask)`, setting `mtval` from the later trigger byte instead of the earlier faulting byte.
4. **`TrapHandleModule.scala`** (lines `55, 77-81`): `highestPrioEX` gives `breakPoint` (`3`) higher priority than `loadAccessFault` (`5`), `storeAccessFault` (`7`), `loadPageFault` (`13`), and `storePageFault` (`15`), assuming all exceptions on a single uop/beat belong to the same architectural point. Across distinct elements inside a 16-byte beat, that assumption is false: an earlier element's fault must take architectural precedence.

### Suggested Fix Direction

In `StoreUnit` / `LoadUnit` S1 (and checked alongside S2 PMP `pmp.st`/`pmp.ld`/`uncache` access faults in S2), when a 16-byte unit-stride beat has both a trigger hit and an exception (`pf`/`af`/`gpf`) whose first active byte `genVFirstUnmask(mask)` precedes the trigger's first matching byte `genVFirstUnmask(triggerMask)` (i.e., `triggerFirstOffset > firstActiveOffset` on the faulting beat):
- Suppress `uop.trigger := TriggerAction.None` and `exceptionVec(breakPoint) := false.B` for that beat,
- Keep `vecVaddrOffset := vaddr + genVFirstUnmask(mask) - vecBaseVaddr` (and `vecTriggerMask := 0.U`) so `mcause`, `mtval`, and `vstart` report the earlier faulting element accurately.

### AI Disclosure

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help inspect the RTL source, construct the minimal assembly reproducers, and draft this report; all RTL line references, standalone `--no-diff` self-checks, and `--diff` simulations were directly executed and verified by us.
