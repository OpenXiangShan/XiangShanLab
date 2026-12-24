### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

Hello, hope you are doing well! I have observed some buggy behavior in XiangShan.

Reproduced at kunminghu-v3 `0485f906d` (tip of 2026-12-02; difftest emulator, `MinimalConfig`), with the same results as
at `45f62db40`, where it was first found. Line numbers below are for `0485f906d`. kunminghu-v2 has the same `PTWFilter`
code, but the program did not reproduce the bug there (see the end of this section).

An S-mode program changes the leaf PTE of a code page X from page A to page B, executes `sfence.vma X`, and calls X. For
some distances between the fence and the call, the call runs the code of the old page A.

The ITLB gets page-walk answers through `itlbRepeater1` (`PTWFilter`, `Frontend.scala:212-213`). On a fence, the ITLB,
the L2TLB and the filter flush in the same cycle F (`Repeater.scala:483`, `DelayN(.., FenceDelay)`). In `PTWFilter`
(`src/main/scala/xiangshan/cache/mmu/Repeater.scala`):

```scala
val ptwResp_valid = GatedValidRegNext(io.ptw.resp.fire && Cat(ptwResp_OldMatchVec).orR, init = false.B)   // :504
...
when (flush) {                                                                                           // :648
  ...
  ptwResp_valid := false.B                                                                               // :653
```

`GatedValidRegNext` returns the output of a register, so `:653` only masks that output in cycle F; the register itself is
not cleared. In the generated `PTWFilter.sv` the register is `ptwResp_valid_last_REG`, loaded with `io_ptw_resp_valid &
match` and output as `io_tlb_resp_valid_0 = ~_flush_delay_io_out & ptwResp_valid_last_REG`. An answer that arrives at the
filter in F (from a walk that started before the fence) is therefore registered in F and handed to the ITLB in F + 1. The
ITLB refills on `ptw.resp.fire && ... && !flush_mmu` (`TLB.scala:167`), and `flush_mmu` is high in F only, so the old
translation is installed after the ITLB was flushed, and the fetch after the fence uses it.

The RISC-V Privileged Specification (SFENCE.VMA) states:

> "If rs1≠x0 and rs2=x0, the fence orders only reads and writes made to leaf page table entries corresponding to the virtual address in rs1, for all address spaces. The fence also invalidates all address-translation cache entries that contain leaf page table entries corresponding to the virtual address in rs1, for all address spaces."

Reproducer `itlb_fence.S` (four trials): set PTE(X) = A, `sfence.vma X`, call X (returns 1); set PTE(X) = B, call four
other pages so that X leaves the ITLB while its leaf stays in the L2TLB page cache, `sfence.vma X`, K `nop`s, call X
(must return 2). While the fence waits, the frontend fetches X speculatively; that walk is answered from the page cache
with A, and for some K its answer reaches the filter in the flush cycle.

| Test | Expected | Observed |
|---|---|---|
| K = 36, 38, 40, 42 (D = 1) | every call after the fence returns 2 (page B) | **3 of 4 calls return 1 (page A)** |
| K = 60 | 2 | 2 |
| K = 38 with `sfence.vma X` issued twice (control) | 2 | 2 |

Over K = 0..160 (step 2), D = 0, 1, 6, 14, with and without the DCache-set eviction loads after each PTE store, 8 of 648
programs have calls after the fence that ran page A (K = 36-42 with D = 1, and K = 16-22 with D = 14, all with the
eviction loads); in all 648, the first call of each trial (right after PTE(X) = A and the fence) returned 1. The sweep
gives the same 8 programs at `0485f906d` and at `45f62db40`.

kunminghu-v2 (`3624cdcaa`): `PTWFilter` has the same register and flush code (`Repeater.scala:490`, `:629`,
`:634`), the ITLB uses it (`Frontend.scala:189`), and the ITLB refill has the same `!flush_mmu` condition
(`TLB.scala:262`). The same 648-program sweep gave no wrong call on kunminghu-v2 (all `R00`). The kunminghu-v2 frontend
and page-walk timing differ from kunminghu-v3, so this shows only that this program does not hit the flush-cycle window
there; whether another distance or program does on kunminghu-v2 was not investigated.

### Expected behavior

After `sfence.vma X`, the fetch of X should use the page tables as they are after the fence, so the call should run page
B. An answer that reaches `PTWFilter` in the flush cycle should be dropped, for example by clearing the register itself:
`GatedValidRegNext(io.ptw.resp.fire && Cat(ptwResp_OldMatchVec).orR && !flush, init = false.B)` (not built or tested in
Chisel).

### Environment


- Hardware
  - CPU: x86_64, 256 threads
  - Memory (GB): 1133
- Software
  - Operating system: Red Hat Enterprise Linux 8.10
  - gcc version: gcc (GCC) 8.5.0 20210514 (Red Hat 8.5.0-29)
  - Verilator 5.044; riscv64-unknown-elf-gcc 15.1.0 to assemble the program
- Repo
  - kunminghu-v3: `0485f906d9441563db81a77dd4cfcefdedcd3636` (difftest `bcd505b3`); first found at
    `45f62db40d035b86349be1a5cacc8ef16d4c3ae4`
  - kunminghu-v2 (not reproduced, see above): `3624cdcaa6e8db6f969120fb983d800a2d9005d7` (difftest `114d29c6`)
- Build & Run
  - Difftest emulator `make emu CONFIG=MinimalConfig` (Verilator, 8 threads), unmodified, run by `run.sh` as
    `build/emu -i <image> --no-diff -C 400000`

### To Reproduce

The zip contains `itlb_fence.S`, `xs_end.h`, `link.ld`, `run.sh` and `evidence/` (the output below, the emulator logs,
and the sweep results on both branches).

1. Check out kunminghu-v3 `0485f906d`, `make init`, and build the emulator (`make emu CONFIG=MinimalConfig`).
2. `sh run.sh <XiangShan checkout>` (riscv64-unknown-elf-gcc on PATH, or `RISCV_PREFIX=<path prefix>`). Each case takes a
   few seconds. `sh run.sh <checkout> K D EVICT FENCE2 ...` runs other cases.

```
XiangShan: 0485f906d  unmodified
K=36  D=1 EVICT=1 FENCE2=0  R03  FETCH AFTER THE FENCE RAN THE OLD PAGE A in 3 of 4 trials
K=38  D=1 EVICT=1 FENCE2=0  R03  FETCH AFTER THE FENCE RAN THE OLD PAGE A in 3 of 4 trials
K=40  D=1 EVICT=1 FENCE2=0  R03  FETCH AFTER THE FENCE RAN THE OLD PAGE A in 3 of 4 trials
K=42  D=1 EVICT=1 FENCE2=0  R03  FETCH AFTER THE FENCE RAN THE OLD PAGE A in 3 of 4 trials
K=60  D=1 EVICT=1 FENCE2=0  R00  ok
K=38  D=1 EVICT=1 FENCE2=1  R00  ok
emulator commit: 0485f906d9, dirty: 0
```

`R03` means 0 wrong calls right after PTE(X) = A and 3 calls after `sfence.vma X` that ran page A. `run.sh` runs the
emulator without `--diff`: with difftest, NEMU itself returns 2 from the first call of the second trial (right after
PTE(X) = A and `sfence.vma X`), so a difftest run stops there; the program checks its own results instead.

### Additional context


- #6814 (open) reports the load DTLB keeping a translation from a walk that overlapped `sfence.vma`; the DTLB path goes
  through `PTWNewFilter`, not `PTWFilter`.
- PR #6968 (open, "unify ITLB and DTLB PTW filters") would replace this `PTWFilter`.
- PR #7095 (open) drops page-walk answers in `PTWRepeater` / `PTWRepeaterNB` whose VPN tag does not match. By reading
  only (not simulated), it does not cover this case: the late answer here is for the same VPN as the fetch.
- #5088 (closed) changed the ITLB `ready` handling after a fence; not this path.

This report was written with AI assistance (Claude Opus 5.5 in Claude Code; the bug was found with an LLM-assisted formal verification flow). The results above were checked in simulation.

Thank you for taking a look.

[ITLB_REFILLED_AFTER_FENCE_BY_OLDER_WALK_bug.zip](https://github.com/user-attachments/files/35718642/ITLB_REFILLED_AFTER_FENCE_BY_OLDER_WALK_bug.zip)
