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

In `XSCache/src/main/scala/coupledL2/MMIOBridge.scala` (instantiated in `DefaultConfig(1)` with `L2Param(bufferableNC = true, endpointOrderNC = false, mmioBridgeSize = 16)` and CHI Issue B), `MMIOBridge` exhibits two distinct memory-attribute / ordering compliance defects reachable with **100% default CSR settings** (only architectural `menvcfg.PBMTE = 1` enabled):

1. **`ScopeOK` — `PMA=MM, PBMT=IO` is downgraded to Normal Non-cacheable Bufferable (`MemAttr = 0x1`) with `Order = RequestOrder` (`2'b10`):**
   - `MMIOBridgeEntry` (`MMIOBridge.scala:255-272`) computes CHI `memAttr` and `order` strictly from `isBackTypeMM` and `isPageTypeNC` (`bufferableNC = true`, `endpointOrderNC = false` in `DefaultConfig`):
     - `device := !isBackTypeMM`
     - `ewa := isPageTypeNC || isBackTypeMM`
     - `order := Mux(!isBackTypeMM, OrderEncodings.EndpointOrder, OrderEncodings.RequestOrder)`
   - Consequently, when software maps a main-memory physical region (`PMA = MM`, `>= 0x8000_0000`, `isBackTypeMM = 1`) with Svpbmt `PBMT = IO` (`PTE[62:61] = 2'b10`, `isPageTypeNC = 0`), `MMIOBridge` emits `device = 0, ewa = 1` (`MemAttr = 0x1`, Normal Non-cacheable Bufferable) and `order = RequestOrder` (`2`) for both loads (`ReadNoSnp`) and stores (`WriteNoSnpPtl`) — **identical to `PMA = MM, PBMT = NC`**. The effective Svpbmt `IO` non-idempotent / strongly-ordered channel-0 semantics are completely lost on the CHI TXREQ output.
2. **`TimeOK` — Younger ordered writes bypass `waitOnReadReceipt` while an older ordered read awaits `ReadReceipt`:**
   - In `MMIOBridgeImp` (`MMIOBridge.scala:364-374`), the TXREQ arbiter computes:
     `val block = isRead && waitOnReadReceipt`
   - In `DefaultConfig(1)`, both `i_mmio_port` (IFU uncached instruction fetch) and `d_mmio_port` (LSU uncached load/store) feed into `CoupledL2.MMIOBridge` (`L2Top.scala:149-150`). Because `IfuUncacheUnit` (`IfuUncacheUnit.scala:87`) skips `WaitLastCommit` for `PBMT=NC` fetches, fetching from a `PBMT=NC` code page while issuing inline uncached stores drives concurrent `ReadNoSnp` (`RequestOrder`) and `WriteNoSnpPtl` (`RequestOrder` and `EndpointOrder`) into `MMIOBridge` with 100% default CSRs.
   - While an older ordered `ReadNoSnp` (`txn=0`) awaits `ReadReceipt` (`waitOnReadReceipt == 1`, e.g., `cyc=9646..9654`), `MMIOBridge` permits younger ordered writes (`WriteNoSnpPtl`, `txn=1`, both `RequestOrder(2)` to `0x80007020` and `EndpointOrder(3)` to UART `0x40600004`) to issue immediately on CHI TXREQ **before `ReadReceipt` arrives**, violating the Arm CHI Issue B ordered-stream rule.

*(Scope note: a separate behavior regarding `PMA = IO, PBMT = NC` (`MemAttr = 0x3` Device nRE) early `CompDBIDResp` / post-fence ordering overlaps [`OpenXiangShan/XiangShan#7377`](https://github.com/OpenXiangShan/XiangShan/issues/7377) and is explicitly excluded from this report.)*

#### Observed Full-Core `./build/emu` Output (Verbatim from `poc/reproduced.log`)

```text
PA_IO=0x0000000080007000 PA_NC=0x0000000080008000 WIN=8848..10700 OK
Core  0's Commit SHA is: 015c647a02, dirty: 0
Core 0: HIT GOOD TRAP at pc = 0x80000282
Core-0 instrCnt = 1,221, cycleCnt = 19,917, IPC = 0.061304

=== [FST MONITOR] CoupledL2.MMIOBridge Live Full-Core Trace ===
  [cyc=  8951] TXREQ ReadNoSnp      txn= 0 addr=0x0080007000 (MM=1,NC=0) memAttr=0x1(dev=0,ewa=1) order=RequestOrder(2) waitRR=0  <-- BUG1a: PMA=MM,PBMT=IO Read downgraded to memAttr=0x1, RequestOrder(2)!
  [cyc=  8959] RXRSP ReadReceipt(op=0x08) txn= 0
  [cyc=  9052] TXREQ WriteNoSnpPtl  txn= 0 addr=0x0080007008 (MM=1,NC=0) memAttr=0x1(dev=0,ewa=1) order=RequestOrder(2) waitRR=0  <-- BUG1b: PMA=MM,PBMT=IO Write downgraded to memAttr=0x1, RequestOrder(2)!
  [cyc=  9134] TXREQ ReadNoSnp      txn= 0 addr=0x0080008010 (MM=1,NC=1) memAttr=0x1(dev=0,ewa=1) order=RequestOrder(2) waitRR=0  [REF: PMA=MM,PBMT=NC identical memAttr=0x1, RequestOrder(2)]
  [cyc=  9142] RXRSP ReadReceipt(op=0x08) txn= 0
  [cyc=  9232] TXREQ ReadNoSnp      txn= 0 addr=0x0040600008 (MM=0,NC=0) memAttr=0x2(dev=1,ewa=0) order=EndpointOrder(3) waitRR=0  [REF: PMA=IO,PBMT=IO Device-nRnE memAttr=0x2, EndpointOrder(3)]
  [cyc=  9245] RXRSP ReadReceipt(op=0x08) txn= 0
  ...
  [cyc=  9646] TXREQ ReadNoSnp      txn= 0 addr=0x0080001018 (MM=1,NC=1) memAttr=0x1(dev=0,ewa=1) order=RequestOrder(2) waitRR=0
  [cyc=  9650] TXREQ WriteNoSnpPtl  txn= 1 addr=0x0080007020 (MM=1,NC=0) memAttr=0x1(dev=0,ewa=1) order=RequestOrder(2) waitRR=1  <-- BUG2: ORDERED WRITE BYPASSED waitOnReadReceipt=1!
  [cyc=  9654] RXRSP ReadReceipt(op=0x08) txn= 0
  ...
  [cyc=  9956] TXREQ WriteNoSnpPtl  txn= 1 addr=0x0040600004 (MM=0,NC=0) memAttr=0x2(dev=1,ewa=0) order=EndpointOrder(3) waitRR=1  <-- BUG2: ORDERED WRITE BYPASSED waitOnReadReceipt=1!
  [cyc=  9960] RXRSP ReadReceipt(op=0x08) txn= 0

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
subclaim1_pma_mm_pbmt_io_read_downgraded  = true (memAttr=0x1, order=RequestOrder(2))
subclaim1_pma_mm_pbmt_io_write_downgraded = true (memAttr=0x1, order=RequestOrder(2))
ref_pma_mm_pbmt_nc_identical              = true (memAttr=0x1, order=RequestOrder(2))
ref_pma_io_pbmt_io_device_nrne_eo         = true (memAttr=0x2, order=EndpointOrder(3))
subclaim2_ordered_write_bypassed_rr_count = 8
subclaim2_first_bypass_witness            = cyc=9650 txn=1 op=0x1c addr=0x80007020 order=2 memAttr=0x1 while olderRead=(cyc=9646, txn=0, addr=0x80001018, order=2, memAttr=0x1)
predicate_result = mmiobridge_pbmt_io_downgrade_and_readreceipt_bypass_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

1. **RISC-V Svpbmt Specification (Privileged Architecture, Svpbmt effective memory type table):** When a page is mapped with `PBMT = IO` over a main-memory PMA region (`PMA = MM`), the effective memory type must preserve strong channel-0 I/O ordering and non-idempotency (i.e., it must not be silently downgraded to bufferable Normal Non-cacheable memory with `EWA = 1` and `RequestOrder`). On Arm CHI Issue B, `Device nRnE` (`device = 1, ewa = 0`, `MemAttr = 0x2`) with `EndpointOrder` (`2'b11`) is a safe encoding that preserves strong I/O semantics (and the downstream high-address OpenLLC uncached path must likewise preserve ordering end-to-end).
2. **Arm CHI Issue B Specification (IHI0050B, Ordered Read/Write Transaction Flows):** After issuing an ordered `ReadNoSnp` (`Order = RequestOrder` or `EndpointOrder`), the requester must await `ReadReceipt` before sending **any** younger ordered request (both reads **and** writes) in the same ordering stream.

Expected (fixed) invariant predicates:

```text
// Disallowed on PMA=MM, PBMT=IO:
!(isBackTypeMM && !isPageTypeNC && (txreq.memAttr.ewa == 1 || txreq.memAttr.device == 0))

// Disallowed while an older ordered read awaits ReadReceipt:
!(waitOnReadReceipt && txreq.fire && (txreq.bits.order >= RequestOrder))
```

### Environment

- Branch: `kunminghu-v3`
- XiangShan HEAD: `015c647a026c519a437c7c20937458a62647c5a0`
- XSCache submodule HEAD: `5a6ef527d87d05c90dce44ca86815b1c29ee4dd7`
- Reachable configuration: `DefaultConfig(1)` -> `OpenLLC`, CHI Issue B, `L2Param(bufferableNC = true, endpointOrderNC = false, mmioBridgeSize = 16)` -> `CoupledL2.MMIOBridge` (100% default custom CSRs; only architectural `menvcfg.PBMTE = 1` enabled).

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839392/poc.zip):
1. `poc/poc.S` — Bare-metal RISC-V assembly program (`_start` at `0x80000000`): enables `menvcfg.PBMTE = 1` and Sv39, maps `VA_MM_PBMT_IO` (DRAM, `PBMT=IO`), `VA_MM_PBMT_NC` (DRAM, `PBMT=NC`), `VA_IO_PBMT_IO` (UART, `PBMT=IO`), and `VA_CODE_IO` (DRAM, `PBMT=NC`, `R|X`); executes Part 1 matrix loads/stores and Part 2 uncached `PBMT=NC` instruction stream with interleaved `PBMT=IO` DRAM and UART stores.
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_mmiobridge.py` — `pywellen` FST checker decoding `CoupledL2.MMIOBridge` `auto_mmio_in_a`, `io_tx_req`, `io_rx_rsp`, and `waitOnReadReceipt`.
4. `poc/run_poc.sh` — One-shot compile, tight-window FST capture (`-b 8900 -e 10600`), verification, and waveform cleanup script.
5. `poc/reproduced.log` — Verbatim captured log from full-core `./build/emu`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness directly driving `MMIOBridge.sv`.

Commands:

```bash
./run_poc.sh
```

Verbatim observed summary from `poc/reproduced.log`:

```text
=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
subclaim1_pma_mm_pbmt_io_read_downgraded  = true (memAttr=0x1, order=RequestOrder(2))
subclaim1_pma_mm_pbmt_io_write_downgraded = true (memAttr=0x1, order=RequestOrder(2))
ref_pma_mm_pbmt_nc_identical              = true (memAttr=0x1, order=RequestOrder(2))
ref_pma_io_pbmt_io_device_nrne_eo         = true (memAttr=0x2, order=EndpointOrder(3))
subclaim2_ordered_write_bypassed_rr_count = 8
subclaim2_first_bypass_witness            = cyc=9650 txn=1 op=0x1c addr=0x80007020 order=2 memAttr=0x1 while olderRead=(cyc=9646, txn=0, addr=0x80001018, order=2, memAttr=0x1)
predicate_result = mmiobridge_pbmt_io_downgrade_and_readreceipt_bypass_reproduced
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-08 reproduced end-to-end on full-core XiangShan emu.
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`XSCache/src/main/scala/coupledL2/MMIOBridge.scala:255-272`**:
```scala
  txreq.bits.order := {
    if (needRR) {
      if (endpointOrderNC) {
        OrderEncodings.EndpointOrder
      } else {
        Mux(!isBackTypeMM, OrderEncodings.EndpointOrder, OrderEncodings.RequestOrder)
      }
    } else {
      OrderEncodings.None
    }
  }
  txreq.bits.memAttr := MemAttr(
    allocate = false.B,
    cacheable = false.B,
    device = !isBackTypeMM,
    ewa = if (bufferableNC) (isPageTypeNC || isBackTypeMM) else false.B
  )
```

2. **`XSCache/src/main/scala/coupledL2/MMIOBridge.scala:364-374`**:
```scala
  for ((a, entry) <- txreqArb.io.in.zip(entries)) {
    val req = entry.io.chi.tx.req
    val isRead = entry.io.isRead
    val block = isRead && waitOnReadReceipt
    assert(!req.valid || !isRead || req.bits.opcode === ReadNoSnp)
    req.ready := a.ready && !block
    a.valid := req.valid && !block
    a.bits := req.bits
  }
```

3. **Downstream architectural note (`Top.scala:505` & `XSCache/src/main/scala/openLLC/utils/MMIOBridge.scala:100`)**:
   - High addresses (`>= 0x80000000`, main memory) route through OpenLLC's uncached diverger, which also clears `Order` and generates `ReadReceipt` immediately on request acceptance. Fixing only `CoupledL2.MMIOBridge`'s attribute bits should therefore be paired with auditing the high-address OpenLLC uncached route to guarantee end-to-end Svpbmt `IO` ordering.
  
#### Recommended RTL fix

1. Carry an explicit effective `isPageTypeIO` (or 2-bit effective Svpbmt attribute) into `MMIOBridgeEntry`. Whenever effective memory type is `IO` (`!isPageTypeNC` with `PBMT=IO`, or `PMA=IO` with `PBMT=PMA/IO`), emit `device = true.B`, `ewa = false.B` (`Device nRnE`, `MemAttr = 0x2`), and `order = OrderEncodings.EndpointOrder`. Audit the high-address OpenLLC uncached path (`openLLC/utils/MMIOBridge.scala`) so `Order` and `ReadReceipt` are preserved end-to-end.
2. In `MMIOBridgeImp` (`MMIOBridge.scala:367`), gate **all** younger ordered requests (not only reads) on `waitOnReadReceipt`:
   ```scala
   val isOrdered = OrderEncodings.isRequestOrder(req.bits.order)
   val block = isOrdered && waitOnReadReceipt
   ```
   Also audit the symmetric `DBIDResp` ordering constraint after ordered writes in the same stream.
