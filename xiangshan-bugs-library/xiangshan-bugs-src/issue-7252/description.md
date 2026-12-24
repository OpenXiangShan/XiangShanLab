## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch (`kunminghu-v2@f2145ad6dd8cd2568711123c28ea5859ef1a60f6`).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

In M-mode with `satp = 0` on ordinary cacheable RAM, an Sdtrig `mcontrol6` load address-compare trigger (`match = EQ`, `load = 1`, `action = 0`) is configured with `tdata2 = 0x80091000`.

When the following sequence of cacheable `ld` instructions executes:

```asm
    ld t0, 0(a4)          # a4 = 0x80090040
victim_ld:
    ld t1, 0(a5)          # a5 = 0x80090000 (!= tdata2)
younger_ld:
    ld t2, 0(a6)          # a6 = 0x80091000 (== tdata2)
    ld t3, 0(a6)
    ld t4, 0(a6)
    ld t5, 0(a6)
```

`kunminghu-v2` falsely raises a Breakpoint exception (`mcause = 3`) attributed to the older innocent load `victim_ld` (`mepc = 0x800000a4`), even though `mtval = 0x80090000` does **not** equal `tdata2 = 0x80091000`.

- Under `--no-diff`, the standalone self-check binary enters `trap_handler` with `mcause = 3`, `mepc = victim_ld (0x800000a4)`, `mtval = 0x80090000` and exits at `fail_victim_spurious` (`pc = 0x800000f8`).
- Under `--diff` (against NEMU), DiffTest immediately aborts with `mcause = 0x3`, `mepc = 0x800000a4`, `mtval = 0x80090000` vs expected `0x0`.
- **Control**: changing only `a6` from `0x80091000` to `0x80092000` (`!= tdata2`) makes the program complete with 0 traps and 0 DiffTest mismatches.
- **Comparison**: on `kunminghu-v3@04d38fe2ac`, the identical binary passes cleanly (`pass_expected`, trapping only at `younger_ld`).

## Expected behavior

`victim_ld` accesses `0x80090000`, which does not match `tdata2 = 0x80091000`, so it must not raise a Breakpoint exception. Execution must only trap at `younger_ld` (accessing `0x80091000 == tdata2`) with `mcause = 3`, `mepc = younger_ld`, `mtval = 0x80091000`, reaching `pass_expected`.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` (`kunminghu-v2`, clean `DefaultConfig` Verilator build `emu`, `dirty: 0`)
  - Comparison (`kunminghu-v3`): `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (`DefaultConfig` Verilator build `emu`, `dirty: 0`)
- Build & Run
  - Configuration: `DefaultConfig` Verilator `emu`
  - Compile command: `riscv64-unknown-elf-gcc -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -nostdlib -nostartfiles -T xs.ld repro_fastrep_bare.S -o repro_fastrep_bare.elf`
  - Run command (`--no-diff`): `./emu -i repro_fastrep_bare.elf --no-diff -C 30000`
  - Run command (`--diff`): `./emu -i repro_fastrep_bare.elf --diff riscv64-nemu-interpreter-so -C 30000`

## To Reproduce

### 1. Linker script (`xs.ld`)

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

### 2. Minimal reproducer (`repro_fastrep_bare.S`)

```asm
.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Pure M-mode, bare translation (satp = 0)
    csrw satp, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Configure Sdtrig mcontrol6 slot 0: EQ(0x80091000), load=1, m/s/u=1, action=0
    csrw mie, x0
    csrw sie, x0
    csrw 0x7a0, x0
    li t0, 0x80091000
    csrw 0x7a2, t0
    li t0, 0x6000000000000059
    csrw 0x7a1, t0

    # Enable MIE/SIE
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    # Pre-warm cacheable addresses 0x80090040 and 0x80090000
    li a4, 0x80090040
    li a5, 0x80090000          # Does NOT match tdata2 = 0x80091000
    li a6, 0x80091000          # Trigger target VA
    sd x0, 0(a4)
    sd x0, 0(a5)
    ld t0, 0(a4)
    ld t1, 0(a5)
    fence rw, rw

    ld t0, 0(a4)
victim_ld:
    ld t1, 0(a5)               # Innocent load (VA 0x80090000 != tdata2)
younger_ld:
    ld t2, 0(a6)               # Expected trigger hit (VA 0x80091000 == tdata2)
    ld t3, 0(a6)
    ld t4, 0(a6)
    ld t5, 0(a6)
    li a0, 3
    .4byte 0x0000006b

.align 2
trap_handler:
    csrr a1, mepc
    csrr a2, mcause
    csrr a3, mtval
    li t0, 3
    bne a2, t0, fail_other
    la t0, victim_ld
    beq a1, t0, fail_victim_spurious
    la t0, younger_ld
    beq a1, t0, pass_expected
fail_other:
    li a0, 2
    .4byte 0x0000006b
fail_victim_spurious:
    li a0, 1
    .4byte 0x0000006b
pass_expected:
    li a0, 0
    .4byte 0x0000006b
```

### 3. Build and Run

```bash
riscv64-unknown-elf-gcc -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -nostdlib -nostartfiles -T xs.ld repro_fastrep_bare.S -o repro_fastrep_bare.elf
riscv64-unknown-elf-objdump -d repro_fastrep_bare.elf | grep -E "<(victim_ld|younger_ld|fail_victim_spurious|pass_expected)>:"

# Standalone RTL run (--no-diff)
./emu -i repro_fastrep_bare.elf --no-diff -C 30000

# Differential check (--diff)
./emu -i repro_fastrep_bare.elf --diff riscv64-nemu-interpreter-so -C 30000
```

### 4. Observed Output

- **`kunminghu-v2@f2145ad6dd` (`--no-diff`)**: exits at `pc = 0x800000f8` (`<fail_victim_spurious> + 4`, `56` instrs, `8,581` cycles), confirming `mcause == 3` and `mepc == victim_ld (0x800000a4)`.
- **`kunminghu-v2@f2145ad6dd` (`--diff`)**:
  ```text
  Core  0's Commit SHA is: f2145ad6dd, dirty: 0
  ...
  mstatus different at pc = 0xffffe0c007b0a572, right = 0x0000000a0000000a, wrong = 0x0000040a00001882
     mepc different at pc = 0xffffe0c007b0a572, right = 0x0000000000000000, wrong = 0x00000000800000a4
    mtval different at pc = 0xffffe0c007b0a572, right = 0x0000000000000000, wrong = 0x0000000080090000
   mcause different at pc = 0xffffe0c007b0a572, right = 0x0000000000000000, wrong = 0x0000000000000003
  Core 0: ABORT at pc = 0xffffe0c007b0a572
  Core-0 instrCnt = 47, cycleCnt = 8,535, IPC = 0.005507
  ```
- **Control (`a6 = 0x80092000 != tdata2`) on `kunminghu-v2@f2145ad6dd`**: `HIT GOOD TRAP at pc = 0x800000bc`, 0 traps, 0 DiffTest mismatches (`53` instrs, `8,580` cycles).
- **`kunminghu-v3@04d38fe2ac` (`--no-diff`)**: exits at `pc = 0x80000100` (`<pass_expected> + 4`, `60` instrs, `8,583` cycles).

## Additional context

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help construct the minimal reproducer and draft this report; all simulation runs and outputs were directly executed and verified by us.
