### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch. 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report. （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy. （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。

### Branch

kunminghu-v3

### Describe the bug

When a keep-VL `vsetvl x0, x0, rs2` instruction executes after a `fence.i` (or trap/exception-return redirect such as `mret`) following an earlier `vsetvli`/`vsetvl` configuration with `LMUL != 1`, XiangShan produces an incorrect `vl` and `vtype` (both false `vill=1` on a legal same-ratio transition, and missing `vill=1` on an illegal different-ratio transition). Without the `fence.i`, both instruction sequences pass DiffTest against NEMU.

#### Case 1: Legal keep-VL `vsetvl x0, x0, rs2` falsely sets `vill=1` and `vl=0`

Setup: `vl = 0x74`, `vtype = 0x43` (`e8, m8, ta, mu`, `SEW/LMUL = 8/8 = 1`), followed by `fence.i`, then `vsetvl x0, x0, x29` with `x29 = 0x83` (`e8, m8, ma`, `SEW/LMUL = 8/8 = 1`, `vta/vma` changed while `VLMAX` is preserved).

DiffTest output (`emu --diff`):

```
     vl different at pc = 0xffff6ce23477b3a5, right = 0x0000000000000074, wrong = 0x0000000000000000
  vtype different at pc = 0xffff6ce23477b3a5, right = 0x0000000000000083, wrong = 0x8000000000000000
Core 0: ABORT at pc = 0xffff6ce23477b3a5
Core-0 instrCnt = 13, cycleCnt = 2,193, IPC = 0.005928
```

Replacing `vsetvl x0, x0, x29` with `nop` passes (`Core 0: HIT GOOD TRAP at pc = 0x8000001c`). A `--no-diff` self-checking test reading `csrr vl` and `csrr vtype` also branches to the failure trap (`0x8000003c`), confirming pure RTL behavior independent of DiffTest.

#### Case 2: Illegal keep-VL `vsetvl x0, x0, rs2` fails to set `vill=1` and keeps stale `vl`

Setup: `vl = 0x35`, `vtype = 0x2` (`e8, m4, tu, mu`, `SEW/LMUL = 8/4 = 2`), followed by `fence.i`, then `vsetvl x0, x0, x0` (`rs2 = 0x0`, `e8, m1, tu, mu`, `SEW/LMUL = 8/1 = 8`, which changes `VLMAX`).

DiffTest output (`emu --diff`):

```
     vl different at pc = 0xffff68e06f50a464, right = 0x0000000000000000, wrong = 0x0000000000000035
  vtype different at pc = 0xffff68e06f50a464, right = 0x8000000000000000, wrong = 0x0000000000000000
Core 0: ABORT at pc = 0xffff68e06f50a464
Core-0 instrCnt = 12, cycleCnt = 2,193, IPC = 0.005472
```

Replacing `vsetvl x0, x0, x0` with `nop` passes (`Core 0: HIT GOOD TRAP at pc = 0x80000018`).

### Expected behavior

Per the RISC-V Vector 1.0 specification (Section 6.2, `vsetvl` with `rd = x0` and `rs1 = x0`):
- In Case 1 (`0x43` -> `0x83`), the `SEW/LMUL` ratio (`VLMAX`) is unchanged, so `vsetvl x0, x0, x29` must preserve `vl = 0x74` and update `vtype = 0x83` without setting `vill`.
- In Case 2 (`0x2` -> `0x0`), the `SEW/LMUL` ratio (`VLMAX`) changes, so `vsetvl x0, x0, x0` must set `vtype.vill = 1` (`0x8000000000000000`) and `vl = 0`.

### Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 7.3 TiB
- Software
  - Operating system: Linux 7.0.0-44-generic x86_64
  - gcc version: gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0 / riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0
  - verilator version: Verilator 5.032 2025-01-01 rev (Debian 5.032-1)
- Repo
  - XiangShan commit id: `9a65d57ba2a7b3dab3152485bdfb28a62542f54b` (`kunminghu-v3`; also verified no subsequent vector/vsetvl changes through `7b0dd7002d`)
  - NEMU commit id (if difftest failed with NEMU): `86874ae` (`ready-to-run`)
- Build & Run
  - Run command:
    `./build/verilator-compile/emu -i repro_false_vill.elf --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 10000`
    `./build/verilator-compile/emu -i repro_miss_vill.elf --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 10000`

### To Reproduce

1. Save `repro_false_vill.S` (Case 1):

```asm
.section .text
.globl _start
_start:
    li      t0, 0x600
    csrs    mstatus, t0
    li      t0, 0x74
    vsetvli t2, t0, e8, m8, ta, mu
    li      x29, 0x83
    fence.i
    vsetvl  x0, x0, x29
    li      a0, 0
    .4byte  0x0000006b
```

2. Save `repro_miss_vill.S` (Case 2):

```asm
.section .text
.globl _start
_start:
    li      t0, 0x600
    csrs    mstatus, t0
    li      t0, 0x35
    vsetvli t2, t0, e8, m4, tu, mu
    fence.i
    vsetvl  x0, x0, x0
    li      a0, 0
    .4byte  0x0000006b
```

3. Compile each reproducer and its single-`nop` control (replacing the final `vsetvl` with `nop`):

```bash
riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -static \
  -Wl,-Ttext=0x80000000,-N,-e,_start -o repro_false_vill.elf repro_false_vill.S

riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -static \
  -Wl,-Ttext=0x80000000,-N,-e,_start -o repro_miss_vill.elf repro_miss_vill.S
```

4. Run with `emu --diff`:
   - `repro_false_vill.elf` aborts with `vl different` (`right = 0x74, wrong = 0x0`) and `vtype different` (`right = 0x83, wrong = 0x8000000000000000`). Replacing `vsetvl x0, x0, x29` with `nop` exits with `HIT GOOD TRAP`.
   - `repro_miss_vill.elf` aborts with `vl different` (`right = 0x0, wrong = 0x35`) and `vtype different` (`right = 0x8000000000000000, wrong = 0x0`). Replacing `vsetvl x0, x0, x0` with `nop` exits with `HIT GOOD TRAP`.

### Additional context

- Removing `fence.i` from either reproducer makes both tests pass (`HIT GOOD TRAP`) under `emu --diff`.
- Replacing `fence.i` with an `mret` redirect produces the same `vl`/`vtype` mismatch in both cases.
- AI assistance: drafted and formatted using an automated verification agent, with all assembly PoCs, compiler commands, and `emu` DiffTest outputs executed and verified directly.
