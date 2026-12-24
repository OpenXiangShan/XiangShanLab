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

### Describe the bug

Hello, hope you are doing well! I have observed some buggy behavior in XiangShan.

Reproduced on both branches with the same program and the same result (difftest emulator against NEMU,
`MinimalConfig`): kunminghu-v3 at `0485f906d` (tip of 2026-12-02) and kunminghu-v2 at `3624cdcaa` (tip of 2026-11-27).
It was first found at kunminghu-v3 `45f62db40`. Line numbers below are for kunminghu-v3 `0485f906d`.

Precondition: `hgatp.MODE` is changed from Bare to Sv39x4 with the same VMID, and the `hfence.gvma` that follows names
one guest page and does not cover a cached VS-stage entry. The specification expects a fence with `rs1` = x0 after such
a change, so the sequence is under-fenced (see the end of this section).

A two-stage walk that starts from a VS-stage level-1 pointer held in the L2TLB page cache (`toFsm.l1Hit`,
`PageTableCache.scala:709`) is given to the LLPTW (`L2TLB.scala:348-357`). The LLPTW sends the pointer's guest physical
address to the HPTW without checking that it is inside the G-stage address space (`PageTableWalker.scala`):

```scala
entries(enq_ptr).ppn := Mux(..., last_hptw_req_ppn, io.in.bits.ppn)     // :973   the cached pointer
hptw_req_arb.io.in(0).bits.ppn := hyper_arb1.io.out.bits.ppn            // :1249  first G-stage request
io.hptw.req.bits.gvpn := hptw_req_arb.io.out.bits.ppn                   // :1260  no range check
```

The PTW has this check for the addresses it sends (`check_gpa_high_fail`, `:403, :414`; `gvpn_gpf`, `:234-244`); the
LLPTW checks only the leaf PTE it reads itself (`isStage1Gpf`, `:920, :926`). The HPTW has no check of its own: under
Sv39x4 it indexes the root table with `gvpn[28:18]` (`:1432, :1437`) and ignores the bits above. So a pointer at guest
physical address 2^41 + x is walked as guest physical address x. This is the LLPTW (`l1Hit`) sibling of #6848, which
was fixed for the PTW `stage1Hit` path by #6898 on kunminghu-v2.

The RISC-V Privileged Specification (hypervisor extension, Sv39x4 guest physical addresses) states:

> "Address bits 63:41 must all be zeros, or else a guest-page-fault exception occurs."

Reproducer `h5_l1hit.S` (machine mode, `HLV.D` with `hstatus.SPVP` = 1): (1) with `vsatp` = Sv39 and `hgatp` = Bare, the
VS-stage level-1 entry for VA `0x4010_0000` is a pointer to address 2^41; `HLV.D` takes a load page fault (cause 13) on
the DUT and on NEMU, and the pointer is now in the page cache. (2) `hgatp` = Sv39x4, VMID 0 as before, then
`hfence.gvma`. (3) `HLV.D` at the same VA; the level-0 PTE is now at guest physical address 2^41 + 0x800.

| Test | Expected | Observed |
|---|---|---|
| `h5_0`: `hfence.gvma` for one unrelated guest page | step 3: load guest-page fault (cause 21, `mtval2` = `0x8000000200`), as NEMU | **no trap; `HLV.D` returns `0x5a5a5a5a5a5a5a5a`** |
| `h5_1`: `hfence.gvma x0, x0` (control) | causes 13 and 21 | causes 13 and 21 |
| `h5_2`: `hfence.gvma x0, t0`, VMID 0 (control) | causes 13 and 21 | causes 13 and 21 |

The value `0x5a5a...` is stored only at `0x8020_0000`; the image holds a valid leaf PTE to that page at guest physical
address 0x800 (host `0x8000_0800`). The waveform below (`h5_0` at `45f62db40`, the same emulator built with
`EMU_TRACE=fst`; `evidence/waveform.png` in the zip) shows the walk going through this PTE: the LLPTW sends `gvpn` =
`0x20000000` to the HPTW, the HPTW reads root-table entry 0 and answers without a guest-page fault, and the LLPTW reads
the level-0 PTE at host `0x8000_0800`.

<img width="1600" height="946" alt="waveform" src="https://github.com/user-attachments/assets/de8bb4c4-5359-4cd8-ab1c-6686076f492f" />

Because `h5_0` is under-fenced, NEMU's fault is not by itself a complete oracle: the hart may still use the old
translation. As in #6848, the observed result is neither the old Bare translation (load page fault, cause 13, as in
step 1) nor the new Sv39x4 one (guest-page fault, cause 21); no table or data is written between step 1 and step 3.
Only `HLV.D` from machine mode was simulated (no VS-mode program, fetch, store or Sv48x4). kunminghu-v2 has the same
unchecked LLPTW line (`PageTableWalker.scala:1080` at `3624cdcaa`) and gives the same three results (output below).


### Expected behavior

A walk that starts from the cached pointer should end in a guest-page fault when the pointer's guest physical address
is outside the range of the current `hgatp.MODE`, as the PTW does for a pointer it reads itself and as the DUT does
after a full fence. Untested hint: apply the PTW's range check to the LLPTW's G-stage requests, or check `gvpn` in the
HPTW.

### Environment

- Hardware
  - CPU: x86_64, 256 threads
  - Memory (GB): 1133
- Software
  - Operating system: Red Hat Enterprise Linux 8.10
  - gcc version: gcc (GCC) 8.5.0 20210514 (Red Hat 8.5.0-29)
  - Verilator 5.044; riscv64-unknown-elf-gcc 15.1.0 to assemble the programs
- Repo
  - kunminghu-v3: `0485f906d9441563db81a77dd4cfcefdedcd3636` (difftest `bcd505b3`, ready-to-run `4cf99835`)
  - kunminghu-v2: `3624cdcaa6e8db6f969120fb983d800a2d9005d7` (difftest `114d29c6`, ready-to-run `c5a45bc8`)
  - first found at kunminghu-v3 `45f62db40d035b86349be1a5cacc8ef16d4c3ae4` (the waveform is from this commit)
- Build & Run
  - Difftest emulator `make emu CONFIG=MinimalConfig` (Verilator, 8 threads), unmodified, run by `run.sh` as
    `build/emu -i <image> --diff ready-to-run/riscv64-nemu-interpreter-so -C 300000 --dump-commit-trace`

### To Reproduce

### To Reproduce

The zip contains `h5_l1hit.S`, `xs_end.h`, `link.ld`, `run.sh`, the three prebuilt images (`prebuilt/`, used when no
compiler is found) and `evidence/` (the outputs below with their emulator logs, and the waveform above).

1. Check out kunminghu-v3 `0485f906d` or kunminghu-v2 `3624cdcaa`, `make init`, build the difftest emulator
   (`make emu CONFIG=MinimalConfig`) and have `ready-to-run/riscv64-nemu-interpreter-so`.
2. `sh run.sh <XiangShan checkout>` (riscv64-unknown-elf-gcc on PATH, or `RISCV_PREFIX=<path prefix>`). The three runs
   take a few seconds.

kunminghu-v3 `0485f906d`:

```
images: assembled with riscv64-unknown-elf-gcc () 15.1.0
h5_0  hfence.gvma for one unrelated guest page             DIFF_MISMATCH  a1: NEMU 0x0000000000000000, DUT 0x5a5a5a5a5a5a5a5a; mcause: NEMU 0x15, DUT 0xd  (load returned data, no guest-page fault)
h5_1  hfence.gvma x0, x0 (control)                         GOOD_TRAP  a0 = 0 (two traps, causes 13 and 21, as NEMU)
h5_2  hfence.gvma x0, t0, VMID 0 (control)                 GOOD_TRAP  a0 = 0 (two traps, causes 13 and 21, as NEMU)
emulator commit: 0485f906d9, dirty: 0
RESULT: BUG REPRODUCED (h5_0: HLV.D returned 0x5a5a5a5a5a5a5a5a where NEMU takes a guest-page fault; both full-fence controls end in a good trap)
```

kunminghu-v2 `3624cdcaa`:

```
images: assembled with riscv64-unknown-elf-gcc () 15.1.0
h5_0  hfence.gvma for one unrelated guest page             DIFF_MISMATCH  a1: NEMU 0x0000000000000000, DUT 0x5a5a5a5a5a5a5a5a; mcause: NEMU 0x15, DUT 0xd  (load returned data, no guest-page fault)
h5_1  hfence.gvma x0, x0 (control)                         GOOD_TRAP  a0 = 0 (two traps, causes 13 and 21, as NEMU)
h5_2  hfence.gvma x0, t0, VMID 0 (control)                 GOOD_TRAP  a0 = 0 (two traps, causes 13 and 21, as NEMU)
emulator commit: 3624cdcaa6, dirty: 0
RESULT: BUG REPRODUCED (h5_0: HLV.D returned 0x5a5a5a5a5a5a5a5a where NEMU takes a guest-page fault; both full-fence controls end in a good trap)
```

The `h5_0` line shows the bug: `a1` holds the loaded data on the DUT, and `mcause` is still 0xd from step 1, where
NEMU has 0x15.

### Additional context

- #6848 (closed): the same precondition and kind of result for a cached VS-stage leaf, which goes to the PTW
  (`stage1Hit`). Fixed by #6898 (merged into kunminghu-v2), which changes only `class PTW`, as does the open #6766.
- #6082 (merged): flushes VS-stage page-cache entries on `HFENCE.GVMA`; by source reading, the two controls rely on it.

We did not find a report of the LLPTW (`l1Hit`) path.

This report was written with AI assistance (Claude Opus 5.5 in Claude Code; the bug was found with an LLM-assisted formal
verification flow). The results above were checked in simulation.

Thank you for taking a look.

[LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug.zip](https://github.com/user-attachments/files/35720424/LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug.zip)
