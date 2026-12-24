### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

A cacheable load misses in L1 and takes its data from the refill through the D-channel (or MSHR) forward. If the Grant carries `corrupt`, and in the same s2 cycle an older store resolves an address that overlaps the load (nuke), the load is written back with a hardware error (cause 19) and is also fast-replayed. The replayed load is written back again with the same `robIdx`. The ROB subtracts both write-backs from the entry's `uopNum`, the counter wraps, the entry never becomes written back, and the core stops committing.

The forward error is merged only into `s2_real_exceptionVec`. `s2_exception`, which gates `s2_troublem`, is computed from `s2_exception_vec` and does not see it:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1262-1263
  val s2_exception = s2_vecActive &&
                    (s2_trigger_debug_mode || ExceptionNO.selectByFu(s2_exception_vec, LduCfg).asUInt.orR)
```

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1373-1375
    s2_real_exceptionVec(hardwareError) := (s2_exception_vec(hardwareError) ||
    s2_fwd_frm_d_chan && s2_d_corrupt && !s2_d_denied ||
    s2_fwd_data_valid && s2_fwd_frm_mshr && s2_mshr_corrupt && !s2_mshr_denied) && !s2_prf
```

With the forward valid, the miss and MSHR-nack causes are masked, so a nuke alone selects fast replay, and `s2_troublem` is still true:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1284-1290
  val s2_dcache_miss   = io.dcache.resp.bits.miss &&
                         !s2_fwd_frm_d_chan_or_mshr &&
                         !s2_full_fwd && !s2_in.nc

  val s2_mq_nack       = io.dcache.s2_mq_nack &&
                         !s2_fwd_frm_d_chan_or_mshr &&
                         !s2_full_fwd && !s2_in.nc
```

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1334-1357
  val s2_troublem        = !s2_exception &&
                           (!s2_uncache || s2_nc_with_data) &&
                           !s2_prf &&
                           !s2_in.delayedLoadError
...
  val s2_nuke_fast_rep   = !s2_mq_nack &&
                           !s2_dcache_miss &&
                           !s2_bank_conflict &&
                           !s2_wpu_pred_fail &&
                           s2_nuke

  val s2_fast_rep = !s2_in.isFastReplay &&
                    !s2_mem_amb &&
                    !s2_tlb_miss &&
                    !s2_fwd_fail &&
                    (s2_dcache_fast_rep || s2_nuke_fast_rep) &&
                    s2_troublem
```

At the same time `s2_safe_writeback` includes `s2_real_exception`, so s3 writes the load back. The s3 check that cancels a fast replay only looks at the late DCache error, which is not set for a forwarded refill:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1387
  val s2_safe_writeback = s2_real_exception || s2_safe_wakeup || s2_vp_match_fail
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1658
  s3_out.valid                := s3_valid && s3_safe_writeback && !toMisalignBufferValid
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1731-1733
  val s3_late_writeback_error = s3_safe_writeback && s3_vecActive && !s3_in.isPrefetch &&
    s3_uses_dcache && !s3_mis_align && (s3_hw_err || io.dcache.resp.bits.tl_error_delayed.asUInt.orR)
  s3_fast_rep := RegNext(s2_fast_rep) && !s3_late_writeback_error
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1851
  io.fast_rep_out.valid := s3_valid && s3_fast_rep
```

`tl_error_delayed` comes from the error flag of a line that hits in L1; for a miss it is zero:

```scala
// src/main/scala/xiangshan/cache/dcache/loadpipe/LoadPipe.scala:320
  val s1_tl_error = Mux(s1_need_replacement, 0.U.asTypeOf(new TLError()), s1_hit_error) // error reported by exist dcache error bit
```

The replayed uop carries `exceptionVec(hardwareError)` from the first pass (`s2_out.uop.exceptionVec := s2_real_exceptionVec`, LoadUnit.scala:1444). In its own s2, `s2_exception` is set, so it is not replayed again and is written back a second time.

The ROB counts every write-back. In the reproduction the load is not yet at the ROB head (older `divu` are still executing), so its exception is not handled before the second write-back arrives. Once `needFlush` is set by the first (exception) write-back, the second one goes through the flush branch, which subtracts without a bound check:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:1053-1056
    when(robEntries(i).valid && (needFlush || needFlushWriteBack)) {
      // exception flush
      robEntries(i).uopNum := robEntries(i).uopNum - wbCnt
      robEntries(i).stdWritebacked := true.B
```

```scala
// src/main/scala/xiangshan/backend/rob/RobBundles.scala:99
    def isWritebacked: Bool = !uopNum.orR && stdWritebacked
```

In a waveform of `fwd-err.bin` (emu built with `EMU_TRACE=fst`), attempt 04 hangs on the `ld` at pc `0x80000458` (robIdx 61) in LoadUnit 2:

| Cycle | Observation |
|---|---|
| 97058 | s2: `s2_fwd_frm_d_chan` = 1, `s2_d_corrupt` = 1, `s2_d_denied` = 0, `s2_real_exception` = 1, `s2_exception` = 0, `s2_nuke` = 1 (store nuke query from robIdx 57) |
| 97059 | `io_ldout` writes back robIdx 61 with `exceptionVec(19)` = 1; `io_fast_rep_out.valid` = 1; `io_lsq.ldin.valid` = 0 |
| 97061 | replayed pass in s2: `s2_exception` = 1; ROB entry 61 `uopNum` 1 → 0, `needFlush` = 1 |
| 97062 | `io_ldout` writes back robIdx 61 again with `exceptionVec(19)` = 1 |
| 97064 | ROB entry 61 `uopNum` = 127 |
| 97236 – 100000 | ROB head at entry 61; no further commit |

### Expected behavior

The load is either written back once with the hardware error or replayed, not both. Its ROB entry completes and the hardware-error trap is taken.

### Environment

- XiangShan: kunminghu-v2 `3624cdcaa6`, KunminghuV2Config, 1 core, Verilator emu, difftest disabled

### To Reproduce

[load-fwd-err-replay.zip](https://github.com/user-attachments/files/35671140/load-fwd-err-replay.zip)

Attachment: `load-fwd-err-replay.zip`. It contains `fwd-err.S`, the image `fwd-err.bin`, the controls `control-noerr.bin` (no error injection) and `control-nonuke.bin` (the store does not overlap the load), `build.sh` (rebuilds the three images with LLVM and checks `SHA256SUMS`), and a short README.

The program marks 96 lines in L2 as corrupt through the L1 data pseudo-ECC injection of CtrlUnit (0x38022000): each line is made dirty, a one-shot error is armed, and the line is evicted (ReleaseData carries corrupt). Then, for each line, it runs a chain of dependent `divu` (to keep the ROB head busy), a store to the line whose address depends on an L2-hit load, and a load of the line (L1 miss, the Grant carries corrupt). 96 attempts vary the timing between the store address and the load. Each load of a corrupt line is expected to trap once with cause 19; the handler counts it and skips the load.

```bash
./build/emu -i fwd-err.bin        --no-diff -C 700000
./build/emu -i control-noerr.bin  --no-diff -C 700000
./build/emu -i control-nonuke.bin --no-diff -C 700000
```

| Image | Result |
|---|---|
| `fwd-err.bin` | prints `S`, `D`, `R`, then `A 00` … `A 04` with one `t` after each of attempts 00–03; nothing after `A 04 017917`; `EXCEEDING CYCLE/INSTR LIMIT` at 700000 cycles, `instrCnt = 18,213` |
| `control-noerr.bin` | prints `A 00` … `A 5f` with no `t`, then `E 000 000`; `HIT GOOD TRAP` at pc `0x800001e4`, 188097 cycles |
| `control-nonuke.bin` | prints `A 00` … `A 5f` with one `t` per attempt, then `E 060 000`; `HIT GOOD TRAP` at pc `0x80000214`, 211437 cycles |

### Additional context

_No response_
