## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant. *(Issue `#6851` fixed `mtval` reporting for unit-stride vector triggers; `#7227` covers chained `EQ+EQ` merging across elements. Neither covers this **single-trigger** architectural data-loss/corruption bug upon `mret` resume.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`DefaultConfig` Verilator build) and verified the RTL source line-for-line identical on latest `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

On `kunminghu-v2`, when a **single** Sdtrig `mcontrol6` data address trigger (`action = 0`, `match = EQ`, no chaining) matches a **non-zero element** within a 16-byte unit-stride vector load or store beat (for example, element 1 at `target_buf + 4` of a `vl = 4, e32` `vse32.v` or `vle32.v`), `kunminghu-v2` reports **`vstart = 1`** into the breakpoint trap (`mcause = 3`), **yet discards or corrupts element 0 (`target_buf + 0`) instead of committing it**. When the trap handler clears the trigger and resumes execution with `mret` (re-starting from `vstart = 1`):

1. **Unit-stride vector store (`vse32.v`) silently loses element 0**:
   - `StoreUnit.scala:405-408,502` derives `vstart = 1` from `triggerVaddr - vecBaseVaddr`.
   - Meanwhile, `VMergeBuffer.scala:119-120` sends `VecFeedbacks.FLUSH` when `hasExp` is set, and `StoreQueue.scala:1270` (`toSbufferVecValid`) suppresses the entire 16-byte store flow (including element 0!).
   - After `mret`, `kunminghu-v2` resumes at `vstart = 1` and only commits bytes `[4..15]` (`DUT origin: ... mask:0xfff0` in DiffTest), leaving `target_buf + 0` at its old pre-store value (`0x11111111` instead of `0xaaaaaaaa`).

2. **Unit-stride vector load (`vle32.v`) permanently corrupts element 0 with garbage**:
   - `LoadUnit.scala:929,964,968,984,1154-1160,1436` kills DCache (`io.dcache.s1_kill`), store-to-load forwarding, and sbuffer forwarding on `s1_exception` (`breakPoint`), while deriving `vstart = 1` from `triggerVaddr - vecBaseVaddr`.
   - However, `VLMergeBuffer` (`VMergeBuffer.scala:443-449`) sets `maskWithexceptionMask` to `~x.bits.vecTriggerMask & x.bits.mask` (`~0x0010 = 0xffef` for byte 4). It therefore merges the killed/uninitialized DCache pipeline output (e.g., `0xb2576a5e`) into `v8[31:0]` (element 0) before trapping with `vstart = 1` (observed immediately in DiffTest as `v8_low wrong = 0xbbbbbbbbb2576a5e` vs `right = 0xbbbbbbbb11111111`).
   - After `mret`, `kunminghu-v2` resumes at `vstart = 1`, leaving `v8[0]` permanently corrupted with garbage.

Both defects reproduce deterministically under `--no-diff` standalone self-check binaries and under `--diff` against NEMU. Neither occurs when the trigger hits element 0 (`vstart = 0`), nor on strided vector operations (`vsse32.v` / `vlse32.v`), isolating the bug specifically to the 16-byte unit-stride beat path.

## Expected behavior

Per the RISC-V Vector 1.0 specification (`vstart` semantics) and the RISC-V Debug Specification 1.0 (*Multiple State Change Instructions*):
- On trapping at `vstart = 1` and resuming via `mret`, **element 0 (`< vstart`) must have already been architecturally completed**: `target_buf[0]` must hold `0xaaaaaaaa` for `vse32.v`, and `v8[0]` must hold `0x11111111` for `vle32.v` (or alternatively, if the entire 16-byte beat is squashed before committing element 0, the trap must report `vstart = 0` so `mret` re-executes element 0 cleanly without overwriting `v8[0]` with killed DCache data).
- All 4 elements (`0..3`) after `mret` must match NEMU (`pass_all_stored` / `pass_all_loaded`, `HIT GOOD TRAP`).

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0` (`-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d`)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan commit id: `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (`kunminghu-v2`, `DefaultConfig` Verilator build; RTL source verified identical on latest `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`)
  - DiffTest reference: `riscv64-nemu-interpreter-so` (KMHv2 `ready-to-run@c5a45bc`), also verified independently with `--no-diff`
  - Comparison (`kunminghu-v3`): `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (`DefaultConfig`)
- Build & Run
  - Compile command: `riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,xs.ld -Wl,-e,_start -o s1_vse32_single_elem1_mret.elf s1_vse32_single_elem1_mret.S`
  - Run command: `./emu -i s1_vse32_single_elem1_mret.elf --no-diff -C 30000` (and with `--diff ./riscv64-nemu-interpreter-so`)

## To Reproduce

### Linker Script (`xs.ld`)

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

### Minimal Reproducer 1 — Single-Trigger `vse32.v` (`s1_vse32_single_elem1_mret.S`)

```asm
.section .text
.globl _start
_start:
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    csrw tdata1, x0

    vsetivli x0, 4, e32, m1, tu, ma
    csrw vstart, x0
    la t0, src_vec
    vle32.v v8, (t0)
    la a5, target_buf

    # Single trigger: Store EQ(target_buf + 4), chain=0, M/S/U=1, action=0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 4
    csrw tdata2, t0
    li t0, 0x600000000000005a
    csrw tdata1, t0

    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop
test_insn:
    vse32.v v8, (a5)
    lwu t1, 0(a5)
    lwu t2, 4(a5)
    lwu t4, 8(a5)
    lwu t5, 12(a5)
    li t3, 0xaaaaaaaa
    bne t1, t3, bug_elem0_lost
    li t3, 0xbbbbbbbb
    bne t2, t3, bug_elem1_bad
    li t3, 0xcccccccc
    bne t4, t3, bug_elem2_bad
    li t3, 0xdddddddd
    bne t5, t3, bug_elem3_bad
pass_all_stored:
    li a0, 0
    .4byte 0x0000006b
bug_elem0_lost:
    li a0, 1
    .4byte 0x0000006b
bug_elem1_bad:
    li a0, 2
    .4byte 0x0000006b
bug_elem2_bad:
    li a0, 3
    .4byte 0x0000006b
bug_elem3_bad:
    li a0, 4
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tselect, x0
    csrw tdata1, x0
    csrr s0, mcause
    csrr s1, mtval
    csrr s2, vstart
    mret

.section .data
.align 6
src_vec:
    .word 0xaaaaaaaa, 0xbbbbbbbb, 0xcccccccc, 0xdddddddd
.align 6
target_buf:
    .word 0x11111111, 0x22222222, 0x33333333, 0x44444444
```

### Minimal Reproducer 2 — Single-Trigger `vle32.v` (`s2_vle32_single_elem1_mret.S`)

Identical prologue/epilogue structure, except:
- `tdata1 = 0x6000000000000059` (`Load EQ(target_buf + 4), chain=0`),
- `test_insn: vle32.v v8, (a5)` (where `v8` starts as `[0xaaaaaaaa..0xdddddddd]` and `target_buf` holds `[0x11111111..0x44444444]`),
- After `mret`, stores `v8` to `readback_buf` via `vse32.v v8, (t0)` and checks `lwu` against `[0x11111111, 0x22222222, 0x33333333, 0x44444444]`, branching to `bug_elem0_corrupt` if `elem0 != 0x11111111`.

### Compile and Run

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,xs.ld -Wl,-e,_start -o s1_vse32_single_elem1_mret.elf s1_vse32_single_elem1_mret.S
riscv64-unknown-elf-objdump -d s1_vse32_single_elem1_mret.elf | grep -E "<(pass_all_stored|bug_elem0_lost|bug_elem.*)>:"

./emu -i s1_vse32_single_elem1_mret.elf --no-diff -C 30000
./emu -i s1_vse32_single_elem1_mret.elf --diff ./riscv64-nemu-interpreter-so -C 30000
```

**Observed output for `s1_vse32_single_elem1_mret` on `kunminghu-v2@7a1bbc6087`**:
- `--no-diff`: terminates at `pc = 0x800000ee` (`<bug_elem0_lost> + 2`, `63` instrs, `8,749` cycles), proving `target_buf[0]` remained `0x11111111` instead of `0xaaaaaaaa`.
- `--diff`:
  ```text
  ==============  Store Commit Event (Core 0)  ==============
  Mismatch for store commits 
    REF commits addr 0x0000000080001040, data 0x00000000aaaaaaaa, mask 0x0f, pc 0x000000008000008a
    DUT commits addr 0x0000000080001040, data 0xbbbbbbbb00000000, mask 0xf0, pc 0x000000008000008a, robidx 0x2f
    DUT origin: addr 0x0000000080001040, high:0xddddddddcccccccc, low 0xbbbbbbbbaaaaaaaa, mask:0xfff0
  Core 0: ABORT at pc = 0x800000ac
  Core-0 instrCnt = 53, cycleCnt = 8,708, IPC = 0.006086
  ```
  *(Notice `DUT origin: ... mask:0xfff0`: bytes `[0..3]` of `vse32.v` were never committed to memory either before or after `mret`!)*

**Observed output for `s2_vle32_single_elem1_mret` on `kunminghu-v2@7a1bbc6087`**:
- `--no-diff`: terminates at `pc = 0x800000e2` (`<bug_elem0_corrupt> + 2`, `64` instrs, `8,830` cycles).
- `--diff`:
  ```text
  v8_low different at pc = 0x00800000a6, right = 0xbbbbbbbb11111111, wrong = 0xbbbbbbbbb2576a5e
  Core 0: ABORT at pc = 0x800000a6
  Core-0 instrCnt = 46, cycleCnt = 8,615
  ```

### Controlled Verification Matrix

| Test Variant | Mode | `kunminghu-v2` (`7a1bbc6087`) | `kunminghu-v3` (`04d38fe2ac`) |
| --- | --- | --- | --- |
| **`s1_vse32_single_elem1_mret`** (`vse32.v`, single `Store EQ(buf+4)`) | `--no-diff` | **FAIL (`bug_elem0_lost`)**: `pc=0x800000ee` (`63` insns, `8,749` cyc) | **PASS (`pass_all_stored`)**: `pc=0x800000e8` (`56` insns, `8,643` cyc) |
| **`s1_vse32_single_elem1_mret`** | `--diff` | **ABORT (`rc=1`)** at `0x800000ac`: `DUT origin mask=0xfff0` (missing elem 0 `mask=0x0f`, `53` insns) | **ABORT**: V3 skipped elem1 trigger (`mcause=0` vs NEMU `mcause=3`, `47` insns) |
| **`s2_vle32_single_elem1_mret`** (`vle32.v`, single `Load EQ(buf+4)`) | `--no-diff` | **FAIL (`bug_elem0_corrupt`)**: `pc=0x800000e2` (`64` insns, `8,830` cyc) | **PASS (`pass_all_loaded`)**: `pc=0x800000dc` (`64` insns, `8,655` cyc) |
| **`s2_vle32_single_elem1_mret`** | `--diff` | **ABORT (`rc=1`)** at `0x800000a6`: `v8_low wrong=0xbbbbbbbbb2576a5e` vs `0xbbbbbbbb11111111` (`46` insns) | **ABORT**: V3 skipped elem1 trigger (`mcause=0` vs NEMU `mcause=3`; V3 loaded all 4 words cleanly) |
| **Control `s3_ctrl_vse32_elem0_mret`** (`vse32.v`, `Store EQ(buf+0)`) | `--no-diff` & `--diff` | **PASS (`pass_all_stored`)**: `pc=0x800000e8` (`78` insns, `8,722` cyc) | **PASS (`pass_all_stored`)**: `pc=0x800000e8` (`71` insns, `8,697` cyc) |
| **Control `s4_ctrl_vle32_elem0_mret`** (`vle32.v`, `Load EQ(buf+0)`) | `--no-diff` & `--diff` | **PASS (`pass_all_loaded`)**: `pc=0x800000dc` (`73` insns, `8,787` cyc) | `--no-diff` **PASS (`pass_all_loaded`)**; `--diff` hits known `#7220` |
| **Control `s5_ctrl_vsse32_elem1_mret`** (`vsse32.v` stride=4, `Store EQ(buf+4)`) | `--no-diff` & `--diff` | **PASS (`pass_all_stored`)**: `pc=0x800000ea` (`79` insns, `8,744` cyc) | Timeout (`360s`, known `#6655` strided-store hang) |
| **Control `s6_ctrl_vlse32_elem1_mret`** (`vlse32.v` stride=4, `Load EQ(buf+4)`) | `--no-diff` & `--diff` | **PASS (`pass_all_loaded`)**: `pc=0x800000de` (`74` insns, `8,822` cyc) | `--no-diff` **PASS (`pass_all_loaded`)**; `--diff` V3 skipped elem1 trigger |

## Additional context

### Root Cause Analysis

1. **Common trigger `vstart` derivation for 16-byte unit-stride beats** (`Debug.scala:268-269`, `LoadUnit.scala:1155-1160,1436`, `StoreUnit.scala:405-410,502`):
   - `BaseTrigger` outputs `triggerVaddr = tdata2` (here `buf+4`) and `triggerMask = UIntToOH(tdata2(lowBitWidth-1, 0))` (`0x0010`, a single 1-hot byte bit at byte 4).
   - `LoadUnit` and `StoreUnit` compute `vecVaddrOffset := triggerVaddr - vecBaseVaddr` (`4`), and convert it to `vstart := vecVaddrOffset >> veew` (`1`).

2. **Store side drops the entire 16B beat despite `vstart = 1`**:
   - In `VSMergeBuffer` (`VMergeBuffer.scala:119-120`), `hasExp` drives `VecFeedbacks.FLUSH` and passes `vstart = 1` to `StoreQueue` (`StoreQueue.scala:242`).
   - In `StoreQueue.scala:1228,1270`, `toSbufferVecValid` requires `!exceptionValid && !vecHasExceptionFlagValid`. Thus the entire 16-byte vector store entry (including element 0 bytes `[0..3]`) is prevented from writing to sbuffer/memory.
   - When `mret` re-executes `vse32.v` starting from `vstart = 1`, `VSplit` masks off element 0 (`0x000f`), producing `DUT origin mask: 0xfff0` and permanently losing element 0. *(By contrast, strided `vsse32.v` splits each element into its own flow, so element 0 commits normally before element 1 traps.)*

3. **Load side writes killed DCache garbage into element 0 via `~vecTriggerMask`**:
   - In `LoadUnit.scala:929,964,968,984`, `s1_exception` (`breakPoint`) asserts `io.dcache.s1_kill` and suppresses `io.sbuffer.valid`, `io.ubuffer.valid`, and `io.lsq.forward.valid`.
   - Yet `LoadUnit` still drives `vecldout` (`LoadUnit.scala:1860-1876`) with the killed/uninitialized `s3_merged_data_frm_pipe` (`0xb2576a5e` in bytes `[0..3]`).
   - In `VLMergeBuffer` (`VMergeBuffer.scala:443-449`):
     ```scala
     val maskWithexceptionMask = io.fromPipeline.map{ x=>
       Mux(
         TriggerAction.isExp(x.bits.trigger) || TriggerAction.isDmode(x.bits.trigger),
         ~x.bits.vecTriggerMask,
         Fill(x.bits.mask.getWidth, !ExceptionNO.selectByFuAndUnSelect(x.bits.exceptionVec, fuCfg, Seq(breakPoint)).asUInt.orR)
       ).asUInt & x.bits.mask
     }
     ```
     Because `vecTriggerMask` is only the single byte bit `0x0010` (and DCache was killed), `~x.bits.vecTriggerMask & x.bits.mask` (`0xffef`) writes killed DCache garbage into `entries(wbIndex).data` (overwriting element 0 and even bytes 5..15!) before reporting `vstart = 1` to ROB. *(Note: `vecTriggerMask` here also erroneously allows bytes strictly **after** the trigger byte—bytes 5..15—to be merged when `s1_exception` killed the read.)*

### Suggested Fix

Either:
- **Option A (cleanest — no partial beat commit on unit-stride trigger squash)**: When a unit-stride 16-byte beat hits an `mcontrol6` trigger and squashes the beat (`StoreQueue` `toSbufferVecValid = false` / `LoadUnit` `io.dcache.s1_kill`), report `vstart` as the **beat's starting element** (e.g., `elemIdx` / `0` for beat 0, rather than `triggerElem = 1`) and zero `maskWithexceptionMask` in `VLMergeBuffer` on trigger exceptions so no killed DCache data modifies `vd`, allowing `mret` to cleanly re-execute from element 0; **or**
- **Option B (true partial-beat commit)**: Allow bytes strictly below the trigger element (`[0 .. triggerElem*SEW - 1]`) to read DCache / commit to sbuffer normally, while suppressing writeback/store only for `[triggerElem*SEW .. 15]`, matching the strided/element-wise path.

### AI Disclosure

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help inspect the RTL source, construct the minimal assembly reproducers, and draft this report; all RTL line citations, simulation runs, and DiffTest outputs were directly executed and verified by us.
