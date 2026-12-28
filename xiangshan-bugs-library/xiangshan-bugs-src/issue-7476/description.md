### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

nanhu

### Describe the bug

In `XiangShan` Nanhu (`997cd5b35cfbd26586674aa553d0f04b27914cb2`), executing **any** Zicbop software prefetch (`prefetch.r` / `prefetch.w`) — or **any standard RV64I `ori x0, rs1, imm` HINT instruction** — whose effective address `(rs1 + (imm & ~31))` matches an older in-flight store in the `StoreQueue` whose address is valid (`addrValid=1`) while its store data is not yet ready (`dataValid=0`, e.g., produced by a slow `divu` or FP op) causes a **permanent ROB-head deadlock** (`No instruction of core 0 commits for 15000 cycles, maybe get stuck`).

#### RTL Root Cause

1. **Broad rewrite of `ORI x0` into load-pipe soft prefetch**:
   - `src/main/scala/xiangshan/Bundle.scala:188-190`:
     ```scala
     def isSoftPrefetch: Bool = {
       fuType === FuType.alu && fuOpType === ALUOpType.or && selImm === SelImm.IMM_I && ldest === 0.U
     }
     ```
   - `src/main/scala/xiangshan/backend/rename/Rename.scala:166-171`: rewrites every `ori x0, rs1, imm` (without validating `imm[4:0]`) to `FuType.ldu` (`LSUOpType.prefetch_r` if `lsrc(1) === 1.U`, else `LSUOpType.prefetch_w`).

2. **Asymmetric handling of `s2_data_invalid` vs `s2_is_prefetch` in `LoadUnit_S2`** (introduced in PR `#1176`, commit `d200f59428bd455a6d8bbf1e5c561089badb3f5d` *"mem: simplify software prefetch logic"*):
   - `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:409-413`: asserts `io.forward(i).dataInvalid` whenever an older `StoreQueue` entry matches the virtual address with `addrValid=1 && dataValid=0` (without excluding soft prefetches).
   - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:340`:
     ```scala
     val s2_data_invalid = io.lsq.dataInvalid && !s2_ldld_violation && !s2_exception
     ```
   - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:386` (**drops the uop from `LoadUnit_S3` / ROB writeback**):
     ```scala
     io.out.valid := io.in.valid && !s2_tlb_miss && !s2_data_invalid
     ```
   - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:449,456-457` (**still reports `hit = true` to the Reservation Station**):
     ```scala
     s2_need_replay_from_rs :=
       s2_tlb_miss ||
       s2_cache_replay && !s2_is_prefetch && !s2_mmio && !s2_exception && !io.dataForwarded ||
       s2_data_invalid && !s2_is_prefetch
     io.rsFeedback.bits.hit := !s2_need_replay_from_rs
     ```

3. **Deadlock mechanism**:
   When `io.in.valid == 1`, `s2_is_prefetch == 1`, `s2_tlb_miss == 0`, and `io.lsq.dataInvalid == 1`:
   - `s2_data_invalid` is **`1`** (missing `&& !s2_is_prefetch`), forcing `io.out.valid = 0` — the prefetch uop is **dropped before `LoadUnit_S3` and never writes back to ROB**;
   - Simultaneously, `s2_need_replay_from_rs` is **`0`** (gated by `&& !s2_is_prefetch`), forcing `io.rsFeedback.bits.hit = 1` — the Reservation Station **deallocates the entry and never replays it**.
   - Once the uop reaches ROB head, it stays `valid=1, writebacked=0` forever, permanently stalling core commit.

4. **Native FST waveform evidence** (from `fuzz_m9b_000004.bin`):
   At `LoadUnit_0.load_s2 @ t=21412` (`pc=0x80000330`, `PREFETCH.R 32(x28)`, `robIdx=94`, `vaddr=0x80406fe0`, colliding with older `C.FSD f10, 32(s0)` whose STA issued at `t=21407` and STD at `t=21413`):
   - `io_in_valid = 1`, `io_in_bits_isSoftPrefetch = 1`, `io_in_bits_tlbMiss = 0`, `io_lsq_dataInvalid = 1`, `s2_data_invalid = 1`
   - **`io_out_valid = 0`** (writeback dropped) AND **`s2_need_replay_from_rs = 0`**, `io_rsFeedback_valid = 1`, **`io_rsFeedback_bits_hit = 1`** (RS entry freed).

#### Suggested 1-Line Fix (`LoadUnit.scala:340`)

```diff
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -337,7 +337,7 @@ class LoadUnit_S2(implicit p: Parameters) extends XSModule with HasLoadHelper {
   val s2_ldld_violation = io.loadViolationQueryResp.valid &&
     io.loadViolationQueryResp.bits.have_violation &&
     RegNext(io.csrCtrl.ldld_vio_check_enable)
-  val s2_data_invalid = io.lsq.dataInvalid && !s2_ldld_violation && !s2_exception
+  val s2_data_invalid = io.lsq.dataInvalid && !s2_ldld_violation && !s2_exception && !s2_is_prefetch
```

*(Note: The same asymmetric `LoadUnit.scala` logic also remains in Nanhu-V3 `abc1c7c1f` at lines `372,418,488,494`. It was eliminated by `LoadUnit` refactoring in `kunminghu-v2` and `kunminghu-v3`.)*

### Expected behavior

Per the **RISC-V Unprivileged ISA Specification**:
1. **RV64I HINT instructions (§2.9)**: Any `ori x0, rs1, imm` instruction is a standard HINT that must not alter architectural state and must make forward progress (retire normally as an architectural NOP) regardless of in-flight store-to-load forwarding state.
2. **Zicbop (`prefetch.r` / `prefetch.w` / `prefetch.i`)**: Software prefetch instructions are non-trapping microarchitectural hints that do not consume forwarded store data and must retire cleanly without stalling the core.

All three minimal workloads (`a_prefetch_r.bin`, `b_plain_ori0.bin`, `c_nop_ctrl.bin`) should complete and print `Core 0: HIT GOOD TRAP` (as verified on `kunminghu-v2` and `kunminghu-v3`).

### Environment

- **Hardware**: 251 GiB RAM, 1.8 TB disk (x86_64)
- **OS**: Ubuntu 24.04.4 LTS (`Linux x86_64`)
- **Toolchain**: `gcc 13.3.0` (`riscv64-linux-gnu-gcc 13.3.0`), `clang 19.1.1`, `OpenJDK 17` / `21`, `mill 0.12.15`, `firtool 1.135.0`, `Verilator 5.048`
- **XiangShan**: `nanhu` branch commit `997cd5b35cfbd26586674aa553d0f04b27914cb2` (`DefaultConfig`, `num_cores=1`, `difftest=4a528c6c0c`, zero RTL modification/instrumentation)
- **NEMU Reference**: `riscv64-nemu-interpreter-so` (matching Nanhu-V2 Difftest; deadlock also reproduces with `--no-diff`)
- **Cross-branch controls**:
  - `kunminghu-v2` (`e1a63206ec`): **PASS** (`HIT GOOD TRAP` on both `a_prefetch_r.bin` and `b_plain_ori0.bin`)
  - `kunminghu-v3` (`015c647a02`): **PASS** (`HIT GOOD TRAP` on both `a_prefetch_r.bin` and `b_plain_ori0.bin`)

### To Reproduce

Attached standalone archive: **`nanhu-v2-softprefetch-datainvalid-deadlock-upstream-repro.zip`** (`34,156 B`, SHA-256: `0d816df731f15ac0e7760403f0dcb03d3e46f3af0ad28601c7106c6052828b87`), containing `minimal_repro.S`, prebuilt `repro_bins/*.bin`, `repro.sh`, `sha256sums.txt`, and sanitized reference logs.

#### 1. Unpack, verify checksums, and run natively
```bash
unzip -q nanhu-v2-softprefetch-datainvalid-deadlock-upstream-repro.zip
cd nanhu-v2-softprefetch-datainvalid-deadlock-repro
sha256sum -c sha256sums.txt

# With Difftest:
EMU=/path/to/nanhu-v2/build/emu NEMU_SO=/path/to/riscv64-nemu-interpreter-so bash repro.sh

# Or directly per binary (also reproduces with --no-diff):
/path/to/nanhu-v2/build/emu -i repro_bins/a_prefetch_r.bin --diff /path/to/riscv64-nemu-interpreter-so --max-cycles=30000
/path/to/nanhu-v2/build/emu -i repro_bins/b_plain_ori0.bin --diff /path/to/riscv64-nemu-interpreter-so --max-cycles=30000
/path/to/nanhu-v2/build/emu -i repro_bins/c_nop_ctrl.bin   --diff /path/to/riscv64-nemu-interpreter-so --max-cycles=30000
```

#### 2. Minimal 8-instruction core sequence (`minimal_repro.S`, at `0x80000130`)
```asm
    addi  x6,  x0, -1       # 0xfff00313 : 64-bit MSB-set dividend
    addi  x7,  x0, 3        # 0x00300393 : divisor 3
    divu  x5,  x6, x7       # 0x027352b3 : ~35-cycle SRT divider latency
    divu  x5,  x5, x7       # 0x0272d2b3 : ~35-cycle chained latency (~70 cyc total)
    sd    x5,  0(sp)        # 0x00513023 : STA enters SQ immediately (addrValid=1, dataValid=0)
    addi  x28, sp, 0        # 0x00010e13 : 2-cycle base-addr delay so STA wins SQ lookup
    addi  x28, x28, 0       # 0x000e0e13
    .word 0x001e6013        # Variant A: ori x0, x28, 1 (PREFETCH.R) -> DEADLOCK on Nanhu-V2
                            # Variant B: 0x000e6013 (ori x0, x28, 0) -> DEADLOCK on Nanhu-V2
                            # Variant C: 0x00000013 (nop control)    -> HIT GOOD TRAP
```

#### 3. Observed A/B/C Matrix & Log Excerpt

| Binary | Instruction at `0x8000014c` | Nanhu-V2 (`997cd5b35c`) | KMH-V2 (`e1a63206ec`) | KMH-V3 (`015c647a02`) |
| --- | --- | --- | --- | --- |
| `repro_bins/a_prefetch_r.bin` | `ori x0, x28, 1` (`PREFETCH.R 0(x28)`) | **DEADLOCK (`15000 cycles`, `ABORT`, `instrCnt=123`)** | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `repro_bins/b_plain_ori0.bin` | `ori x0, x28, 0` (plain RV64I `ORI x0` HINT) | **DEADLOCK (`15000 cycles`, `ABORT`, `instrCnt=123`)** | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `repro_bins/c_nop_ctrl.bin` | `addi x0, x0, 0` (`NOP` negative control) | **`HIT GOOD TRAP` (`instrCnt=353`)** | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `repro_bins/fuzz_m9b_000004.bin` | Original Sv39 fuzz capture (`C.FSD` + `PREFETCH.R`) | **DEADLOCK (`15000 cycles`, `ABORT`, `instrCnt=606`)** | *(unrelated `#7305`)* | *(unrelated `#6592`)* |

```text
=== a_prefetch_r.bin ===
No instruction of core 0 commits for 15000 cycles, maybe get stuck
Core 0: ABORT at pc = 0x80000160
Core-0 instrCnt = 123, cycleCnt = 23987, IPC = 0.005128

=== b_plain_ori0.bin ===
No instruction of core 0 commits for 15000 cycles, maybe get stuck
Core 0: ABORT at pc = 0x80000160
Core-0 instrCnt = 123, cycleCnt = 23987, IPC = 0.005128

=== c_nop_ctrl.bin ===
Core 0: HIT GOOD TRAP at pc = 0x800005aa
Core-0 instrCnt = 353, cycleCnt = 9584, IPC = 0.036832
```

[nanhu-v2-softprefetch-datainvalid-deadlock-upstream-repro.zip](https://github.com/user-attachments/files/36894925/nanhu-v2-softprefetch-datainvalid-deadlock-upstream-repro.zip)

### Additional context

#### Purpose of Filing on `nanhu`

We are fully aware that the `nanhu` branch (Nanhu-V2) is no longer actively maintained and that `kunminghu-v2` / `kunminghu-v3` are unaffected (resolved via `LoadUnit` refactoring), so **we are not requesting a fix or backport on `nanhu`**.

We are filing this report because this deadlock was uncovered automatically by our dataflow-guided RTL verification framework, and after searching existing issues and PRs we found no prior report of this `LoadUnit_S2` `s2_data_invalid` vs. `s2_is_prefetch` asymmetry (originally introduced in PR `#1176`, commit `d200f5942`, 2021-10-27). We would greatly appreciate it if the maintainers could briefly confirm whether this qualifies as a valid RTL bug on `nanhu` (e.g., closing it as `type: bug/won't fix`), so that we can accurately document and validate our finding in our research evaluation.

#### Related Notes
- **Nanhu-V3 (`abc1c7c1f`)**: The same asymmetric `LoadUnit_S2` logic also appears in `LoadUnit.scala:372,418,488,494` (with `Rename.scala:217` additionally checking `lsrc(0) === 1.U`).
- **AI disclosure**: AI assistance was used only to help format the report and cross-check source line numbers; all RTL analysis, Verilator `emu` runs, native FST waveform checks, and A/B/C cross-branch controls were executed and verified directly.
