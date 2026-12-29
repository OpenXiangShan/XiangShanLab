### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

When a multi-uop vector load (e.g., `vle64.v` with `e64, m2, vl = 4`, which splits into two uops sharing a single ROB slot per `Rename.scala:504`) encounters faults on multiple uops, `Rob` and `ExceptionGen` overwrite an earlier element's fault cause with a later-arriving higher element's fault cause:

1. **Writeback metadata hardwired to zero in `Rob.scala:1253-1264`:**
   - Every writeback input into `excpGen.in.wb` hardwires `vstartEn := false.B`, `vstart := 0.U`, `vuopIdx := 0.U`, and `isVecLoad := false.B` (with `// Todo[Vector]: support vector ls exception`; enqueue inputs at `Rob.scala:1214-1217` similarly hardwire these fields).
2. **Unconditional same-slot overwrite in `ExceptionGen.scala:123, 133-142`:**
   - Because `current.vstartEn` is permanently `false.B`, the update predicate `val isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn` evaluates to **`true.B` on every same-slot writeback**.
   - Consequently, when uop 0 (elements 0–1) writes back an earlier fault (`EX_LAF`, `mcause = 5`) and uop 1 (elements 2–3) writes back a later fault (`EX_LPF`, `mcause = 13`) for the same `robIdx`, `ExceptionGen` unconditionally replaces `current.excpVec` with uop 1's fault (`EX_LPF`).
   - Additionally, for simultaneous same-slot faults across load writeback ports, `ExceptionGen.getOldest` (`ExceptionGen.scala:55`) compares hardwired zero `vuopIdx` values and selects by port position rather than element order.
3. **Misreported `mcause` and suppressed `vstart` update (`Rob.scala:664, 704-705`):**
   - When the ROB head commits the trap, it forwards the overwritten `current.excpVec` (`EX_LPF`, `mcause = 13`) to the CSR trap path while leaving `vstart = 0` (`out.csr.vstart.valid` gated by `excpState.bits.vstartEn == false`).

In our full-core bare-metal reproducer (`poc/poc.S`):
- **Control**: `vle64.v` (`e64, m2, vl=4`) at `VA_CTRL_LAF + 0xFF0` where uop 0 (elements 0–1) hits a PMP-denied page (`EX_LAF = 5`) and uop 1 (elements 2–3) hits a valid mapped page (`VA_CTRL_OK`). Traps cleanly with **`mcause = 5` (`EX_LAF`)**, confirming element 0 raises `EX_LAF`.
- **Witness**: `vle64.v` (`e64, m2, vl=4`) at `VA_WIT_LAF + 0xFF0` where uop 0 (elements 0–1) hits an L1-DTLB-warm PMP-denied page (`EX_LAF = 5`, fast writeback) and uop 1 (elements 2–3) misses L1/L2 TLB into an unmapped page `VA_WIT_LPF` (`EX_LPF = 13`, slow PTW writeback 22 cycles later), behind four dependent `divu` instructions holding the ROB head. Even though element 0 faulted with `EX_LAF (5)`, **`ExceptionGen.current` on `robIdx = (0, 150, 1)` flips from `e5 = 1, e13 = 0` at cycle 9590 to `e5 = 0, e13 = 1` at cycle 9612 (`vstartEn = 0`), and the core architecturally traps with `mcause = 13` (`EX_LPF`) and `vstart = 0`!**

Verbatim observed output from running `./poc/run_poc.sh` on `./build/emu --no-diff -C 30000 -b 9400 -e 10200 --dump-wave`:

```text
BUG-24 CTRL traps=1 mcause=5 mepc=0x00000000800001f4
BUG-24 WIT  traps=1 mcause=13 mepc=0x0000000080000274 vstart=0 win=9580..9803
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000488
Core-0 instrCnt = 2,005, cycleCnt = 20,453, IPC = 0.098030

=== [FST MONITOR] Rob.excpGen Same-Slot Vector Fault Overwrite ===
  [WITNESS] SAME robIdx=(0, 150, 1): EX_LAF(5) latched at cyc=9590 (vstartEn=0) -> OVERWRITTEN to EX_LPF(13) at cyc=9612 (vstartEn=0, delta=+22 cyc)!
    Cyc   | s1_out (robIdx, e5, e13)         | ExceptionGen.current (valid, robIdx, e5, e13, vstartEn) | flushOut
    ------+----------------------------------+---------------------------------------------------------+---------
     9588 | v=0                              | v=0 r=(0,136,1) e5=0 e13=0 vstartEn=0                  | 0
     9589 | v=1 r=(0,150,1) e5=1 e13=0       | v=0 r=(0,136,1) e5=0 e13=0 vstartEn=0                  | 0
     9590 | v=0                              | v=1 r=(0,150,1) e5=1 e13=0 vstartEn=0                  | 0
     9591 | v=0                              | v=1 r=(0,150,1) e5=1 e13=0 vstartEn=0                  | 0
     9592 | v=0                              | v=1 r=(0,150,1) e5=1 e13=0 vstartEn=0                  | 0
    ...
     9610 | v=0                              | v=1 r=(0,150,1) e5=1 e13=0 vstartEn=0                  | 0
     9611 | v=1 r=(0,150,1) e5=0 e13=1       | v=1 r=(0,150,1) e5=1 e13=0 vstartEn=0                  | 0
     9612 | v=0                              | v=1 r=(0,150,1) e5=0 e13=1 vstartEn=0                  | 0
     9613 | v=0                              | v=1 r=(0,150,1) e5=0 e13=1 vstartEn=0                  | 0
     9614 | v=0                              | v=1 r=(0,150,1) e5=0 e13=1 vstartEn=0                  | 0
     9615 | v=0                              | v=1 r=(0,150,1) e5=0 e13=1 vstartEn=0                  | 0

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
fst_same_slot_laf_to_lpf_overwrite = true
BUG_REPRODUCED=true
```

### Expected behavior

Per the RISC-V Vector 1.0 Specification (precise vector exceptions / `vstart` restart semantics) and the RISC-V Privileged Specification (`mcause` identifies the event causing the trap):
- Because element 0 itself has an unresolved Load Access Fault (`EX_LAF`, `mcause = 5`), reporting a later element's Load Page Fault (`EX_LPF`, `mcause = 13`) with `vstart = 0` violates precise restart and `mcause`/`vstart` consistency (an OS handler inspecting `mcause = 13` and `vstart = 0` sees an inconsistency with element 0's valid mapped, PMP-denied page).
- In the witness above, the core must preserve uop 0's `EX_LAF` (`mcause = 5`) and must not allow uop 1's later-arriving `EX_LPF` (`mcause = 13`) to overwrite it.

Expected (fixed) invariant predicates:

```text
// Witness (uop 0 = elem 0 EX_LAF, uop 1 = elem 2 EX_LPF):
(elem0_fault == EX_LAF && elem2_fault == EX_LPF) -> (mcause == 5 && vstart == 0)

// Same-slot ExceptionGen update must compare real element index (vstart) when vstartEn == true:
(currentValid && same_slot && current.vstartEn && s1_out.vstart >= current.vstart) -> !isVecUpdate
```

### Environment

- Branch: `kunminghu-v3`
- XiangShan HEAD: `015c647a026c519a437c7c20937458a62647c5a0`
- Emulator configuration: `top.DefaultConfig` (`NUM_CORES=1`, `HasVPU = true`, LDU0–2).

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36933603/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly reproducer (`_start` at `0x80000000`) configuring Sv39 + PMP and testing the Control (`uop 0 = EX_LAF`, `uop 1 = valid` -> `mcause = 5`) and Witness (`uop 0 = warm-DTLB EX_LAF`, `uop 1 = cold-DTLB EX_LPF` behind `4 x divu` -> overwrites to `mcause = 13`).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_bug24.py` — `pywellen` FST waveform monitor confirming `Rob.excpGen.current` flips from `e5=1, e13=0` to `e5=0, e13=1` on the exact same `robIdx` with `current_vstartEn == 0`.
4. `poc/run_poc.sh` — One-shot build, run, architectural + FST verification, and temporary `.fst` cleanup script.
5. `poc/reproduced.log` — Verbatim output captured from running `./run_poc.sh` on this machine.

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`src/main/scala/xiangshan/backend/rob/Rob.scala:1253-1264`** (hardwires `vstartEn = false.B`, `vstart = 0.U`, `vuopIdx = 0.U`, `isVecLoad = false.B` on all `excpGen.in.wb` inputs):
```scala
    exc_wb.bits.vstartEn := false.B // Todo[Vector]: support vector ls exception
    exc_wb.bits.vstart := 0.U // Todo[Vector]: support vector ls exception
    exc_wb.bits.vuopIdx :=  0.U // Todo[Vector]: support vector ls exception
    exc_wb.bits.isVecLoad := false.B // Todo[Vector]: support vector ls exception
```

2. **`src/main/scala/xiangshan/backend/rob/ExceptionGen.scala:123, 132-146`** (`!current.vstartEn` makes `isVecUpdate` permanently `true.B` on same-slot writebacks):
```scala
  val isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn
  ...
      }.elsewhen (current.robIdx.isSameSlot(s1_out_bits.robIdx)) {
        current.excpVec := ExceptSparseVec.mux2(isVecUpdate, s1_out_bits.excpVec, current.excpVec)
        current.hasExcp := Mux(isVecUpdate, s1_out_bits.hasExcp, current.hasExcp)
        ...
        current.vstart    := Mux(isVecUpdate, s1_out_bits.vstart,     current.vstart)
        current.vstartEn  := Mux(isVecUpdate, s1_out_bits.vstartEn,   current.vstartEn)
```

*(Note per independent review: `NewStoreUnit.scala:823` suppresses ordinary vector STA writebacks and `Exu.scala:499` clears vector load trigger metadata upstream, so this report specifically establishes the confirmed vector-load writeback overwrite and `mcause`/`vstart` mismatch.)*

#### Recommended RTL fix

Carry the real faulting element index (`vstart`), valid vector-fault flag (`vstartEn`), `vuopIdx`, `isVecLoad`, and vector recovery metadata through the vector load writeback path into `Rob.excpGen.in.wb`. Select same-slot faults strictly by architectural element order across both simultaneous writeback ports (`getOldest`) and subsequent cycles (`isVecUpdate`), updating cause, `vstart`, and recovery metadata atomically as a single record while keeping scalar and enqueue handling separate.
