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

When `vsatp.PPN` is written with bit 36 set while `hgatp.MODE = Sv48x4`, and `hgatp.MODE` is subsequently switched to `Bare` (`onlyStage1`), bit 36 is retained in `vsatp`. When a subsequent `hlv.d` triggers a VS-stage page-table walk, `PageTableWalker` truncates the 50-bit out-of-range page-table entry address (carried in 56-bit `hptw_addr`, `ptePaddrLen = 56`) to `PAddrBits` (48 bits) and walks aliased memory at PA `0x80100000` instead of raising a Load Access Fault (`mcause = 5`). In the reproducer, `hlv.d` returns the sentinel `0xcafebabe11223344` with no trap.

First, `VirtualSupervisorLevel` masks `vsatp.PPN` to 38 bits (`48 + 2 - 12`) under `hgatp.MODE = Sv48x4` and preserves the register value unchanged when `hgatp.MODE` switches to `Bare`:

```scala
// src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:196-224
  val vsatp = Module(new CSRModule("VSatp", new SatpBundle) with VirtualSupervisorBundle {
    val ppnMask = Fill(PPNLength, 1.U(1.W))
    val ppnMaskHgatpIsBare   = ZeroExt(ppnMask.take(PAddrBits - PageOffsetWidth), PPNLength)
    val ppnMaskHgatpIsSv39x4 = ZeroExt(ppnMask.take(39 + 2    - PageOffsetWidth), PPNLength)
    val ppnMaskHgatpIsSv48x4 = ZeroExt(ppnMask.take(48 + 2    - PageOffsetWidth), PPNLength)

    val effectivePPNMask = Mux1H(Seq(
      (hgatp.MODE === HgatpMode.Bare)   -> ppnMaskHgatpIsBare,
      (hgatp.MODE === HgatpMode.Sv39x4) -> ppnMaskHgatpIsSv39x4,
      (hgatp.MODE === HgatpMode.Sv48x4) -> ppnMaskHgatpIsSv48x4,
    ))
    ...
    when(wen && wdata.MODE.isLegal) {
      reg := wdata
      reg.PPN := wdata.PPN & effectivePPNMask
    }.elsewhen(wen && !v && !wdata.MODE.isLegal) {
      reg.PPN := wdata.PPN & effectivePPNMask
      reg.ASID := wdata.ASID
    }.otherwise {
      reg := reg
    }
  }).setAddr(CSRs.vsatp)
```

Second, `PageTableWalker` checks high-address bits (`check_gpa_high_fail`) only for `onlyStage2` and `allStage`. Its `.otherwise` branch, which handles `onlyStage1`, skips any range check on `vsatp.PPN` and proceeds directly to `s_pmp_check`:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:374-401
    when(io.req.bits.req_info.s2xlate === onlyStage2){
      full_gvpn_reg := io.req.bits.req_info.vpn
      val onlys2_gpaddr = Cat(io.req.bits.req_info.vpn, 0.U(offLen.W))
      val check_gpa_high_fail = Mux(io.req.bits.req_info.s2xlate === onlyStage2 && io.csr.hgatp.mode === Sv39x4, onlys2_gpaddr(onlys2_gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U, false.B)
      ...
    }.elsewhen(io.req.bits.req_info.s2xlate === allStage){
      full_gvpn_reg := 0.U
      val allstage_gpaddr = Cat(gvpn_wire, 0.U(offLen.W))
      val check_gpa_high_fail = Mux(io.csr.hgatp.mode === Sv39x4, allstage_gpaddr(allstage_gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U, Mux(io.csr.hgatp.mode === Sv48x4, allstage_gpaddr(allstage_gpaddr.getWidth - 1, GPAddrBitsSv48x4) =/= 0.U, false.B))
      ...
    }.otherwise {
      full_gvpn_reg := 0.U
      need_last_s2xlate := false.B
      s_pmp_check := false.B
    }
```

Third, `PageTableWalker` truncates `hptw_addr` directly to `PAddrBits - 1` when forming `mem_addr`:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:186-201
  val hptw_addr = Wire(UInt(ptePaddrLen.W))
  val mem_addr = Wire(UInt(PAddrBits.W))
  ...
  hptw_addr := Mux(af_level === 3.U, l3addr, Mux(af_level === 2.U, l2addr, l1addr))
  mem_addr := hptw_addr(PAddrBits - 1, 0)
```

Fourth, PMP checking receives the already-truncated `mem_addr` under `onlyStage1` (`s2xlate` is `false`), so it cannot observe the dropped high bits:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:275-278
  io.pmp.req.valid := DontCare // samecycle, do not use valid
  io.pmp.req.bits.addr := Mux(s2xlate, hpaddr, mem_addr)
  io.pmp.req.bits.size := 3.U // TODO: fix it
  io.pmp.req.bits.cmd := TlbCmd.read
```

Because bit 48 (`vsatp.PPN[36]`) is dropped before PMP checking and without raising an access fault, the PTW reads the page table at aliased PA `0x80100000` and completes `hlv.d` without faulting.

### Expected behavior

Under the RISC-V Privileged Architecture specification, implicit CSR reads must match explicit reads, `hgatp.MODE = Bare` passes GPAs as SPAs without modification, and a page-table entry access that fails physical-address/PMA/PMP checks raises an access fault matching the original access type. Because `vsatp.PPN[36] = 1` is retained after switching `hgatp.MODE` to `Bare`, the `hlv.d` walk must raise a Load Access Fault (`mcause = 5`, `mtval = 0x80200000`) and leave `s1 = 0`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Reference cross-check: Spike `1.1.1-dev`, Sail-RISCV `0.16`, and NEMU (`--diff`) all read back `vsatp = 0x8000001000080100` after `csrw hgatp, zero`, raise Load Access Fault (`mcause = 5`, `mtval = 0x80200000`) on `ptw-onlys1-ppn`, and pass `control-valid-ppn` with no trap.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[ptw-onlystage1-vsatp-ppn-truncation.zip](https://github.com/user-attachments/files/36723120/ptw-onlystage1-vsatp-ppn-truncation.zip)

Attachment: `ptw-onlystage1-vsatp-ppn-truncation.zip`. It contains `ptw-onlys1-ppn.S`, `link.ld`, `build.sh` (rebuilds both images and checks `SHA256SUMS`), the positive image (`ptw-onlys1-ppn.bin`), the control image (`control-valid-ppn.bin`, with `vsatp.PPN[36] = 0`), and a short README.

```bash
unzip ptw-onlystage1-vsatp-ppn-truncation.zip -d repro && cd repro && sh build.sh
./build/emu -i ptw-onlys1-ppn.bin    --diff <nemu-so> -C 15000
./build/emu -i ptw-onlys1-ppn.bin    --no-diff        -C 15000
./build/emu -i control-valid-ppn.bin --diff <nemu-so> -C 15000
./build/emu -i control-valid-ppn.bin --no-diff        -C 15000
```

| Image | Target / Mode | Result |
|---|---|---|
| `ptw-onlys1-ppn.bin` | 1C (`--diff`) | `[Hint] read not in pmem, maybe in speculative state! addr: 1000080100010`; `Warning: l1tlb resp test of core 0 failed! vpn = 0x80200`; `s1: right = 0x0, wrong = 0xcafebabe11223344`; `mcause: right = 5, wrong = 0`; `mtval: right = 0x80200000, wrong = 0`; `ABORT at pc = 0x80000078`, `Guest cycle spent: 5178` |
| `ptw-onlys1-ppn.bin` | 1C (`--no-diff`) | `HIT BAD TRAP at pc = 0x80000184`, `Guest cycle spent: 5185` |
| `control-valid-ppn.bin` | 1C (`--diff` & `--no-diff`) | `HIT GOOD TRAP at pc = 0x80000128`, `Guest cycle spent: 5185` |

### Additional context

_No response_
