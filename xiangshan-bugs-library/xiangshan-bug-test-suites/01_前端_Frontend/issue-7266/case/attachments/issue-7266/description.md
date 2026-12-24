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

`IPrefetch` raises `itlbFlushPipe` on s1 flush, including a BPU stage-3 redirect. `Frontend` connects that wire to every iTLB port. The last port is blocking and is `ifu.io.iTLBInter`.

```scala
// IPrefetch.scala#L471-L474
from_bpu_s1_flush := s1_valid && !s1_isSoftPrefetch && io.flushFromBpu.shouldFlushByStage3(s1_req_ftqIdx)
s1_flush          := io.flush || from_bpu_s1_flush
io.itlbFlushPipe := s1_flush
```

```scala
// Frontend.scala#L177-L183
itlb.io.requestor.last <> ifu.io.iTLBInter // mmio may need re-tlb, blocked
itlb.io.flushPipe.foreach(_ := icache.io.itlbFlushPipe)
```

A 32-bit uncacheable instruction with `PC[2:0]==6` sets `needResend` and waits on that port. `outsideRecvFlush` is false. `handle_block` answers with `pf.instr` and `pbmt=0`. IFU takes the response in `m_tlbResp`. `ExceptionType.merge` keeps the page fault ahead of the `pbmt` mismatch access fault. The MMIO state returns to idle only on an IFU redirect.

```scala
// IFU.scala#L764-L765
val needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)
mmio_state      := Mux(needResend, m_sendTLB, m_waitCommit)
```

```scala
// TLB.scala#L704-L714
if (!q.outsideRecvFlush) {
  when (req_out_v(idx) && flush_pipe(idx) && portTranslateEnable(idx)) {
    resp(idx).valid := true.B
    for (d <- 0 until nRespDups) {
      resp(idx).bits.pbmt(d) := 0.U
      resp(idx).bits.excp(d).pf.ld := true.B
      resp(idx).bits.excp(d).pf.st := true.B
      resp(idx).bits.excp(d).pf.instr := true.B
    }
  }
}
```

```scala
// IFU.scala#L782-L791
val tlb_exception = ExceptionType.fromTlbResp(io.iTLBInter.resp.bits)
val pbmt_mismatch_exception = Mux(
  io.iTLBInter.resp.bits.pbmt(0) =/= f3_itlb_pbmt,
  ExceptionType.af,
  ExceptionType.none
)
val exception = ExceptionType.merge(tlb_exception, pbmt_mismatch_exception)
mmio_state := Mux(ExceptionType.hasException(exception), m_waitCommit, m_sendPMP)
```

```scala
// IFU.scala#L851-L853
when(f3_ftq_flush_self || f3_ftq_flush_by_older || mmioF3Flush && !f3_need_not_flush) {
  mmio_state := m_idle
}
```

### Expected behavior

The inst should not trap.

### Environment

- XiangShan branch: `kunminghu-v2`
- XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
- XiangShan config: `KunminghuV2Config`

### To Reproduce

Attachment `ifu-nc-itlb-flush.tar.gz`

[ifu-nc-itlb-flush.tar.gz](https://github.com/user-attachments/files/36486644/ifu-nc-itlb-flush.tar.gz)

S-mode, Sv39, `PBMTE=1`. Eight 4KiB pages at `VA 0x1_0000_0000` are `PBMT=NC` with PTE `0xcf`. The program jumps to `PC[2:0]==6` in those pages.

`--no-diff`: `cycleCnt=108303`, `instrCnt=5491`, `bpu_s1_flush=521`.

```text
SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420
BUG_HITS=0000000000000001
```

`mcause=12`, `mepc=0x10000041e`, `mtval=0x100000420`. Both addresses are in the same page.

Difftest, NEMU `10424.0` and Spike `10425.0`, both `cycleCnt=102154`, `instrCnt=4261`, `rc=1`. `right` is the reference, `wrong` is XiangShan. `pc` is the DUT `commit[0].pc`.

```text
mode   different at pc = 0x010000040e, right = 1, wrong = 3
mepc   different at pc = 0x010000040e, right = 0x80000144, wrong = 0x10000041e
mtval  different at pc = 0x010000040e, right = 0, wrong = 0x100000420
mcause different at pc = 0x010000040e, right = 0, wrong = 0xc
```

### Additional context

_No response_
