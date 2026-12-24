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

On `VFEX1`, `Vfdiv` (`VFDivWrapper`) shares a single writeback port (`Mux1H`) with fixed-latency vector FUs (`Vialu`, `Vfmac`) as well as `Vidiv`.

In `src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala:85-89`, because `VectorFloatDivider` does not expose its completion latency in advance, `VFDivWrapper` asserts `outFuLat.valid := divInFire` with the maximum 5-bit value `31.U`:

```scala
// src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala:85-89
// The divider has no latency output. Reserve the non-fixed-latency WB
// entry conservatively when the request is accepted; the result wakeup
// below releases dependent vector operations at the actual completion.
outFuLat.valid := divInFire
outFuLat.bits := ((1 << WbFuBusyTable.NonFixedLatencyWidth) - 1).U
```

However, in `src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala:68-85`, `fromNonFixedLatFu.valid` is interpreted as an **exact** known latency (as produced by `VIDiv.scala:54-55`): it sets only a **single** one-hot bit at offset `31` (`UIntToOH(31.U, nonFixedLatTableSize)`) and **immediately clears `ctrlBlockNext.normalFuBlock := false.B`**:

```scala
// src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala:68-85
nonFixedLatFuPortIndices.foreach { regfilePortIdx =>
  val busyTableShift = nonFixedLatFuBusyTable(regfilePortIdx) >> 1.U
  val inSet = Mux(
    in.fromNonFixedLatFu(regfilePortIdx).valid,
    UIntToOH(in.fromNonFixedLatFu(regfilePortIdx).bits, nonFixedLatTableSize),
    0.U(nonFixedLatTableSize.W)
  )
  nonFixedLatFuBusyTableNext(regfilePortIdx) := busyTableShift | inSet

  val nextNormalFuBlock = Mux(
    in.fromIssueQueueNonFixedLatFu(regfilePortIdx),
    true.B,
    Mux(in.fromNonFixedLatFu(regfilePortIdx).valid, false.B, ctrlBlock(regfilePortIdx).normalFuBlock)
  )
  ctrlBlockNext(regfilePortIdx).normalFuBlock := nextNormalFuBlock
  ctrlBlockNext(regfilePortIdx).nonFixedLatFuBlock :=
    nextNormalFuBlock || nonFixedLatFuBusyTableNext(regfilePortIdx)(nonFixedLatTableSize - 1, exLatency).orR
}
```

As a result, setting `outFuLat.bits := 31.U` on `divInFire` does the **opposite** of conservatively reserving the writeback port:
1. It only marks cycle `t + 31` busy in `nonFixedLatFuBusyTable`, leaving cycles `t + 1 .. t + 30` completely unreserved (`0`).
2. It clears `normalFuBlock` immediately, allowing fixed-latency FUs (`Vfmac` / `Vialu`) to issue freely onto `VFEX1` while `vfdiv` is still executing.
3. Because `VectorFloatDivider` completes in `L < 31` cycles (e.g., standard `e32, m1` unmasked `vfdiv.vv`), a subsequent `vfadd.vv` issued to `VFEX1` finishes on the **exact same cycle** as `vfdiv.vv`.
4. Both `_Vfdiv_out_ex_0_valid` and `_Vfmac_out_ex_*_valid` assert simultaneously in `src/main/scala/xiangshan/backend/vector/Exu.scala:203-209`:

```scala
// src/main/scala/xiangshan/backend/vector/Exu.scala:203-209
val fuOutValidOH: Seq[Bool] = fus.flatMap(_.out.ex.map(_.valid))
val simultaneousOutCnt = PopCount(fuOutValidOH)

assert(
  simultaneousOutCnt <= 1.U,
  s"${param.name} produced multiple Exu outputs in one cycle"
)
```

This trips the assertion in simulation and causes a `Mux1H` writeback bus collision (`out.uop.bits := Mux1H(...)` at `Exu.scala:212`) on real hardware.


### Expected behavior

While an in-flight `Vfdiv` operation has not yet reported its exact completion cycle (or until it completes/flushes), `VFEX1` must prevent fixed-latency FUs sharing the same writeback port from writing back on the same cycle as `Vfdiv`, so `simultaneousOutCnt <= 1.U` always holds and no writeback collision occurs.

### Environment

- **XiangShan branch / commit id**: `kunminghu-v3` @ `206f5c4dfee1c3b14eae5285952a686af4b2d1ef` (verified all cited files are byte-identical on upstream HEAD `1b10e2b03539c004eadbf8e69a580e8c5169ddd9`)
- **difftest submodule commit id**: `ffc83021e3b3ea18139b93717468c96689ff1ff2`
- **NEMU reference**: Bundled `ready-to-run/riscv64-nemu-interpreter-so` (SHA-256: `dda75984fa4ad0116b9e8bc7f012c7fe98ec1383449f91f2f3e15f71de2967ff`) — *not required; reproduces standalone with `--no-diff`*
- **Config / Build command**: `DefaultConfig` (`NUM_CORES=1`, `EMU_THREADS=8`, `NO_ZSTD_COMPRESSION=1`, `make emu EMU_THREADS=8 NO_ZSTD_COMPRESSION=1`)
- **Simulator / Toolchain**:
  - Verilator: `Verilator 5.055 devel rev v5.054-573-g822dc1e5a (mod)`
  - Host C++ compiler: `g++ (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - Mill / JDK: `mill 0.12.17`, `OpenJDK 17.0.21.0.3`
- **OS / Kernel**: `Ubuntu 24.04.5 LTS`, Linux `7.0.0-28-generic` (`x86_64`)
- **Reproducibility**: 5/5 deterministic standalone (`--no-diff`).

### To Reproduce

### Minimal standalone bare-metal PoC

Reproduces standalone (`--no-diff`, no NEMU required) in ~8,388 cycles, 5/5 deterministic:

```bash
./build/emu -i poc_bugA_vfex1_multi_wb.bin -F preset_flash.bin -C 15000 --no-diff
```

Python generator for `poc_bugA_vfex1_multi_wb.bin`:
```python
import struct

def enc_i(imm, rs1, f3, rd, op): return ((imm & 0xfff) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 0x7f)
def enc_u(imm20, rd, op): return ((imm20 & 0xfffff) << 12) | ((rd & 31) << 7) | (op & 0x7f)
def enc_vsetivli(uimm, vtypei, rd=0): return (3 << 30) | ((vtypei & 0x3ff) << 20) | ((uimm & 0x1f) << 15) | (7 << 12) | ((rd & 31) << 7) | 0x57
def enc_vop(f6, vm, vs2, vs1, f3, vd): return ((f6 & 0x3f) << 26) | ((vm & 1) << 25) | ((vs2 & 31) << 20) | ((vs1 & 31) << 15) | ((f3 & 7) << 12) | ((vd & 31) << 7) | 0x57
def enc_vle(width_f3, vd, rs1, vm=1): return (vm << 25) | ((rs1 & 31) << 15) | ((width_f3 & 7) << 12) | ((vd & 31) << 7) | 0x07

words = [
    # Enable FS=Dirty | VS=Dirty, clear fcsr/vcsr/vstart
    enc_u(0x7, 1, 0x37),           # lui      x1, 7
    enc_i(-0xa00, 1, 0, 1, 0x13),  # addi     x1, x1, -0xa00       (0x6600)
    enc_i(0x300, 1, 2, 0, 0x73),   # csrs     mstatus, x1
    enc_i(0x003, 0, 1, 0, 0x73),   # csrw     fcsr, x0
    enc_i(0x00f, 0, 1, 0, 0x73),   # csrw     vcsr, x0
    enc_i(0x008, 0, 1, 0, 0x73),   # csrw     vstart, x0
    # Initialize v0..v23 with 1.0f from 0x80000800
    enc_u(0, 3, 0x17),             # auipc    x3, 0
    enc_i(0x7e8, 3, 0, 3, 0x13),   # addi     x3, x3, 0x7e8        (0x80000800)
    enc_vsetivli(16, 0x01b, 0),    # vsetivli x0, 16, e64, m8, tu, mu
    enc_vle(7, 0, 3),              # vle64.v  v0, (x3)
    enc_vle(7, 8, 3),              # vle64.v  v8, (x3)
    enc_vle(7, 16, 3),             # vle64.v  v16, (x3)
    # Trigger: vfdiv.vv on VFEX1 + vmv8r.v occupying VFEX0 + 5x vfadd.vv routed to VFEX1
    enc_vsetivli(4, 0x10, 0),      # vsetivli x0, 4, e32, m1, tu, mu
    enc_vop(0x20, 1, 2, 1, 1, 5),  # vfdiv.vv v5, v2, v1
    enc_vop(0x27, 1, 8, 7, 3, 16), # vmv8r.v  v16, v8
    enc_vop(0x00, 1, 4, 3, 1, 6),  # vfadd.vv v6, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 7),  # vfadd.vv v7, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 8),  # vfadd.vv v8, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 9),  # vfadd.vv v9, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 10), # vfadd.vv v10, v4, v3
    0x0000006b,                    # nemu_trap
]

buf = bytearray(0x1000)
for i, w in enumerate(words):
    struct.pack_into("<I", buf, i * 4, w)
for off in range(0, 512, 8):
    struct.pack_into("<Q", buf, 0x800 + off, 0x3f8000003f800000) # 1.0f
open("poc_bugA_vfex1_multi_wb.bin", "wb").write(buf)
```

### Observed output
```text
Assertion failed: VFEX1 produced multiple Exu outputs in one cycle
Assertion failed at .../build/rtl/VFEX1.sv:787.
Core 0: ABORT at pc = ...
Core-0 instrCnt = 17, cycleCnt = 8388, IPC = 0.002027
```

[poc_bugA_vfex1_multi_wb.zip](https://github.com/user-attachments/files/36788122/poc_bugA_vfex1_multi_wb.zip)

### Additional context

Two clean directions matching `WbFuBusyTable` / `VIDiv` semantics:

1. **Report true remaining latency (preferred, matching `VIDiv.scala:54-55`):** Have `VectorFloatDivider` / `VFDivWrapper` assert `outFuLat.valid` only when the exact remaining cycles to `divResultValid` is known (e.g., at `N >= maxFixedExLatency` cycles before completion, or from the divider's known iteration/early-exit latency), keeping `normalFuBlock = true.B` until then.
2. **Or keep `normalFuBlock` asserted until completion/flush:** If `VectorFloatDivider` cannot expose remaining latency ahead of completion, do not assert `outFuLat.valid` on `divInFire` with `31.U`; instead release `normalFuBlock` (and `nonFixedLatFuBlock`) only when `divResultValid` or `divFlush` occurs (or wait until `exLatency` cycles before result valid before releasing normal FUs).
