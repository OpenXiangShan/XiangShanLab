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

When `Smcntrpmf` inhibits `minstret` in M-mode (`minstretcfg.MINH = 1`) while leaving U-mode uninhibited (`UINH = 0`), executing `mret` from M-mode to U-mode increments `minstret` by 1. Similarly, when both M-mode and S-mode are inhibited (`minstretcfg = MINH | SINH`), executing `sret` from S-mode to U-mode increments `minstret` by 1.

In `NewCSR.scala` (`kunminghu-v3` `1b10e2b03539c004eadbf8e69a580e8c5169ddd9`), `minstret.countingEn` is evaluated purely combinatorially from the current `privState` at the cycle `robCommit.instNum` arrives at `minstret`:

- [`NewCSR.scala#L1537-L1545`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala#L1537-L1545)
- [`MachineLevel.scala#L382-L406`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala#L382-L406)
- [`Rob.scala#L1580-L1588`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/rob/Rob.scala#L1580-L1588) and [`CtrlBlock.scala#L860`](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/backend/CtrlBlock.scala#L860)

```scala
  // NewCSR.scala:1537-1545
  minstret match {
    case m: SmcntrpmfBundle =>
      m.countingEn := (privState.isModeM && !minstretcfg.regOut.MINH) ||
        (privState.isModeHS && !minstretcfg.regOut.SINH)  ||
        (privState.isModeHU && !minstretcfg.regOut.UINH)  ||
        (privState.isModeVS && !minstretcfg.regOut.VSINH) ||
        (privState.isModeVU && !minstretcfg.regOut.VUINH)
    case _ =>
  }
```

Because `mret` / `sret` updates `privState` when it executes in `NewCSR`, whereas `rob.out.csr.perfinfo.retiredInstr` arrives several cycles later (`Rob.scala` -> `RegNext` in `CtrlBlock.scala` -> `MachineLevel.scala#L397`), the `xRET`'s own retirement pulse is filtered against the **destination** privilege mode (`privState.isModeHU`) rather than the **originating** privilege mode (`ModeM` / `ModeHS`).

*(Note: `mhpmcounters` under `Sscofpmf` use the same current-cycle `privState` `countingEn` at `NewCSR.scala#L1513-L1517`, so `xINH`-filtered `INSTRET` HPM events exhibit the same off-by-one behavior across `xRET`.)*

### Expected behavior

Per the RISC-V Privileged Specification (`Smcntrpmf` extension):
> *"There are two types of instructions that can affect a privilege mode change: instructions that cause synchronous exceptions to a more privileged mode, and xRET instructions that return to a less privileged mode. The former are not considered to retire, and hence do not increment `instret`. The latter do retire, and should increment `instret` only if the originating privilege mode is not inhibited."*

The accompanying `NOTE` in `Smcntrpmf` explicitly illustrates this exact case: when `minstret` is configured to count only in U-mode (`MINH = 1`), none of the instructions in an M-mode trap handler increment `instret`, *"including the xRET (it arguably retires in a non-inhibited mode, but it originates in an inhibited mode)"*.

### Environment

- Software: Ubuntu 24.04 LTS, Verilator 5.020, `riscv64-unknown-elf-gcc` 13.2.0 / 16.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `1b10e2b03539c004eadbf8e69a580e8c5169ddd9` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): standalone Verilator C++ AXI4 testbench around `XSTop` (`NewCSR.scala`, `MachineLevel.scala`, and `CtrlBlock.scala` `minstret` `countingEn` / `retiredInstr` logic are unchanged through `1b10e2b03539c004eadbf8e69a580e8c5169ddd9`).

### To Reproduce

Reproducer files (`instcnt.S` and `xstop_spike.log`): `https://gist.github.com/ttkxclr/540c33dd5c74e6dbf958adcec79546c6`

1. Build `instcnt.S` with `-DVAR=4`, `-DVAR=0`, and `-DVAR=2`:
   ```bash
   riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax,-N,-Ttext=0x80000000 \
     -nostdlib -nostartfiles -static -DVAR=4 instcnt.S -o instcnt_v4.elf
   riscv64-unknown-elf-objcopy -O binary instcnt_v4.elf instcnt_v4.bin
   ```
2. Compare Spike (`--isa=rv64gc_smcntrpmf_smrnmi_smdbltrp_zicntr`) against full-core `XSTop` (`DefaultConfig`):

| Case | Scenario | Spike (`instret`) | `XSTop` (`instret`) |
|---|---|---:|---:|
| `VAR=4` | `MINH = 1`; `minstret = 0`; `mret` -> U; **1st U instruction is `csrr a0, instret`** | **0** | **1** (`tohost = 0x3`) |
| `VAR=0` | `MINH = 1`; `minstret = 0`; `mret` -> U; 21 U instructions; `ecall`; M reads `minstret` | **21** | **22** (`tohost = 0x2d`) |
| `VAR=2` | `MINH \| SINH`; `minstret = 0`; `mret` -> S loop -> `sret` -> U (21 instructions); `ecall` | **21** | **22** (`tohost = 0x2d`) |

In `VAR=4`, zero instructions have retired in U-mode before `csrr a0, instret`, and M-mode is inhibited (`MINH = 1`), isolating the `+1` increment directly to `mret`.

### Additional context

Latching the pre-`xRET` privilege mode when an `xRET` event fires and applying that originating mode to the `xRET`'s own retirement pulse aligns `minstret` (and `Sscofpmf` `countingEn`) with `Smcntrpmf`.
