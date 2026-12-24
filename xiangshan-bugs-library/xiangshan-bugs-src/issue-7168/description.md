### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

yanqihu

### Describe the bug

## Summary

After a store rewrites an instruction and `fence.i` executes, the hart must fetch the new instruction (Zifencei). However, Yanqihu can execute the old instruction. Yanqihu has three I-cache pipeline: stage 1, stage 2, and stage 3. `fence.i` clears only the ICache valid bits, and the stage2's tag and refill mechinism bypass the invalided instructions in some conditions.

## Affected

Branch: `yanqihu`, `#f633dc231` (latest commit, 2025-12-18). 

`nanhu` `#997cd5b35` (latest), `kunminghu` `#533652847` (latest), `kunminghu-v2` `#015cc225b` and `kunminghu-v3` `#3c75c53c` don't have this issue.

## Reproduction

M-mode, bare, RV64IMAC. Two `sh` rewrite the word at `0x80000c20` from `c.nop; c.nop` (`0x00010001`) into `csrrw a1, mscratch, a1` (`0x340595f3`), then `fence.i` and a jump to it. The program ends with XiangShan's trap instruction (`0x0000006b`): `a0 = 0` if `csrrw` ran, otherwise `a0 = 1`.

```asm
80000000:  li    t0, 0x31907724fc10638f
           csrw  mscratch, t0
           li    a1, 0x87ffb188
           la    a4, 0x80000c18          # T
           j     0x800008c0
800008c0:  li    t4, 0x3405
           sh    t4, 10(a4)              # 0x80000c22 = 0x3405
           li    t4, 0x95f3
           sh    t4, 8(a4)               # 0x80000c20 = 0x95f3
           addi  t4, t4, 1               # x10
           c.nop                         # ... up to 0x80000932
80000932:  fence.i
80000936:  c.j   0x80000c18
80000c18:  nop                           # T
80000c1c:  nop
80000c20:  .word 0x00010001              # old: c.nop; c.nop  ->  new: csrrw a1, mscratch, a1
80000c24:  li    t0, 0x31907724fc10638f
           li    a0, 0
           beq   a1, t0, 1f
           li    a0, 1
1:         .word 0x0000006b
```

| | `0x80000c20` executes | `a1` after it |
| :--- | :--- | :--- |
| Correct (Spike) | `csrrw a1, mscratch, a1` | `0x31907724fc10638f` | 
| Yanqihu `#f633dc231` | `c.nop; c.nop` (old bytes) | `0x87ffb188` (unchanged) | 

### Expected behavior

The yanqihu core should have flush the instruction cache and execute the new instruction.

### Environment

- Hardware
  - Memory (GB): 25 
- Software
  - Operating system: Ubuntu 24.04.4 LTS (WSL2, kernel 6.18.58.1-microsoft-standard-WSL2)
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "17.0.20" 2026-07-21 (Temurin)
  - mill version: Mill Build Tool version 0.12.15
  - verilator version: Verilator 5.040 2025-08-30 rev v5.040
  - gsim version: not used
- Repo
  - XiangShan commit id: `f633dc23114ade05a22afe9cfff151e413b15bed` (branch yanqihu, latest)
  - SPIKE commit id: `` (not used for difftest; Spike 1.1.1-dev run standalone as the reference)
- Build & Run
  - Build command: `make init && make sim-verilog WITH_CHISELDB=0 WITH_CONSTANTIN=0 && make emu EMU_THREADS=0 WITH_CHISELDB=1 WITH_CONSTANTIN=0 CXX=clang++ LINK=clang++ -j6`
  - Run command (if applicable): `./build/yanqihu-simulator -i repro.bin --no-diff`



### To Reproduce

Reproduction commands

```sh
riscv64-unknown-elf-gcc -march=rv64imac_zicsr_zifencei -mabi=lp64 -nostdlib -static -T link.ld repro.S -o repro.elf
riscv64-unknown-elf-objcopy -O binary repro.elf repro.bin
./yanqihu-simulator -i repro.bin --no-diff
```

[xiangshan-yanqihu-icache-stale-hit-after-fencei.zip](https://github.com/user-attachments/files/36047142/xiangshan-yanqihu-icache-stale-hit-after-fencei.zip)

### Additional context

## Potential root cause

`src/main/scala/xiangshan/cache/ICache.scala`: `hitVec` matches `metaArray.io.readResp.tags` (read in stage 1) against `validArray` (read again in stage 2). `when(icacheFlush){ validArray := 0.U }` leaves the old tags and data in the SRAMs, so a refill that completes while the request waits in s2 makes its stale read hit. 

## Tools used

I found this by my fuzzing framework. I use claude Opus 5.5 to invoke my fuzzing tool and let it work as an agent to automatically handle the fuzzing and draft potential bugs. For each bug to be report, I have manually checked it and make sure it is not false positive. I also make sure I rewrite my own report based on the claude's first draft of triaging the bug.
