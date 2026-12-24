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

A pure scalar RV64GC program can observe the wrong trap cause (`mcause = 0x6`, store/AMO address misaligned, instead of `mcause = 0xf`, store/AMO page fault) on a faulting misaligned store when an earlier misaligned store previously faulted on an uncacheable (`PBMT=NC` or MMIO) split.

First, `StoreMisalignBuffer` stores accumulated exception bits in a register `exceptionVec`, but never resets it when finishing a transaction in `s_wb`, exiting `s_block`, or handling `flush || s2_needRevoke` (nor on `s_split` entry, unlike `LoadMisalignBuffer.scala:507`):

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:205-205
  val exceptionVec   = RegInit(0.U.asTypeOf(ExceptionVec()))
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:291-303
      when (writeBack && (!isCrossPage || globalUncache || globalException)) {
        bufferState := s_idle
        req_valid := false.B
        curPtr := 0.U
        unSentStores := 0.U
        unWriteStores := 0.U
        globalException := false.B
        globalUncache := false.B
        isCrossPage := false.B

        globalMMIO := false.B
        globalNC   := false.B
        globalMemBackTypeMM := false.B
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:311-325
    is (s_block) {
      when (io.sqControl.toStoreMisalignBuffer.doDeq) {
        bufferState := s_idle
        req_valid := false.B
        curPtr := 0.U
        unSentStores := 0.U
        unWriteStores := 0.U
        globalException := false.B
        globalUncache := false.B
        isCrossPage := false.B

        globalMMIO := false.B
        globalNC   := false.B
        globalMemBackTypeMM := false.B
      }
    }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:644-657
  when (flush || s2_needRevoke) {
    bufferState := s_idle
    req_valid := false.B
    curPtr := 0.U
    unSentStores := 0.U
    unWriteStores := 0.U
    globalException := false.B
    globalUncache := false.B
    isCrossPage := false.B

    globalMMIO := false.B
    globalNC   := false.B
    globalMemBackTypeMM := false.B
  }
```

Second, when Store #1 hits `isUncache` on its `PBMT=NC` split, `StoreMisalignBuffer` sets `exceptionVec(storeAddrMisaligned) := true.B` (bit `6`) and exits `s_wb` without clearing `exceptionVec`. When Store #2 subsequently faults on split 0 with `storePageFault` (bit `15`), line 561 ORs the new fault bit into the stale register instead of replacing it, leaving both bit `6` and bit `15` asserted on writeback (line 601):

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:542-574
  when (io.splitStoreResp.valid && bufferState === s_resp && req.uop.robIdx === io.splitStoreResp.bits.uop.robIdx) {
    val resp = io.splitStoreResp.bits
    splitStoreResp(curPtr) := io.splitStoreResp.bits
    when (isUncache) {
      unWriteStores := 0.U
      unSentStores := 0.U
      exceptionVec := ExceptionNO.selectByFu(0.U.asTypeOf(exceptionVec.cloneType), StaCfg)
      // delegate to software
      exceptionVec(storeAddrMisaligned) := true.B
      ...
    } .elsewhen (hasException) {
      unWriteStores := 0.U
      unSentStores := 0.U
      StaCfg.exceptionOut.map(no => exceptionVec(no) := exceptionVec(no) || resp.uop.exceptionVec(no))
      ...
    } .elsewhen (!io.splitStoreResp.bits.need_rep) {
      unSentStores := unSentStores & (~UIntToOH(curPtr)).asUInt
      curPtr := curPtr + 1.U
      exceptionVec := 0.U.asTypeOf(ExceptionVec())
    }
  }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:598-601
  io.writeBack.valid := req_valid && (bufferState === s_wb) && !io.storeOutValid && !req.isvec
  io.writeBack.bits.uop := req.uop
  io.writeBack.bits.uop.exceptionVec := DontCare
  StaCfg.exceptionOut.map(no => io.writeBack.bits.uop.exceptionVec(no) := (globalUncache || globalException) && exceptionVec(no))
```

Finally, `ExceptionNO.priorities` ranks `storeAddrMisaligned` (`6`) ahead of `storePageFault` (`15`), `storeGuestPageFault` (`23`), and `storeAccessFault` (`7`):

```scala
// src/main/scala/xiangshan/package.scala:890-910
    def priorities = Seq(
      ...
      storeAddrMisaligned,
      loadAddrMisaligned,
      storePageFault,
      loadPageFault,
      storeGuestPageFault,
      loadGuestPageFault,
      storeAccessFault,
      loadAccessFault,
      hardwareError
    )
```

Because bit `6` remains set from Store #1, Store #2 traps with `mcause = 0x6` instead of `mcause = 0xf`.

### Expected behavior

Store #2 traps with `mcause = 0xf` (`storePageFault`) and `mtval = 0x80210ffc` regardless of whether an earlier misaligned store hit `PBMT=NC`, matching NEMU difftest and reaching `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[smb-stale-exceptionvec-mcause.zip](https://github.com/user-attachments/files/36709071/smb-stale-exceptionvec-mcause.zip)

Attachment: `smb-stale-exceptionvec-mcause.zip`. It contains `smb-stale-excp.S` (pure scalar RV64GC with Sv39 and Svpbmt), `link.ld`, `build.sh` (rebuilds both `.bin` images and checks `SHA256SUMS`), the positive image (`smb-stale-excp.bin`), a 1-instruction control (`control-smb-stale-excp.bin`, built with `-DCONTROL`, replacing only the aligned `sd` at `0x80200008` with a non-faulting cross-16B `sd` at `0x8020000c` that clears `exceptionVec` on line 572), and a short README.

```bash
unzip smb-stale-exceptionvec-mcause.zip -d repro && cd repro && sh build.sh
./build/emu -i smb-stale-excp.bin         --diff <nemu-so> -C 60000
./build/emu -i smb-stale-excp.bin         --no-diff        -C 60000
./build/emu -i control-smb-stale-excp.bin --diff <nemu-so> -C 60000
```

| Image | Target / Mode | Result |
|---|---|---|
| `smb-stale-excp.bin` | 1C default (`--no-diff`) | Prints `S1 06`, `T0 06 0000000080210ffc` (wrong `mcause = 0x6`); `HIT GOOD TRAP at pc = 0x80000630`, `Guest cycle spent: 14961` |
| `smb-stale-excp.bin` | 1C default (`--diff`) | Prints `S1 06`; `mcause different at pc = 0x0080000458, right = 0x000000000000000f, wrong = 0x0000000000000006`; `ABORT at pc = 0x80000458`, `Guest cycle spent: 12769` |
| `smb-stale-excp.bin` | 2C default & `STOP_COND=0` (`--no-diff`) | Prints `S1 06`, `T0 06 0000000080210ffc`; `HIT GOOD TRAP at pc = 0x80000630`, `Guest cycle spent: 15,022` |
| `smb-stale-excp.bin` | 2C default & `STOP_COND=0` (`--diff`) | Prints `S1 06`; `mcause different at pc = 0x0080000458, right = 0x000000000000000f, wrong = 0x0000000000000006`; `ABORT at pc = 0x80000458`, `Guest cycle spent: 12,823` |
| `control-smb-stale-excp.bin` | 1C, 2C default & `STOP_COND=0` (`--diff` & `--no-diff`) | Prints `S1 06`, `T0 0f 0000000080210ffc`; `HIT GOOD TRAP at pc = 0x80000630`, `Guest cycle spent: 14957 (1C) / 15,018 (2C)`, passes NEMU difftest |

### Additional context

_No response_
