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

In `DefaultConfig(1)` (`HasVPU = true`, `RobSize = 160`), vector-load S3 writebacks (`LDU0/1/2` -> `MemBlock.scala:575` -> `Backend.scala:494` -> `VecRegionModule.scala:276`) are delayed by 3 cycles inside `VecRegionModule` using Chisel's bare `Pipe(exuWB, 3)`, which registers `valid` and payload across 3 pipeline stages with **no flush or redirect gating**. Because `CtrlBlock`'s writeback filter (`CtrlBlock.scala:162-167`) only checks a 2-cycle redirect window (`writeBackRedirects = Seq(s1_s3_redirect, s2_s4_redirect)`), a killed speculative vector-load writeback entering `vldS3RobWb` at $T_r - 1$ survives the redirect at $T_r$ and $T_r + 1$, emerges valid from `out.toRob.vldWriteback` at $T_r + 2$ after both redirect signals have cleared, enters `CtrlBlock.delayedNotFlushedWriteBack` -> `Rob` / `ExceptionGen` at $T_r + 3$, and latches its stale killed fault into `ExceptionGen.current` at $T_r + 6$:

| Relative Cycle | Live Full-Core `./build/emu` State (Witness `#1`: killed `vle8.v` `robIdx=(1,17,1)`, `excp13=1`; older branch redirect at $T_r=9355$, `robIdx=(0,159,1)`) |
| --- | --- |
| $T_r - 1$ (`9354`) | Valid at `VecRegionModule.in_fromMem_vldS3RobWb_7_0` entering `Pipe(exuWB, 3)` |
| $T_r + 0$ (`9355`) | In `Pipe` stage 1; older mispredicted branch fires `s1_s3_redirect = 1` & `VecRegion.in_flush = 1`, killing `robIdx=(1,17,1)`, but `Pipe` ignores `in_flush` |
| $T_r + 1$ (`9356`) | In `Pipe` stage 2; `s2_s4_redirect = 1` clears `ExceptionGen.current` (`v=0`), but `Pipe` still ignores the redirect |
| $T_r + 2$ (`9357`) | Exits `Pipe` stage 3 (`out_toRob_vldWriteback_7_0_valid = 1`, `robIdx=(1,17)`, `excp13=1`); both `s1_s3_redirect` and `s2_s4_redirect` are now `0` |
| $T_r + 3$ (`9358`) | Latched into `CtrlBlock.delayedNotFlushedWriteBack_12` (`v=1`, `robIdx=(1,17)`, `excp13=1`) and delivered to `Rob` (`Rob.scala:962`) and `ExceptionGen` (`ExceptionGen.scala:97`) with no live-owner check |
| $T_r + 6\dots9$ (`9361..9364`) | Latched into `ExceptionGen.current` (`currentValid = 1`, `robIdx = (1,17)`, `excpVec[13] = 1`), poisoning exception state with a killed instruction |

*(Qualification: in `Rob`, `slotNeedFlush` is gated by `robEntries(i).valid` and same-cycle allocation overrides count subtraction, so immediate same-cycle reused-slot corruption before $T_r + 3$ is not claimed here. However, `Rob` count subtraction and `ExceptionGen` admission both lack a live-owner check; absent another redirect, `ExceptionGen` retains the killed fault by $T_r + 6$ and rejects legitimate younger exceptions at newer ROB indices, threatening precise traps and forward progress — as also verified directly on `ExceptionGen.sv` in `poc/rtl_unit/`.)*

#### Observed Full-Core `./build/emu` Output (Verbatim from `poc/reproduced.log`)

```text
=== BUG-10 Full-Core VecRegion Unflushed vldS6 Pipe ===
PROBES_RUN=36
TEST_CYCLE_WIN=9311..10497
ARCH_RUN_OK=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Core 0: HIT GOOD TRAP at pc = 0x8000022a
Core-0 instrCnt = 2,549, cycleCnt = 25,659, IPC = 0.099341

=== [FST MONITOR] VecRegionModule Unflushed 3-Stage vldS6RobWb Scan ===

  [WITNESS #1] pipe=vldS3_7_0 -> wbData_12 | killed_vld robIdx=(1,17,1) excp13=1 | older_redir@T_r=9355 robIdx=(0,159,1) lv=0
    RelCyc |  Cyc   | vldS3 | redir(s1/s2) | vldS6(out)         | ctrlDelayedWB      | ExceptionGen.current
    -------+--------+-------+--------------+--------------------+--------------------+---------------------------
    T_r -1 |   9354 |   1   |    0 / 0     | v=0 r=(1,  5) e13=1 | v=0 r=(1,  5) e13=1 | v=1 r=(1,  0) e13=1
    T_r +0 |   9355 |   0   |    1 / 0     | v=0 r=(1,  5) e13=1 | v=0 r=(1,  5) e13=1 | v=1 r=(1,  0) e13=1
    T_r +1 |   9356 |   0   |    0 / 1     | v=0 r=(1,  5) e13=1 | v=0 r=(1,  5) e13=1 | v=0 r=(1,  0) e13=1
    T_r +2 |   9357 |   0   |    0 / 0     | v=1 r=(1, 17) e13=1 | v=0 r=(1,  5) e13=1 | v=0 r=(1,  0) e13=1
    T_r +3 |   9358 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=1 r=(1, 17) e13=1 | v=0 r=(1,  0) e13=1
    T_r +4 |   9359 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=0 r=(1,  0) e13=1
    T_r +5 |   9360 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=0 r=(1,  0) e13=1
    T_r +6 |   9361 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=1 r=(1, 17) e13=1
    T_r +7 |   9362 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=1 r=(1, 17) e13=1
    T_r +8 |   9363 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=1 r=(1, 17) e13=1
    T_r +9 |   9364 |   0   |    0 / 0     | v=0 r=(1, 17) e13=1 | v=0 r=(1, 17) e13=1 | v=1 r=(1, 17) e13=1

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
escaped_killed_vlds6_writebacks_count    = 4
exceptiongen_poisoned_with_stale_fault   = true (count=4)
predicate_result = vecregion_unflushed_vlds6_pipe_escaped_redirect_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

A speculative vector-load writeback killed by an older redirect at $T_r$ must be squashed inside `VecRegionModule`'s 3-cycle delay chain (just as the analogous CSR delay chain was fixed in PR `#6853` / `CSR.scala:348`) and must **never** exit `out.toRob.vldWriteback` valid at $T_r + 2$ or enter `Rob` / `ExceptionGen` at $T_r + 3$. Independently, `ExceptionGen` and `Rob` writeback admission must not allow a killed instruction with no live ROB owner to poison exception state or block legitimate younger traps (RISC-V Privileged Architecture & Vector Extension precise-trap requirements).

Expected (fixed) invariant predicates:

```text
// A writeback R killed by in_flush at T_r must NEVER emerge valid from vldS6RobWb at T_r+2:
!(vld_s3_valid_at(T_r-1) && killed_by_redirect_at(T_r) && vld_s6_valid_at(T_r+2))

// Stale killed R must never poison ExceptionGen.current at T_r+6:
!(excp_state_valid_at(T_r+6) && excp_state_robIdx == killed_robIdx)
```

### Environment

- Branch: `kunminghu-v3`
- XiangShan HEAD: `015c647a026c519a437c7c20937458a62647c5a0`
- Reachable configuration: `top.DefaultConfig(1)` -> `BaseConfig(1)` -> `XSCoreParameters(HartId = 0, HasVPU = true, RobSize = 160)` -> `LDU0/1/2` -> `MemBlock.vecWriteback` -> `VecRegionModule` (`out_toRob_vldWriteback_{6,7,8}_0`) -> `CtrlBlock` (`io_fromWB_wbData_{10,12,14}`) -> `Rob` -> `ExceptionGen`

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839473/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`): enables V (`mstatus.VS = Dirty`), warms DTLB with a `PTE.U = 0` page (`VA_VLD_FAULT = 0xC0000000`), drops to U-mode, and runs 36 unrolled cold branches (`divu` + `bnez` predicted not-taken, actually taken) with a fall-through speculative faulting `vle8.v v1, (t2)` delayed by `k = 0..35` dependent `addi` cycles followed by a quiet taken-path window.
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_vecregion.py` — `pywellen` FST checker tracing `in_fromMem_vldS3RobWb_{6,7,8}_0` -> `out_toRob_vldWriteback_{6,7,8}_0` -> `CtrlBlock.delayedNotFlushedWriteBack_{10,12,14}` -> `ExceptionGen.current` across `CtrlBlock`'s `s1_s3_redirect` / `s2_s4_redirect` window.
4. `poc/run_poc.sh` — One-shot compile, tight-window FST capture (`-b 9250 -e 10600`), verification, and waveform cleanup script.
5. `poc/reproduced.log` — Verbatim captured log from full-core `./build/emu`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness on `VecRegionModule.sv` + `ExceptionGen.sv` additionally demonstrating that the latched stale fault blocks a subsequent legitimate younger exception.

Commands:

```bash
./run_poc.sh
```

Verbatim observed summary from `poc/reproduced.log`:

```text
=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
escaped_killed_vlds6_writebacks_count    = 4
exceptiongen_poisoned_with_stale_fault   = true (count=4)
predicate_result = vecregion_unflushed_vlds6_pipe_escaped_redirect_reproduced
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-10 reproduced end-to-end on full-core XiangShan emu.
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`src/main/scala/xiangshan/backend/vector/VecRegionModule.scala:276-278`** (bare unflushed 3-stage `Pipe`):
```scala
  private val vldS6RobWb: Seq[Seq[ValidIO[Exu.ToRob]]] = in.fromMem.vldS3RobWb.map { iqWB => iqWB.map {
    exuWB => Pipe(exuWB, 3)
  }}
```

2. **Elaborated RTL evidence (`build/rtl/VecRegionModule.sv:4393-4402`)** (zero redirect/flush gating on any of the 3 pipe stages for all 3 vector-load pipes `6_0`, `7_0`, `8_0`):
```systemverilog
      vldS6RobWb_pipe_v <= in_fromMem_vldS3RobWb_6_0_valid;
      vldS6RobWb_pipe_pipe_v <= vldS6RobWb_pipe_v;
      vldS6RobWb_pipe_pipe_pipe_v <= vldS6RobWb_pipe_pipe_v;
      vldS6RobWb_pipe_v_1 <= in_fromMem_vldS3RobWb_7_0_valid;
      vldS6RobWb_pipe_pipe_v_1 <= vldS6RobWb_pipe_v_1;
      vldS6RobWb_pipe_pipe_pipe_v_1 <= vldS6RobWb_pipe_pipe_v_1;
      vldS6RobWb_pipe_v_2 <= in_fromMem_vldS3RobWb_8_0_valid;
      vldS6RobWb_pipe_pipe_v_2 <= vldS6RobWb_pipe_v_2;
      vldS6RobWb_pipe_pipe_pipe_v_2 <= vldS6RobWb_pipe_pipe_v_2;
```

3. **`src/main/scala/xiangshan/backend/CtrlBlock.scala:159-168`** (only checks a 2-cycle redirect window):
```scala
  val s2_s4_redirect = RegNextWithEnable(s1_s3_redirect)
  private val writeBackRedirects = Seq(s1_s3_redirect, s2_s4_redirect)
...
  private val delayedNotFlushedWriteBack = io.fromWB.wbData.map(x => {
    val valid = x.valid
    val killedByOlder = x.bits.robIdx.needFlush(writeBackRedirects)
    val delayed = Wire(Valid(new WriteBackRobBundle(x.bits.params, backendParams)))
    delayed.valid := GatedValidRegNext(valid && !killedByOlder)
```

4. **`src/main/scala/xiangshan/backend/rob/Rob.scala:962-993` & `ExceptionGen.scala:97-130`**: neither `Rob` count subtraction nor `ExceptionGen` writeback admission verifies live ROB ownership for `robIdx`.

#### Recommended RTL fix

1. Replace `Pipe(exuWB, 3)` in `VecRegionModule.scala:276` with a 3-stage redirect-aware delay chain (following `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:348`) that clears `valid` on `bits.robIdx.needFlush(in.flush)` at **every stage transfer** and masks the final output against a same-cycle redirect.
2. Independently, gate writeback admission in `Rob` and `ExceptionGen` on a live matching ROB entry (noting that `robIdx.flag` alone is insufficient because redirect recovery can reuse the same full `robIdx` pointer).
