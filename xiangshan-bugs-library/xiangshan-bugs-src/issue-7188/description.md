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

With Svpbmt enabled (`menvcfg.PBMTE = 1`, Sv39), every vector load or store that touches a page whose leaf PTE has PBMT = NC (1) raises an access fault: load access fault (mcause 5) for loads, store/AMO access fault (mcause 7) for stores, with mtval the address of the faulting element. Scalar `ld`/`sd`/`lw`/`sw` to the same NC page complete normally. NEMU (`riscv64-xs-kmhv2-ref_defconfig`) performs the vector access, so difftest aborts.

We see it for every vector memory form we tried on an NC page: unit-stride, strided, indexed (ordered and unordered), segment, mask (`vlm.v`), whole-register load and store, and fault-only-first with element 0 on the NC page (a fault-only-first load whose first NC element is element 2 trims `vl` to 2 instead). Both `MinimalConfig` and `DefaultConfig` behave the same.

The NC page type is defined as "Non-cacheable, idempotent, weakly-ordered (RVWMO), main memory" (Svpbmt, table "Encodings for PBMT field"), and "Main memory regions always support read and write of all access widths required by the attached devices" (privileged spec, "Supported Access Type PMAs"). We understand that vector access to MMIO is not supported on purpose (#3168, #4792; #7141 also handles faulting vector stores on uncache pages), and we do not report PBMT = IO pages: an implementation may restrict access types on I/O. The Svpbmt text (`svpbmt.adoc:30-35`) allows an implementation to override additional PMAs not listed in the table, so faulting vector accesses to NC may be a deliberate choice; we could not find it documented, and NC is otherwise described as idempotent main memory. NC pages, however, are described as main memory, the same widths work for scalar accesses, and NC is treated as idempotent memory elsewhere (on `kunminghu-v3`, #5700: "Unalign access to NC region still raises misalign exception for its idempotent memory attribute"). Software such as an OS that maps write-combining or non-coherent DMA buffers as NC, followed by a vectorised `memcpy`/`memset` on them, would get an access fault.

The guard that keeps vector accesses away from MMIO appears to also catch PBMT = NC; details in "Additional context".

### Expected behavior

We expected a vector load or store to a PBMT = NC page to complete like a scalar access to the same page (non-cacheable, RVWMO), as NEMU does. In the program below, we expected the vector load to return `0x1122334455667788` and the test to end with a0 = 0 and `HIT GOOD TRAP`. If vector access to NC is intentionally unsupported, we would be glad to know, so that we can treat it as implementation-defined on our side.

### Environment

- Hardware
  - Memory (GB): 376
  - Storage (GB): 1800 (544 free)
- Software
  - Operating system: Ubuntu 24.04.4 LTS (Linux 6.8.0-151-generic)
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3 (from the repository's `.mill-version`)
  - verilator version: Verilator 5.054 2026-11-01 rev v5.054
  - gsim version: not used
- Repo
  - XiangShan commit id: `ab00d4358062c21b334d02e8df73a0a0c8ddd766` (`kunminghu-v2`, `MinimalConfig` and `DefaultConfig`); the only later commit on `kunminghu-v2`, `be04022a0` (#7150), changes `scripts/` only
  - NEMU commit id (if difftest failed with NEMU): `75ef4aed4` (`riscv64-xs-kmhv2-ref_defconfig`)
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make NOOP_HOME=$XS_DIR CONFIG=MinimalConfig FIRTOOL=<firtool 1.62.1> JVM_XMX=40G NO_XSDEV_IMAGE=1 sim-verilog`, then the same line with `emu -j 16` (`CONFIG=DefaultConfig` for the other configuration, `-j 8`), without `EMU_THREADS`
  - Run command (if applicable): `./build/emu -i vnc.bin --no-diff -s 1 -C <N>` and `./build/emu -i vnc.bin --diff $NEMU_HOME/build/riscv64-nemu-interpreter-so -s 1 -C <N>`, with `-C 100000` on MinimalConfig and `-C 200000` on DefaultConfig (both runs end far earlier)
  - The workload (`vnc.S` and `vnc.bin`) is attached in [poc.zip](https://github.com/user-attachments/files/36111787/poc.zip)

### To Reproduce

Build with `riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -Ttext=0x80000000 vnc.S -o vnc.elf && riscv64-unknown-elf-objcopy -O binary vnc.elf vnc.bin`:

```asm
# B-042: vector load through a Svpbmt NC page (XiangShan kunminghu-v2). Bare metal, starts in M mode at 0x80000000.
# Expected: HIT GOOD TRAP (the vector load returns what the scalar store wrote). On ab00d4358: the vector load
# raises a load access fault (mcause 5) and the handler ends with a0 = 5 (HIT BAD TRAP).
  .globl _start
  .text
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0                # PMP: all memory RWX for S mode
  la t0, pt_root
  la t1, pt_l1
  srli t2, t1, 12
  slli t2, t2, 10
  ori t2, t2, 1
  sd t2, 16(t0)                   # root[2] -> pt_l1 (VA 0x80000000-0xbfffffff)
  li t3, 0x80000000
  srli t2, t3, 12
  slli t2, t2, 10
  ori t2, t2, 0xcf                # D A X W R V
  sd t2, 0(t1)                    # l1[0]: 2 MiB at 0x80000000, VA = PA, PBMT = PMA (code, data, tables)
  li t3, 0x80800000
  srli t2, t3, 12
  slli t2, t2, 10
  ori t2, t2, 0xcf
  li t4, 1
  slli t4, t4, 61
  or t2, t2, t4
  sd t2, 32(t1)                   # l1[4]: 2 MiB at 0x80800000, VA = PA, PBMT = NC (1)
  li t0, 1
  slli t0, t0, 62
  csrs menvcfg, t0                # menvcfg.PBMTE = 1
  la t0, pt_root
  srli t0, t0, 12
  li t1, 8
  slli t1, t1, 60
  or t0, t0, t1
  csrw satp, t0                   # Sv39
  sfence.vma
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 0x0a00
  csrs mstatus, t0                # MPP = S, VS = Initial
  la t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  li s0, 0x80800000               # NC page
  li t0, 0x1122334455667788
  sd t0, 0(s0)                    # scalar store to NC: completes
  ld a1, 0(s0)                    # scalar load from NC: completes, a1 = 0x1122334455667788
  vsetivli x0, 1, e64, m1, ta, ma
  vle64.v v1, (s0)                # vector load from NC: XiangShan raises load access fault (mcause 5, mtval 0x80800000)
  vmv.x.s a2, v1
  sub a0, a2, a1                  # 0 when the vector load returned the stored value
  ecall                           # to the M-mode handler, which ends the test with a0

  .align 2
handler:
  csrr t1, mcause
  li t2, 9                        # ecall from S mode: keep a0
  beq t1, t2, 1f
  mv a0, t1                       # any other trap: end with a0 = mcause
1:
  .word 0x0005006b                # XiangShan/NEMU trap: a0 = 0 is GOOD TRAP

  .align 12
pt_root: .zero 4096
pt_l1:   .zero 4096
```

`poc.zip` (attached above) holds `vnc.S`, `vnc.bin` (the binary assembled with the command above) and the full log `vnc_diff_min.txt`.

Observed, `--no-diff` (`MinimalConfig`; `DefaultConfig` prints the same trap code with `cycleCnt = 8,794`):

```text
Core 0: Unknown trap code: 5
Core-0 instrCnt = 74, cycleCnt = 1,924, IPC = 0.038462
```

Observed, `--diff` against NEMU (excerpt; the full log `vnc_diff_min.txt` is in `poc.zip`; `MinimalConfig`; `DefaultConfig` gives the same `mepc`, `mtval`, `mcause` and the same NEMU-side `v1`):

```text
   mepc different at pc = 0x0080000008, right = 0x00000000800000ae, wrong = 0x00000000800000d8
  mtval different at pc = 0x0080000008, right = 0x0000000000000000, wrong = 0x0000000080800000
 mcause different at pc = 0x0080000008, right = 0x0000000000000000, wrong = 0x0000000000000005
 v1_low different at pc = 0x0080000008, right = 0x1122334455667788, wrong = 0xa1f4b6cec53abc50
Core 0: ABORT at pc = 0x80000008
```
`0x800000d8` is the `vle64.v`. NEMU executed it and loaded the value of the scalar store. The same program with the second page left at PBMT = PMA (delete the line `or t2, t2, t4`) ends with `HIT GOOD TRAP` under `--diff` on both configurations.

### Additional context

Found by differential testing against a reference model.

Our reading of the cause (at `ab00d4358`), which may be wrong:

1. `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1037-1038`: `s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf`, `s1_out.mmio := Pbmt.isIO(s1_pbmt)`; `:1237` `s2_actually_uncache = ... || s2_in.nc || s2_in.mmio`; `:1249` the load access fault includes `s2_isvec && s2_uncache`.
2. `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:390-391`, `:482`, `:500`: the store access fault includes `(s2_in.isvec && s2_actually_uncache)`, and `s2_actually_uncache` includes `s2_in.nc`.
3. `src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala:500-501`: `Pbmt.isUncache(io.dtlb.resp.bits.pbmt.head)` (true for NC and IO) is ORed into the load and store access fault.
4. `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:931`: `// TODO: CAN NOT deal with vector nc now!`

So the guard that keeps vector accesses away from MMIO also catches PBMT = NC, because both are "uncache".

#### Suggested fix

We have not built a fix. Two directions, which may not fit your design:

- Let vector element accesses to PBMT = NC pages take the existing NC path (the uncache buffer used for scalar NC loads and stores), and keep the access fault only for MMIO (PMA I/O regions and PBMT = IO), that is, use an MMIO-only condition (as `s2_actually_all_mmio` computes) instead of `s2_uncache`/`s2_actually_uncache` in the vector term of the load and store fault, and `Pbmt.isIO` instead of `Pbmt.isUncache` in `VSegmentUnit`, once the vector units can issue NC requests.
- If vector NC support is not planned for `kunminghu-v2`, a note in the documentation that vector accesses to PBMT = NC pages raise access faults would let software and verification tools account for it.
