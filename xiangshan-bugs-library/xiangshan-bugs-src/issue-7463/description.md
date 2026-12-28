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

Under Sv39 + Sv39x4 two-stage translation with RVV enabled, a fault-only-first vector load (`vle8ff.v`) whose non-first element hits an already-cached G-stage guest-page-fault entry in `dtlb_ld` while matching an `mcontrol6` breakpoint trigger permanently leaves `need_gpa = 1` in `dtlb_ld`. Every subsequent load requiring a DTLB refill hangs indefinitely at the ROB head, deadlocking the core with no assertion fired.

#### Root cause

1. When the `vle8ff.v` element looks up `dtlb_ld` at the ROB head (`canGetGpa(i) = true`) and hits the cached faulting entry (`hasGpf(i) = true`), `TLB.scala` latches `need_gpa := true.B` waiting for the load to replay and consume the `getGpa` PTW response:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:351-359
      when(canGetGpa(i)) {
        maybe_need_gpa_not_allow_refill := true.B
        need_gpa_wire := true.B
        need_gpa := true.B
        need_gpa_vpn := get_pn(req_out(i).vaddr)
        need_gpa_s2xlate := req_out_s2xlate(i)
        resp_gpa_refill := false.B
        need_gpa_robidx := req_out(i).debug.robIdx
        need_gpa_robidx_valid := true.B
```

2. On the same element, the `mcontrol6` load breakpoint trigger sets `s1_out.uop.exceptionVec(breakPoint) := s1_trigger_breakpoint`. In `LoadUnit.scala`, `breakPoint` is treated as a TLB-unrelated exception (`s2_tlb_unrelated_exceps`), so `s2_exception` becomes `true`, `s2_troublem` becomes `false`, and replay is suppressed — the load completes immediately without replaying to `dtlb_ld`:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1256-1265
  val s2_tlb_unrelated_exceps = s2_in.uop.exceptionVec(breakPoint)
  when (!s2_in.delayedLoadError && (s2_prf || s2_in.tlbMiss && !s2_tlb_unrelated_exceps)) {
    s2_exception_vec := 0.U.asTypeOf(s2_exception_vec.cloneType)
    s2_isMisalign := false.B
  }
  when (s2_nc_with_data) {
    s2_exception_vec := s2_in.uop.exceptionVec
  }
  val s2_exception = s2_vecActive &&
                    (s2_trigger_debug_mode || ExceptionNO.selectByFu(s2_exception_vec, LduCfg).asUInt.orR)
```

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1336-1339
  val s2_troublem        = !s2_exception &&
                           (!s2_uncache || s2_nc_with_data) &&
                           !s2_prf &&
                           !s2_in.delayedLoadError
```

3. Because the exception is on a non-first element (`vstart =/= 0.U`) of a fault-only-first load (`entry.fof`), `VMergeBuffer.scala` only shrinks `entry.vl` and retires the instruction normally with no trap and no redirect:

```scala
// src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310
      when(!entry.fof || vstart === 0.U){
        // For fof loads, if element 0 raises an exception, vl is not modified, and the trap is taken.
        entry.vstart       := vstart
        entry.exceptionVec := ExceptionNO.selectByFu(selExceptionVec, fuCfg)
        entry.uop.trigger     := selPort(0).trigger
        entry.vaddr        := vaddr
        entry.vaNeedExt    := selPort(0).vaNeedExt
        entry.gpaddr       := gpaddr
        entry.isForVSnonLeafPTE := selPort(0).isForVSnonLeafPTE
        when(entry.fof) {
          entry.vl         := entry.originVl
        }
      }.otherwise{
        entry.vl           := Mux(entry.vl < vstart, entry.vl, vstart)
      }
```

4. When the `getGpa` PTW response arrives, `resp_gpa_refill` becomes `true.B` and `need_gpa_count` increments to `1`, but no load ever replays to consume it. `TLB.scala` only clears `need_gpa` on redirect-flushing `need_gpa_robidx`, `need_clear_need_gpa`, `need_gpa_count_full`, `entries.io.multiHit`, or `flush_mmu`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:337-346
    when (
      (!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) ||
      (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit || flush_mmu
    ) {
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
      resp_gpa_refill := false.B
      need_gpa_vpn := 0.U
      need_gpa_robidx_valid := false.B
    }.elsewhen (
```

5. While `need_gpa` stays `1`, `TLB.scala` discards all non-`getGpa` PTW refills:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:267
  val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
```

The first subsequent load requiring a DTLB refill repeatedly queries the PTW (every 19 cycles in the reproducer trace), its `getGpa = 0` responses are dropped every time, and `need_gpa_count` stays stuck at `1` (never reaching `NeedGpaRespCountLimit = 512`). Because that load sits at the ROB head (`interrupt_safe = false`), interrupts cannot break the deadlock either.

#### Waveform trace (`fof-twice-deadlock.bin`, `dtlb_ld` & `LoadUnit_1`)

- `t=5015` / `5045`: first `vle8ff.v` (cold DTLB) hits `LoadUnit_1.s1_trigger_breakpoint = 1`; PTW installs the faulting entry for VPN `0x40001` into `dtlb_ld`.
- `t=5120` → `5121` → `5122`: second `vle8ff.v` at ROB head (`canGetGpa_1 = 1`) hits `hasGpf_1 = 1` simultaneously with `LoadUnit_1.s1_trigger_breakpoint = 1`, setting `need_gpa = 1` (`need_gpa_vpn = 0x40001`, `need_gpa_robidx_valid = 1`, `need_gpa_robidx_value = 5`).
- `t=5151` → `5152`: `io_ptw_resp_valid = 1, io_ptw_resp_bits_getGpa = 1` arrives; `need_gpa_count` becomes `1` and `resp_gpa_refill` becomes `1`, with `need_gpa` never cleared. The subsequent load to VPN `0x40008` issues `io_ptw_req_2_valid = 1`.
- `t=5221, 5240, 5259, 5278, ...` (every 19 cycles): `io_ptw_resp_valid = 1` (`getGpa = 0`) is discarded while `need_gpa = 1` and `need_gpa_count` stays at `1`.

### Expected behavior

`need_gpa` is cleared when the owning load terminates without replaying (for example, when a trigger suppresses replay or when `need_gpa_robidx` is already committed / older than `robPendingPtr`), allowing the subsequent load to refill `dtlb_ld`, complete, and exit with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `b9764a813920b83b3e93794ea1b592835b3adad9` (`difftest` `9c8bd2b004`, `ready-to-run` `d7c4ecac0f`), `KunminghuV2Config`, 1 core, Verilator 5.052 (`clang++` 21.1.8).
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[tlb-vleff-trigger-need-gpa-deadlock.zip](https://github.com/user-attachments/files/36868010/tlb-vleff-trigger-need-gpa-deadlock.zip)

Attachment: `tlb-vleff-trigger-need-gpa-deadlock.zip`. It contains `fof-trigger-need-gpa-deadlock.S`, `link.ld`, `fof-twice-deadlock.bin`, two single-variable controls (`control-no-trigger.bin` without arming `mcontrol6`, and `control-cold-dtlb.bin` omitting the warm-up `vle8ff.v`), `build.sh` (rebuilds all three images and verifies `SHA256SUMS`), and `README.md`.

In VS-mode under Sv39 + Sv39x4, the program arms an `mcontrol6` load breakpoint trigger (`VS=1, ACTION=0, MATCH=EQ, LOAD=1`) on `0x40001000` (mapped to unmapped G-stage GPA `0xC0003000`). It executes `vle8ff.v v8, (a1)` (`e8, m1, vl=16`, `a1=0x40000ff8`, elements 8..15 in `0x40001000`) twice without any intervening `sfence.vma`/`hfence` or mode change, then issues a dependent load to `0x40008000` (a distinct 8-page PTW sector, cold in `dtlb_ld`). The two controls pass `ecall` checks (`vl = 8`, loaded word `0x5b5b5b5b5b5b5b5b`) and exit with `a0 = 0` (`HIT GOOD TRAP`).

```bash
./build/emu -i fof-twice-deadlock.bin --no-diff -C 60000
./build/emu -i control-no-trigger.bin --no-diff -C 60000
./build/emu -i control-cold-dtlb.bin  --no-diff -C 60000
```

| Image | Build | Result |
|---|---|---|
| `fof-twice-deadlock.bin` | Default (assertions enabled) | `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000028`, `instrCnt = 342, cycleCnt = 60,000` |
| `fof-twice-deadlock.bin` | `STOP_COND=0` | `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000028`, `instrCnt = 342, cycleCnt = 60,000` |
| `control-no-trigger.bin` | Default & `STOP_COND=0` | `Core 0: HIT GOOD TRAP at pc = 0x800005bc`, `instrCnt = 345, cycleCnt = 5,357` |
| `control-cold-dtlb.bin` | Default & `STOP_COND=0` | `Core 0: HIT GOOD TRAP at pc = 0x800001bc`, `instrCnt = 99, cycleCnt = 5,225` |

### Additional context

_No response_
