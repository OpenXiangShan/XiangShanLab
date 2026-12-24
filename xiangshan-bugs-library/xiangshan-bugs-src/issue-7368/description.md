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

An enabled `mcontrol6` load or store trigger can be missed on an AMO when the slot before it has never held a load/store trigger. A plain load of the same address raises the breakpoint.

The program below configures one slot at a time (3, 2, 1, 0) as an S-mode load trigger on `var`, and executes one `ld` and one `amoadd.d` on `var` in S-mode. 1 means that the breakpoint exception was taken:

```
slot 3: ld 1, amo 0
slot 2: ld 1, amo 0
slot 1: ld 1, amo 1
slot 0: ld 1, amo 1
```

With DiffTest the run stops at the first AMO (NEMU takes the breakpoint, the DUT executes the AMO):

```
[31] commit pc 0000000080000078 inst 000435af wen 1 dst 11 data 0000000000000000 idx 029 <--
   mode different at pc = 0xffff5409fdddcfec, right = 0x0000000000000003, wrong = 0x0000000000000001
mstatus different at pc = 0xffff5409fdddcfec, right = 0x0000040a00000800, wrong = 0x0000000a00000080
```

### Expected behavior

The trigger fires on the AMO as on the `ld`, in every slot.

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
  - Run command (if applicable): `./build/emu -i amotrig.bin --no-diff`

### To Reproduce

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o amotrig.elf amotrig.S
riscv64-unknown-elf-objcopy -O binary amotrig.elf amotrig.bin
./build/emu -i amotrig.bin --no-diff
```

<details><summary>amotrig.S</summary>

```asm
# For slots 3, 2, 1, 0: only this slot holds an S-mode load trigger (match = EQ) on `var`.
# One ld and one amoadd.d on `var` run in S-mode; each must raise a breakpoint exception.
# Good trap (a0 = 0): all eight breakpoints were taken.
#   -DINIT: first write a load trigger to every slot and clear it again.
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
  la   s0, var
  li   s4, (6 << 60) | (1 << 4) | (1 << 0)   # mcontrol6: s, load, match = EQ, action = 0
  li   s5, 0                                 # result
#ifdef INIT
  li   s1, 3
0:csrw tselect, s1
  csrw tdata1, s4
  csrw tdata1, zero
  addi s1, s1, -1
  bgez s1, 0b
#endif
  li   s1, 3                                 # slot
slot:
  csrw tselect, s1
  csrw tdata2, s0
  csrw tdata1, s4
  li   s2, 0                                 # breakpoint on ld
  li   s3, 0                                 # breakpoint on amoadd.d
  li   t0, 3 << 11
  csrc mstatus, t0
  li   t0, 1 << 11
  csrs mstatus, t0
  la   t0, smode
  csrw mepc, t0
  mret
smode:
ld_pc:
  ld       a1, 0(s0)
amo_pc:
  amoadd.d a1, zero, (s0)
  ecall
done:
  csrw tdata1, zero
  la   a1, msg
  addi t0, s1, '0'
  sb   t0, 5(a1)
  addi t0, s2, '0'
  sb   t0, 11(a1)
  addi t0, s3, '0'
  sb   t0, 18(a1)
  li   t1, 0x40600000                        # UART lite
1:lbu  t0, 0(a1)
  beqz t0, 3f
2:lw   t2, 8(t1)
  andi t2, t2, 8
  bnez t2, 2b
  sb   t0, 4(t1)
  addi a1, a1, 1
  j    1b
3:and  t0, s2, s3
  xori t0, t0, 1
  or   s5, s5, t0
  addi s1, s1, -1
  bgez s1, slot
  mv   a0, s5
  .word 0x0005006b
.align 4
handler:
  csrr t0, mcause
  li   t1, 9
  beq  t0, t1, done
  li   t1, 3
  bne  t0, t1, fail
  csrr t0, mepc
  la   t1, ld_pc
  bne  t0, t1, 1f
  li   s2, 1
  j    2f
1:li   s3, 1
2:addi t0, t0, 4
  csrw mepc, t0
  mret
fail:
  li   a0, 2
  .word 0x0005006b
.align 6
var: .dword 0
msg: .asciz "slot 0: ld 0, amo 0\n"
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

`AtomicsUnit.scala` line 184 keeps its own copy of the trigger configuration in registers without a reset value:

```scala
val tdata = Reg(Vec(TriggerNum, new MatchTriggerIO))
```

The entry of a slot is written only when a load/store trigger is written to that slot. Until then its `chain` bit is undefined after power-up, and `TriggerCheckCanFire` lets slot `i` fire only if `!chainVec(i - 1)` or slot `i - 1` hits as well. In this build the simulator initialises `tdata_1_chain` and `tdata_2_chain` to 1, so slots 2 and 3 are blocked. An execute trigger in the previous slot has the same effect, because it does not update this copy.

With `-DINIT` the program first writes a load trigger to every slot and clears it again. All eight breakpoints are then taken.

The copy for loads and stores in `MemBlock.scala` line 832 is initialised:

```scala
val tdata = RegInit(VecInit(Seq.fill(TriggerNum)(0.U.asTypeOf(new MatchTriggerIO))))
```

With the same `RegInit` in `AtomicsUnit.scala`, all eight breakpoints are taken.

`kunminghu-v3` has the same line (`AtomicsUnit.scala` line 197), and the program misses the same two breakpoints there (`54f29110fc1756b9ee88a6dfc033b1d4b0a824ea`).
