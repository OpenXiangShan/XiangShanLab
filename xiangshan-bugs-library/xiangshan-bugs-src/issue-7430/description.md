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

Tested on `kunminghu-v3` (`015c647a02`, unchanged at `002fcf7cce`). Related: #7429.

Following up on #4764 / #4765: now that the frontend generates `hardwareError` (`EX_HWE = 19`) for `ICache` / `InstrUncache` fetch errors, `NewCSR` still treats every `EX_HWE` as a data-side memory exception:
- `ExceptionNO.getFetchFault` (`package.scala:776`, `ExceptionBundle.scala:50`) omits `EX_HWE`, while `getLoadFault` / `getStoreFault` include it.
- In `TrapEntryMEvent.scala:70-71,89,99` (and `TrapEntryHSEvent.scala:71-72,90,100`, `TrapEntryVSEvent.scala:77-78`), a fetch `EX_HWE` hits `isMemExcp = true` (`tvalFillMemVaddr = true`), so `mtval`/`stval`/`vstval` gets filled with `in.memExceptionVAddr` instead of `trapPC` (or `0`), and `GVA` uses `memIsVirt` instead of `fetchIsVirt`.

Possible fix: pass `excpState.bits.isEnqExcp` (already tracked in `Rob.scala:713`) to `TrapEntry{M,HS,VS}Event` so frontend fetch `EX_HWE` fills `trapPC` (or `0`) + `fetchIsVirt` instead of `memExceptionVAddr`.

### Expected behavior

Per the RISC-V Privileged Architecture Specification (Vol. II, Section 3.1.15–3.1.16 `mcause` / `mtval` for Hardware-Error Exception, and Section 21.2.1 `mstatus.GVA` / `hstatus.GVA`):
- On an instruction-fetch hardware-error exception (`cause = 19`), `mepc` is set to the faulting instruction PC, and `mtval` (`stval`/`vstval`) must be set either to `0` or to the faulting instruction virtual address (`trapPC` / `trapPC + 2` on cross-page fetch).
- `mtval` must never be populated with an unrelated or uninitialized data-side `memExceptionVAddr` (e.g. non-canonical `0x37bdfffe5bdfb987`), and `mstatus.GVA` / `hstatus.GVA` must reflect `fetchIsVirt` rather than `memIsVirt`.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS (Linux x86_64)
  - gcc version: g++ (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - riscv64-linux-gnu-gcc version: riscv64-linux-gnu-gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: java 21.0.12 LTS
  - verilator version: Verilator 5.054 2026-11-01 rev v5.054
- Repo
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`, verified unchanged on `002fcf7cce`)
  - NEMU commit id: `940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401`
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NUM_CORES=1 EMU_TRACE=fst` (`XSTop` unmodified; external `OpenNCB_1.sv` CHI RXDAT `RespErr=2'b10` injection)
  - Run command: `./build/verilator-compile/emu -i b2_mmode_valid_fetch_mtval.bin -F flash_defect_b.bin --diff <nemu-so> -s 491269120 -C 25000`

### To Reproduce

1. Unzip the attached `02_issue1b_trapentry_fetch_hwe_mtval.zip` (contains `b2_mmode_valid_fetch_mtval.S`, `b2_mmode_valid_fetch_mtval.bin`, and `flash_defect_b.bin` which places a valid `nop; ret` at Flash offset `0x40` -> `0x10000040`, routed via `chi_mmioBridge_opt` -> `MMIOBridge` -> `InstrUncache`, bypassing `OpenLLC`).
2. In the external testbench bridge (`OpenNCB_1.sv` / `chi_mmioBridge_opt`, without modifying `XSTop`), set `RespErr = 2'b10 (DERR)` on the `CHI RXDAT` (`CompData`) flit returning `0x10000040`.
3. Run the minimal workload (triggers a benign data-side Load Access Fault at `0x12340`, explicitly clears `csrw mtval, zero`, then jumps to `0x10000040`):
```bash
./build/verilator-compile/emu -i b2_mmode_valid_fetch_mtval.bin -F flash_defect_b.bin \
  --diff <nemu-so> -s 491269120 -C 25000
```
4. Observed result (confirmed in native FST at `trapEntryMEvent`):
   - `trapHandleMod.io_in_trapInfo_bits_trapVec = 0x80000` (`mcause = 0x13 = 19`, `mepc = 0x10000040`)
   - `trapEntryMEvent.in_memExceptionVAddr = 0x37bdfffe5bdfb987`
   - `trapEntryMEvent.out_mtval_bits_ALL = 0x37bdfffe5bdfb987` (written directly into architectural `mtval`, instead of `0x10000040` or `0`).

<details>
<summary>b2_mmode_valid_fetch_mtval.S</summary>

```asm
.section .text
.globl _start
_start:
    lla t0, m_handler
    csrw mtvec, t0
    li s7, 0

    # Unrelated data-side Load Access Fault at VA 0x12340 (unmapped PMA < 0x10000000)
    li t1, 0x12340
    ld t2, 0(t1)

after_laf:
    # Explicitly clear mtval = 0 before faulting fetch
    csrw mtval, zero
    fence
    li s0, 0x10000040     # valid `nop; ret` in Flash, CHI RXDAT injected with DERR
    jalr ra, s0, 0

after_hwe:
    fence
    li a0, 0
    .word 0x0000006b

.align 4
m_handler:
    addi s7, s7, 1
    li t0, 1
    beq s7, t0, handle_laf
    csrr s4, mcause
    csrr s5, mtval
    csrr s6, mepc
    lla t0, after_hwe
    csrw mepc, t0
    mret

handle_laf:
    lla t0, after_laf
    csrw mepc, t0
    mret
```
</details>

[02_issue1b_trapentry_fetch_hwe_mtval.zip](https://github.com/user-attachments/files/36836348/02_issue1b_trapentry_fetch_hwe_mtval.zip)

### Additional context

_No response_
