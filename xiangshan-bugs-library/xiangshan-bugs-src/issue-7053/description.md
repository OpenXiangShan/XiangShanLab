### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

A DiffTest mismatch was observed between XiangShan and NEMU on `stval` only. When an AMO raises a store/AMO address-misaligned exception, the DUT writes only the low 56 bits of the faulting effective address, zero-extended, whereas NEMU writes the full 64-bit address:

```
stval different at pc = 0x0080000388, right = 0x5ea1a7c796075cd7, wrong = 0x00a1a7c796075cd7
```

All other state agrees: the trapping instruction (`amomax.w.aq`, encoding `a4d8a02f`), `scause` = 6, `sepc`, the privilege mode, and bits 47:0 of the address. The faulting effective address is `a7 = 0x5ea1a7c796075cd7`, and the DUT writes `0x00a1a7c796075cd7`, i.e. `a7 & 0x00FF_FFFF_FFFF_FFFF`. Bit 55 of `a7` is set while bits 63:56 are written as zeros, so the value is zero-extended rather than sign-extended. `satp` is 0 (Bare) at the fault, so the address is neither translated nor canonicality-checked, and the effective address itself is the value that has to be reported.

The test reaches this state as follows. The misaligned AMO takes its address from the destination register of a preceding `amoadd.d`, so bits 63:48 of the address are non-zero and do not come from a base-plus-offset computation; its low two bits are `0b11`, which makes the `amomax.w.aq` raise cause 6. The AMO executes in S-mode, and immediately before it the core has been through M-mode: an environment call traps into M-mode, the handler reads `sstatus` and writes it into `menvcfg`, and a second environment call returns the core to S-mode, with the misaligned AMO being the first instruction after that return. `satp` stays 0 throughout, so the address reaches memory unchanged and its upper bits are still meaningful. In this state the trap-value write loses bits 63:56; the same misaligned AMO with the same 64-bit address, written as ordinary straight-line code, does not diverge.

The DiffTest report is as follows：

[seed_000455_min.log](https://github.com/user-attachments/files/35390478/seed_000455_min.log)

### Expected behavior

Per the RISC-V Privileged Specification §3.1.16, if `stval` is written with a nonzero value on an address-misaligned exception, it must contain the faulting virtual address. With `satp` = 0 that address is not translated, so the value is the full 64-bit effective address `0x5ea1a7c796075cd7`.

The DUT should therefore write `stval = 0x5ea1a7c796075cd7`, matching NEMU, instead of `0x00a1a7c796075cd7`.


### Environment

- Repo
    - XiangShan commit id: `9c53db086a`
    - NEMU commit id: bundled `riscv64-nemu-interpreter-so`
- Build & Run
    - Build command: `NOOP_HOME=$(pwd)/difftest NEMU_HOME=$(pwd)/../NEMU make emu CONFIG=KunminghuV2Config  -j$(nproc)`
    - Run command: `/***/dut/XiangShan/build/emu -b 0 -e 0 -i /***/seed.elf --diff /***/dut/XiangShan/ready-to-run/riscv64-nemu-interpreter-so`
    - Config: `KunminghuV2Config`

### To Reproduce

[seed_000455_min.zip](https://github.com/user-attachments/files/35390525/seed_000455_min.zip)

### Additional context

_No response_
