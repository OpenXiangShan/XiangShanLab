## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything covering this root cause. *(Issue #7087 reports single-trigger `mcontrol6.match = GE/LT` being ignored on `isVectorUnitStride` and misclassified indexed accesses; this report documents a distinct chained-trigger bug that occurs even when every trigger uses `match = EQ` only: chaining two `EQ` triggers targeting different byte/element offsets within the same 16-byte beat falsely fires across separate elements.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (and verified via git diff against `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` that `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala` is unchanged).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

On `kunminghu-v2`, unit-stride vector loads and stores (`vle*.v`, `vse*.v`) set `isVectorUnitStride = true` when entering `MemTrigger` (`LoadUnit.scala:1146`, `StoreUnit.scala:350`). Inside `BaseTrigger` (`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:243-251`), the `hitVecVectorStride` path computes a single per-trigger boolean indicating whether *any* active byte inside the 16-byte beat matches that trigger:

```scala
val highEq = highBitsEq()
val lowMatch = tdataVec.map(tdata => UIntToOH(tdata.tdata2(lowBitWidth-1, 0)) & mask)
val lowEq  = VecInit(lowMatch.map(lm => lm.orR))
val hitVecVectorStride = VecInit(highEq.zip(lowEq).map{case(hi, lo) => hi && lo})
```

`TriggerCheckCanFire` (`Debug.scala:251`) then simply ANDs `hitVecVectorStride(i - 1)` and `hitVecVectorStride(i)` when `chain = 1`.

Consequently, when two `match = EQ` triggers are chained on distinct byte/element addresses within the same 16-byte beat — for example:
- Trigger 0 (`tselect = 0`): `EQ`, `tdata2 = buf + 0x00`, `chain = 1`
- Trigger 1 (`tselect = 1`): `EQ`, `tdata2 = buf + 0x04`, `chain = 0`

executing `vse32.v` or `vle32.v` (`vl = 4`, `e32`, `base = buf = 0x80001000`) causes slot 0 to match element 0 (`buf+0x00`) and slot 1 to match element 1 (`buf+0x04`) independently. `TriggerCheckCanFire` merges them across distinct elements and **falsely raises a Breakpoint exception (`mcause = 3`, `mtval = 0x80001004`, `vstart = 1`)**, even though **no** single element or byte access equals both `buf+0x00` and `buf+0x04`.

## Expected behavior

Per the RISC-V Debug / Sdtrig 1.0 specification (*Trigger Chains* and *Combined Accesses*):
- A vector load/store is matched as the individual SEW-sized element memory accesses it contains.
- Every trigger in a trigger chain (`chain = 1`) must match the **same** memory access / compare value in order for the chain to fire.
- Since no single accessed address equals both `buf+0x00` and `buf+0x04`, neither `vse32.v` nor `vle32.v` may raise a breakpoint (`pass_no_trap`, matching NEMU and `kunminghu-v3`).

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
  - DiffTest reference: `riscv64-nemu-interpreter-so` (`de1cb67b1a1d1c946ac0e985b869e04470d1719e`), also verified independently with `--no-diff`
  - Comparison (`kunminghu-v3`): `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (clean `DefaultConfig` build, `riscv64-nemu-interpreter-so` `75ef4aed42da43fe6da78e020398c072d3e4a3c5`). Both `c1_vse32_chain_eq_eq_fp` and `c1_vle32_chain_eq_eq_fp` **PASS (`pass_no_trap`, `54` instrs)** on `kunminghu-v3` because `NewLoadUnit` (`NewLoadUnit.scala:189-192`) and `NewStoreUnit` (`NewStoreUnit.scala:93`) route decomposed vector memory ops through `scalarIssue` (`accessType.isVector() == false`), bypassing `hitVecVectorStride` (note that `Debug.scala:268-276` in `kunminghu-v3` still contains the same `hitVecVectorStride` code on the `isVectorUnitStride` branch).
- Build & Run
  - Configuration: `DefaultConfig` Verilator `emu`
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,xs.ld -Wl,-e,_start -o c1_vse32_chain_eq_eq_fp.elf c1_vse32_chain_eq_eq_fp.S`
  - Run command (`--diff`): `./emu -i c1_vse32_chain_eq_eq_fp.elf --diff ./riscv64-nemu-interpreter-so -C 30000`
  - Run command (`--no-diff`): `./emu -i c1_vse32_chain_eq_eq_fp.elf --no-diff -C 30000`

## To Reproduce

### Linker script (`xs.ld`)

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

### Minimal Reproducer 1 — `vse32.v` with chained `EQ(buf+0)` + `EQ(buf+4)` (`c1_vse32_chain_eq_eq_fp.S`)

```asm
.section .text
.globl _start
_start:
    # Unlock PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector (FS=Dirty, VS=Dirty) and set trap vector
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Clear triggers 0 and 1 cleanly before programming
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    csrw tdata1, x0
    li t0, 1
    csrw tselect, t0
    csrw tdata1, x0

    vsetivli x0, 4, e32, m1, tu, ma
    csrw vstart, x0
    la a5, target_buf

    # T1: Store EQ (target_buf + 4), chain=0, M/S/U=1, action=0
    li t0, 1
    csrw tselect, t0
    la t0, target_buf
    addi t0, t0, 4
    csrw tdata2, t0
    li t0, 0x600000000000005a
    csrw tdata1, t0

    # T0: Store EQ (target_buf + 0), chain=1, M/S/U=1, action=0
    csrw tselect, x0
    la t0, target_buf
    csrw tdata2, t0
    li t0, 0x600000000000085a
    csrw tdata1, t0

    # Enable MIE and SIE
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

test_insn:
    vse32.v v8, (a5)
pass_no_trap:
    li a0, 0
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tselect, x0
    csrw tdata1, x0
    li t0, 1
    csrw tselect, t0
    csrw tdata1, x0
    csrr t0, mcause
    li t1, 3
    bne t0, t1, bug_other_trap
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bug_other_trap
bug_false_trap_bp:
    li a0, 1
    .4byte 0x0000006b
bug_other_trap:
    li a0, 2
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

### Minimal Reproducer 2 — `vle32.v` (`c1_vle32_chain_eq_eq_fp.S`)

Identical to `c1_vse32_chain_eq_eq_fp.S` except:
- `T1`: `Load EQ (target_buf + 4), chain=0` (`0x6000000000000059`)
- `T0`: `Load EQ (target_buf + 0), chain=1` (`0x6000000000000859`)
- `test_insn: vle32.v v8, (a5)`

### Compile and Run (`--diff` and `--no-diff`)

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,xs.ld -Wl,-e,_start -o c1_vse32_chain_eq_eq_fp.elf c1_vse32_chain_eq_eq_fp.S
riscv64-unknown-elf-objdump -d c1_vse32_chain_eq_eq_fp.elf | grep -E "<(pass_no_trap|bug_false_trap_bp|bug_other_trap|test_insn)>:"

./emu -i c1_vse32_chain_eq_eq_fp.elf --diff ./riscv64-nemu-interpreter-so -C 30000
./emu -i c1_vse32_chain_eq_eq_fp.elf --no-diff -C 30000
```

### Observed Results (`kunminghu-v2@7a1bbc6087` vs `kunminghu-v3@04d38fe2ac`)

| Case | Instruction & Chained `EQ` Triggers | `kunminghu-v2` `--diff` (vs NEMU) | `kunminghu-v2` `--no-diff` | `kunminghu-v3` (`--diff` & `--no-diff`) |
| --- | --- | --- | --- | --- |
| **`c1_vse32_chain_eq_eq_fp`** | `vse32.v`, `T0: Store EQ(buf+0) chain=1`, `T1: Store EQ(buf+4) chain=0` | **ABORT (`rc=1`)**: `mcause 0 vs 3`, `mepc=0x800000a2`, `mtval=0x80001004`, `vstart 0 vs 1` (`54` insns, `8,592` cyc) | **`bug_false_trap_bp`** (`pc=0x800000da`, `67` insns, `8,668` cyc) | **PASS (`pass_no_trap`)** (`pc=0x800000a8`, `54` insns, `8,596` cyc) |
| **`c1_vle32_chain_eq_eq_fp`** | `vle32.v`, `T0: Load EQ(buf+0) chain=1`, `T1: Load EQ(buf+4) chain=0` | **ABORT (`rc=1`)**: `mcause 0 vs 3`, `mepc=0x800000a2`, `mtval=0x80001004`, `vstart 0 vs 1`, `v8` diff (`54` insns, `8,600` cyc) | **`bug_false_trap_bp`** (`pc=0x800000da`, `67` insns, `8,668` cyc) | **PASS (`pass_no_trap`)** (`pc=0x800000a8`, `54` insns, `8,647` cyc) |

Representative `--diff` abort output (`c1_vse32_chain_eq_eq_fp` on `kunminghu-v2@7a1bbc6087`):

```text
mstatus different at pc = 0xf80e8c4a2738, right = 0x8000000a0000660a, wrong = 0x8000040a00007e82
   mepc different at pc = 0xf80e8c4a2738, right = 0x0000000000000000, wrong = 0x00000000800000a2
  mtval different at pc = 0xf80e8c4a2738, right = 0x0000000000000000, wrong = 0x0000000080001004
 mcause different at pc = 0xf80e8c4a2738, right = 0x0000000000000000, wrong = 0x0000000000000003
 vstart different at pc = 0xf80e8c4a2738, right = 0x0000000000000000, wrong = 0x0000000000000001
Core 0: ABORT at pc = 0xf80e8c4a2738
Core-0 instrCnt = 54, cycleCnt = 8,592
```

## Additional context

### Root Cause Analysis

1. **Vector unit-stride classification**:
   - `LoadUnit.scala:1146`: `loadTrigger.io.fromLoadStore.isVectorUnitStride := s1_in.isvec && s1_in.is128bit`
   - `StoreUnit.scala:350`: `storeTrigger.io.fromLoadStore.isVectorUnitStride := s1_in.isvec && s1_in.is128bit`
2. **Per-beat existential reduction before chain conjunction in `BaseTrigger`** (`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:243-251,300-306`):
   ```scala
   val highEq = highBitsEq()
   val lowMatch = tdataVec.map(tdata => UIntToOH(tdata.tdata2(lowBitWidth-1, 0)) & mask)
   val lowEq  = VecInit(lowMatch.map(lm => lm.orR))
   val hitVecVectorStride  = VecInit(highEq.zip(lowEq).map{case(hi, lo) => hi && lo})
   val tiggerVaddrHit = Mux(isCacheLine, cacheLineEq, Mux(isVectorStride, hitVecVectorStride, triggerHitVec))
   TriggerCheckCanFire(TriggerNum, triggerCanFireVec, tiggerVaddrHit, triggerTimingVec, triggerChainVec)
   ```
   Because `lowEq` applies `.orR` across all 16 byte lanes of the beat *before* `TriggerCheckCanFire` evaluates `chain = 1`, two triggers matching completely different active bytes inside the same 16-byte beat are falsely combined into a firing chain.

### Suggested Fix

For `isVectorUnitStride` in `BaseTrigger` (`Debug.scala`):
1. Instead of reducing each trigger to a single bit before chaining, compute a 16-bit per-byte match mask `byteHitMask(i)` (covering `EQ`, `GE`, and `LT` across the 16-byte beat against `vaddr` and `mask`, which simultaneously resolves `#7087` as well).
2. Evaluate trigger chains **per byte lane** (`chainByteMask(i) = byteHitMask(i-1) & byteHitMask(i)` when `chainVec(i-1) && !chainVec(i)`, intersecting permissions/timing/enable/non-`select`) before reducing `.orR` into `triggerCanFireVec`.
3. Derive `triggerVaddr` / `triggerMask` from the lowest active matching byte of the surviving chain mask (`PriorityEncoder` over the byte mask) rather than blindly taking `tdataVec(i).tdata2`.
4. Note: `kunminghu-v3` avoids this path in practice by decomposing unit-stride vector accesses into `scalarIssue` requests, though cleaning up the shared `hitVecVectorStride` helper in `BaseTrigger` ensures safety if `isVectorUnitStride` is ever asserted there too.
