## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything covering this root cause. *(`#5809` reported `vmv.x.s` executing instead of trapping when `vtype.vill == 1` (`vmv.x.s` does depend on `vtype`); `#5772` / `#5919` / `#6037` covered misaligned registers and reserved `NREG` encodings on `vmv<nr>r.v`; `#6036` covered `vstart >= evl`. This report documents the inverse compliance bug: legally aligned whole-register moves (`vmv{1,2,4,8}r.v`) falsely raise Illegal Instruction when `vtype.vill == 1` on both `kunminghu-v2` and `kunminghu-v3`.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` and `kunminghu-v3@04d38fe2acf604921bc3fe74b34e39a93a0115bc` (and verified via git diff against both branch HEADs that `VecExceptionGen.scala` and `IsVtypeIgnoreField.scala` are unchanged).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3` *(also affects `kunminghu-v2`)*

## Describe the bug

When `vtype.vill == 1` (for example after an unsupported `vsetvl` configuration sets `vtype = 0x8000000000000000`), executing any legally aligned whole-register vector move (`vmv1r.v`, `vmv2r.v`, `vmv4r.v`, `vmv8r.v`) raises an Illegal Instruction exception (`mcause = 2`) on both `kunminghu-v2` and `kunminghu-v3`:

- On **`kunminghu-v2`**, `src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:161-178` includes `lsWholeInst` in `notDependVtypeInst`, but omits `vmvWholeInst` (`VMV1R_V, VMV2R_V, VMV4R_V, VMV8R_V`), so `villIllegal` triggers for all four whole-register move instructions:
  ```scala
  private val vmvWholeInst = Seq(
    VMV1R_V, VMV2R_V, VMV4R_V, VMV8R_V
  ).map(_ === inst.ALL).reduce(_ || _)
  ...
  private val notDependVtypeInst = Seq(VSETVLI, VSETIVLI, VSETVL).map(_ === inst.ALL).reduce(_ || _) || lsWholeInst
  ...
  private val villIllegal = io.vtype.illegal && isVArithMem && !notDependVtypeInst
  ```
- On **`kunminghu-v3`**, `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/IsVtypeIgnoreField.scala:7-16` only returns `y` for `VecMemWhole` (`vl<nf>re<eew>.v` / `vs<nf>r.v`) and returns `n` for `VecIntS2DVWholeMvPattern` (`VMV1R_V`/`VMV2R_V`/`VMV4R_V`/`VMV8R_V`):
  ```scala
  override def genTable(op: VecInstPattern): BitPat = {
    op match {
      case _: VecMemWhole => y
      case _: VecConfigInstPattern | _: ScaMultUopInstPattern => dc
      case _ => n
    }
  }
  ```

Meanwhile, `vl1re8.v` (which is also whole-register and `vtype`-independent) passes without trapping under `vtype.vill == 1`, demonstrating the inconsistency.

## Expected behavior

Per the RISC-V Vector 1.0 specification:
- **Section 3.4.2 (`vill`)**: When `vill` is set, instructions that *depend* on `vtype` raise an illegal-instruction exception, whereas instructions that do not depend on `vtype` remain executable.
- **Section 16.6 (Whole Vector Register Move Instructions)**: *"The instruction operates as if `vtype` was configured with `SEW=8`, `LMUL=NREG`, ... and `vl=NREG*VLEN/SEW`. ... Note that the instruction does not depend on `vtype` or `vl`."*

All four legally aligned whole-register moves (`vmv1r.v v0, v8`, `vmv2r.v v2, v8`, `vmv4r.v v4, v8`, `vmv8r.v v16, v8`) must execute normally and **not** trap (`TRAPS=0000000000000000`) when `vtype.vill == 1` and `vstart == 0`.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan `kunminghu-v2` commit id: `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`DefaultConfig` Verilator build `build/emu`)
  - XiangShan `kunminghu-v3` commit id: `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (`DefaultConfig` Verilator build `build/emu`)
  - DiffTest reference (`OpenXiangShan/NEMU`): `d2083355b0eec5edc2a85586f3475fcfd50a9c8f` (`build/riscv64-nemu-interpreter-so` also shares this bug, creating a dual-model blind spot where `--diff` shows 0 mismatches while both models diverge from the RISC-V Vector 1.0 specification; companion NEMU issue filed separately)
- Build & Run
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -T xs.ld -o c1_vmvnr_vill.elf c1_vmvnr_vill.S`
  - Run command: `./build/emu -i c1_vmvnr_vill.elf --no-diff -C 50000` (and with `--diff <path-to-nemu>/build/riscv64-nemu-interpreter-so`)

## To Reproduce

### 1. Linker script (`xs.ld`)

```ld
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text : { *(.text*) }
  . = ALIGN(0x1000);
  .data : { *(.data*) }
  .bss  : { *(.bss*)  }
}
```

### 2. Minimal reproducer (`c1_vmvnr_vill.S`)

```asm
.section .text
.globl _start

_start:
    # Unlock PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector (FS=Dirty, VS=Dirty -> 0x6600)
    li t0, 0x6600
    csrs mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Setup stack / data pointer
    la sp, target_buf

    # Initialize v8..v15 with non-zero pattern using valid vtype (vill=0)
    vsetivli x0, 16, e32, m8, ta, ma
    vmv.v.i v8, 7

    # Zero destination groups v0..v7 and v16..v23
    vmv.v.i v0, 0
    vsetivli x0, 16, e32, m8, ta, ma
    vmv.v.i v16, 0

    # Control 1: whole-register move while vill == 0 (should NOT trap)
    la a1, trap_count
    sd x0, 0(a1)
ctrl_vmv1r_ok:
    vmv1r.v v0, v8
    ld t0, 0(a1)
    bnez t0, fail_ctrl_ok

    # Set vtype.vill = 1 via reserved encoding (bit 10 = 1)
    li t1, (1 << 10)
    vsetvl t2, x0, t1
    csrr s0, vtype
    # Verify bit 63 (vill) is set
    bgez s0, fail_vill_not_set

    # Clear v0 again (using whole-reg load from zeroed buffer won't disturb vill)
    la t3, zero_buf
    vl1re8.v v0, (t3)
    ld t0, 0(a1)
    bnez t0, fail_vl1re8

    # Now execute vmv{1,2,4,8}r.v with vill == 1 (all legally aligned, MUST NOT trap per RVV 1.0)
insn_vmv1r:
    vmv1r.v v0, v8
insn_vmv2r:
    vmv2r.v v2, v8
insn_vmv4r:
    vmv4r.v v4, v8
insn_vmv8r:
    vmv8r.v v16, v8

    # Print summary to UARTLite (0x40600004)
    la a0, msg_done
    jal ra, puts
    la a1, trap_count
    ld a0, 0(a1)
    jal ra, puthex
    li a0, '\n'
    jal ra, putc

    la a1, trap_count
    ld a0, 0(a1)
    beqz a0, no_bug_exit
    li t0, 4
    bne a0, t0, unexpected_exit
    mv s1, a0
    li a0, 0
    .4byte 0x0000006b

no_bug_exit:
    li s1, 0
    li a0, 0
    .4byte 0x0000006b

fail_ctrl_ok:
    li a0, 0x11
    .4byte 0x0000006b

fail_vill_not_set:
    li a0, 0x12
    .4byte 0x0000006b

fail_vl1re8:
    li a0, 0x13
    .4byte 0x0000006b

unexpected_exit:
    li a0, 0x14
    .4byte 0x0000006b

.align 2
trap_handler:
    csrr t0, mcause
    csrr t1, mepc
    csrr t2, mtval

    la t3, trap_count
    ld t4, 0(t3)
    slli t5, t4, 5          # 32 bytes per entry
    la t6, trap_log
    add t6, t6, t5
    sd t0, 0(t6)            # mcause
    sd t1, 8(t6)            # mepc
    sd t2, 16(t6)           # mtval
    addi t4, t4, 1
    sd t4, 0(t3)

    # Print 'TRAP ', mcause, mepc, mtval
    mv s2, ra
    mv s3, t0
    mv s4, t1
    mv s5, t2
    la a0, msg_trap
    jal ra, puts
    mv a0, s3
    jal ra, puthex
    li a0, ' '
    jal ra, putc
    mv a0, s4
    jal ra, puthex
    li a0, ' '
    jal ra, putc
    mv a0, s5
    jal ra, puthex
    li a0, '\n'
    jal ra, putc
    mv ra, s2

    addi t1, s4, 4
    csrw mepc, t1
    mret

putc:
    li t0, 0x40600004
    sw a0, 0(t0)
    ret

puts:
    mv t2, ra
    mv t3, a0
1:
    lbu a0, 0(t3)
    beqz a0, 2f
    jal ra, putc
    addi t3, t3, 1
    j 1b
2:
    mv ra, t2
    ret

puthex:
    mv t2, ra
    mv t3, a0
    li t4, 60
1:
    srl t5, t3, t4
    andi t5, t5, 0xf
    li t6, 10
    blt t5, t6, 2f
    addi a0, t5, ('a' - 10)
    j 3f
2:
    addi a0, t5, '0'
3:
    jal ra, putc
    addi t4, t4, -4
    bgez t4, 1b
    mv ra, t2
    ret

.section .data
.align 6
target_buf:
    .fill 16, 8, 0xdeadbeef
zero_buf:
    .fill 16, 8, 0
trap_count:
    .dword 0
trap_log:
    .fill 32, 8, 0
msg_done:
    .asciz "TRAPS="
msg_trap:
    .asciz "TRAP "
```

### 3. Build and Run

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -T xs.ld -o c1_vmvnr_vill.elf c1_vmvnr_vill.S

# Run on kunminghu-v2 (standalone & with NEMU DiffTest)
./build/emu -i c1_vmvnr_vill.elf --no-diff -C 50000
./build/emu -i c1_vmvnr_vill.elf --diff <path-to-nemu>/build/riscv64-nemu-interpreter-so -C 50000

# Run on kunminghu-v3
./build/emu -i c1_vmvnr_vill.elf --no-diff -C 50000
```

### Observed Output

#### `kunminghu-v2` (`7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`)

Controls `ctrl_vmv1r_ok` (`0x8000004e`) and `vl1re8.v` (`0x80000072`) execute without trapping. After `vtype` becomes `8000000000000000` (`vill=1`), all four `vmv{1,2,4,8}r.v` instructions raise `mcause=2`:

```text
CSR_STATE_COVER_V1|core=00|group=vector|vstart=0000000000000000|...|vl=0000000000000000|vtype=8000000000000000|vlenb=0000000000000010
CSR_STATE_COVER_V1|core=00|group=base|priv=0000000000000003|...|mepc=000000008000007e|...|mtval=000000009e803057|...|mcause=0000000000000002|...
CSR_STATE_COVER_V1|core=00|group=base|priv=0000000000000003|...|mepc=0000000080000082|...|mtval=000000009e80b157|...|mcause=0000000000000002|...
CSR_STATE_COVER_V1|core=00|group=base|priv=0000000000000003|...|mepc=0000000080000086|...|mtval=000000009e81b257|...|mcause=0000000000000002|...
CSR_STATE_COVER_V1|core=00|group=base|priv=0000000000000003|...|mepc=000000008000008a|...|mtval=000000009e83b857|...|mcause=0000000000000002|...
Core 0: HIT GOOD TRAP at pc = 0x800000c4
Core-0 instrCnt = 3,094, cycleCnt = 19,993, IPC = 0.154754
```

Running the same ELF with `--diff` against `riscv64-nemu-interpreter-so` (`d2083355b0eec5edc2a85586f3475fcfd50a9c8f`) also terminates at `Core 0: HIT GOOD TRAP at pc = 0x800000c4` with 0 DiffTest mismatches, confirming NEMU's `def_EHelper(vmvnr)` (`src/isa/riscv64/instr/rvv/vcompute.h:333`, `require_vector(true);`) exhibits the identical bug.

#### `kunminghu-v3` (`04d38fe2acf604921bc3fe74b34e39a93a0115bc`)

```text
Core  0's Commit SHA is: 04d38fe2ac, dirty: 0
...
TRAP 0000000000000002 000000008000007e 000000009e803057
TRAP 0000000000000002 0000000080000082 000000009e80b157
TRAP 0000000000000002 0000000080000086 000000009e81b257
TRAP 0000000000000002 000000008000008a 000000009e83b857
TRAPS=0000000000000004
Core 0: HIT GOOD TRAP at pc = 0x800000c4
Core-0 instrCnt = 3,082, cycleCnt = 26,088, IPC = 0.118139
```

## Additional context

### Root Cause & Proposed Fix

Whole-register move instructions must be marked as ignoring `vtype` (`vill` check disabled), while keeping their alignment and `vstart == 0` checks intact:

1. **`kunminghu-v2`** (`src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:171`):
   ```scala
   private val notDependVtypeInst = Seq(VSETVLI, VSETIVLI, VSETVL).map(_ === inst.ALL).reduce(_ || _) || lsWholeInst || vmvWholeInst
   ```
2. **`kunminghu-v3`** (`src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/IsVtypeIgnoreField.scala:11-15`):
   ```scala
   op match {
     case _: VecMemWhole | _: VecIntS2DVWholeMvPattern => y
     case _: VecConfigInstPattern | _: ScaMultUopInstPattern => dc
     case _ => n
   }
   ```
3. **Note on `OpenXiangShan/NEMU`** (`src/isa/riscv64/instr/rvv/vcompute.h:333`): a companion fix changing `require_vector(true);` to `require_vector(false);` in `def_EHelper(vmvnr)` is required so DiffTest stays in sync once XiangShan is fixed.

### AI Disclosure

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help inspect the RTL source, construct the minimal assembly reproducer, and draft this report; all specification citations, source line references, and Verilator/DiffTest runs were directly verified by us.
