### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

`amocas.q` with an odd `rd` is a reserved encoding and raises an illegal-instruction exception on kunminghu-v2. With `rd = x31` the simulation stops at an assertion before the exception is taken:

```
Assertion failed at .../build/rtl/RenameTableWrapper.sv:847.
Core 0: ABORT at pc = 0x7cd3e6e8f7f0
Core-0 instrCnt = 13, cycleCnt = 4,218, IPC = 0.003082
[ERROR][time=                4222] SimTop.cpu.l_soc.core_with_l2.core.backend.inner.ctrlBlock.rat: pdest for $0 should be 0
```

The result is the same with `--no-diff` and with `CONFIG=DefaultConfig`. The program reaches the good trap with `rd = x29` (also odd, takes the exception) and with `rd = x30` (legal).

### Expected behavior

An illegal-instruction exception, as for the other odd `rd` values.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - java version: 17.0.20.1
  - mill version: 0.12.3
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
  - NEMU commit id (if difftest failed with NEMU): `75ef4aed42da43fe6da78e020398c072d3e4a3c5` (`ready-to-run` of that commit)
- Build & Run
  - Build command: `make emu CONFIG=KunminghuV2Config NO_ZSTD_COMPRESSION=1 OPT_FAST=-O3 -j32`
  - Run command (if applicable): `./build/emu -i amocasq.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`

### To Reproduce

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o amocasq.elf amocasq.S
riscv64-unknown-elf-objcopy -O binary amocasq.elf amocasq.bin
./build/emu -i amocasq.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

<details><summary>amocasq.S</summary>

```asm
# amocas.q with an odd rd is a reserved encoding: an illegal-instruction exception is expected.
# Good trap (a0 = 0): exactly WANT illegal-instruction exceptions were taken and x0 reads 0.
#   -DRD=x31 -DWANT=1   (default)   -DRD=x29 -DWANT=1 (odd rd)   -DRD=x30 -DWANT=0 (even rd, legal)
#ifndef RD
#define RD x31
#define WANT 1
#endif
.option norvc
.section .text.init
.globl _start
_start:
  la   t0, handler
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   s0, 0                          # number of illegal-instruction exceptions
  la   a1, data
  li   a2, 0
  li   a3, 0
  .insn r 0x2f, 4, 0x14, RD, a1, a2   # amocas.q RD, a2, (a1)
  add  a4, x0, x0
  bnez a4, fail
  li   t1, WANT
  bne  s0, t1, fail
  li   a0, 0
  .word 0x0005006b
fail:
  li   a0, 1
  .word 0x0005006b
.align 4
handler:
  csrr t0, mcause
  li   t1, 2
  bne  t0, t1, fail
  addi s0, s0, 1
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret
.align 6
data:
  .dword 0, 0
```

</details>

<details><summary>link.ld</summary>

```
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS { . = 0x80000000; .text : { *(.text.init) *(.text) } }
```

</details>

### Additional context

`amocas.q` is split into four uops, and `DecodeUnitComp.scala` line 276 gives the last one the destination `rd + 1`:

```scala
csBundle(3).ldest := Mux(dest === 0.U, 0.U, dest + 1.U)
```

For `rd = 31` this is 32. The uops are renamed although decode has marked the instruction as illegal, and `Rename.scala` line 640 uses the low five bits of `ldest` as the address of the integer rename table, so the entry of `x0` is written with a newly allocated physical register.

With `dest | 1.U` instead of `dest + 1.U` (the same value for an even `rd`, 31 for `rd = 31`), this program takes the exception and ends normally, and the `x29` and `x30` variants still end normally.
