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

With 2-slot hybrid ROB compression enabled (the reset default in `DefaultConfig`), when the latter slot of a compressed ROB entry (such as `CompressType.CS` packing `4 × addi` in the Complex former slot and a faulting `ld` in the Simple latter slot) raises a synchronous exception, `Rob.scala` signals `out.exception` for the latter slot and downgrades the entry to `CompressType.NORMAL` so that the surviving former slot commits *after* the rollback walk completes:

- [`Rob.scala#L941-L960`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/rob/Rob.scala#L941-L960) and [`Rob.scala#L2260-L2273`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/rob/Rob.scala#L2260-L2273) (`// A latter exception flushes itself but preserves its older former slot. // Hold only the difftest observation until that slot really retires after walk.`)
- [`Rob.scala#L1580-L1588`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/rob/Rob.scala#L1580-L1588) and [`CtrlBlock.scala#L860`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/CtrlBlock.scala#L860)
- [`NewCSR.scala#L1509-L1518`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1509-L1518) (`mhpmcounters` `countingEn`), [`NewCSR.scala#L1537-L1545`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1537-L1545) (`minstret` `countingEn`), and [`MachineLevel.scala#L382-L406`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala#L382-L406)

By the time the surviving former slot commits after the walk and sends `rob.out.csr.perfinfo.retiredInstr` to `NewCSR`, the latter slot's trap has already switched `NewCSR.privState` to the trap handler's privilege mode (e.g., M-mode or HS-mode). Because `minstret.countingEn` (`Smcntrpmf` `minstretcfg`) and `mhpmcounters` `countingEn` (`Sscofpmf` `mhpmevent.*INH`) filter `robCommit.instNum` using the current `privState`:
1. When M-mode counting is inhibited (`minstretcfg = MINH`, user-only counting), the 4 retired U-mode `addi` instructions in the former slot are dropped from `minstret` (`delta = 3` instead of `7`).
2. Symmetrically, when U-mode counting is inhibited (`minstretcfg = UINH`, kernel-only counting), those 4 inhibited U-mode `addi` instructions are falsely added to M-mode's `minstret` (`delta = 4` instead of `0`).

*(Note: PR `#6912` addresses this surviving-former-slot-after-trap window specifically for `FS` dirty updates, while `retiredInstr` / `countingEn` privilege filtering for `minstret` and `mhpmcounters` still evaluates under the post-trap `privState`.)*

### Expected behavior

Per the RISC-V Privileged Specification (`Smcntrpmf` extension, Section *Counter Behavior*):
> *"For the `instret` counter, most instructions do not affect mode transitions, so for those the behavior is clear: instructions that retire in a non-inhibited mode increment `instret`, and instructions that retire in an inhibited mode do not."*

Architectural instructions in the former slot that execute and retire in U-mode prior to a faulting U-mode instruction must be counted (under `MINH = 1`) and inhibited (under `UINH = 1`) according to U-mode, matching the `-DNOCOMP` behavior where ROB compression is disabled.

### Environment

- Software: Ubuntu 24.04 LTS, Verilator 5.020, `riscv64-unknown-elf-gcc` 13.2.0 / 16.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `1b10e2b03539c004eadbf8e69a580e8c5169ddd9` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): standalone Verilator C++ AXI4 testbench around `XSTop` (`Rob.scala`, `CtrlBlock.scala`, `NewCSR.scala`, and `MachineLevel.scala` former-slot walk retirement and `countingEn` logic are unchanged through `1b10e2b03539c004eadbf8e69a580e8c5169ddd9`).

### To Reproduce

Reproducer files (`crobcnt.S` and `xstop_spike.log`): `https://gist.github.com/ttkxclr/f843c48356a4b706a9e0408feb7d2ddf`

`crobcnt.S` samples baseline `s0 = csrr instret` inside U-mode (followed by `fence; j u_test`), executes a 64-byte-aligned block of `4 × addi` + faulting `ld` (PMP load access fault `mcause = 5`), and reads `delta = minstret - s0` at the entry of `m_trap`:

```bash
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax,-N,-Ttext=0x80000000 \
  -nostdlib -nostartfiles -static -DMODE_MINH crobcnt.S -o crob_MINH.elf
riscv64-unknown-elf-objcopy -O binary crob_MINH.elf crob_MINH.bin
```

| Mode (`minstretcfg`) | Spike (`delta`) | `XSTop` (`-DNOCOMP`, `srnctl` bit 4 = 0) | `XSTop` (default ROB compression ON) |
|---|---:|---:|---:|
| `-DMODE_MINH` (count U-mode only: `csrr` + `fence` + `j` + `4 × addi` = 7) | **7** (`tohost = 0xf`) | **7** (`tohost = 0xf`) | **3** (`tohost = 0x7`, **-4 lost**) |
| `-DMODE_UINH` (count M-mode only: 0 M-mode insts retired before trap `csrr`) | **0** (`tohost = 0x1`) | **0** (`tohost = 0x1`) | **4** (`tohost = 0x9`, **+4 added**) |

Disabling ROB compression (`-DNOCOMP`) reproduces the exact Spike golden counts (`7` and `0`) in both modes.

### Additional context

Retiring or accounting the surviving former slot under the pre-trap privilege mode (before or alongside the latter slot's trap transition) ensures `minstret` and `mhpmcounter` privilege filtering match architectural program order regardless of ROB compression.
