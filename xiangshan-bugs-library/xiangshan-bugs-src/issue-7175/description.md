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

In **M-mode**, when both **vsatp and hgatp are Bare** (`vsatp.mode == 0` and `hgatp.mode == 0`, which is the default state after reset), executing the hypervisor memory-access instructions **`hlv` / `hsv` / `hlvx` causes the core to hang**: the instruction never commits (no corresponding commit line in the commit trace), no trap is raised, and the core stalls (`instrCnt` freezes, no `HIT GOOD TRAP`).

Affected instructions (all three reproduced):

| Instruction | Encoding (Chisel BitPat, `?` = don't-care bit) | Behavior |
| ----------- | ---------------------------------------------- | -------- |
| `hlv.w`     | `011010000000?????100?????1110011`             | hangs    |
| `hsv.w`     | `0110101??????????100000001110011`             | hangs    |
| `hlvx.wu`   | `011010000011?????100?????1110011`             | hangs    |

> Encodings are quoted verbatim from XiangShan source `src/main/scala/xiangshan/backend/decode/isa/Instructions.scala` (Chisel `BitPat` definitions), where `?` denotes a don't-care bit.

Deadlock evidence (`emu --dump-commit-trace`, tail of log):

```
[19] commit pc 000000008000002c inst 00a4b023 wen 0 dst 00 data 000000008ffffff8 idx 013 (00)
Core-0 instrCnt = 32, cycleCnt = 8385, IPC = 0.003816
```

The commit stream stops after the `sd` (store) instruction; `hlv.w` produces no commit line, no trap, and `instrCnt` freezes at 32 (prologue + setup instructions) while `cycleCnt` is high (8385), indicating the pipeline is spinning idle.

### Expected behavior

Per the RISC-V Privileged Specification (Hypervisor Extension) for hlv/hsv/hlvx:

- `vsatp.mode = Bare` → stage-1 address translation is skipped (VA is used directly as GPA)
- `hgatp.mode = Bare` → stage-2 address translation is skipped (GPA is used directly as PA)

Therefore, in **M-mode + vsatp=Bare + hgatp=Bare**, hlv/hsv/hlvx should **access memory using the physical address directly** (equivalent to a normal load/store), with no address translation involved.

Reference model Spike exhibits the correct behavior (verified):

```
hlv.w   x12, 0(x9)  →  x12 = 42                  (loads the value correctly)
hsv.w   x10, 0(x9)  →  mem[0x8ffffff8] = 42      (stores correctly)
hlvx.wu x12, 0(x9)  →  x12 = 42                  (loads the value correctly)
```

All three complete normally with no exception. XiangShan should behave identically but instead hangs.

### Environment

- Hardware
  - Memory (GB): 62G
  - Storage (GB): 468G
- Software
  - Operating system: Ubuntu 16.04 host (Linux 4.15.0-142) / Ubuntu 20.04 container
  - gcc version: gcc (Ubuntu 9.4.0-1ubuntu1~20.04.2) 9.4.0
  - java version: openjdk 11.0.27
  - mill version: 0.10.8
  - verilator version: 5.040 (2025-08-30)
- Repo
  - XiangShan commit id: a863b899b17c80936b6a4ada27cfc0ccfaeed5a0
  - NEMU commit id (difftest): 53bcb5686f8fd05248ae98546b7dc04bdca1bbb0
- Build & Run
  - Build command: reused the existing Verilator build (make emu -C build/verilator-compile)
  - Run command: ./emu -i <program.elf> --diff <nemu.so> --dump-commit-trace

### To Reproduce

1. Build the minimal test case (assembly sources attached: `repro/hlv_w.S`, `repro/hsv_w.S`, `repro/hlvx_wu.S`):

```asm
# hlv_w.S — execute hlv.w in M-mode with both satp modes Bare
    li   x9, 0x8ffffff8
    li   x10, 42
    sd   x10, 0(x9)
    hlv.w x12, 0(x9)
```

2. Compile to ELF with the RISC-V toolchain (prebuilt binaries attached: `repro/hlv_w.elf`):

```bash
riscv64-unknown-elf-gcc -march=rv64imafdch -mabi=lp64d -nostdlib -T <linker.ld> hlv_w.S -o hlv_w.elf
```

3. Run on XiangShan emu (M-mode, vsatp/hgatp default to Bare):

```bash
./emu -i hlv_w.elf --diff riscv64-nemu-interpreter-so --dump-commit-trace
```

4. Observe: `hlv.w` produces no commit, no trap, and `instrCnt` freezes — the core hangs (attachment `repro/xiangshan_deadlock_trace.txt`).

5. Cross-check: the same ELF runs correctly on Spike (`spike -d hlv_w.elf` reads x12=42; attachment `repro/spike_expected.txt`).

> Attachments: the `repro/` directory contains 3 minimal assembly sources, 3 compiled ELF binaries, the XiangShan deadlock trace, and the Spike expected behavior.

[repro.zip](https://github.com/user-attachments/files/36080791/repro.zip)

### Additional context

The root cause is in the XiangShan MMU stage-2 translation selection logic. The latest `kunminghu-v3` branch centralizes this into the `getS2xlate` function (`src/main/scala/xiangshan/cache/mmu/MMUConst.scala:194`):

```scala
// Select translation stages from virtual mode and the VS/G-stage page-table modes
def getS2xlate(isVirt: Bool, vsatpMode: UInt, hgatpMode: UInt): UInt = {
    MuxCase(noS2xlate, Seq(
      !isVirt -> noS2xlate,
      (vsatpMode =/= 0.U && hgatpMode =/= 0.U) -> allStage,
      (vsatpMode === 0.U) -> onlyStage2,      // ← BUG: does not exclude hgatpMode === 0 (Bare)
      (hgatpMode === 0.U) -> onlyStage1
    ))
}
```

**The bug**: the `(vsatpMode === 0.U) -> onlyStage2` arm does not exclude the case `hgatpMode === 0.U` (Bare).

When hlv/hsv/hlvx executes in M-mode with vsatp=Bare and hgatp=Bare:

- `isVirt = true` (the hyperinst flag is set)
- the `(vsatpMode === 0.U) -> onlyStage2` arm is taken, incorrectly requesting **stage-2 translation**
- but stage-2 translation should be skipped when hgatp=Bare (no G-stage page table), so the PTW enters the onlyStage2 path and can never complete → **hang**

The correct behavior is `noS2xlate` (both Bare = direct physical access).

**Suggested fix** (the `(vsatpMode === 0.U)` arm should additionally require a non-Bare hgatp):

```scala
def getS2xlate(isVirt: Bool, vsatpMode: UInt, hgatpMode: UInt): UInt = {
    MuxCase(noS2xlate, Seq(
      !isVirt -> noS2xlate,
      (vsatpMode =/= 0.U && hgatpMode =/= 0.U) -> allStage,
      (vsatpMode === 0.U && hgatpMode =/= 0.U) -> onlyStage2,  // onlyStage2 only when hgatp enabled
      (vsatpMode === 0.U && hgatpMode === 0.U) -> noS2xlate,   // both Bare → physical address
      (hgatpMode === 0.U && vsatpMode =/= 0.U) -> onlyStage1
    ))
}
```

(Equivalently: reorder so `hgatpMode === 0.U -> onlyStage1` is checked before `vsatpMode === 0.U -> onlyStage2`, and explicitly route the both-Bare case to `noS2xlate`.)
