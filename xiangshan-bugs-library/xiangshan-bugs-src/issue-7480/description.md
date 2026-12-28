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

Under Sv39 over Sv39x4 two-stage translation in VS-mode, the load DTLB sets `need_gpa` when a lookup hits a cached entry with a guest page fault and waits for a `getGpa` PTW walk. If the G-stage PTE is updated from invalid to a valid leaf in the meantime (without an immediate `hfence.gvma`), the `getGpa` walk returns a valid translation. When the waiting load re-queries the page on the same cycle the walk returns, the PTW bypass (`p_hit`) supplies the updated permissions and the load completes. Because the `need_gpa` clear condition requires `hasGpf(i)`, `need_gpa` stays set to `1`.

While `need_gpa` is `1`, the load DTLB drops every ordinary (`getGpa = 0`) PTW refill. The next load that misses the load DTLB replays indefinitely and permanently deadlocks the core.

This reproduces on unmodified RTL with two instructions that repeatedly re-query the DTLB until they receive a response:

1. Vector segment load `vlseg2e8.v` with a field on the updated page (`VSegmentUnit`, re-querying every 3 cycles).
2. Cross-page scalar `ld` straddling into the updated page (`LoadMisalignBuffer`, re-querying about every 4 cycles).

#### Root cause

1. **The returning walk sets `resp_gpa_refill` regardless of whether it still reports a guest page fault**:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:367-375
    }.elsewhen (ptw.resp.fire && need_gpa &&
      need_gpa_s2xlate === ptw.resp.bits.s2xlate &&
      need_gpa_vpn === ptw.resp.bits.getVpn(need_gpa_vpn)) {
      resp_gpa_gvpn := Mux(ptw.resp.bits.s2xlate === onlyStage2, ptw.resp.bits.s2.entry.tag, ptw.resp.bits.s1.genGVPN(need_gpa_vpn))
      resp_s1_level := ptw.resp.bits.s1.entry.level.get
      resp_s1_isLeaf := ptw.resp.bits.s1.isLeaf()
      resp_s1_isFakePte := ptw.resp.bits.s1.isFakePte()
      resp_gpa_refill := true.B
    }
```

2. **Clearing `need_gpa` requires `hasGpf(i)`**: when the waiting lookup arrives in the same cycle as `ptw.resp.fire`, the PTW bypass (`p_hit`) provides the newly valid G-stage permissions, so `hasGpf(i)` evaluates to `false.B` and `need_gpa` is left set:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:377-380
    when (req_out_v(i) && hasGpf(i) && resp_gpa_refill && need_gpa_req_match){
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
    }
```

3. **All subsequent DTLB refills are blocked**: once the completed load retires, subsequent loads send ordinary walks (`getGpa = 0`) that are continuously discarded while `need_gpa = 1`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:267-268
  val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
  // prevent ptw refill when: 1) it's a getGpa request; 2) l1tlb is in need_gpa state; 3) mmu is being flushed.
```

Because `need_gpa_count` only increments on `getGpa = 1` responses (`TLB.scala:113-115`), ordinary misses never advance the counter, and no older instruction remains to trigger a redirect. For the cross-page scalar `ld`, the accessed line on page A must also hit in L1D so the load completes immediately rather than replaying on a cache miss and hitting the old TLB entry.

#### Waveform trace

Signals are in `core.memBlock.inner_dtlb_ld_tlb_ld`. Page A is VPN `0xc0000`.

- **`seg_hang.bin` (round 3)**:
  - `t = 7555`: lookup of `0xc0000000` hits the cached faulting entry (`miss_read_0 = 1`, `hasGpf_0 = 1`).
  - `t = 7556`: latches `need_gpa = 1`, `need_gpa_vpn = 0xc0000`, `resp_gpa_refill = 0`.
  - `t = 7558..7603`: `VSegmentUnit` re-queries every 3 cycles, observing `miss_read_0 = 1`, `hasGpf_0 = 1`.
  - `t = 7605`: walk returns (`io_ptw_resp_valid = 1`, `getGpa = 1`, `s2_gpf = 0`) on the same cycle `VSegmentUnit` issues its next lookup.
  - `t = 7606`: `resp_gpa_refill = 1`; the bypass lookup returns `miss_read_0 = 0`, `hasGpf_0 = 0`, leaving `need_gpa = 1`.
  - `t = 7607`: `VSegmentUnit` advances from `s_wait_tlb_resp` to `s_pm` and completes without re-querying page A.
  - `t = 7655..10499`: the dependent load to `0x1000006f0` misses DTLB and replays; 146 ordinary walks return (about every 19 cycles) with `entries.io_w_valid = 0` and `need_gpa = 1`.

- **`mis_hang.bin` (round 9)**:
  - `t = 13494`: `getGpa = 1` walk returns (`io_ptw_resp_valid = 1`, `s2_gpf = 0`) on the same cycle `LoadMisalignBuffer` re-queries `0xc0000000`.
  - `t = 13495`: `resp_gpa_refill = 1`; port-1 bypass response returns `miss_read_1 = 0`, `hasGpf_1 = 0`, leaving `need_gpa = 1`.
  - `t = 13499..16999`: `LoadMisalignBuffer` finishes the lower half (`0xbffffffc`) and retires; the subsequent load misses DTLB and receives 182 ordinary walks that are all dropped while `need_gpa = 1`.


### Expected behavior

Changing an invalid PTE to a valid leaf without an immediate fence is permitted by the RISC-V Privileged Specification:

> For the special cases of increasing the permissions on a leaf PTE and changing an invalid PTE to a valid leaf, software may choose to execute the SFENCE.VMA lazily. After modifying the PTE but before executing SFENCE.VMA, either the new or old permissions will be used. In the latter case, a page-fault exception might occur, at which point software should execute SFENCE.VMA in accordance with the previous bullet point.

`HFENCE.GVMA` performs the corresponding function for G-stage translation structures. The access to page A may either complete with the new translation or raise a guest page fault, and subsequent loads must continue to make forward progress so `seg_hang.bin` and `mis_hang.bin` complete with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `b9764a813920b83b3e93794ea1b592835b3adad9` (`difftest` `9c8bd2b004`, `ready-to-run` `d7c4ecac0f`), `KunminghuV2Config`, 1 core, Verilator 5.052 (`clang++` 21.1.8).
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[tlb-bypass-hit-need-gpa-deadlock.zip](https://github.com/user-attachments/files/36908491/tlb-bypass-hit-need-gpa-deadlock.zip)

Attachment: `tlb-bypass-hit-need-gpa-deadlock.zip` (`repro.S`, `build.sh`, `bin.py`, `README.md`, `SHA256SUMS`, `seg_hang.bin`, `seg_ctrl.bin`, `mis_hang.bin`, `mis_ctrl.bin`).

Each round sets page A's G-stage PTE invalid in M-mode, flushes translation caches, enters VS-mode (Sv39 over Sv39x4, 1 GiB pages), installs the faulting entry into the load DTLB via `prefetch.r`, makes page A's G-stage PTE valid with `amoswap.d` (without executing a fence), varies walk latency with pseudo-random prefetches/divisions, executes the target access (`vlseg2e8.v` in `seg_hang.bin` or cross-page `ld` in `mis_hang.bin`), and then issues a dependent load to a cold page that requires a DTLB refill. In the control images (`seg_ctrl.bin`, `mis_ctrl.bin`, built with `-DSTAY`), `amoswap.d` writes an unused PTE in the same cache line so page A remains invalid.

```bash
./build/emu -i seg_hang.bin --no-diff -C 30000
./build/emu -i seg_hang.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 30000
./build/emu -i seg_ctrl.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 30000

./build/emu -i mis_hang.bin --no-diff -C 30000
./build/emu -i mis_hang.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 30000
./build/emu -i mis_ctrl.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 30000
```

| Image | Mode | Result |
|---|---|---|
| `seg_hang.bin` | `--no-diff -C 30000` | **Deadlock**: `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x8000019c`, `instrCnt = 768, cycleCnt = 30000` |
| `seg_hang.bin` | `--diff` (NEMU) `-C 30000` | **Deadlock**: `No instruction of core 0 commits for 15000 cycles, maybe get stuck`, `instrCnt = 768, cycleCnt = 22756` |
| `seg_ctrl.bin` | `--diff` (NEMU) `-C 30000` | **Pass**: `HIT GOOD TRAP at pc = 0x800005f4`, `instrCnt = 921, cycleCnt = 8708` |
| `mis_hang.bin` | `--no-diff -C 30000` | **Deadlock**: `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000190`, `instrCnt = 1993, cycleCnt = 30000` |
| `mis_hang.bin` | `--diff` (NEMU) `-C 30000` | **Deadlock**: `No instruction of core 0 commits for 15000 cycles, maybe get stuck`, `instrCnt = 1993, cycleCnt = 28553` |
| `mis_ctrl.bin` | `--diff` (NEMU) `-C 30000` | **Pass**: `HIT GOOD TRAP at pc = 0x800005e4`, `instrCnt = 2155, cycleCnt = 14572` |

### Additional context

_No response_
