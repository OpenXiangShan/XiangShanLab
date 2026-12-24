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

In a 1-core `KunminghuV2Config` run with a testbench-only `SimMMIO` peripheral that delays AXI4 write commit (`B` response) while serving independent AXI4 reads in 1 cycle, executing `sw`, `fence iorw, iorw`, and `lw` to the same `PBMT=NC` MMIO address (`0x40070100`, initialized to `0x11111111`) returns the stale pre-write value (`0x11111111` instead of `0x22220000`) on all 16 iterations (`STALE=00000010`). Changing only the PTE `PBMT` field from `NC` to `IO` (a 1-byte difference in the binary) eliminates all stale reads (`STALE=00000000`). Under Svpbmt (`svpbmt.adoc`, `norm:Svpbmt_io_pma_nc_pbmt_obey_rvwmo` and `norm:Svpbmt_io_pma_nc_pbmt_treated_as_io_and_memory`), accesses to an I/O PMA region mapped with `PBMT=NC` obey RVWMO and are ordered as both I/O and main memory by `FENCE`, so returning the pre-write value violates RVWMO preserved program order rule 4 (`norm:rvwmo_ppo_sync1`) and the Load Value Axiom (`norm:rvwmo_ld_val_axiom_list`).

On `kunminghu-v2 @ f2145ad6dd` (`src/main/scala/top/Top.scala:143-159`), `chi_mmioBridge_opt` instantiates `OpenNCB` (`5073e2c2ef`, pinned via `openLLC @ 9e6f78209b`) with `axiMasterOrder = EnumAXIMasterOrder.None` and `writeNoError = true`. In `coupledL2 @ 88c39b9e3e` (`src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:81,264-269`), `bufferableNC` is `true`, so a `PBMT=NC` MMIO access sets `memAttr.ewa = true` (with `device = true`), whereas `PBMT=IO` sets `memAttr.ewa = false`.

In `NCBUpstreamRXREQ.scala`, `Comp.barrier.CHICancelOrAXIBresp` waits for the AXI write response when `axiMasterOrder == EnumAXIMasterOrder.None` (even when `EWA` is set) outside Issue B, whereas `CompDBIDResp.valid` uses logical OR (`CHIFieldMemAttr.EWA.is(regRXREQ) || (paramNCB.axiMasterOrder != EnumAXIMasterOrder.None).B`) and therefore asserts whenever `EWA` is set regardless of `axiMasterOrder`:

```scala
// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:482-512
    io.queueAllocate.bits.op.chi.Comp.barrier.CHICancelOrAXIBresp   := (
        logicTransactionWrite
    ) && {
        if (paramCHI.issue == EnumCHIIssue.B)
            (!CHIFieldMemAttr.EWA.is(regRXREQ) && (
                (paramNCB.axiMasterOrder == EnumAXIMasterOrder.None ).B ||
                (paramNCB.writeNoError   == false                   ).B))
        else
            (!CHIFieldMemAttr.EWA.is(regRXREQ) || (
                (paramNCB.axiMasterOrder == EnumAXIMasterOrder.None ).B ||
                (paramNCB.writeNoError   == false                   ).B))
    }

    // allocate CHI operation 'DBIDResp'
    io.queueAllocate.bits.op.chi.DBIDResp.valid := (
        logicTransactionWrite
    ) && !io.queueAllocate.bits.op.chi.CompDBIDResp.valid

    // allocate CHI operation 'CompDBIDResp'
    io.queueAllocate.bits.op.chi.CompDBIDResp.valid := (
        logicTransactionWrite
    ) && (paramNCB.writeNoError            == true ).B &&
         (paramNCB.writeCompPreferSeperate == false).B && (
        (CHIFieldMemAttr.EWA.is(regRXREQ)) || (paramNCB.axiMasterOrder != EnumAXIMasterOrder.None).B
    )
```

For `WriteNoSnpPtl` with `writeNoError == true`, AXI `AW` is held until `CHIWriteBackData` arrives:

```scala
// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:532-535
    io.queueAllocate.bits.op.axi.WriteAddress.valid     := logicTransactionWrite
    io.queueAllocate.bits.op.axi.WriteAddress.barrier.CHIWriteBackData := {
        (paramNCB.writeNoError == true).B && !uDecoder.is(WriteNoSnpFull)
    } || paramNCB.axiAWAfterFirstData.B
```

Because `chi_mmioBridge_opt` sets `axiMasterOrder = EnumAXIMasterOrder.None`, no AXI-side write-to-read ordering dependency is allocated:

```scala
// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:575-578
        case EnumAXIMasterOrder.None => {
            io.queueAllocate.bits.order.valid   := false.B
            io.queueAllocate.bits.order.index   := DontCare
        }
```

As a result, `OpenNCB` sends `CompDBIDResp` to the core immediately after receiving `WriteNoSnpPtl`—before write data arrives, before AXI `AW`/`W` are issued, and before AXI `B` completes. The core retires `sw` and `fence iorw, iorw` and issues `ReadNoSnp`, which `OpenNCB` forwards as an AXI `AR` with a different ID and `order.valid = false`. On an AXI4 peripheral whose write commit is slower than reads, `AR`/`R` completes ahead of `B` and returns stale data.

### Expected behavior

For a `PBMT=NC` MMIO write (`sw`) followed by `fence iorw, iorw` and `lw` to the same address, the write does not complete ahead of its AXI write response when `axiMasterOrder = EnumAXIMasterOrder.None`, and the subsequent `lw` observes the written value (`0x22220000`, `STALE=00000000`) even when the MMIO slave delays write commit relative to reads.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd` (`coupledL2` `88c39b9e3e`, `openLLC` `9e6f78209b`, `OpenNCB` `5073e2c2ef`), `KunminghuV2Config`, 1 core, Verilator emu (`--no-diff`, default assertions enabled).
- All `XSTop`, `OpenNCB_1`, `NCBUpstreamRXREQ_1`, and `MMIOBridge` RTL is unmodified. Only the external `SimMMIO` testbench peripheral (`AXI4IntrGenerator.sv` + `xs_mmio_wdelay.cpp`, provided in `testbench/` inside the attachment) is replaced to add a runtime-parameterized AXI4-compliant multi-cycle write-commit delay (`XS_MMIO_WDELAY`).
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[openncb-early-compdbidresp-stale-mmio.zip](https://github.com/user-attachments/files/36754876/openncb-early-compdbidresp-stale-mmio.zip)

Attachment: `openncb-early-compdbidresp-stale-mmio.zip`. It contains `b2-mmio-nc-stale.S`, `link.ld`, `b2-nc-stale-mmio.bin`, `control-io-mmio.bin`, `build.sh` (rebuilds both images and checks `SHA256SUMS`), `SHA256SUMS`, `testbench/AXI4IntrGenerator.sv`, `testbench/xs_mmio_wdelay.cpp`, and a short README.

Copy `testbench/AXI4IntrGenerator.sv` over the generated `build/rtl/AXI4IntrGenerator.sv`, add `testbench/xs_mmio_wdelay.cpp` to `difftest/src/test/csrc/common/`, and build `emu` with the command in Environment. Then rebuild the images and run:

```bash
unzip openncb-early-compdbidresp-stale-mmio.zip -d repro && cd repro
sh build.sh

XS_MMIO_WDELAY=0  ./build/emu -i b2-nc-stale-mmio.bin --no-diff -C 30000
XS_MMIO_WDELAY=80 ./build/emu -i b2-nc-stale-mmio.bin --no-diff -C 30000
XS_MMIO_WDELAY=80 ./build/emu -i control-io-mmio.bin  --no-diff -C 30000
```

Under `--no-diff`, the `0x6b` trap prints `HIT GOOD TRAP` regardless of `a0`; pass/fail is distinguished by the UART `STALE=...` line and exit PC (`0x800002d0` sets `a0=0`, `0x800002c4` sets `a0=1`).

| Image | `XS_MMIO_WDELAY` | PBMT | Result |
|---|---|---|---|
| `b2-nc-stale-mmio.bin` | `0` | `NC` | `STALE=00000000 EXP=00000000 GOT=00000000 ITER=00000000`, `pc = 0x800002d0`, `instrCnt = 11003`, `cycleCnt = 15083` |
| `b2-nc-stale-mmio.bin` | `80` | `NC` | `STALE=00000010 EXP=22220000 GOT=11111111 ITER=00000000`, `pc = 0x800002c4`, `instrCnt = 11039`, `cycleCnt = 15049` |
| `control-io-mmio.bin` | `80` | `IO` | `STALE=00000000 EXP=00000000 GOT=00000000 ITER=00000000`, `pc = 0x800002d0`, `instrCnt = 11003`, `cycleCnt = 17082` |

Waveform trace for `b2-nc-stale-mmio.bin` with `XS_MMIO_WDELAY=80` (iteration 0):

| Cycle | Module / Channel | Event |
|---|---|---|
| `6549` | `chi_mmioBridge_opt.uNCB200.io_chi_rxreq` | `WriteNoSnpPtl` (`Opcode=0x1c`, `TxnID=0x800`, `Addr=0x40070100`, `Order=0x3`, `MemAttr=0x3`) |
| `6553` | `chi_mmioBridge_opt.uNCB200.io_chi_txrsp` | Early `CompDBIDResp` (`Opcode=0x5`, `TxnID=0x800`, `DBID=0x0`), 106 cycles before AXI `B` |
| `6560` | `chi_mmioBridge_opt.uNCB200.io_chi_rxdat` | Write data `0x22220000` (`Opcode=0x3`, `NCBWrDataCompAck`) |
| `6564` | `chi_mmioBridge_opt.uNCB200.io_axi_{aw,w}` | `AW` (`id=0x0`, `addr=0x40070100`) and `W` (`data=0x22220000`, `strb=0xf`) fire |
| `6570` | `l_simMMIO.intrGen.auto_in_{aw,w}` | `AW` (`id=0x1`, `addr=0x40070100`) and `W` (`data=0x22220000`, `strb=0xf`) enter `intrGen` |
| `6572` | `l_simMMIO.intrGen` | `q_cnt=1`, `q_wr_ptr=2`, `q_rd_ptr=1`, `q_countdown[1]=80` |
| `6625` | `chi_mmioBridge_opt.uNCB200.io_chi_rxreq` | `ReadNoSnp` (`Opcode=0x4`, `TxnID=0x800`, `Addr=0x40070100`, `Order=0x3`, `MemAttr=0x3`) after `sw` and `fence iorw, iorw` retired |
| `6628` | `chi_mmioBridge_opt.uNCB200.io_axi_ar` | `AR` (`id=0x1 != aw.id=0x0`, `addr=0x40070100`) fires while write `id=0x0` is still unacknowledged |
| `6632` | `chi_mmioBridge_opt.uNCB200.io_chi_txrsp` | `ReadReceipt` (`Opcode=0x8`, `TxnID=0x800`, `DBID=0x1`) |
| `6634` | `l_simMMIO.intrGen.auto_in_ar` | `AR` (`id=0x2`, `addr=0x40070100`) accepted while `q_cnt=1`, `b_valid_q=0` |
| `6635` | `l_simMMIO.intrGen.auto_in_r` | Returns stale `0x11111111` (`id=0x2`, `resp=0x0`, `last=1`), 18 cycles before `intrGen` `B` |
| `6642` | `chi_mmioBridge_opt.uNCB200.io_axi_r` | Returns stale `0x11111111` (`id=0x1`) to `OpenNCB_1` |
| `6646` | `chi_mmioBridge_opt.uNCB200.io_chi_txdat` | Sends stale `CompData` `0x11111111` (`Opcode=0x4`) to Core 0 |
| `6653` | `l_simMMIO.intrGen.auto_in_b` | `q_cnt=0`, `test_regs[0]` updated to `0x22220000`, `B` (`id=0x1`, `resp=0x0`) fires |
| `6659` | `chi_mmioBridge_opt.uNCB200.io_axi_b` | `B` (`id=0x0`) arrives at `OpenNCB_1` (17 cycles after `io_axi_r`, 13 cycles after `CompData`) |

### Additional context

_No response_
