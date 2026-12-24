### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

A program sets `slvpredctl.NO_SPEC_LOAD` (CSR 0x5c2, bit 1) and then runs, eight times, a store whose address comes late and a load from the same address. After the first store-to-load violation the pair is in a store set. In the fourth iteration the load waits in `LoadQueueReplay` with cause `C_MA` and is never released. It is the oldest instruction, so nothing commits and the emu stops after 37 instructions:

```
No instruction of core 0 commits for 15000 cycles, maybe get stuck
...
[28] commit pc 000000008000001a inst 0093b023 wen 0 dst 00 data 0000000000000000 idx 012 (06) <--
...
Core 0: ABORT at pc = 0x80000028
Core-0 instrCnt = 37, cycleCnt = 23,460, IPC = 0.001577
...
[CROB-STUCK] deq=13 valid=1 realDest= 1 ctype=11 slotNeedFlush=00 formerCnt= 1 latterCnt= 1 formerUopNum= 1 latterUopNum= 1 headPC=000008000001e tailPC=0000080000022
```

`0x8000001e` is the load (`ld t3, 0(s0)`). With `--force-dump-result -C 20000`, `loadQueueReplay` reports `replay_mem_amb 7`, `replay_mem_amb_release_count 6` and `replay_mem_amb_scalar_rob_head_blocked_cycles 11533`. The same program without the `csrs` reaches `HIT GOOD TRAP`.

### Expected behavior

The run reaches the good trap. With `NO_SPEC_LOAD` a load may wait for an older store, but the wait should end.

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
  - Run command (if applicable): `./build/emu -i nospec.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

Workload: `nospec.S` and `link.ld` below. Build and run:

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o nospec.elf nospec.S
riscv64-unknown-elf-objcopy -O binary nospec.elf nospec.bin
./build/emu -i nospec.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

<details><summary>nospec.S</summary>

```asm
# nospec.S: set slvpredctl.NO_SPEC_LOAD (CSR 0x5c2, bit 1), then run a store whose address comes late and a load
# from the same address, eight times. Good trap: a0 = 0 + 0x0005006b.
.option norelax
.section .text.init
.globl _start
_start:
  li   s0, 0x80100000
  li   s1, 1
  li   t0, 0x2
  csrs 0x5c2, t0         # slvpredctl.NO_SPEC_LOAD = 1
  li   s6, 8
1:
  div  t2, s0, s1
  div  t2, t2, s1
  sd   s1, 0(t2)         # store, address known late
  ld   t3, 0(s0)         # load from the same address
  sd   t3, 8(s0)
  addi s6, s6, -1
  bnez s6, 1b
  li   a0, 0
  .word 0x0005006b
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

In `LFST` (`src/main/scala/xiangshan/mem/mdp/StoreSet.scala`), `shouldWait` ends with `|| io.csrCtrl.noSpecLoad` (line 487), so a store-set load is told to wait even when no LFST entry of its store set is valid. `sqIdx` starts as `sqIdxVec(respSsid)(allocPtr(respSsid) - 1.U)` (line 489) and is replaced only by a valid entry (lines 491-496) or by a store in the same dispatch bundle. Without either, the pointer comes from an entry that is not valid: its store has issued or was flushed, or the entry was never written after reset. Dispatch passes it on as `waitSqIdx` (`Dispatch.scala` lines 752-753), `NewStoreQueue` reports `addrInvalid` for it (lines 586-592), the load unit raises `C_MA` (`NewLoadUnit.scala` line 1117), and none of the release conditions in `LoadQueueReplay.scala` (lines 394-395) becomes true. Without `NO_SPEC_LOAD`, `shouldWait` is false in this case and the pointer is not used.

Changing only that default to the load's own `sqIdx - 1.U` (the youngest older store) makes this workload reach the good trap, so the wait that never ends is one that used the default. 3b3f15c9b only bumps difftest, so the RTL is the same as at d2bf6e048. A PR with this change follows.
