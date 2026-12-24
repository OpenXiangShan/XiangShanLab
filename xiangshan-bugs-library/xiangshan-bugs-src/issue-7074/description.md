### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the default branch.
- [x] If this report was generated with AI assistance, I have verified the correctness of its content.

### Branch

kunminghu-v3

### Describe the bug

With `hvictl.VTI = 1`, `vstopi` reports the injected IID correctly. For IID 0, 2, 6, 10 and 64, though, no trap to VS-mode is taken, even in VS-mode with `vsstatus.SIE = 1`. IID 1, 3, 5, 13 and 129 are taken normally.

In [InterruptFilter.scala L486-L512](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala#L486-L512), the VS IID goes through `UIntToOH(_, 64)` and then the VS-to-host remapping (VS 1/5/9 → host bits 2/6/10). That remapping is right for real VSSI/VSTI/VSEI. An hvictl-injected IID takes the same path, though:
- IID 2, 6 and 10 land on bits the remapping never forwards;
- IID 64 has the same low 6 bits as 0, so it ends up like IID 0 (129 ends up like 1, which is why it works);
- IID 0 makes `vsIRVecReg` zero, so `irToVS` and `interruptVec.valid` stay low.

`interruptVec` is also only 8 bits wide ([L615](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala#L615)).

From this we expect every IID whose low 6 bits are 0, 2, 6 or 10 to behave the same way. We only tested the values listed above.

The same problem was fixed on kunminghu-v2 by #6793, which is not on kunminghu-v3.

### Expected behavior

AIA 1.0: "Whenever `vstopi` is not zero, if either the current privilege mode is VS-mode and the SIE bit in `vsstatus` is one, or the current privilege mode is VU-mode, a trap is taken to VS-mode for the interrupt indicated by field IID of `vstopi`."

AIA also says: "When `hvictl`.VTI = 1, the absence of an interrupt for VS level can be indicated only by setting `hvictl`.IID = 9." So IID 0 is a real injected interrupt too.

`vscause` should be interrupt 0/2/6/10/64.

### Environment

- Intel Xeon Platinum 8163, Ubuntu 22.04.5, gcc 11.4.0, OpenJDK 21, Verilator 5; test program built with riscv64-unknown-elf-gcc 10.2.0
- XiangShan commit: `120f25407b`, DefaultConfig, 1 core. The files involved are unchanged at the current HEAD `d2bf6e0481`.
- Not emu/difftest: our own Verilator testbench around `XSTop`. The build stubs the topdown DPI and adds simulation monitors and an inert ECC-injection hook to the generated RTL.

### To Reproduce

`hvictl.S` is bare metal and needs no IMSIC traffic. M-mode:
- sets hgatp/vsatp to Bare, `vstvec = vs_handler`, `vsstatus.SIE = 1`;
- writes `hvictl = VTI | IID<<16 | IPRIOM | IPRIO=1` and reads `vstopi`;
- `mret`s to VS-mode.

The guest spins for 200 iterations and then executes `ecall`.

| IID | `vstopi` (read in M-mode) | Result |
|---|---|---|
| 1, 3, 5, 13, 129 | `IID<<16 \| 1` | trap to `vs_handler`, `vscause` = interrupt IID |
| **2, 6, 10, 64** | `IID<<16 \| 1` (e.g. 0x00020001) | **no trap**: the guest reaches its `ecall` (mcause 10) |
| **0** | 0x00000001 | **no trap** |

Files: https://gist.github.com/fireceW/6c072a700f12a802c1d7ae48c66a5a5d

### Additional context

Applying the change from #6793 to kunminghu-v3 makes IID 2, 6, 10 and 64 trap correctly, but IID 0 still does not trap.

This report was prepared with AI assistance (Claude Opus 5.5).
