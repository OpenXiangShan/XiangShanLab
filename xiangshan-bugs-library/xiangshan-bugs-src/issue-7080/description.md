### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

A program clears `sbpctl.RAS_ENABLE` (CSR 0x5c0, bit 6) and keeps the other predictors on (`0x3f`). Since #6461 the RAS then no longer provides return targets, and a taken return is predicted with the MBTB target. As soon as such a return is mispredicted, the emu stops with:

```
Assertion failed at .../build/rtl/Ftq.sv:46582.
Core 0: ABORT at pc = 0x1e78d20bf8b46
Core-0 instrCnt = 21, cycleCnt = 8,330, IPC = 0.002521
Assertion failed at LogUtils.scala:133
[ERROR][time=                8334] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.ftq: prediction source cannot be mbtb when resolved branch type is return
```

The workload below calls one function from two call sites in turn, so the MBTB return target is wrong on every call. It stops after 21 instructions. The same program with `0x7f` (RAS on) reaches `HIT GOOD TRAP`.

### Expected behavior

The run reaches the good trap. With the RAS disabled, a return predicted from the MBTB follows the configuration and is not an error.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: not used
  - java version: openjdk version "17.0.20.1" 2026-08-18
  - mill version: 0.12.17
- Repo
  - XiangShan commit id: `d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d`
  - NEMU commit id (if difftest failed with NEMU): `513786c4c597dd628c6126144937372d6f7fc92e`
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NO_ZSTD_COMPRESSION=1 OPT_FAST=-O3 -j40`
  - Run command (if applicable): `./build/emu -i rasoff.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

Workload: `rasoff.S` and `link.ld` below. Build and run:

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o rasoff.elf rasoff.S
riscv64-unknown-elf-objcopy -O binary rasoff.elf rasoff.bin
./build/emu -i rasoff.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

<details><summary>rasoff.S</summary>

```asm
# rasoff.S: clear sbpctl.RAS_ENABLE (CSR 0x5c0, bit 6) and call one function from two call sites in turn,
# so the return target taken from the MBTB is wrong every time. Good trap: a0 = 0 + 0x0005006b.
.option norelax
.section .text.init
.globl _start
_start:
  li   t1, 0x3f          # sbpctl: every predictor on except RAS
  csrw 0x5c0, t1
  li   s0, 100
1:
  call f
  call f
  addi s0, s0, -1
  bnez s0, 1b
  li   a0, 0
  .word 0x0005006b
.align 6
f:
  addi a1, a1, 1
  ret
```

</details>

<details><summary>link.ld</summary>

```
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS { . = 0x80000000; .text : { *(.text.init) *(.text) } .data : { *(.data) } }
```

</details>

### Additional context

`BlameBpuSource` in `src/main/scala/xiangshan/frontend/Bundles.scala` sets `retError := src.s3Mbtb` for a return resolved at the predicted position (line 400) and raises `XSError` on it (line 429). This assumes a taken return always uses the RAS. In `Bpu.scala`, `s3_useRas` is `isReturn && ras.io.enable` (line 445) and `ras.io.enable` is `ctrl.rasEnable && ctrl.mbtbEnable` (line 112), so with `RAS_ENABLE` cleared the s3 source of a taken return is `Mbtb`, and the first mispredicted return fails the check.

3b3f15c9b only bumps difftest, so the RTL is the same as at d2bf6e048. A fix that records `ras.io.enable` in `BpuPerfMeta` and raises `retError` only when the RAS was enabled for that prediction follows in a PR.
