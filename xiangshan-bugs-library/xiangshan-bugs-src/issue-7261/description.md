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

In `NewCSR`, `sstateen0` (`0x10c`) masks `regOut` on reads according to `mstateen0`/`hstateen0`, but **does not mask writes** to `sstateen0.C` (`bit 0`).

When `mstateen0.SE0 = 1`, `mstateen0.C = 1`, `hstateen0.SE0 = 1`, and `hstateen0.C = 0`:
- VS-mode is permitted to access `sstateen0` (since both `mstateen0.SE0` and `hstateen0.SE0` are `1`).
- In VS-mode, `sstateen0.C` must appear as **read-only zero** because `hstateen0.C = 0`, and writes to read-only bits must be **ignored**.
- However, XiangShan unconditionally latches `wdata.C` into the shared backing register `reg.C`. Upon trapping back to HS-mode **without modifying `mstateen0` or `hstateen0`**, HS-mode observes `sstateen0.C = 1` instead of `0`.

This issue exists on both `master` and `kunminghu-v3`.

- **`SupervisorLevel.scala`** ([`master`: L164–L170](https://github.com/OpenXiangShan/XiangShan/blob/master/src/main/scala/xiangshan/backend/fu/NewCSR/SupervisorLevel.scala#L164-L170), [`kunminghu-v3`: L174–L180](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/src/main/scala/xiangshan/backend/fu/NewCSR/SupervisorLevel.scala#L174-L180)):
  ```scala
  val sstateen0 = Module(new CSRModule("Sstateen0", new Sstateen0Bundle) with HasStateenBundle {
    // For every bit in an mstateen CSR that is zero (whether read-only zero or set to zero), the same bit
    // appears as read-only zero in the matching hstateen and sstateen CSRs. For every bit in an hstateen
    // CSR that is zero (whether read-only zero or set to zero), the same bit appears as read-only zero in
    // sstateen when accessed in VS-mode.
    regOut := Mux(privState.isVirtual, fromHstateen0.asUInt, fromMstateen0.asUInt) & reg.asUInt
  }).setAddr(CSRs.sstateen0)
  ```
- **`StateEnBundle.scala`** (`Sstateen0Bundle`): declares `val C = RW(0)`.
- **`NewCSR.scala`** (`csrRwMap` write loop): `sstateen0` is not in `sMapVS`/`vsMapS`, so `wBundle.wen := wenLegalReg && addr === CSRs.sstateen0.U` and `wBundle.wdata := wdata`.
- **`CSRModule.scala`** (`RWType()`): updates `reg.C := wdata.C` unconditionally whenever `wen` is asserted, without checking `fromMstateen0.C` or `(!privState.isVirtual || fromHstateen0.C)`.

### Expected behavior

From the RISC-V Privileged Architecture Specification (`Smstateen/Ssstateen` v1.0 & Privileged ISA v1.13):

1. **Section 6.1.1 (State Enable Extensions)**:
   > *"For every bit in an `hstateen` CSR that is zero (whether read-only zero or set to zero), the same bit appears as read-only zero in `sstateen` when accessed in VS-mode."*
2. **Section 2.1 (CSR Address Mapping Conventions)**:
   > *"A read/write register might also contain some bits that are read-only, in which case writes to the read-only bits are ignored."*
3. **Section 6.1.2 (State Enable 0 Registers)**:
   > *"The C bit of these registers is not custom state itself; it is a standard field of a standard CSR, either `mstateen0`, `hstateen0`, or `sstateen0`."*
4. **Why Section 2.4 (CSR Field Modulation) does not apply**:
   In the reproduction sequence below, neither `mstateen0` nor `hstateen0` is written between the VS-mode write and the HS-mode read; only the virtualization mode changes (`V: 1 -> 0`) on trap entry into HS-mode.

For reference, Spike (`riscv-isa-sim/riscv/csrs.cc`, `sstateen_csr_t::unlogged_write`) masks VS-mode writes with `state->hstateen[index]->read()` and returns `0` in HS-mode under this sequence.


### Environment

-

### To Reproduce

**Setup** (RV64 with `H` and `Smstateen`/`Ssstateen`):
- `mstateen0`: `SE0 = 1`, `C = 1`
- `hstateen0`: `SE0 = 1`, `C = 0`
- `medeleg[10] = 1` (delegate VS-mode `ecall` to HS-mode), `stvec = hs_read` (Direct), `sepc = vs_probe`, `hstatus.SPV = 1`, `sstatus.SPP = 1`, `mstatus.TSR = 0`

**Instructions**:
```asm
hs_begin:
    csrwi 0x10c, 0       # 1. HS-mode: initialize sstateen0.C = 0
    sret                 # 2. Enter VS-mode at vs_probe

vs_probe:
    csrsi 0x10c, 1       # 3. VS-mode: write to read-only-zero sstateen0.C (must be ignored)
    ecall                # 4. Trap to HS-mode at hs_read (mstateen0/hstateen0 untouched)

hs_read:
    csrr t0, 0x10c       # 5. HS-mode: read sstateen0 (e.g., hypervisor context save)
```

- **Expected (RISC-V Spec & Spike)**: `t0[0] == 0`
- **Actual (XiangShan)**: `t0[0] == 1`

### Additional context

_No response_
