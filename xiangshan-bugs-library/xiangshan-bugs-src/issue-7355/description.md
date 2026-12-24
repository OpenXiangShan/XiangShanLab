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

When a pure scalar RV64GC misaligned store crossing a 16-byte / 4 KiB boundary faults on its first split (split 0, e.g., `storePageFault`, `mcause = 0xf`), `mtval`/`stval` can report an address up to 7 bytes **below** the store's effective virtual address range `[va, va + size - 1]`. For example, `sd` at `0x80210ffe` reports `mtval = 0x80210ff8` (6 bytes below `0x80210ffe`), violating the RISC-V Privileged Specification requirement that the faulting virtual address lie within the accessed byte range.

First, to align split accesses, `StoreMisalignBuffer` shifts `lowAddrStore.vaddr` downward by `1`, `2`, `3`, `5`, `6`, or `7` bytes for unaligned `SW` (`vaddr(1, 0) === "b01"`) and `SD` (`vaddr(2, 0)` in `001, 010, 011, 101, 110, 111`):

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:396-401
            is ("b01".U) {
              lowAddrStore.uop.fuOpType := SW
              lowAddrStore.vaddr := req.vaddr - 1.U
              lowAddrStore.mask  := 0xf.U << lowAddrStore.vaddr(3, 0)
              lowResultWidth    := BYTE3
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:440-516
            is ("b001".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 1.U
              ...
            is ("b010".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 2.U
              ...
            is ("b011".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 3.U
              ...
            is ("b101".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 5.U
              ...
            is ("b110".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 6.U
              ...
            is ("b111".U) {
              lowAddrStore.uop.fuOpType := SD
              lowAddrStore.vaddr := req.vaddr - 7.U
```

Second, when split 0 re-enters `StoreUnit` via `io.misalign_stin`, `StoreUnit` uses `io.misalign_stin.bits.vaddr` directly as both `s0_vaddr` and `s0_fullva`, and in stage 1 assigns `s1_fullva` from `s1_out.vaddr` whenever `s1_frm_mabuf` is true (preserving the subtracted address `0x80210ff8`):

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:145-198
  val s0_vaddr = Mux(
    s0_use_flow_ma,
    io.misalign_stin.bits.vaddr,
    ...
  )
  ...
  s0_fullva := Mux(
    s0_use_flow_rs,
    s0_stin.src(0) + SignExt(s0_stin.uop.imm(11,0), XLEN),
    Mux(
      s0_use_flow_vec,
      s0_vecstin.vaddr,
      s0_vaddr
    )
  )
```

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:307-309
  val s1_fullva    = Mux(s1_frm_mabuf,
    PointerMasking.clearTag16(s1_out.vaddr, io.tlb.resp.bits.pmTag16),
    io.tlb.resp.bits.fullva)
```

Third, for scalar misaligned stores (`!isvec`), `StoreQueue` feeds `StoreUnit`'s s1/s2 outputs straight into `StoreExceptionBuffer` rather than reading `StoreMisalignBuffer.req.fullva`. `StoreExceptionBuffer` outputs `req.fullva` to `io.exceptionAddr.vaddr`, so `mtval`/`stval` receives the subtracted address `0x80210ff8`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:520-521
    exceptionBuffer.io.storeAddrIn(i).valid := io.storeAddrIn(i).fire && !io.storeAddrIn(i).bits.miss && !io.storeAddrIn(i).bits.isvec
    exceptionBuffer.io.storeAddrIn(i).bits := io.storeAddrIn(i).bits
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:591-595
    when (storeAddrInFireReg) {
      exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).valid := io.storeAddrInRe(i).hasException && !io.storeAddrInRe(i).isvec
      exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).bits := io.storeAddrInRe(i)
      exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).bits.uop.exceptionVec(storeAccessFault) := io.storeAddrInRe(i).af
    }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:137-137
  io.exceptionAddr.vaddr     := req.fullva
```

In addition, when `StoreMisalignBuffer` handles `isUncache` or `hasException` in `s_resp`, it unconditionally overwrites `req.vaddr` and `req.fullva` with `resp.vaddr` and `resp.fullva` without gating on `curPtr === 1.U`, propagating the same subtracted address into `io.writeBack.bits.debug.vaddr` (line 610) and `io.vecWriteBack.bits.vaddr` (line 630):

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:545-568
    when (isUncache) {
      ...
      req.vaddr := resp.vaddr
      req.fullva := resp.fullva
      ...
    } .elsewhen (hasException) {
      ...
      req.vaddr := resp.vaddr
      req.fullva := resp.fullva
      ...
    }
```

### Expected behavior

A split-0 `storePageFault` on `sd` at `0x80210ffe` reports `mtval = 0x80210ffe` (within `[0x80210ffe, 0x80211005]`), matching NEMU difftest and reaching `HIT GOOD TRAP`.


### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[smb-split0-mtval-underflow.zip](https://github.com/user-attachments/files/36709005/smb-split0-mtval-underflow.zip)

Attachment: `smb-split0-mtval-underflow.zip`. It contains `smb-split0-mtval.S` (pure scalar RV64GC with Sv39 and no Svpbmt), `link.ld`, `build.sh` (rebuilds both `.bin` images and checks `SHA256SUMS`), the positive image (`smb-split0-mtval.bin`, `sd` at `0x80210ffe`), a 1-offset control (`control-smb-split0-mtval.bin`, built with `-DCONTROL`, `sd` at `0x80210ffc` where `lowAddrStore.vaddr == req.vaddr`), and a short README.

```bash
unzip smb-split0-mtval-underflow.zip -d repro && cd repro && sh build.sh
./build/emu -i smb-split0-mtval.bin         --diff <nemu-so> -C 60000
./build/emu -i smb-split0-mtval.bin         --no-diff        -C 60000
./build/emu -i control-smb-split0-mtval.bin --diff <nemu-so> -C 60000
```

| Image | Target / Mode | Result |
|---|---|---|
| `smb-split0-mtval.bin` | 1C default (`--no-diff`) | Prints `T0 0f 0000000080210ff8` (`mtval` 6 bytes below `0x80210ffe`); `HIT GOOD TRAP at pc = 0x80000590`, `Guest cycle spent: 14117` |
| `smb-split0-mtval.bin` | 1C default (`--diff`) | `mtval different at pc = 0x00800003b8, right = 0x0000000080210ffe, wrong = 0x0000000080210ff8`; `ABORT at pc = 0x800003b8`, `Guest cycle spent: 11912` |
| `smb-split0-mtval.bin` | 2C default & `STOP_COND=0` (`--no-diff`) | Prints `T0 0f 0000000080210ff8`; `HIT GOOD TRAP at pc = 0x80000590`, `Guest cycle spent: 14,132` |
| `smb-split0-mtval.bin` | 2C default & `STOP_COND=0` (`--diff`) | `mtval different at pc = 0x00800003b8, right = 0x0000000080210ffe, wrong = 0x0000000080210ff8`; `ABORT at pc = 0x800003b8`, `Guest cycle spent: 11,938` |
| `control-smb-split0-mtval.bin` | 1C, 2C default & `STOP_COND=0` (`--diff` & `--no-diff`) | Prints `T0 0f 0000000080210ffc`; `HIT GOOD TRAP at pc = 0x80000590`, `Guest cycle spent: 14118 (1C) / 14,133 (2C)`, passes NEMU difftest |

### Additional context

_No response_
