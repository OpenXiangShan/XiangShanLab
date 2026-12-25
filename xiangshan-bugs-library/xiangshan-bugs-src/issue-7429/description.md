### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

Tested on `kunminghu-v3` (`015c647a02`, unchanged at `002fcf7cce`).

When a frontend instruction fetch raises `hardwareError` (`cause = 19`, from `ICache` ECC/parity error or `InstrUncache` `corrupt && !denied`):
- `IFU` prioritizes `ExceptionType.Hwe` over RVC illegal decode (`Ifu.scala:604,714`) and passes `exceptionVec(hardwareError) = 1` to `IBuffer`.
- In `src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala:173-175`, `DecodeStage` still decodes the corrupted instruction bits and unconditionally asserts `illegalInstr` / `virtualInstr`:
  ```scala
  bits.exceptionVec extendFrom mopInfo.exceptionVec
  bits.exceptionVec(illegalInstr) := mopInfo.exceptionVec(illegalInstr) || uopInfo.exceptionII
  bits.exceptionVec(virtualInstr) := uopInfo.exceptionVI
  ```
- Because `ExceptionNO.priorities` (`package.scala:782-802`) ranks `illegalInstr (2)` and `virtualInstr (22)` above `hardwareError (19)` (last), `TrapHandleModule` sees both bit 19 and bit 2 set (`trapVec = 0x80004`) and reports `cause = 2` instead of `19`.

Possible fix: gate `uopInfo.exceptionII` / `uopInfo.exceptionVI` with `!mopInfo.exceptionVec.orR` in `DecodeStage.scala:174-175` (keeping LSU `loadAccessFault > hardwareError` ordering intact in `ExceptionNO.priorities`).

### Expected behavior

Per the RISC-V Privileged Architecture Specification (Vol. II, Section 3.1.15 `mcause` — Hardware-Error Exception, cause 19, and Synchronous Exception Priority):
- A hardware-error exception is expected to be recognized at the point in the priority order where the hardware error is discovered (instruction fetch, prior to instruction decode).
- Once an instruction fetch fails with a hardware error (corrupted instruction bytes), decoding those corrupted bits must not override `cause = 19` with decode-stage `Illegal instruction (2)` or `Virtual instruction (22)`.
- In the reproducer below (`medeleg = 1 << 2`, `medeleg[19] = 0`), the poisoned fetch in S-mode should trap to M-mode (`mtvec`) with `mcause = 19` (`M=0000000000000013`), matching `IFU`'s own precedence rule (`Ifu.scala:604,714`). Instead, it traps to S-mode (`stvec`) with `scause = 2` (`S=0000000000000002`), bypassing M-mode.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS (Linux x86_64)
  - gcc version: g++ (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - riscv64-linux-gnu-gcc version: riscv64-linux-gnu-gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: java 21.0.12 LTS
  - verilator version: Verilator 5.054 2026-11-01 rev v5.054
- Repo
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`, verified unchanged on `002fcf7cce`)
  - XSCache submodule commit id: `5a6ef527d87d05c90dce44ca86815b1c29ee4dd7`
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NUM_CORES=1 EMU_TRACE=fst` (unmodified upstream RTL)
  - Run command: `./build/verilator-compile/emu -i repro_1a_icache.bin --no-diff -s 491269120 -C 30000`

### To Reproduce

Reproduces directly on unmodified upstream `kunminghu-v3` `build/emu` using the built-in `L1ICacheCtrl` (`0x38022080`) ICache DataArray parity error injector (zero RTL patch):

1. Unzip the attached `01_issue1a_decodestage_fetch_hwe.zip` (contains `repro_1a_icache.S` and prebuilt `repro_1a_icache.bin`), or rebuild from source:
```bash
riscv64-linux-gnu-gcc -march=rv64gc -mabi=lp64 -fno-pic -mcmodel=medany \
  -nostdlib -nostartfiles -Wl,-Ttext=0x80000000,--build-id=none \
  -o repro_1a_icache.elf repro_1a_icache.S
riscv64-linux-gnu-objcopy -O binary -j .text repro_1a_icache.elf repro_1a_icache.bin
```

2. Run on unmodified `kunminghu-v3` `emu`:
```bash
./build/verilator-compile/emu -i repro_1a_icache.bin --no-diff -s 491269120 -C 30000
```

3. Observed UART output (S-mode handler runs with `scause = 2`, M-mode bypassed):
```text
S=0000000000000002
E=0000000080000200
T=0000000000000000
```

<details>
<summary>repro_1a_icache.S</summary>

```asm
.section .text
.globl _start
_start:
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    lla t0, m_handler
    csrw mtvec, t0
    lla t0, s_handler
    csrw stvec, t0

    # Warm ICache line at target_line_1a (0x80000200)
    lla t0, target_line_1a
    jalr ra, t0, 0
    fence

    # Inject ICache DataArray parity error (overwrites line data with 0x00000000 + bad parity)
    li t1, 0x38022080
    lla t2, target_line_1a
    sd t2, 8(t1)
    li t3, 0x0b           # enable=1, inject=1, iTarget=DataArray(2)
    sd t3, 0(t1)
    fence
poll_1a:
    ld t4, 0(t1)
    srli t4, t4, 4
    andi t4, t4, 7
    li t5, 1
    beq t4, t5, poll_1a
    li t5, 2
    bne t4, t5, inj_fail

    # Delegate Illegal Instruction (bit 2) to S-mode; keep Hardware Error (bit 19) in M-mode
    li t0, (1 << 2)
    csrw medeleg, t0

    # Enter S-mode and jump to poisoned target_line_1a (0x80000200)
    csrw satp, zero
    li t0, (3 << 11)
    csrc mstatus, t0
    li t0, (1 << 11)
    csrs mstatus, t0
    lla t0, smode_entry
    csrw mepc, t0
    mret

.align 4
smode_entry:
    lla s0, target_line_1a
    jalr ra, s0, 0
    li a0, 99
    .word 0x0000006b

.align 4
m_handler:
    li a1, 'M'
    csrr a2, mcause
    call print_kv
    li a1, 'E'
    csrr a2, mepc
    call print_kv
    li a1, 'T'
    csrr a2, mtval
    call print_kv
    li a0, 0
    .word 0x0000006b

.align 4
s_handler:
    li a1, 'S'
    csrr a2, scause
    call print_kv
    li a1, 'E'
    csrr a2, sepc
    call print_kv
    li a1, 'T'
    csrr a2, stval
    call print_kv
    li a0, 2
    .word 0x0000006b

inj_fail:
    li a1, 'F'
    mv a2, t4
    call print_kv
    li a0, 77
    .word 0x0000006b

print_kv:
    li t0, 0x40600004
    sw a1, 0(t0)
    li t1, '='
    sw t1, 0(t0)
    li t2, 60
1:
    srl t3, a2, t2
    andi t3, t3, 0xf
    li t4, 10
    blt t3, t4, 2f
    addi t3, t3, ('a' - 10)
    j 3f
2:
    addi t3, t3, '0'
3:
    sw t3, 0(t0)
    addi t2, t2, -4
    bgez t2, 1b
    li t1, 10
    sw t1, 0(t0)
    ret

.balign 256
target_line_1a:
    ret
```
</details>

[01_issue1a_decodestage_fetch_hwe.zip](https://github.com/user-attachments/files/36836203/01_issue1a_decodestage_fetch_hwe.zip)

### Additional context

_No response_
