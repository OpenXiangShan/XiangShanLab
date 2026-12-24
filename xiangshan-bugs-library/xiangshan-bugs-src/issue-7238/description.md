### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

On `kunminghu-v3` (`ab701884f1`), `src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala:153-161` still constructs remote `regionTargets` by prepending the source fetch block's guard bit `s2_startPc(GuardedVAddrBits - 1)` onto the predicted target region `rTable.io.respRegion(i)`:

```scala
regionTargets(i) := GuardedPcInit(Mux(
  rTable.io.respHit(i) && !regionReadTargetOffset(i).usePcRegion,
  Cat(
    s2_startPc(GuardedVAddrBits - 1),
    rTable.io.respRegion(i),
    regionReadTargetOffset(i).offset.toUInt
  ),
  Cat(targetGetRegion(s2_startPc), regionReadTargetOffset(i).offset.toUInt)
))
```

When a program performs repeated indirect jumps (`jalr x0, reg, 0`) between validly mapped lower-half (`0x0000_0000_8000_xxxx`) and upper-half (`0xffff_ffc0_8000_xxxx` / `0xffff_ffc0_c000_xxxx`) Sv39 canonical addresses, ITTAGE reuses the source PC's guard bit for the target, producing a non-canonical predicted fetch address and causing a spurious Instruction Page Fault (`mcause = 12`, `mepc/mtval = 0xffffffc080000200`) that fails NEMU DiffTest.

Note: I found that PR #6986 (`fix(frontend): reconstruct ITTAGE target guard by address mode`) already fixed this exact root cause on `kunminghu-v2`, but it has not yet been ported to `kunminghu-v3`.

Logs for both the cross-half trigger (`emu_difftest_clean.log`) and the same-half control (`emu_control_clean.log`) are attached below.

[emu_control_clean.log](https://github.com/user-attachments/files/36371516/emu_control_clean.log)
[emu_difftest_clean.log](https://github.com/user-attachments/files/36371518/emu_difftest_clean.log)

### Expected behavior

Indirect jumps (`jalr`) between validly mapped lower-half and upper-half canonical Sv39 virtual addresses should never raise an Instruction Page Fault (`mcause = 12`). Both `witness.bin` and `control.bin` should complete cleanly with `HIT GOOD TRAP` under NEMU DiffTest, matching NEMU (`af453e6d74`) and the behavior on `kunminghu-v2` after PR #6986.

### Environment

- Hardware
  - Memory (GB): 503 GiB
  - Storage (GB): 376 GiB total (303 GiB available)
- Software
  - Operating system: Rocky Linux 8.7 (Linux 4.18.0-425.10.1.el8_7.x86_64 x86_64)
  - gcc version: gcc (conda-forge gcc 13.4.0-20) 13.4.0
  - clang version: clang version 18.1.8
  - java version: openjdk version "17.0.21.1" 2026-11-17
  - mill version: 0.12.17
  - verilator version: Verilator 5.044 2026-01-01
  - firtool version: CIRCT firtool-1.149.0
  - riscv-gcc version: riscv-none-elf-gcc (GCC) 13.1.0
- Repo
  - XiangShan commit id: `ab701884f1d5605f18db29888a8f1bcfaba12080`
  - NEMU commit id (if difftest failed with NEMU): `af453e6d744ad758af1ee645c4bd7f0899b1b5cd`
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig NUM_CORES=1 EMU_THREADS=2 JVM_XMX=16G`
  - Run command: `./build/emu -i witness.bin --diff=riscv64-nemu-interpreter-so -C 40000 --ram-size=256MB`

### To Reproduce

1. Download and unzip the attached `bug9_xs_0208_repro.zip` (contains `repro_0208_witness.S`, `repro_0208_control.S`, `add_test.ld`, `witness.bin`, and `control.bin`).
2. (Optional) Rebuild from source:
   ```bash
   riscv-none-elf-gcc -march=rv64gc_zicsr_zifencei -mabi=lp64d -mcmodel=medany \
     -nostdlib -nostartfiles -ffreestanding -T add_test.ld repro_0208_witness.S -o witness.elf
   riscv-none-elf-objcopy -O binary --gap-fill=0 witness.elf witness.bin

   riscv-none-elf-gcc -march=rv64gc_zicsr_zifencei -mabi=lp64d -mcmodel=medany \
     -nostdlib -nostartfiles -ffreestanding -T add_test.ld repro_0208_control.S -o control.elf
   riscv-none-elf-objcopy -O binary --gap-fill=0 control.elf control.bin
   ```
3. Run the cross-half trigger workload with NEMU DiffTest:
   ```bash
   ./build/emu -i witness.bin --diff=riscv64-nemu-interpreter-so -C 40000 --ram-size=256MB
   ```
   Observed: After `jalr` at `0x80000158` jumps to `0xffffffc080000200`, commit `[31]` raises a spurious Instruction Page Fault (`cause = 0xc`, `mepc/mtval = 0xffffffc080000200`) and aborts DiffTest.
4. Run the same-half control workload with NEMU DiffTest:
   ```bash
   ./build/emu -i control.bin --diff=riscv64-nemu-interpreter-so -C 40000 --ram-size=256MB
   ```
   Observed: Passes cleanly (`HIT GOOD TRAP at pc = 0x800000f8`).

[bug9_xs_0208_repro.zip](https://github.com/user-attachments/files/36371568/bug9_xs_0208_repro.zip)

### Additional context

Note: AI assistance (Antigravity / Gemini) was used to help organize this report and minimal reproducer; I have manually reviewed the RTL root cause, assembly test, and simulation logs.
