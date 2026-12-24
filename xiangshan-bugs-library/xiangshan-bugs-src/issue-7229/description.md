### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

When S-mode instruction execution sequentially falls through from a 4 KiB Sv39 page mapped with `PBMT=PMA` (`0`) into an adjacent 4 KiB executable page mapped with `PBMT=NC` (`1`), `IFU` raises a spurious **Instruction Access Fault (`mcause = 1`, `mepc = 0x40001000`, `mtval = 0x40001000`)** on the first instruction of the second page (`0x40001000`).

Key observations from controlled experiments using the exact same page table, physical addresses, instruction bytes, and RWX permissions:
- Every instruction is **strictly 4-byte aligned** and lies completely within its own 4 KiB page (`0x40000FF0..0x40000FFC` in Page 0, `0x40001000..0x40001008` in Page 1; no cross-page instruction).
- **Direct entry (`IFUPBMT02`)** to the exact same `0x40001000` (`PBMT=NC`) executes cleanly with zero faults on both NEMU and `kunminghu-v2` RTL.
- **Sequential fall-through** across `PMA -> PMA` (`IFUPBMT04`) and `NC -> NC` (`IFUPBMT05`) also executes cleanly with zero faults.
- Only **sequential fall-through `PMA -> NC` (`IFUPBMT01`)** traps with `mcause = 1` at `0x40001000`, diverging from NEMU:

| Case | Page 0 PBMT | Page 1 PBMT | Entry | NEMU | `kunminghu-v2` RTL |
|---|---|---|---|---|---|
| **`IFUPBMT01` (Core)** | `PMA (0)` | `NC (1)` | `0x40000FF0` (4B-aligned fall-through) | PASS (`s4=4, s5=2`) | **FAIL** (`EX_IAF`, `mcause=1`, `mepc=mtval=0x40001000`) |
| `IFUPBMT02` (Control) | `PMA (0)` | `NC (1)` | `0x40001000` (direct entry) | PASS (`s5=2`) | PASS |
| `IFUPBMT04` (Control) | `PMA (0)` | `PMA (0)` | `0x40000FF0` (4B-aligned fall-through) | PASS (`s4=4, s5=2`) | PASS |
| `IFUPBMT05` (Control) | `NC (1)` | `NC (1)` | `0x40000FF0` (4B-aligned fall-through) | PASS (`s4=4, s5=2`) | PASS |

*(Supplementary observation `IFUPBMT03`: a 32-bit instruction at `0x40000FFE` straddling `NC -> PMA` also traps with `mcause=1` on RTL while passing on NEMU. Because uncached cross-page instructions involve additional spec considerations noted in #7146, `IFUPBMT01` is the primary clean reproducer.)*

### Expected behavior

Because `kunminghu-v2` executes `0x40001000` (`PBMT=NC`) cleanly on direct entry (`IFUPBMT02`) and on `NC -> NC` sequential fall-through (`IFUPBMT05`), sequential execution from the aligned instruction at `0x40000FFC` (Page 0, `PBMT=PMA`) to the aligned instruction at `0x40001000` (Page 1, `PBMT=NC`) should execute cleanly without raising an Instruction Access Fault. How the microarchitectural IFU groups instructions into a single-line vs. double-line fetch block must not change whether an aligned instruction is architecturally executable.

### Environment

- Hardware
  - Memory (GB):  96GB
- Software
  - Operating system: Linux 6.11.0-26-generic (Ubuntu 24.04)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - verilator version: `Verilator 5.051 devel`
- Repo
  - XiangShan commit id: `1fd6f257` (RTL code verified identical on `kunminghu-v2` HEAD `f2145ad6dd8c` and `master`)
  - NEMU commit id (if difftest failed with NEMU): frozen `riscv64-nemu-interpreter-so` bundled with `kunminghu-v2` difftest runtime
- Build & Run
  - Run command: `emu -F boot.bin -i payload.bin --diff=riscv64-nemu-interpreter-so -C 8000`


### To Reproduce

1. Configure Sv39 (`satp.MODE = 8`), `menvcfg.PBMTE = 1`, full RWX PMP, and an M-mode trap handler (`mtvec`).
2. Map two adjacent 4 KiB executable pages (`R=1, W=1, X=1, A=1, D=1`):                                                                                                                                     
   - `VA_PAGE0 = 0x40000000 -> PA_PAGE0 = 0x80300000`, `PBMT = 0` (`PMA`)
   - `VA_PAGE1 = 0x40001000 -> PA_PAGE1 = 0x80301000`, `PBMT = 1` (`NC`)
3. Place 4-byte-aligned instructions:
   - `0x40000FF0..0x40000FFC`: four `addi s4, s4, 1`
   - `0x40001000..0x40001008`: two `addi s5, s5, 1` followed by `ecall`
4. Enter S-mode via `mret` with `mepc = 0x40000FF0` (`IFUPBMT01`).
   - Observed: after the four `addi s4` instructions retire (`s4 = 4`), `0x40001000` raises `mcause = 1`, `mepc = 0x40001000`, `mtval = 0x40001000`, `s5 = 0` (difftest aborts against NEMU, where `s5 = 1`, `mode = S`, `mcause = 0`).
5. Control (`IFUPBMT02`): keep the exact same image/page tables and only change `mret` entry to `mepc = 0x40001000` -> executes cleanly (`s5 = 2`, zero faults).

[IFUPBMT_01_02_ELF.zip](https://github.com/user-attachments/files/36337555/IFUPBMT_01_02_ELF.zip)

### Additional context

**Suspected RTL root cause (`src/main/scala/xiangshan/frontend/IFU.scala:396-412`, introduced by PR #3873 / #3963):**

```scala
  // FIXME: raise af if one fetch block crosses the cacheable-noncacheable boundary, might not correct
  val f2_mmio_mismatch_exception = VecInit(Seq(
    ExceptionType.none, // mark the exception only on the second line
    Mux(
      // not double-line, skip check
      !fromICache.bits.doubleline || (
        // is double-line, ask for consistent pmp_mmio and itlb_pbmt value
        fromICache.bits.pmp_mmio(0) === fromICache.bits.pmp_mmio(1) &&
          fromICache.bits.itlb_pbmt(0) === fromICache.bits.itlb_pbmt(1)
      ),
      ExceptionType.none,
      ExceptionType.af
    )
  ))

  // merge exceptions
  val f2_exception = ExceptionType.merge(f2_exception_in, f2_mmio_mismatch_exception)
```

When a double-line fetch block starting near the end of Page 0 (`PBMT=PMA`) crosses into Page 1 (`PBMT=NC`), `itlb_pbmt(0) =/= itlb_pbmt(1)` causes `f2_mmio_mismatch_exception(1)` to inject an architectural `ExceptionType.af` onto the entire second cache line.
