### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

`FrontendTrigger` matches `mcontrol6` execute triggers with `TriggerCmpConsecutive`:

- [`FrontendTrigger.scala#L69-L76`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala#L69-L76)
- [`Trigger.scala#L255-L315`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/fu/util/Trigger.scala#L255-L315)

With `IBufferEnqueueWidth = 36`, `highPos = log2Up(36) + 1 = 7` (128-byte chunks). `TriggerCmpConsecutive` compares only bits `[6:0]` of each `pcVec(i)` against `tdata2`, takes `highPC = pcVec(0)(VAddrBits - 1, 7)` and `highPC1 = highPC + 1.U`, sets `carry(i) = pcVec(i)(7) =/= pcVec(0)(7)`, and effectively evaluates slot `i` at `{carry(i) ? highPC1 : highPC, pcVec(i)(6, 0)}`. This requires every valid entry of `pcVec` to lie in `pcVec(0)`'s 128-byte chunk (`highPC`) or the next one (`highPC + 1`).

However, `Ifu` feeds `frontendTrigger.io.pc` with `s2_alignedInstrPcVec` ([`Ifu.scala#L524-L526`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L524-L526)), which violates that invariant:

1. **Shifted IBuffer alignment + carried-over half RVI (`highPC - 1` mapped to `highPC + 1`, +256-byte error)**:
   - `s1_baseAlignedInstrVec = align(s1_instrVec, s1_alignShiftInstrNum)` ([`Ifu.scala#L283-L286`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L283-L286), [`ifu/Helpers.scala#L197-L209`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/frontend/ifu/Helpers.scala#L197-L209)) zero-pads slots `0 .. shift-1` whenever `s1_alignShiftInstrNum = prevIBufEnqPtr.value(1, 0)` is `1, 2, or 3`, leaving `pcVec(0) = s1_fetchBlock(0).startVAddr` (e.g. `page + 0x80` or `page + 0x1000`).
   - Slot `k = s1_alignShiftInstrNum` is then overwritten with `s1_prevEndHalfRviInfo.bits.pc` ([`Ifu.scala#L335-L342`](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L335-L342)), e.g. `page + 0x7e` or `page + 0x0ffe` — 2 bytes *below* `pcVec(0)`, in chunk `highPC - 1`.
   - Because `pcVec(k)(7) =/= pcVec(0)(7)`, `carry(k)` asserts and `TriggerCmpConsecutive` substitutes `highPC + 1` instead of `highPC - 1`, comparing the instruction as **`pc + 256`** (`page + 0x17e` instead of `page + 0x7e`).
2. **Multi-block / cross-chunk fetch vectors**: `s2_alignedInstrPcVec` combines up to two fetch blocks (`fetchBlock(0)` and `fetchBlock(1)`) plus `prevEndHalfRviInfo`, so slots in the same vector can also span outside `{highPC, highPC + 1}` (including `highPC + 2`, where `bit 7` matches `pcVec(0)(7)` so `carry = 0` maps the slot 256 bytes *backwards*, or non-contiguous `fetchBlock(1)` targets).

#### Observations

1. **Standalone `FrontendTrigger` unit check (`tb_ft.sv`)** at `dde6d7c99e3a` (`pc[0] = 0x8000_0080`, `pc[1] = 0x8000_007e`):
   - `EQ 0x8000_007e`: `ORIG` -> `0xf` (`None`, **missed**); `FIX` -> `0x0` (fires).
   - `EQ 0x8000_017e` (+256 B): `ORIG` -> `0x0` (**false hit on `0x8000_007e`**); `FIX` -> `0xf`.
   - `GE 0x8000_0100`: `ORIG` -> `0x0` (**false hit on `0x8000_007e`**); `FIX` -> `0xf`.

2. **Full-core `XSTop` Test 1 (`xp3gen.py`)**: S-mode enters `page + s` for `s = 0, 2, …, 0x7c` (63 cases; `c.addi` padding, 32-bit `addi` at `0x7e` crossing `0x80`, `c.addi` padding, 32-bit `addi` at `0xfe` crossing `0x100`, `ecall`), with one `mcontrol6` execute trigger in slot 0 (`S+U`, `action = 0`):
   - `eq7e` (`EQ` at `page + 0x7e`): Spike fires in all 63/63 cases; `XSTop` **misses the breakpoint in 24 of 63 cases** (the 3/4 of alignments where `s1_alignShiftInstrNum != 0`).
   - `eqfe` (`EQ` at `page + 0xfe`): `XSTop` **misses in 24 of 63 cases**.
   - `ge100` (`GE` at `page + 0x100`): in 24 of 63 cases `XSTop` **falsely fires at `page + 0x7e`** (below `tdata2`).

3. **Full-core `XSTop` Test 2 (`xpscan.py 0xffe` / `xpgen.py 0xffe`)**: `c.addi` at `page + 0xffc`, 32-bit `addi` at `xpc = page + 0xffe` (crosses page boundary), followed by 64 × 32-bit `addi` and `ecall`:

| Trigger (`tdata2`) | `Spike` | `XSTop` (`orig`) | `XSTop` (per-slot PC `fix`) |
|---|---|---|---|
| `EQ xpc` | fires at `xpc` | **no breakpoint** | fires at `xpc` |
| `EQ xpc + 128` | fires at `xpc + 128` | **no breakpoint** | fires at `xpc + 128` |
| `EQ xpc + 256` | fires at `xpc + 256` | **fires at `xpc`** | fires at `xpc + 256` |
| `EQ xpc + 384` | no breakpoint (not executed) | **fires at `xpc + 128`** | no breakpoint |
| `EQ xpc + 512` | no breakpoint (not executed) | **fires at `xpc + 256`** | no breakpoint |
| `GE xpc + d` (`d = 4 … 200`) | fires at `xpc + d` | **fires at `xpc`** for every `d` | fires at `xpc + d` |

### Expected behavior

Each slot in `FrontendTrigger` must compare `tdata2` against that instruction's own PC: `EQ` triggers on executed instructions must fire at `tdata2`, and `EQ`/`GE`/`LT` triggers must not fire on instructions whose PC does not satisfy the match condition.

### Environment

- Software: Ubuntu 22.04.5 LTS, gcc 11.4.0, OpenJDK 21, Verilator 5, `riscv64-unknown-elf-gcc` 10.2.0, Spike 1.1.1-dev
- Repo:
  - Standalone `FrontendTrigger` verification (`tb_ft.sv`): matches `dde6d7c99e3ae8eb03349b02d345090bc9079923` (`kunminghu-v3` HEAD, `DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `120f25407b34454154b8ef8a5605784ceac908b0` (`FrontendTrigger.scala`, `Trigger.scala`, and `ifu/Helpers.scala` have zero changes through `dde6d7c99e3a`, and `Ifu.scala` differs only in `TopDownPipeline` counters)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core runs use our own Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store signature monitors, and an unused ECC injection hook left disabled).
  - Full-core `fix` check wraps `FrontendTrigger.sv` (`mkfix_ft.py`) so each of the 36 slots is compared against its own `io_pc_k`.

### To Reproduce

Reproducer files (`xp3gen.py`, `xpscan.py`, `xpgen.py`, `link.ld`, `tb_ft.sv`, `mkfix_ft.py`, `xstop_runs.log`, and `frontend-trigger-per-slot-pc.patch`): https://gist.github.com/fireceW/2355ad376eda633fe70e49065629ff78

Generate and build the bare-metal programs:

```sh
# (use -march=rv64gc_zicsr on GCC >= 12)
python3 xp3gen.py eq7e > xp3_eq7e.S
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static \
  -T link.ld xp3_eq7e.S -o xp3_eq7e.elf
riscv64-unknown-elf-objcopy -O binary xp3_eq7e.elf xp3_eq7e.bin

python3 xpscan.py 0xffe > xpscan_0xffe.S
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static \
  -T link.ld xpscan_0xffe.S -o xpscan_0xffe.elf
riscv64-unknown-elf-objcopy -O binary xpscan_0xffe.elf xpscan_0xffe.bin
```

Run `tb_ft.sv` against `FrontendTrigger` or run the `.bin`/`.elf` binaries on `XSTop` and `Spike` (`+signature=... +signature-granularity=8`); full side-by-side signature logs are in `xstop_runs.log`.

### Additional context

- Related items with distinct causes: #4320 (closed, `LT` comparison formula in `TriggerCmpConsecutive`) and open PR #7138 (widening `VAddrBits` to `XLEN` in `TriggerCmp` / `TriggerCmpConsecutive`; `#7138` still computes `highPC`/`highPC1` from `pcVec(0)`).
- Comparing each slot with `TriggerCmp` removes the `pcVec(0)` assumption:

```diff
diff --git a/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala b/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
--- a/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
@@ -67,13 +67,11 @@ class FrontendTrigger(implicit p: Parameters) extends IfuModule with SdtrigExt {
   private val triggerCanRaiseBpExp = io.frontendTrigger.triggerCanRaiseBpExp
   // val triggerHitVec = Wire(Vec(FetchBlockInstNum, Vec(TriggerNum, Bool())))
   private val triggerHitVec = (0 until TriggerNum).map { j =>
-    TriggerCmpConsecutive(
-      VecInit(io.pc.map(_.toUInt)),
-      tdataVec(j).tdata2,
-      tdataVec(j).matchType,
-      triggerEnableVec(j)
-    ).map(hit => hit && !tdataVec(j).select && !debugMode)
+    io.pc.map(pc =>
+      TriggerCmp(pc.toUInt, tdataVec(j).tdata2, tdataVec(j).matchType, triggerEnableVec(j)) &&
+        !tdataVec(j).select && !debugMode
+    )
   }.transpose
```
