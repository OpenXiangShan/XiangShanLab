### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

A no-commit stall was observed between XiangShan and NEMU. Right after a `vsetvli` at `0x8000000a`, the instruction `vmv.v.x v8, x0` at `0x8000000e` never retires: no exception is taken, nothing commits afterwards, and the DiffTest no-commit watchdog fires after 15,000 cycles.

```asm
_start:
  li      x5, 0x200            # mstatus.VS = 1  (vector state enabled)
  csrw    0x300, x5
  li      x5, -1
  vsetvli x0, x5, e8, m1, tu, mu    # vl = 16, vtype = e8/m1     (commits, 0x8000000a)
  vmv.v.x v8, x0                    # <<< never commits           (0x8000000e)
  .4byte  0x0000006b                # good-trap, never reached
```

The last committed instruction is the `vsetvli`; the CROB then holds a uop whose PC is a garbage value and that never resolves:

```
[09] commit pc 000000008000000a inst 0002f057 wen 0 dst 00 data ffffffffffffffff idx 009 <--
No instruction of core 0 commits for 15000 cycles, maybe get stuck
[CROB-STUCK] deq=0a valid=1 realDest= 1 ctype=00 slotNeedFlush=00 formerCnt= 1 latterCnt= 0
             formerUopNum= 1 latterUopNum= 0 headPC=000008000000e tailPC=3f6e603da01a3
v8_low  different at pc = 0x1ed450ddccc29, right = 0x0000000000000000, wrong = 0x8b140419960b9abc
v8_high different at pc = 0x1ed450ddccc29, right = 0x0000000000000000, wrong = 0x532cd9f3a65fff16
Core 0: ABORT at pc = 0x1ed450ddccc29
```

NEMU executes the `vmv.v.x` and broadcasts zero into `v8` (the `v8_low/high` "right" values are `0`); XiangShan never returns, so `v8` keeps a stale value and the reported abort PC is garbage.

The stall is not a DiffTest artifact: the same ELF run with `--no-diff` reaches the cycle limit with the instruction count frozen at 10:

```
Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x1ed450ddccc29
Core-0 instrCnt = 10, cycleCnt = 40,000, IPC = 0.000250
[CROB-STUCK] deq=0a valid=1 realDest= 1 ctype=00 slotNeedFlush=00 formerCnt= 1 latterCnt= 0
             formerUopNum= 1 latterUopNum= 0 headPC=000008000000e tailPC=3f6e603da01a3
```

The trigger is the scalar operand: the stall happens for **any** `.vx` (vector-scalar) instruction whose scalar operand is a constant zero, i.e. `rs1 = x0`, or `rs1` produced by `addi rd, x0, 0` (`li rd, 0`, `mv rd, x0`). It is **not** about the value being zero at run time: a zero that is *computed* is fine. 

| instruction (same environment) | result |
|---|---|
| `vmv.v.x v8, x0` | stall |
| `li x7, 0` + `vmv.v.x v8, x7` | stall |
| `vadd.vx v8, v8, x0` | stall |
| `vsll.vx v8, v8, x0` | stall |
| `vand.vx v8, v8, x0` | stall |
| `vmul.vx v8, v8, x0` | stall |
| `vsrl.vx v8, v8, x0` | stall |
| `li x7, 5` + `vmv.v.x v8, x7` | PASS |
| `and x7, x0, x0` (computed zero) + `vmv.v.x v8, x7` | PASS |
| `vmv.v.i v8, 0` (immediate zero) | PASS |
| `vmv.v.v v8, v9` (pure vector move) | PASS |

(`vadd.vx` / `vsll.vx` rows were measured with the zero supplied by `li rd, 0`; `vand.vx` / `vmul.vx` / `vsrl.vx` with `rs1 = x0` directly.)

Also verified: the stall reproduces for both `vl = 1` and `vl = VLMAX`. All runs in this report use `mstatus.VS = 1` in M-mode, with a `vsetvli`/`vsetivli` immediately before the instruction under test.

### Expected behavior

A legal vector instruction in a legal vector state must either execute and retire, or raise an exception. `vmv.v.x v8, x0` (and every other `.vx` form with a zero scalar operand) must broadcast zero / compute with zero exactly like any other scalar value, and must not stall the pipeline.

### Environment

- Repo
    - XiangShan commit id: `9b3589414f`
    - NEMU commit id: bundled `riscv64-nemu-interpreter-so`
- Build & Run
    - Build command: `NOOP_HOME=$(pwd)/difftest NEMU_HOME=$(pwd)/../NEMU make emu -j$(nproc)`
    - Run command: `/***/dut/XiangShan/build/emu -b 0 -e 0 -i /***/seed.elf --diff /***/dut/XiangShan/ready-to-run/riscv64-nemu-interpreter-so`
    - Config: `DefaultConfig`

### To Reproduce

[elf_log.zip](https://github.com/user-attachments/files/35409337/elf_log.zip)

### Additional context

_No response_
