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

When IFU uses the blocking iTLB port (port 2) to re-translate an 8-byte-crossing 32-bit instruction in an uncacheable (`PBMT = IO`) page after switching from HS-mode (`noS2xlate = 0`) to VS-mode (`allStage = 3`), if port 2 asserts `io.ptw.req(2).fire` on the exact cycle an earlier port 0/1 PTW response for the same page arrives at iTLB, port 2 rejects the valid PTW response and permanently deadlocks the frontend. With no page fault, no `sfence`/`sinval`, and no RTL assertion, Core 0 commits zero instructions for 15,000 cycles and terminates with `ABORT`.

In `Frontend.scala`, iTLB port 2 is the sole blocking port (`handle_block`) and serves `ifu.io.iTLBInter`:

```scala
// src/main/scala/xiangshan/frontend/Frontend.scala:177-180
  val itlb =
    Module(new TLB(coreParams.itlbPortNum, nRespDups = 1, Seq.fill(PortNumber)(false) ++ Seq(true), itlbParams))
  itlb.io.requestor.take(PortNumber) zip icache.io.itlb foreach { case (a, b) => a <> b }
  itlb.io.requestor.last <> ifu.io.iTLBInter // mmio may need re-tlb, blocked
```

In `IFU.scala`, a non-RVC instruction crossing an 8-byte boundary (`offset +6`) in an uncacheable page enters `m_sendTLB`, sends a single blocking request on port 2, and waits indefinitely in `m_tlbResp` for `io.iTLBInter.resp.fire`:

```scala
// src/main/scala/xiangshan/frontend/IFU.scala:764-781
        val needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)
        mmio_state      := Mux(needResend, m_sendTLB, m_waitCommit)
        ...
    is(m_sendTLB) {
      mmio_state := Mux(io.iTLBInter.req.fire, m_tlbResp, m_sendTLB)
    }

    is(m_tlbResp) {
      when(io.iTLBInter.resp.fire) {
        // we are using a blocked tlb, so resp.fire must have !resp.bits.miss
        assert(!io.iTLBInter.resp.bits.miss, "blocked mode iTLB miss when resp.fire")
```

In `TLB.scala`, `handle_block` registers `miss_req_s2xlate_reg` only on `io.ptw.req(idx).fire`, yet compares that stale register directly against `io.ptw.resp.bits.s2xlate` in the same cycle. Simultaneously, `io.ptw.req(idx).fire` clears `miss_req_v` while `resp(idx).fire` remains false so `miss_v` stays latched at `true.B`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:639-652
    val miss_req_s2xlate_reg = RegEnable(miss_req_s2xlate, io.ptw.req(idx).fire)
    val hit = io.ptw.resp.bits.hit(miss_req_vpn, csr.satp.asid, csr.vsatp.asid, csr.hgatp.vmid, allType = true, ignoreAsid = false) && io.ptw.resp.valid && miss_req_s2xlate_reg === io.ptw.resp.bits.s2xlate

    val new_coming_valid = WireInit(false.B)
    new_coming_valid := req_in(idx).fire && !req_in(idx).bits.kill && !flush_pipe(idx)
    val new_coming = GatedValidRegNext(new_coming_valid)
    val miss_wire = new_coming && missVec(idx)
    val miss_v = ValidHoldBypass(miss_wire, resp(idx).fire, flush_pipe(idx))
    val miss_req_v = ValidHoldBypass(miss_wire || (miss_v && flush_mmu && !mmu_flush_pipe),
      io.ptw.req(idx).fire || resp(idx).fire, flush_pipe(idx))

    // when ptw resp, check if hit, reset miss_v, resp to lsu/ifu
    resp(idx).valid := req_out_v(idx) && !(miss_v && portTranslateEnable(idx))
    when (io.ptw.resp.fire && hit && req_out_v(idx) && portTranslateEnable(idx)) {
```

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:691-694
    val ptw_req = io.ptw.req(idx)
    ptw_req.valid := miss_req_v
    ptw_req.bits.vpn := miss_req_vpn
    ptw_req.bits.s2xlate := miss_req_s2xlate
```

Because `miss_req_s2xlate_reg` still holds `0` (`noS2xlate`) from the previous HS-mode request on the exact cycle `io.ptw.req(2).fire` and `io.ptw.resp.valid` (`s2xlate = 3`, `allStage`) coincide, `hit` evaluates to `false`, `resp(2).valid` stays `0`, `miss_req_v` clears to `0`, and `miss_v` stays stuck at `1`. From the next cycle onward, `miss_req_s2xlate_reg` finally updates to `3`, but no further PTW request is issued (`miss_req_v = 0`) and IFU remains wedged in `m_tlbResp` forever.

Key cycles observed in `itlb-port2-deadlock.bin` vs `control-nobubble.bin`:

| Image | Cycle | `mmio_state` | `req2_v/r` | `ptw_req_2_v` | `ptw_resp_v` | `resp_s2x` | `miss_req_s2xlate_reg` | `miss_v` | `miss_req_v` | `resp2_v` |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|
| `itlb-port2-deadlock.bin` | 40851 | 4 (`m_sendTLB`) | 1/1 | 0 | 0 | 3 | 0 | 0 | 0 | 0 |
| `itlb-port2-deadlock.bin` | 40852 | 5 (`m_tlbResp`) | 0/0 | 1 | 1 | 3 | 0 | 1 | 1 | 0 |
| `itlb-port2-deadlock.bin` | 40853+ | 5 (`m_tlbResp`) | 0/0 | 0 | 0 | 3 | 3 | 1 | 0 | 0 |
| `control-nobubble.bin` | 40734 | 5 (`m_tlbResp`) | 0/0 | 1 | 0 | 3 | 0 | 1 | 1 | 0 |
| `control-nobubble.bin` | 40735 | 5 (`m_tlbResp`) | 0/1 | 0 | 1 | 3 | 3 | 1 | 0 | 1 |
| `control-nobubble.bin` | 40736 | 6 (`m_sendPMP`) | 0/1 | 0 | 0 | 3 | 3 | 0 | 0 | 0 |

### Expected behavior

Port 2 matches the same-cycle PTW response using the current `miss_req_s2xlate` (`3`), asserts `resp(2).valid`, clears `miss_v`, and finishes executing the VS-mode instruction (`OK` and `HIT GOOD TRAP`).

### Environment

- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[itlb-port2-stale-s2xlate-deadlock.zip](https://github.com/user-attachments/files/36614965/itlb-port2-stale-s2xlate-deadlock.zip)

Attachment: `itlb-port2-stale-s2xlate-deadlock.zip`. It contains `itlb-port2-deadlock.S`, `link.ld`, `itlb-port2-deadlock.bin` (built with `-DFETCH_BUBBLE=1`), the control `control-nobubble.bin` (built with `-DFETCH_BUBBLE=0`, replacing a single `jal zero, 1f` with an equal-length `addi t4, t4, 1` so the PTW response arrives one cycle after `io.ptw.req(2).fire`), `build.sh` (rebuilds both images and checks `SHA256SUMS`), and a short README.

The program executes an uncacheable 8-byte-crossing instruction in HS-mode (leaving `miss_req_s2xlate_reg = 0`), switches to VS-mode (`allStage = 3`), evicts iTLB entries, issues a `prefetch.i` to start a PTW walk for `VA_P` (`0x100010000`, `PBMT = IO`), and jumps to offset `+6` on `VA_P` so IFU sends the blocking port 2 request on the exact cycle the in-flight PTW response returns.

```bash
./build/emu -i itlb-port2-deadlock.bin --diff <nemu-so> -C 200000
./build/emu -i control-nobubble.bin    --diff <nemu-so> -C 200000
./build/emu -i itlb-port2-deadlock.bin --no-diff -C 200000
./build/emu -i control-nobubble.bin    --no-diff -C 200000
```

| Image | Mode | Result |
|---|---|---|
| `itlb-port2-deadlock.bin` | NEMU difftest | `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x80001234`, `instrCnt = 61,186, cycleCnt = 55,809` |
| `control-nobubble.bin` | NEMU difftest | UART `OK`; `Core 0: HIT GOOD TRAP at pc = 0x800012e4`, `instrCnt = 61,198, cycleCnt = 41,182` |
| `itlb-port2-deadlock.bin` | `--no-diff` | `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80001234`, `instrCnt = 61,186, cycleCnt = 200,000` |
| `control-nobubble.bin` | `--no-diff` | UART `OK`; `Core 0: HIT GOOD TRAP at pc = 0x800012e4`, `instrCnt = 61,198, cycleCnt = 41,182` |

### Additional context

_No response_
