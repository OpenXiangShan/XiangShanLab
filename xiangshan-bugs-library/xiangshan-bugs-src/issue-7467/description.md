### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [ ] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [ ] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

`genVWmask` (`src/main/scala/xiangshan/mem/MemCommon.scala`) computes a byte mask from `sizeEncode.take(2)`. Unit-stride vector accesses use the size codes `VB = 100`, `VH = 101`, `VW = 110`, `VD = 111`, so the top bit is lost and a 16-byte access gets a mask of 1, 2, 4 or 8 bytes. `genVWmask128`, used on the first issue, handles `1??` as 16 bytes.

Two places still call `genVWmask` for vector accesses. Both give wrong results on a single hart, without any fault.

**1. Replayed loads**, `LoadQueueReplay.scala`:

```scala
replay_req(i).bits.mask := Mux(
  s1_vecReplay.isvec,
  s1_vecReplay.mask,
  genVWmask(replay_req_vaddr, replay_req_size)
)
```

`isvec` is always false here: in `NewLoadUnit.scala` vector loads enter through `scalarIssue`, which sets `accessType.instrType` to `InstrType.scalar`, and `lqWrite.isvec` is derived from it.

- A `vle8`/`vle16`/`vle32` that crosses a 16-byte block and is replayed reads only its first element (rounded up to the 2-byte bank) from the first block. The bytes from there to the boundary are what those banks returned for an earlier load, so bytes of an unrelated address reach the destination register. (Variant 1)
- An aligned `vle64` that is replayed is checked against older stores over its first 8 bytes only. If an older store to the second element gets its address later, the violation is missed and the load keeps the old value. (Variant 2)

**2. Second half of a crossing store**, `NewStoreUnit.scala`:

```scala
unalignTail.mask := genVWmask(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes
```

For `vse64` at offset 8 this is `0xff00 >> 16 = 0`. A younger load of the second element that ran before the store address was known is not flushed and returns the old memory value. (Variant 3; the same happens with `vse8` and `vse32`.)

### Expected behavior

All 16 bytes are covered, in a replayed vector load and in the second half of a crossing vector store. All three variants below should reach `good`.

### Environment

- XiangShan commit id: `869d375d119a645b0dbb314fb1c9d2403f14053a`, unmodified, `DefaultConfig`
- Simulator: gsim, clang 21.1.8
- Reference: `ready-to-run/riscv64-nemu-interpreter-so` of that commit (ready-to-run `ace0e3f05a27`)
- Operating system: Rocky Linux 8.10
- Run command: `./build/gsim-compile/emu -i t1.bin --diff ready-to-run/riscv64-nemu-interpreter-so`

### To Reproduce

```asm
    .option norelax
    .globl _start
_start:
    li   t0, 0x6600            # mstatus.FS = mstatus.VS = dirty
    csrs mstatus, t0
    li   s0, 0x80200000        # buf: bytes 10 11 12 ... 4f
    li   t0, 0
1:  add  t1, s0, t0
    addi t2, t0, 0x10
    sb   t2, 0(t1)
    addi t0, t0, 1
    li   t1, 64
    blt  t0, t1, 1b
    li   s1, 0x80100000
    li   s2, 4                 # rounds
    fence rw, rw

again:
#if VARIANT == 1
    # 1. vle32 that crosses a 16-byte block, right after two other loads
    la   t4, other
    vsetivli x0, 2, e64, m1, ta, ma
    vle64.v v8, (t4)
    addi t4, t4, 16
    vle64.v v9, (t4)
    addi t5, s0, 8
    vsetivli x0, 4, e32, m1, ta, ma
    vle32.v v10, (t5)
    li   a4, 0x1f1e1d1c1b1a1918
    li   a5, 0x2726252423222120
#elif VARIANT == 2
    # 2. aligned vle64 after a store to its second element whose address is late
    cbo.flush (s0)
    fence
    li   a4, 0x1716151413121110
    li   a5, 0x5a5a5a5a00000000
    add  a5, a5, s2
    vsetivli x0, 2, e64, m1, ta, ma
    li   t3, 0x7fffffffffffffff
    li   t2, 7
    .rept 24
    div  t3, t3, t2
    addi t3, t3, 77
    slli t3, t3, 20
    .endr
    sub  t3, t3, t3
    add  t3, t3, s0            # t3 = s0, known late
    sd   a5, 8(t3)
    vle64.v v10, (s0)
#else
    # 3. vse64 that crosses a 16-byte block, with a late address, then a load of its second element
    sd   x0, 8(s0)
    sd   x0, 16(s0)
    li   a4, 0x1111111111111100
    add  a4, a4, s2
    li   a5, 0x2222222222222200
    add  a5, a5, s2
    sd   a4, 0(s1)
    sd   a5, 8(s1)
    fence
    vsetivli x0, 2, e64, m1, ta, ma
    vle64.v v8, (s1)
    fence
    li   t3, 0x7fffffffffffffff
    li   t2, 7
    .rept 4
    div  t3, t3, t2
    addi t3, t3, 77
    slli t3, t3, 20
    .endr
    sub  t3, t3, t3
    add  t3, t3, s0
    addi t3, t3, 8             # t3 = s0 + 8, known late
    vse64.v v8, (t3)
    ld   a1, 16(s0)
    ld   a0, 8(s0)
#endif
#if VARIANT != 3
    vsetivli x0, 2, e64, m1, ta, ma
    vse64.v v10, (s1)
    fence
    ld   a0, 0(s1)
    ld   a1, 8(s1)
#endif
    bne  a0, a4, bad
    bne  a1, a5, bad
    addi s1, s1, 16
    addi s2, s2, -1
    bnez s2, again
    li   a0, 0
    .balign 4
good: .word 0x0005006b         # good trap
    j    good
bad: li   a0, 1
    .balign 4
fail: .word 0x0005006b         # bad trap
    j    fail

    .balign 64
other: .dword 0xc7c6c5c4c3c2c1c0, 0xd7d6d5d4d3d2d1d0
       .dword 0xe7e6e5e4e3e2e1e0, 0xf7f6f5f4f3f2f1f0
```

```
for v in 1 2 3; do
  riscv64-unknown-elf-gcc -march=rv64gcv_zicsr_zifencei_zicbom -mabi=lp64d -nostdlib -Wl,-Ttext=0x80000000 -DVARIANT=$v t.S -o t$v.elf
  riscv64-unknown-elf-objcopy -O binary t$v.elf t$v.bin
done
```

Difftest:

```
variant 1: v10_low different, right = 0x1f1e1d1c1b1a1918, wrong = 0x000000001b1a1918
variant 2: v10_high different, right = 0x5a5a5a5a00000004, wrong = 0x1f1e1d1c1b1a1918
variant 3: a1 different, right = 0x2222222222222204, wrong = 0x0000000000000000
```

With `--no-diff` all three stop at `fail` (pc `0x800000b8`, `0x8000019c`, `0x800000e8`). Go by the pc: the simulator prints `HIT GOOD TRAP` for either label.

### Additional context

I corrected the two masks one at a time in the generated model, with nothing else changed. This was done on `d42c05513be1`, where `MemCommon.scala`, `LoadQueueReplay.scala`, `NewLoadUnit.scala` and `NewStoreUnit.scala` are identical to `869d375d119a`:

| | variant 1 | variant 2 | variant 3 |
|---|---|---|---|
| original | fail | fail | fail |
| replayed-load mask corrected | good | good | fail |
| store second-half mask corrected | fail | fail | good |
| both corrected | good | good | good |

#6659 is about `vl`, `vstart`, stride and LMUL being ignored. The accesses here are plain unit-stride, LMUL = 1, full `vl`.
