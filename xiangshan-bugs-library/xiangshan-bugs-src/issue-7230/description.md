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

When a 32-bit instruction starts at the last 2 bytes of a 4 KiB Sv39 page mapped with `PBMT=NC` (`VA_PAGE0 + 0xFFE = 0x40000FFE`) and its upper halfword on the next 4 KiB page (`VA_PAGE1 = 0x40001000`) raises an **Instruction Page Fault (`mcause = 12`)** (either because Page 1 is unmapped `V=0` or mapped non-executable `X=0`), `kunminghu-v2` traps with the correct `mcause = 12` and `mepc = 0x40000FFE`, **but writes `mtval = 0x40000FFE` (`pc`) instead of `0x40001000` (`pc + 2`)**.

For the exact same 32-bit instruction when Page 0 is mapped with `PBMT=PMA` (`0`), `kunminghu-v2` correctly writes `mtval = 0x40001000` (`pc + 2`).

Direct RTL `--dump-commit-trace` CSR readback comparison:

| CSR | Spec Expected | `IFUNCTV01` (`PBMT=NC` → unmapped `V=0`) | `IFUNCTV03` (`PBMT=NC` → `X=0`) | `IFUNCTV02` (`PBMT=PMA` → unmapped `V=0`, control) |
|---|---|---|---|---|
| `mcause` | `12` | `12` | `12` | `12` |
| `mepc` | `0x40000FFE` | `0x40000FFE` | `0x40000FFE` | `0x40000FFE` |
| `mtval` | `0x40001000` | **`0x40000FFE` (WRONG)** | **`0x40000FFE` (WRONG)** | `0x40001000` (OK) |

Note: `emu --diff` masks this bug because XiangShan Difftest syncs/copies `mtval` from DUT to REF on trap; inspecting `mtval` in software (`csrr t6, mtval`) or via `--dump-commit-trace` immediately exposes the wrong CSR writeback, and standalone NEMU passes all 3 cases with `mtval = 0x40001000`.

### Expected behavior

Per **RISC-V Privileged ISA 1.13** (*Machine Trap Value Register*, `src/machine.adoc#L1871-L1905`), on machines supporting variable-length instructions, when an instruction-fetch page fault writes a nonzero `mtval`, `mtval` must point to the portion of the instruction that actually caused the fault (`pc + 2 = 0x40001000`), while `mepc` points to the starting address of the instruction (`pc = 0x40000FFE`). Both `PBMT=NC` and `PBMT=PMA` should report `mtval = 0x40001000`.

### Environment

- Hardware
  - Memory (GB): 96 GiB
- Software
  - Operating system: Linux 6.11.0-26-generic (Ubuntu 24.04)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - verilator version: `Verilator 5.051 devel`
- Repo
  - XiangShan commit id: `1fd6f257` (RTL code verified identical on `kunminghu-v2` HEAD `f2145ad6dd8c` and `master`)
  - NEMU commit id (if difftest failed with NEMU): frozen `riscv64-nemu-interpreter-so` bundled with `kunminghu-v2` difftest runtime
- Build & Run
  - Run command: `emu -F boot.bin -i payload.bin --diff=riscv64-nemu-interpreter-so -C 6000 --dump-commit-trace -b 0 -e 6000`


### To Reproduce

1. Configure Sv39 (`satp.MODE = 8`), `menvcfg.PBMTE = 1`, full RWX PMP, and an M-mode trap handler (`mtvec`) that reads `mcause`, `mepc`, and `mtval` into GPRs and checks `mcause == 12`, `mepc == 0x40000FFE`, `mtval == 0x40001000`.
2. Map `VA_PAGE0 = 0x40000000 -> PA_PAGE0 = 0x80300000` (`R=1, W=1, X=1, A=1, D=1`, `PBMT = 1 (NC)`).
3. Leave `VA_PAGE1 = 0x40001000` unmapped (`V=0`, `IFUNCTV01`) or mapped with `X=0, PBMT=NC` (`IFUNCTV03`).
4. Place a 32-bit `addi s5, s5, 1` at `PA_PAGE0 + 0xFFE` (spanning `0x40000FFE..0x40001001`).
5. Enter S-mode via `mret` with `mepc = 0x40000FFE`.
   - Observed on `kunminghu-v2` RTL: `mcause = 12`, `mepc = 0x40000FFE`, **`mtval = 0x40000FFE`** (fails the `mtval == 0x40001000` check).
6. Control (`IFUNCTV02`): change Page 0 `PBMT` to `0 (PMA)` -> `mcause = 12`, `mepc = 0x40000FFE`, **`mtval = 0x40001000`** (passes).

[IFUNCTV_01_02_03_ELF.zip](https://github.com/user-attachments/files/36338106/IFUNCTV_01_02_03_ELF.zip)

### Additional context

**Suspected RTL root cause (`src/main/scala/xiangshan/frontend/IFU.scala:752-771, 1072-1075`, introduced by PR #4301):**

```scala
    is(m_waitResp) {
      when(fromUncache.fire) {
        val isRVC        = fromUncache.bits.data(1, 0) =/= 3.U
        val busException = ExceptionType.fromTilelink(fromUncache.bits.corrupt)
        val crossPageException = Mux(!isRVC && isLastInLine(f3_paddrs(0)), f3_exception(1), ExceptionType.none)
        val exception = ExceptionType.merge(busException, crossPageException)

        val needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)
        mmio_state      := Mux(needResend, m_sendTLB, m_waitCommit)
        mmio_exception  := exception
        mmio_is_RVC     := isRVC
        mmio_has_resend := needResend
        ...
      }
    }
```

And at `IFU.scala:1072-1075`:

```scala
    io.toIbuffer.bits.exceptionType(0) := mmio_exception
    // exception can happens in next page only when resend
    io.toIbuffer.bits.crossPageIPFFix(0) := mmio_has_resend && ExceptionType.hasException(mmio_exception)
```
                                                                                                                                                                                                            
When `f3_exception(1)` already holds the second page's `ExceptionType.pf`, `needResend` is gated off by `!ExceptionType.hasException(exception)`, so `mmio_has_resend` stays `false`, forcing `crossPageIPFFix(0)` to `false` and causing the backend trap handler to write `trapPC` (`0x40000FFE`) instead of `trapPC + 2` (`0x40001000`).

*(Static RTL inspection note — not dynamically tested in `IFUNCTV01..03`: at `IFU.scala:1020`, `gpaddrMem_wdata.gpaddr := Mux(f3_req_is_mmio, mmio_resend_gpaddr, f3_gpaddr)` also appears to forward `mmio_resend_gpaddr = 0` instead of `f3_gpaddr` when `crossPageException === ExceptionType.gpf`.)*
