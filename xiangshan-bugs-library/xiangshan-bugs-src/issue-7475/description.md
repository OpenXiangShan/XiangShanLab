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

In `StoreMisalignBuffer`, operator precedence in `hasException` leaves `TriggerAction.isDmode(io.splitStoreResp.bits.uop.trigger)` outside `!io.splitStoreResp.bits.need_rep` and `io.splitStoreResp.bits.vecActive`. When a cross-4 KiB misaligned store split hits a cached G-stage guest-page-fault entry in `dtlb_st` (`need_rep = 1`, setting `dtlb_st.need_gpa = 1`) and matches an `mcontrol6` Debug Mode store trigger (`dmode = 1, action = 1`), `StoreMisalignBuffer` evaluates `hasException = true` on the `need_rep = 1` cycle and exits immediately (`s_resp -> s_wb -> s_idle`) without replaying the split:

1. **Vector misaligned store (`vsuxei16.v`)**: exits early while leaving `dtlb_st.need_gpa = 1` orphaned; a subsequent cold misaligned element in `VSMergeBuffer` replays forever because `dtlb_st` drops all `getGpa = 0` refills while `need_gpa = 1`, deadlocking the core permanently.
2. **Scalar misaligned store (`sd`)**: skips replay while `s1_tlb_miss = 1`, drops Debug Mode, and raises a spurious Store Guest-Page Fault (`mcause = 0x17`) carrying stale `mtval` and `mtval2` from an earlier unrelated store.

#### Root cause

1. **`hasException` operator precedence (`&&` binds tighter than `||`)**: `TriggerAction.isDmode(...)` bypasses `!need_rep` and `vecActive`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:219-221
  val hasException = io.splitStoreResp.bits.vecActive && !io.splitStoreResp.bits.need_rep &&
    ExceptionNO.selectByFu(io.splitStoreResp.bits.uop.exceptionVec, StaCfg).asUInt.orR || TriggerAction.isDmode(io.splitStoreResp.bits.uop.trigger)
  val isUncache = (io.splitStoreResp.bits.mmio || io.splitStoreResp.bits.nc) && !io.splitStoreResp.bits.need_rep
```

2. **Early exit on `need_rep = 1`**: `StoreUnit` forwards `s1_tlb_miss` as `need_rep` (`StoreUnit.scala:533`), including when a cached G-stage fault sets `dtlb_st.need_gpa = 1` and launches a `getGpa` PTW walk. Because `hasException` is `true`, `StoreMisalignBuffer` jumps directly to `s_wb` instead of replaying via `s_req`, latches the unrefilled `exceptionVec` (`StoreMisalignBuffer.scala:558-568`), and releases `io.toVecSplit.empty`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:264-275
        when (hasException || isUncache) {
          // commit directly when exception ocurs
          // if any split store reaches mmio space, delegate to software storeAddrMisaligned exception
          bufferState := s_wb
          globalException := hasException
          globalUncache := isUncache
          globalMMIO := io.splitStoreResp.bits.mmio
          globalNC   := io.splitStoreResp.bits.nc
          globalMemBackTypeMM := io.splitStoreResp.bits.memBackTypeMM
        } .elsewhen(io.splitStoreResp.bits.need_rep || (unSentStores & (~clearOh).asUInt).orR) {
          // need replay or still has unsent requests
          bufferState := s_req
```

3. **Downstream effects**:
   - **Vector deadlock**: abandoning `dtlb_st.need_gpa = 1` releases misaligned Element 7 (`VPN_C`) from `VSSplitBuffer` (`VSplit.scala:469,479-482`). While `need_gpa = 1`, `TLB.scala` discards every `getGpa = 0` PTW refill for Element 7 (and `need_gpa_count` at `TLB.scala:113-115` only counts `getGpa = 1` responses), so `VSMergeBuffer` (`VMergeBuffer.scala:356-395`) never finishes writeback to ROB:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:267-268
  val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
  // prevent ptw refill when: 1) it's a getGpa request; 2) l1tlb is in need_gpa state; 3) mmu is being flushed.
```

   - **Scalar stale `mtval`/`mtval2`**: because Split 1 has `miss = 1`, `StoreQueue` does not update `StoreExceptionBuffer` (`StoreQueue.scala:520`), and `StoreMisalignBuffer` ties `io.overwriteExpBuf.valid := false.B` (`StoreMisalignBuffer.scala:670`). Writing back `exceptionVec(23) = 1` without `DebugMode` causes ROB to raise `mcause = 23` with the stale `StoreExceptionBuffer` entry (`0x40002800` / `0xC0005800` → `mtval = 0x40002800`, `mtval2 = 0x30001600`).

#### Waveform trace

- **`smb_dmode_vec_deadlock.bin` (`pos`, `dmode=1, action=1`)**:
  - `t = 52287..52293`: Element 0 (`0x40000fff`) completes Split 0; Split 1 (`0x40001000`) hits cached GPF `VPN_1` in `dtlb_st`, launching `getGpa = 1` and setting `need_gpa = 1`.
  - `t = 52294..52296`: `bufferState = s_resp` receives `need_rep = 1, uop_trigger = DebugMode, exceptionVec_23 = 1` → `hasException = 1`, transitions `s_resp -> s_wb -> s_idle`, and releases `io_toVecSplit_empty = 1` with `dtlb_st.need_gpa = 1` orphaned.
  - `t = 52308..54200`: Orphaned `getGpa = 1` response sets `resp_gpa_refill = 1, need_gpa_count = 1`; Element 7 (`0x40008001`, `VPN_C`) replays every 22 cycles while all 84 `getGpa = 0` PTW refills are dropped (`entries.io_w_valid = 0`), stalling ROB commits permanently.
- **`smb_dmode_scalar_gpf.bin` (`pos`, `dmode=1, action=1`)**:
  - `t = 52257..52266`: Split 1 (`0x40001000`) arrives with `need_rep = 1, uop_trigger = DebugMode, exceptionVec_23 = 1` → `hasException = 1` while `storeQueue.exceptionBuffer.req_valid = 0` (retaining stale `0x40002800` / `0xc0005800`). `StoreMisalignBuffer` exits `s_resp -> s_wb -> s_idle` and ROB takes `mcause = 0x17`, `mepc = 0x800001a8`, `mtval = 0x40002800`, `mtval2 = 0x30001600` (`debugMode = 0`).

### Expected behavior

When a split store reports `need_rep = 1`, `StoreMisalignBuffer` should replay the split and resolve `dtlb_st.need_gpa` rather than exiting early. After translation completes, the matching `mcontrol6` Debug Mode trigger (`dmode = 1, action = 1`) should halt the core in Debug Mode instead of deadlocking or raising a spurious `mcause = 23` trap with stale `mtval`/`mtval2`.

### Environment

- XiangShan: `kunminghu-v2` `b9764a813920b83b3e93794ea1b592835b3adad9` (`difftest` `9c8bd2b004`, `ready-to-run` `d7c4ecac0f`), `KunminghuV2Config`, 1 core, Verilator 5.052 (`clang++` 21.1.8).
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[smb-dmode-trigger-need-gpa-deadlock.zip](https://github.com/user-attachments/files/36894097/smb-dmode-trigger-need-gpa-deadlock.zip)

Attachment: `smb-dmode-trigger-need-gpa-deadlock.zip` (`repro.S`, `link.ld`, `build.sh`, `jtag_repro.py`, `run_one.sh`, `README.md`, `SHA256SUMS`, `smb_dmode_vec_deadlock.bin`, `smb_dmode_scalar_gpf.bin`).

`run_one.sh` launches `emu --no-diff --enable-jtag` with `jtag_repro.py`, which programs `mcontrol6` trigger 0 via JTAG (`pos`: `dmode=1, action=1`; `ctrl_action0`: `dmode=0, action=0`; `ctrl_notrig`: disabled) and resumes Core 0 into VS-mode Sv39 + Sv39x4. Both images warm `VPN_0` (RWX), `VPN_1` (`0x40001800`, G-stage RO), and `VPN_2` (`0x40002800`, G-stage RO), then execute either `vsuxei16.v` (Element 0 straddling `VPN_0 -> VPN_1` at `0x40000fff`, Element 7 targeting cold `VPN_C` at `0x40008001`) or scalar `sd` at `0x40000ffc` (`Split 1 = 0x40001000`).

```bash
EMU=./build/emu ./run_one.sh smb_dmode_vec_deadlock.bin pos 85000
EMU=./build/emu ./run_one.sh smb_dmode_vec_deadlock.bin ctrl_action0 85000
EMU=./build/emu ./run_one.sh smb_dmode_vec_deadlock.bin ctrl_notrig 85000

EMU=./build/emu ./run_one.sh smb_dmode_scalar_gpf.bin pos 85000
EMU=./build/emu ./run_one.sh smb_dmode_scalar_gpf.bin ctrl_action0 85000
EMU=./build/emu ./run_one.sh smb_dmode_scalar_gpf.bin ctrl_notrig 85000
```

| Image | Preset (`tdata1` readback) | Result |
|---|---|---|
| `smb_dmode_vec_deadlock.bin` | `pos` (`0x6800000001001002`) | **Deadlock**: `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x38020828`, `instrCnt = 922, cycleCnt = 85000`, `allhalted = false` |
| `smb_dmode_vec_deadlock.bin` | `ctrl_action0` (`0x6000000001000002`) | **Pass**: `HIT GOOD TRAP at pc = 0x8000025c`, `instrCnt = 1718, cycleCnt = 59427`, `TRAP mcause=0x3 mtval=0x800001b4 mtval2=0x0 mepc=0x800001b4` |
| `smb_dmode_vec_deadlock.bin` | `ctrl_notrig` (`0xf000000000000000`) | **Pass**: `HIT GOOD TRAP at pc = 0x8000025c`, `instrCnt = 1718, cycleCnt = 59427`, `TRAP mcause=0x17 mtval=0x40001000 mtval2=0x30000c00 mepc=0x800001b4` |
| `smb_dmode_scalar_gpf.bin` | `pos` (`0x6800000001001002`) | **Dropped DebugMode + stale tval**: `HIT GOOD TRAP at pc = 0x8000025c`, `instrCnt = 1714, cycleCnt = 59377`, `TRAP mcause=0x17 mtval=0x40002800 mtval2=0x30001600 mepc=0x800001a8` |
| `smb_dmode_scalar_gpf.bin` | `ctrl_action0` (`0x6000000001000002`) | **Pass**: `HIT GOOD TRAP at pc = 0x8000025c`, `instrCnt = 1714, cycleCnt = 59395`, `TRAP mcause=0x3 mtval=0x40001000 mtval2=0x0 mepc=0x800001a8` |
| `smb_dmode_scalar_gpf.bin` | `ctrl_notrig` (`0xf000000000000000`) | **Pass**: `HIT GOOD TRAP at pc = 0x8000025c`, `instrCnt = 1715, cycleCnt = 59397`, `TRAP mcause=0x17 mtval=0x40001000 mtval2=0x30000c00 mepc=0x800001a8` |

### Additional context

_No response_
