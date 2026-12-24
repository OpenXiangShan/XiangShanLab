### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.

### Branch

nanhu

### Describe the bug

Two CSR deviations on the nanhu branch:

1. In M-mode, the illegal-instruction flag stays clear on writes to 36 tested read-only CSR addresses in DefaultConfig, including `cycle` (0xC00), `instret` (0xC02) and `hpmcounter3`–`hpmcounter31`. The same execution unit raises the expected exception for a write to unimplemented address 0xFFF.
2. `mcountinhibit` stores the whole 64-bit write value. Bit 1 and bits 63:32 (33 bits in all) can be written and read back as 1.

Both are already correct in Kunminghu: we checked kunminghu-v2 at e7bab53, where the new CSR unit has the read-only check (`MLevelPermitModule`) and `McountinhibitModule` has no bit 1 and no bits above 31. This report is about the nanhu branch only.

### Expected behavior

1. An instruction that writes a read-only CSR must raise an illegal-instruction exception, including when the value written is zero. [Privileged ISA §2.1](https://docs.riscv.org/reference/isa/v20211203/_attachments/riscv-privileged.pdf#page=20)
2. `mcountinhibit` is 32 bits wide and its register layout specifies a constant zero at bit 1. A CSR read zero-extends the value to XLEN, so on RV64 bits 63:32 must also read zero. [Privileged ISA, Fig. 3.19](https://docs.riscv.org/reference/isa/v1.11/_attachments/riscv-privileged.pdf#page=47) · [Zicsr 2.0](https://docs.riscv.org/reference/isa/v20240411/unpriv/zicsr.html)

### Environment

- XiangShan commit id: 997cd5b3 (nanhu branch head), DefaultConfig

### To Reproduce

Run the two checks independently in M-mode.

```
li   t0, 0x1234
csrw instret, t0          # 0xC02 is read-only: expected illegal-instruction, actual: no exception
```

```
li   t0, 2
csrw mcountinhibit, t0
csrr t1, mcountinhibit    # expected t1 = 0, actual t1 = 2

li   t0, 1
slli t0, t0, 32
csrw mcountinhibit, t0
csrr t1, mcountinhibit    # expected t1 = 0, actual t1 = 0x100000000
```

Verilator on the generated RTL and Icarus on the synthesized netlist agreed. The `CSR` unit test reproduced the missing exception on 35 read-only addresses and tested each bit of `mcountinhibit` separately. A second test passed instructions through the original `DecodeUnit` and `JumpCSRExeUnit`. It confirmed the missing exception on all 35 addresses plus `cycle` and observed the incorrect `mcountinhibit` value at integer writeback. We did not run a full-core simulation.

### Additional context

Cause, in `src/main/scala/xiangshan/backend/fu/CSR.scala` at 997cd5b3:

- Line 710 passes `false.B` as the write enable to `csrAccessPermissionCheck`, disabling its read-only address check. Counter addresses take a separate path through `perfcntPermissionCheck`, which checks privilege without testing for a read-only address. [Permission logic](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/CSR.scala#L694-L714) · [Permission helpers](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/util/CSRConst.scala#L254-L263)
- `mcountinhibit` has XLEN bits and its mapping uses the default full write and read masks. A 64-bit write mask of `0x00000000fffffffd` would keep the 33 fixed-zero bits at their reset value. [Register declaration](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/CSR.scala#L542) · [CSR mapping](https://github.com/OpenXiangShan/XiangShan/blob/997cd5b35cfbd26586674aa553d0f04b27914cb2/src/main/scala/xiangshan/backend/fu/CSR.scala#L637)

The missing read-only exception has public fixes in Nanhu-V3 and in the rewritten CSR unit. The behavior reported here persists on the `nanhu` branch at 997cd5b3. [Nanhu-V3 fix](https://github.com/OpenXiangShan-Nanhu/Nanhu-V3/commit/2a60a7d5c968659107bc41cbd89d8c695132a7fd) · [NewCSR fix](https://github.com/OpenXiangShan/XiangShan/commit/5cfbb4960116bda40828fc388c78a9133bd2be59)

As of 2026-12-04, we found no prior public report of the Nanhu `mcountinhibit` readback. The closest documentation issue corrects bit positions in the Kunminghu manual. [Design documentation issue #135](https://github.com/OpenXiangShan/XiangShan-Design-Doc/issues/135)
