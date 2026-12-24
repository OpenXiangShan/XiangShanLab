### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

A level-0 PTE with V = 0 should only make its own 4 KiB page fault. If its other bits happen to have N (bit 63) = 1 and PPN[3:0] = 1000, the response that LLPTW sends to the L1 TLB marks it as a 64 KiB NAPOT entry. The L1 TLB then caches the page fault for the whole 64 KiB region, and accesses to the 15 valid pages next to it take load page faults.

[L2TLB.scala L927](https://github.com/OpenXiangShan/XiangShan/blob/0a43375a7df2b73f942d6a2de30d8c09d4fb297e/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L927), in `contiguous_pte_to_merge_ptwResp`:

```scala
ptw_resp.n.map(_ := pte_in.n === true.B && pte_in.getPPN()(3, 0) === 8.U)
```

This does not check that the PTE is a valid leaf. The result sets `not_super := not_super.B && !napot` ([L947-L948](https://github.com/OpenXiangShan/XiangShan/blob/0a43375a7df2b73f942d6a2de30d8c09d4fb297e/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L947-L948)), so the faulting entry is refilled into the L1 TLB as a 64 KiB page. The other places that decide NAPOT, such as the PTW cache refill and `PtwMergeResp.apply`, use `PteBundle.isNapot` ([MMUBundle.scala L836-L838](https://github.com/OpenXiangShan/XiangShan/blob/0a43375a7df2b73f942d6a2de30d8c09d4fb297e/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala#L836-L838)), which requires `isLeaf()` (V = 1 and R/W/X).

### Expected behavior

Only the page with the invalid PTE faults. Privileged spec, Sv39: "If V=0, all other bits in the PTE are don't-cares and may be freely used by software." Svnapot defines N only for valid leaf PTEs.

### Environment

- Intel Xeon Platinum 8163, Ubuntu 22.04.5, gcc 11.4.0, OpenJDK 21, Verilator 5; test program built with riscv64-unknown-elf-gcc 10.2.0
- XiangShan commit: `120f25407b` (also reproduced on `ffe2c0f7`), DefaultConfig, 1 core. `L2TLB.scala` and `MMUBundle.scala` are identical at the current HEAD `0a43375a`.
- Not emu/difftest: our own Verilator testbench around `XSTop`. The build stubs the topdown DPI and adds simulation monitors and an inert ECC-injection hook to the generated RTL. Reference: Spike (`rv64gc_svnapot`).

### To Reproduce

`napotv0.S` in the gist, bare-metal, S-mode with Sv39. The level-0 table for the 64 KiB region at VA 0xC0000000 has:

- `T0[0]` = `(1<<63) | (0x8<<10)`: V = 0, but N = 1 and PPN[3:0] = 1000
- `T0[1..15]`: valid R/W/A/D 4 KiB leaves

The program loads from VA+0 (a page fault is expected; the M-mode handler counts it and skips the load), then loads from VA+0x1000, +0x2000, …, +0xF000 and writes the fault count to `tohost`.

| Case | Spike | XiangShan |
|---|---|---|
| `T0[0]` looks like NAPOT, page 0 accessed first | 1 page fault | **16 page faults** (page 0 and all 15 valid pages) |
| `T0[0]` = 0 (control) | 1 | 1 |
| `T0[0]` looks like NAPOT, page 0 not accessed (control) | 0 | 0 |

With this change the first case gives 1 page fault, as in Spike, and both controls are unchanged:

```diff
-      ptw_resp.n.map(_ := pte_in.n === true.B && pte_in.getPPN()(3, 0) === 8.U)
+      ptw_resp.n.map(_ := pte_in.isNapot(0.U))
```

We did not run a wider regression (for example valid NAPOT mappings) on the patched build.

Files: https://gist.github.com/fireceW/e0ae9c576d3f96485e375d35e205e2c9

### Additional context

- `HptwResp.apply` ([MMUBundle.scala L1197](https://github.com/OpenXiangShan/XiangShan/blob/0a43375a7df2b73f942d6a2de30d8c09d4fb297e/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala#L1197)) sets `n` for G-stage PTEs without checking for a valid leaf either. We did not test that path.
- #7098 / #7099 also involve V = 0 PTEs, but on a different path (PtwCache l0 hit with two-stage translation). This case uses S-mode without virtualization and goes through LLPTW.
