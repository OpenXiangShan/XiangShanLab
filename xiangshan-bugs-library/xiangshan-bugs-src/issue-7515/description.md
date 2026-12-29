### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

On `kunminghu-v3`, scalar `MemTrigger` (`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:311-323`) compares only a single virtual address (`TriggerCmp(vaddr, tdata2, ...)` — the architectural effective address / lowest accessed byte), matching NEMU's `rvi/ldst_trig.h` (`check_triggers_mcontrol6(..., vaddr, ...)`). For aligned loads/stores and for misaligned loads/stores that stay within a 16-byte DCache bank, inner bytes of the access never fire an `mcontrol6` address trigger.

However, whenever a scalar load or store crosses a **16-byte DCache bank boundary** (`DCacheVWordOffset = 4`) — **either within the same 4 KB page (e.g., `0x80008fec` crossing `0x80008ff0`) or across a 4 KB page boundary (e.g., `0x80008ffc` crossing `0x80009000`)** — both `NewLoadUnit` and `NewStoreUnit` inject an `unalignTail` sub-request back into stage S0 with its address overwritten to the 16-byte boundary `((vaddr >> 4) + 1) << 4`, and **stage S1 unconditionally evaluates `MemTrigger` on `unalignTail` without gating by `!isUnalignTail`**:

1. **`NewLoadUnit` (`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:646-685`)**:
   ```scala
   // S1: loadTrigger runs unconditionally on fullva (no gate on !isUnalignTail)
   loadTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   ...
   val triggerAction = Mux(noQuery, TriggerAction.None, loadTrigger.io.toLoadStore.triggerAction)
   val bp = TriggerAction.isBreakpoint(triggerAction)

   // Unalign tail injected back to S0 with synthetic 16B-aligned boundary address & noQuery = false
   unalignTail.entrance := LoadEntrance.unalignTail.U
   unalignTail.vaddr := ((vaddr >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.fullva := ((in.fullva >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   ...
   unalignTail.noQuery.get := false.B
   ```

2. **`NewStoreUnit` (`src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala:359-386`)**:
   ```scala
   // S1: storeTrigger runs unconditionally on fullva (no gate on !isUnalignTail)
   storeTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   ...
   val triggerAction = storeTrigger.io.toLoadStore.triggerAction
   val bp = TriggerAction.isBreakpoint(triggerAction)

   // Unalign tail injected back to S0 with synthetic 16B-aligned boundary address
   unalignTail.entrance := StoreEntrance.unalignTail.U
   unalignTail.vaddr := ((vaddr >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.fullva := ((fullva >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   ```

### Architectural & DiffTest Impact

- **Microarchitectural 16-byte bank-boundary leakage**: For scalar loads/stores under `mcontrol6` (`select=0`, `size=0`, `match=EQ` or `match=GE`), whether an accessed non-base byte triggers a Breakpoint depends purely on the invisible microarchitectural 16-byte DCache bank alignment:
  - `ld` / `sd` at `0x80008fec` (`[0x80008fec..0x80008ff3]`) with `tdata2 = 0x80008ff0` → **fires Breakpoint** (`mcause = 3`, `mtval = 0x80008ff0`).
  - `ld` / `sd` at `0x80008ff4` (`[0x80008ff4..0x80008ffb]`) with `tdata2 = 0x80008ff8` → **does NOT fire**.
  - `ld` / `sd` at `0x80008ff0` (`[0x80008ff0..0x80008ff7]`) with `tdata2 = 0x80008ff4` → **does NOT fire**.
  - `ld` / `sd` at `0x80008ffc` (`[0x80008ffc..0x80009003]`) with `tdata2 = 0x80009000` → **fires Breakpoint** (`mcause = 3`, `mtval = 0x80009000`), while `tdata2 = 0x80009002` (another byte of the same tail) → **does NOT fire**.
- **Deterministic DiffTest ABORT**: Bundled NEMU (`ready-to-run/riscv64-nemu-interpreter-so`, `src/isa/riscv64/instr/rvi/ldst_trig.h:4-20`) compares `mcontrol6` only against the architectural effective address (`*dsrc1 + imm`), matching XiangShan's `MemTrigger` contract for non-split accesses (and consistent with PR #7003's direction for `kunminghu-v2`). Thus every cross-16B scalar load or store whose 16-byte split boundary hits `tdata2` (under `match=EQ` or `match=GE`) causes an immediate **DiffTest ABORT** (`mcause = 3`, `mtval = tail_addr` on XiangShan vs no trap on NEMU).

### Empirical Matrix on `kunminghu-v3` (Bare Mode, M-mode `mstatus.MIE=1`, `mcontrol6` `action=0`, `size=0`, `select=0`)

| Case | Instruction & Range | `match` | `tdata2` | XiangShan V3 (`--no-diff`) | V3 + NEMU (`--diff`) |
|---|---|---|---|---|---|
| Control 1 (`c1`/`e1`) | `ld` / `sd` `[0x80008ffc..0x80009003]` | `EQ` | `0x80008ffc` (base EA) | Breakpoint (`mtval=0x80008ffc`) | **PASS** |
| Control 2 (`c4`) | `ld` `[0x80008ff4..0x80008ffb]` (same 16B) | `EQ` | `0x80008ff8` | No trap (`pc=0x80000124`) | **PASS** |
| Control 3 (`c5`) | `ld` `[0x80008ff0..0x80008ff7]` (aligned 8B) | `EQ` | `0x80008ff4` | No trap | **PASS** |
| Control 4 (`c6`) | `ld` `[0x80008ffc..0x80009003]` (non-boundary byte) | `EQ` | `0x80009002` | No trap | **PASS** |
| **Bug 1 (`c2`)** | `ld` `[0x80008ffc..0x80009003]` (cross-4K/16B) | `EQ` | `0x80009000` (tail addr) | **Breakpoint (`mcause=3, mtval=0x80009000`)** | **DIFF ABORT** |
| **Bug 2 (`c3`)** | `ld` `[0x80008fec..0x80008ff3]` (same-page cross-16B) | `EQ` | `0x80008ff0` (tail addr) | **Breakpoint (`mcause=3, mtval=0x80008ff0`)** | **DIFF ABORT** |
| **Bug 3 (`c8`)** | `sd` `[0x80008ffc..0x80009003]` (cross-4K/16B) | `EQ` | `0x80009000` (tail addr) | **Breakpoint (`mcause=3, mtval=0x80009000`)** | **DIFF ABORT** |
| **Bug 4 (`c9`)** | `sd` `[0x80008fec..0x80008ff3]` (same-page cross-16B) | `EQ` | `0x80008ff0` (tail addr) | **Breakpoint (`mcause=3, mtval=0x80008ff0`)** | **DIFF ABORT** |
| **Bug 5 (`e4`/`e5`)** | `ld` / `sd` `[0x80008fec..0x80008ff3]` | `GE` | `0x80008ff0` (tail addr) | **Breakpoint (`mcause=3, mtval=0x80008ff0`)** | **DIFF ABORT** |

*(All failing cases reproduced 5/5 deterministically under both `--no-diff` and `--diff`.)*

### Expected behavior

Consistent with XiangShan's scalar `MemTrigger` design (compare architectural EA only — the lowest virtual address of the access, permitted by RISC-V `Sdtrig` 1.0 `mcontrol6.select=0`), PR #7003 on `kunminghu-v2`, and NEMU's `rvi/ldst_trig.h`, scalar `unalignTail` sub-requests should **not** independently evaluate `MemTrigger` against the internal 16-byte split boundary address:

- In `NewLoadUnit.scala:656`:
  ```scala
  val triggerAction = Mux(noQuery || (accessType.isScalar() && isUnalignTail), TriggerAction.None, loadTrigger.io.toLoadStore.triggerAction)
  ```
- In `NewStoreUnit.scala:371`:
  ```scala
  val triggerAction = Mux(isScalar && isUnalignTail, TriggerAction.None, storeTrigger.io.toLoadStore.triggerAction)
  ```

*(Alternatively, if XiangShan intentionally wishes scalar `mcontrol6` triggers to match all accessed bytes `[EA, EA + size - 1]` as recommended in RISC-V `Sdtrig` 1.0, then both aligned/same-16B accesses in `MemTrigger` and NEMU's `rvi/ldst_trig.h` would need range/byte-mask matching — either way, firing exclusively on the internal 16-byte bank boundary `((EA >> 4) + 1) << 4` is a microarchitectural leak.)*

### Environment

- Hardware
  - Memory (GB): 121Gi total
  - Storage (GB): 1007G total
- Software
  - Operating system: Ubuntu 24.04.5 LTS (Linux `7.0.0-28-generic` x86_64)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - java version: `openjdk version "17.0.21.0.3" 2026-10-24`
  - mill version: `0.12.17`
  - verilator version: `Verilator 5.055 devel rev v5.054-573-g822dc1e5a (mod)`
- Repo
  - XiangShan commit id: `206f5c4dfee1c3b14eae5285952a686af4b2d1ef` (`kunminghu-v3`; verified `NewLoadUnit.scala:646-685` and `NewStoreUnit.scala:359-386` are identical on latest upstream `kunminghu-v3` HEAD `015c647a026c519a437c7c20937458a62647c5a0`)
  - Bundled NEMU ref (`ready-to-run/riscv64-nemu-interpreter-so` SHA-256 `dda75984fa4ad0116b9e8bc7f012c7fe98ec1383449f91f2f3e15f71de2967ff`, verified `src/isa/riscv64/instr/rvi/ldst_trig.h` identical on `OpenXiangShan/NEMU` `master` HEAD `940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401`)

### To Reproduce

### 1. Minimal Bare-Metal Reproducer (Zero Paging, M-mode)

```asm
.section .text.init
.globl _start
_start:
    la      t0, trap_handler         # 0x80000200
    csrw    mtvec, t0
    csrsi   mstatus, 8               # mstatus.MIE = 1 (enable M-mode action=0 triggers)

    csrwi   tselect, 0
    li      t0, 0x80008ff0           # 16-byte boundary inside [0x80008fec..0x80008ff3]
    csrw    tdata2, t0
    li      t0, 0x600000000180005b   # mcontrol6: match=0(EQ), size=0, action=0(BP), vs/vu/m/s/u=1, load=1, store=1
    csrw    tdata1, t0

    li      s0, 0x80008fec           # same-page cross-16B address (also fails for 0x80008ffc / tdata2=0x80009000)
    li      s1, 0x1122334455667788
    li      a0, 0
    ld      s1, 0(s0)                # (or `sd s1, 0(s0)` for NewStoreUnit)

    # Trailing instructions so DiffTest commits cleanly
    .rept 20
    addi    a1, a1, 1
    .endr
    .word   0x0000006b               # main_end (0x80000124): expected exit when no trigger fires

.org 0x200
trap_handler:
    csrr    a0, mcause               # observed: 3 (Breakpoint)
    csrr    a2, mtval                # observed: 0x80008ff0 (unalignTail vaddr)
    .word   0x0000006b               # trap_end (0x80000208): reached ONLY when trigger fires
```

### 2. Self-Contained Python Generator & Run Commands

```bash
# Build emu on kunminghu-v3
make emu CONFIG=MinimalConfig EMU_THREADS=4 -j$(nproc)

# Run load PoC standalone (--no-diff) -> traps to 0x80000208 (instead of main_end 0x80000124):
./build/emu -i repro_v3_ld_cross16b.bin -F preset_flash.bin -C 50000 --no-diff
# Observed: Core 0: HIT GOOD TRAP at pc = 0x80000208   (trapped into trap_handler!)

# Run load PoC with DiffTest (--diff):
./build/emu -i repro_v3_ld_cross16b.bin -F preset_flash.bin -C 50000 \
    --diff ready-to-run/riscv64-nemu-interpreter-so
# Observed:
#   s1 different      ... right = 0x0000000000000000, wrong = 0x1122334455667788
#   mstatus different ... right = 0x0000000a00000008, wrong = 0x0000040a00001880
#   mepc different    ... right = 0x0000000000000000, wrong = 0x00000000800000d0
#   mtval different   ... right = 0x0000000000000000, wrong = 0x0000000080008ff0
#   mcause different  ... right = 0x0000000000000000, wrong = 0x0000000000000003
#   Core 0: ABORT

# Control (same-16B misaligned ld at 0x80008ff4, tdata2=0x80008ff8):
./build/emu -i repro_v3_ld_same16b_ctrl.bin -F preset_flash.bin -C 50000 --no-diff
# Observed: Core 0: HIT GOOD TRAP at pc = 0x80000124   (did NOT trap; also PASS under --diff)
```

*(Same behavior for `repro_v3_sd_cross16b.bin` exercising `NewStoreUnit`: `--no-diff` traps to `pc = 0x80000208`, `--diff` ABORTs with `mcause = 3`, `mtval = 0x80008ff0`.)*

[repro_v3_sd_cross16b.zip](https://github.com/user-attachments/files/36950323/repro_v3_sd_cross16b.zip)

### Additional context

_No response_
