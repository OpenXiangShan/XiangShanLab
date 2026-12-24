## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything covering this root cause. *(Issue #6420 previously added single-trigger `GE`/`LT` comparisons to `DcacheLineBitsEq`, leaving chained triggers (`mcontrol6.chain = 1`) broken across both `kunminghu-v2` and `kunminghu-v3`.)*
- [x] I have reproduced the issue on `kunminghu-v3@04d38fe2acf604921bc3fe74b34e39a93a0115bc` (and verified via git diff against both `kunminghu-v3` HEAD and `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` that `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala` is unchanged).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3` *(also affects `kunminghu-v2` when CHI/CMO is enabled)*

## Describe the bug

Both **`kunminghu-v2`** and **`kunminghu-v3`** share an identical Sdtrig trigger evaluation bug for cache-block management instructions (`cbo.zero`, `cbo.flush`, `cbo.clean`, `cbo.inval`). When an `mcontrol6` trigger chain (`chain = 1`) is active, `BaseTrigger` / `MemTrigger.DcacheLineBitsEq` (`Debug.scala:241-251,308-324` on `kunminghu-v2`; `Debug.scala:266-276,333-349` on `kunminghu-v3`) evaluates each trigger slot **independently** against the entire 64-byte cache line (`∃ addr_i ∈ line: trigger_i(addr_i)`), and then `TriggerCheckCanFire` simply **ANDs** adjacent chained slots together.

Mathematically, this computes `(∃ x ∈ line, P(x)) ∧ (∃ y ∈ line, Q(y))` instead of requiring a single address `x ∈ line` to satisfy the chain `∃ x ∈ line, (P(x) ∧ Q(x))`.

As a result, **`kunminghu-v2` (with CHI/CMO enabled) and `kunminghu-v3` both falsely raise a Breakpoint exception (`mcause = 3`, `mtval = 0x80001000`)** on valid RAM for impossible / empty chained trigger intervals that match **zero bytes**:

1. **Empty interval `[buf+0x30, buf+0x10)` (`T0: Store GE(buf+0x30), chain=1` + `T1: Store LT(buf+0x10), chain=0`)**:
   - No address `x` can simultaneously satisfy `x >= buf+0x30` and `x < buf+0x10`.
   - Yet executing `cbo.zero (buf)` or `cbo.flush (buf)` on `buf = 0x80001000` satisfies `cacheLineLast (0x8000103f) >= 0x80001030` in slot 0 AND `cacheLineBase (0x80001000) < 0x80001010` in slot 1, falsely trapping with `mcause = 3`.
2. **Disjoint `EQ + EQ` (`T0: Store EQ(buf+0x00), chain=1` + `T1: Store EQ(buf+0x08), chain=0`)**:
   - No single compare address equals both `buf+0x00` and `buf+0x08`.
   - Yet both slots match the cache-line index `[VAddrBits-1 : 6]` independently, so `cbo.zero (buf)` falsely traps with `mcause = 3`.

By contrast, NEMU (`src/isa/riscv64/instr/rvcbo/cbo_impl.c:65-75`) iterates byte-by-byte (`offset = 0..63`) and evaluates `check_triggers_mcontrol6` across the full chain at each individual byte `block_addr + offset`, so none of these empty/disjoint chains fire.

## Expected behavior

Per the RISC-V Debug / Sdtrig 1.0 specification (*Trigger Chains* and *Cache Operations*):
- A chain of triggers fires **only** when every trigger in the chain matches for the **same** memory access / compare value.
- An empty range `[buf+0x30, buf+0x10)` (`GE > LT`) and two distinct `EQ` addresses (`buf+0x00` and `buf+0x08`) match zero bytes in the 64-byte cache block and must **never** raise a Breakpoint exception (`pass_no_trap`, matching NEMU).
- Positive control: a non-empty chained range inside the cache block, such as `[buf+0x10, buf+0x30)` (`T0: Store GE(buf+0x10), chain=1` + `T1: Store LT(buf+0x30), chain=0`), must fire `mcause = 3` (`pass_trap_vaddr`).

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan commit id (`kunminghu-v3`, runtime-verified): `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (clean `DefaultConfig` Verilator build `emu`, `HasCMO = true` by default)
  - XiangShan commit id (`kunminghu-v2`, identical RTL verified): `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:241-251,308-324` and `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:159,352` implement the line-for-line identical `DcacheLineBitsEq` + `TriggerCheckCanFire` RTL for CHI/CMO-enabled configurations where `EnableCHI = true` / `HasCMO = true`; AXI `DefaultConfig` has `HasCMO = false` per #6964)
  - DiffTest reference: `riscv64-nemu-interpreter-so` (`75ef4aed42da43fe6da78e020398c072d3e4a3c5`), also verified independently with `--no-diff`
- Build & Run
  - Configuration: `DefaultConfig` Verilator `emu`
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,xs.ld -Wl,-e,_start -o c2_cbo_zero_empty_range_fp.elf c2_cbo_zero_empty_range_fp.S`
  - Run command (`--diff`): `./emu -i c2_cbo_zero_empty_range_fp.elf --diff ./riscv64-nemu-interpreter-so -C 30000`
  - Run command (`--no-diff`): `./emu -i c2_cbo_zero_empty_range_fp.elf --no-diff -C 30000`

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

### Minimal Reproducer 1 — `cbo.zero` with empty `[buf+0x30, buf+0x10)` chain (`c2_cbo_zero_empty_range_fp.S`)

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

    la a5, target_buf

    # T1: Store LT (target_buf + 16), chain=0, M/S/U=1, action=0
    li t0, 1
    csrw tselect, t0
    la t0, target_buf
    addi t0, t0, 16
    csrw tdata2, t0
    li t0, 0x60000000000001da
    csrw tdata1, t0

    # T0: Store GE (target_buf + 48), chain=1, M/S/U=1, action=0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 48
    csrw tdata2, t0
    li t0, 0x600000000000095a
    csrw tdata1, t0

    # Enable MIE and SIE
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

test_insn:
    .4byte 0x0047a00f          # cbo.zero (a5)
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

### Additional Variants & Positive Control

- **`c2_cbo_zero_eq_eq_fp.S`** (expect NO trap): same as above, except `T1` is `Store EQ (target_buf + 8), chain=0` (`0x600000000000005a`) and `T0` is `Store EQ (target_buf + 0), chain=1` (`0x600000000000085a`).
- **`c2_cbo_flush_empty_range_fp.S`** (expect NO trap): identical to `c2_cbo_zero_empty_range_fp.S`, replacing `cbo.zero (a5)` with `cbo.flush (a5)` (`.4byte 0x0027a00f`).
- **`c2_ctrl_cbo_zero_valid_range.S`** (positive control — expect TRAP `mcause = 3`, `mtval = target_buf`): `T1` is `Store LT (target_buf + 48), chain=0` (`0x60000000000001da`), `T0` is `Store GE (target_buf + 16), chain=1` (`0x600000000000095a`), forming valid interval `[+0x10, +0x30)` inside the 64B line, checking `mcause == 3 && mepc == test_insn && mtval == target_buf` in `trap_handler`.

### Compile and Run (`--diff` and `--no-diff`)

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,xs.ld -Wl,-e,_start -o c2_cbo_zero_empty_range_fp.elf c2_cbo_zero_empty_range_fp.S
riscv64-unknown-elf-objdump -d c2_cbo_zero_empty_range_fp.elf | grep -E "<(pass_no_trap|bug_false_trap_bp|bug_other_trap|test_insn)>:"

./emu -i c2_cbo_zero_empty_range_fp.elf --diff ./riscv64-nemu-interpreter-so -C 30000
./emu -i c2_cbo_zero_empty_range_fp.elf --no-diff -C 30000
```

*(Note: XiangShan `--no-diff` prints `HIT GOOD TRAP at pc = ...` for any `.4byte 0x0000006b`; match the printed PC against `objdump -d` labels to observe whether execution landed at `pass_no_trap` or `bug_false_trap_bp`.)*

### Observed Results on `kunminghu-v3@04d38fe2ac`

| Case | Chain Configuration (`target_buf = 0x80001000`) | Expected | `kunminghu-v3` `--diff` (vs NEMU) | `kunminghu-v3` `--no-diff` |
| --- | --- | --- | --- | --- |
| **`c2_cbo_zero_empty_range_fp`** (`cbo.zero`) | `T0: GE(+0x30) chain=1`, `T1: LT(+0x10) chain=0` | No trap (`pass_no_trap`) | **ABORT (`rc=1`)**: `mcause 0 vs 3`, `mepc=0x8000009e`, `mtval=0x80001000` (`53` insns, `8,594` cyc) | **`bug_false_trap_bp`** (`pc=0x800000d6`, `64` insns, `8,675` cyc) |
| **`c2_cbo_zero_eq_eq_fp`** (`cbo.zero`) | `T0: EQ(+0x00) chain=1`, `T1: EQ(+0x08) chain=0` | No trap (`pass_no_trap`) | **ABORT (`rc=1`)**: `mcause 0 vs 3`, `mepc=0x8000009a`, `mtval=0x80001000` (`52` insns, `8,593` cyc) | **`bug_false_trap_bp`** (`pc=0x800000d2`, `63` insns, `8,674` cyc) |
| **`c2_cbo_flush_empty_range_fp`** (`cbo.flush`) | `T0: GE(+0x30) chain=1`, `T1: LT(+0x10) chain=0` | No trap (`pass_no_trap`) | **ABORT (`rc=1`)**: `mcause 0 vs 3`, `mepc=0x8000009e`, `mtval=0x80001000` (`53` insns, `8,594` cyc) | **`bug_false_trap_bp`** (`pc=0x800000d6`, `64` insns, `8,675` cyc) |
| **Control (`c2_ctrl_cbo_zero_valid_range`)** (`cbo.zero`) | `T0: GE(+0x10) chain=1`, `T1: LT(+0x30) chain=0` | Trap (`mtval=0x80001000`) | **PASS (`pass_trap_vaddr`)**: `pc=0x800000fc` (`70` insns, `8,689` cyc) | **PASS (`pass_trap_vaddr`)**: `pc=0x800000fc` (`70` insns, `8,689` cyc) |

Representative `--diff` abort output (`c2_cbo_zero_empty_range_fp` on `kunminghu-v3@04d38fe2ac`):

```text
mstatus different at pc = 0xdd71caeb03d6, right = 0x8000000a0000660a, wrong = 0x8000040a00007e82
   mepc different at pc = 0xdd71caeb03d6, right = 0x0000000000000000, wrong = 0x000000008000009e
  mtval different at pc = 0xdd71caeb03d6, right = 0x0000000000000000, wrong = 0x0000000080001000
 mcause different at pc = 0xdd71caeb03d6, right = 0x0000000000000000, wrong = 0x0000000000000003
Core 0: ABORT at pc = 0xdd71caeb03d6
Core-0 instrCnt = 53, cycleCnt = 8,594
```

## Additional context

### Root Cause Analysis

Both **`kunminghu-v2`** and **`kunminghu-v3`** contain the identical defect across the store-to-trigger plumbing and `MemTrigger`:
- **`kunminghu-v2`**: `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:159,352` (`storeTrigger.io.isCbo.get := s1_isCbo`) and `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:241-251,308-324`.
- **`kunminghu-v3`**: `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala:94,371` (`storeTrigger.io.isCbo.get := isCbo`) and `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:266-276,333-349`.

In `Debug.scala`:

```scala
  def DcacheLineBitsEq(): (Bool, Vec[Bool])= {
    val cacheLineBase = Cat(vaddr(VAddrBits - 1, DCacheLineOffset), 0.U(DCacheLineOffset.W))
    val cacheLineLast = Cat(vaddr(VAddrBits - 1, DCacheLineOffset), Fill(DCacheLineOffset, 1.U(1.W)))
    (
    io.isCbo.getOrElse(false.B),
    VecInit(tdataVec.zip(tEnableVec).map{ case(tdata, en) =>
      val tdata2 = tdata.tdata2(VAddrBits - 1, 0)
      val cacheLineMatch = MuxLookup(tdata.matchType, false.B)(Seq(
        TrigMatchEnum.EQ -> (vaddr(VAddrBits - 1, DCacheLineOffset) === tdata2(VAddrBits - 1, DCacheLineOffset)),
        TrigMatchEnum.GE -> (cacheLineLast >= tdata2),
        TrigMatchEnum.LT -> (cacheLineBase < tdata2)
      ))
      !tdata.select && !debugMode && en &&
        tdata.store && io.isCbo.getOrElse(false.B) && cacheLineMatch
    })
    )
  }
```

And in `BaseTrigger`:

```scala
  val tiggerVaddrHit = Mux(isCacheLine, cacheLineEq, Mux(isVectorStride, hitVecVectorStride, triggerHitVec))
  TriggerCheckCanFire(TriggerNum, triggerCanFireVec, tiggerVaddrHit, triggerTimingVec, triggerChainVec)
```

Because `DcacheLineBitsEq` collapses each trigger's 64-byte matching set into a single per-slot `Bool` before `TriggerCheckCanFire`, chained triggers only require that *some* byte in the cache line satisfy slot `i-1` and *some possibly different* byte in the cache line satisfy slot `i`, rather than requiring a common byte address in `[cacheLineBase, cacheLineLast]`.

### Suggested Fix

Since XiangShan enforces `TriggerChainMaxLength = 2` and supports only `{EQ, GE, LT}` in `mcontrol6.match`, each enabled trigger `i` with `tdata2_i = tdataVec(i).tdata2(VAddrBits - 1, 0)` represents a closed byte interval `[lo_i, hi_i]` inside `[cacheLineBase, cacheLineLast]`:
- `EQ`: valid iff `tdata2_i ∈ [cacheLineBase, cacheLineLast]`, with interval `[tdata2_i, tdata2_i]`.
- `GE`: valid iff `cacheLineLast >= tdata2_i`, with interval `[max(cacheLineBase, tdata2_i), cacheLineLast]`.
- `LT`: valid iff `tdata2_i > cacheLineBase`, with interval `[cacheLineBase, min(cacheLineLast, tdata2_i - 1)]`.

For any chained pair `(i - 1, i)` during a CBO access (`isCacheLine`):
1. Require both slots to satisfy common enable/permission/timing/non-`select`/type/store checks AND `lo <= hi` individually.
2. Require the **intersection** of their intervals inside `[cacheLineBase, cacheLineLast]` to be non-empty:
   `max(lo_{i-1}, lo_i) <= min(hi_{i-1}, hi_i)`
   (Equivalently, `lo_{i-1} <= hi_i && lo_i <= hi_{i-1}`, which reduces empty intervals like `GE(+0x30) && LT(+0x10)` and disjoint `EQ(+0x00) && EQ(+0x08)` to `false` in combinational logic without needing a 64-byte loop.)
3. Apply this fix to **both `kunminghu-v2` and `kunminghu-v3`** `BaseTrigger` / `MemTrigger.DcacheLineBitsEq`.
