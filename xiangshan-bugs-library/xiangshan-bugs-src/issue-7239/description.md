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

On `kunminghu-v3` (`ab701884f1`), `vstart` only implements the low 7 bits `[6:0]` (`Unprivileged.scala:63,68`, `VlWidth - 2 = 6` for `VLEN = 128`). However, `NewCSR.scala:1037-1040` computes `vstartChange` (which drives `flushPipe`) by comparing the full 64-bit `vstart.w.wdata` against `0.U`:

```scala
val vstartChange = vstart.w.wen && (
  vstart.w.wdata === 0.U && vstart.regOut.vstart.asUInt =/= 0.U ||
  vstart.w.wdata =/= 0.U && vstart.regOut.vstart.asUInt === 0.U
)
```

When `vstart` is currently `1` and software executes `csrw vstart, 0x80`, the stored 7-bit `reg.vstart` transitions from `1` to `0`, but `vstart.w.wdata === 0.U` evaluates to `false`. As a result, `flushPipe` is not asserted, Decode still observes stale `vstart != 0`, and the immediately following legal `vadd.vv` (`0x80000054`) raises a spurious Illegal Instruction exception (`mcause = 2`), causing NEMU DiffTest to fail.

By contrast, the in-test control sequence `csrw vstart, 1` -> `csrw vstart, 0` -> `vadd.vv` (`0x8000003c`) flushes properly and succeeds.

Logs are attached below (`emu_difftest_clean.log`, `emu_nodiff_clean.log`, and `spike_clean.log`).

[emu_difftest_clean.log](https://github.com/user-attachments/files/36371738/emu_difftest_clean.log)
[emu_nodiff_clean.log](https://github.com/user-attachments/files/36371737/emu_nodiff_clean.log)
[spike_clean.log](https://github.com/user-attachments/files/36371739/spike_clean.log)

### Expected behavior

After `csrw vstart, 0x80` truncates the implemented 7-bit `vstart` CSR from `1` to `0`, `vstartChange` should trigger `flushPipe` so that Decode observes the updated `vstart == 0`. The subsequent `vadd.vv v3, v1, v2` at `0x80000054` should execute normally without raising an Illegal Instruction exception (`mcause = 2`), matching both NEMU (`af453e6d74`) and Spike (`6a5a107ef7`, which writes `tohost = 1` at `fin_spec_pass`).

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
  - SPIKE commit id (if difftest failed with SPIKE): `6a5a107ef722680aadb1998e64781388a919748e`
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig NUM_CORES=1 EMU_THREADS=2 JVM_XMX=16G`
  - Run command: `./build/emu -i test.bin --diff=riscv64-nemu-interpreter-so -C 20000 --ram-size=256MB`

### To Reproduce

1. Download and unzip the attached `bug4_xs_0081_repro.zip` (contains `repro_0081_clean.S`, `add_test.ld`, and prebuilt `test.bin`).
2. (Optional) Rebuild from source:
   ```bash
   riscv-none-elf-gcc -march=rv64gcv_zicsr_zifencei -mabi=lp64d -mcmodel=medany \
     -nostdlib -nostartfiles -ffreestanding -T add_test.ld repro_0081_clean.S -o test.elf
   riscv-none-elf-objcopy -O binary --gap-fill=0 test.elf test.bin
   ```
3. Run with NEMU DiffTest:
   ```bash
   ./build/emu -i test.bin --diff=riscv64-nemu-interpreter-so -C 20000 --ram-size=256MB
   ```
   Observed: Commit `[20]` (`ctrl_vadd` at `0x8000003c`, after `vstart: 1 -> 0`) commits cleanly, whereas `[24]` (`trig_vadd` at `0x80000054`, after `vstart: 1 -> 0x80`) raises spurious `cause = 2` (`EX_II`) and triggers a DiffTest abort.
4. (Optional) Verify with Spike:
   ```bash
   spike --isa=rv64gcv_zvl128b_zicsr_zifencei --log-commits --instructions=5000 test.elf
   ```
   Observed: Spike executes `0x80000054` without trapping (`v3 = 0x0b`) and exits cleanly at `fin_spec_pass` (`tohost = 1`).

[bug4_xs_0081_repro.zip](https://github.com/user-attachments/files/36371782/bug4_xs_0081_repro.zip)

### Additional context

Note: AI assistance (Antigravity / Gemini) was used to help organize this report and minimal reproducer; I have manually reviewed the RTL root cause, assembly test, and simulation logs.
