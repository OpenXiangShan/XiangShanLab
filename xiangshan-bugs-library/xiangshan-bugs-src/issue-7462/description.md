### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

When the G stage maps a guest's page tables with `PBMT = NC` or `PBMT = IO`, a guest load can still use the old translation after the guest has stored a new PTE and executed `sfence.vma`. The guest reads the new PTE back, but the next page-table walk gets the old PTE from a cached copy outside the MMU. No exception is raised: the guest's load goes to the old physical page. Svpbmt makes the walker's own reads of these page tables non-cacheable (see "Expected behavior"), so the walker must ignore that copy.

The same test passes when the page tables are cacheable, when M mode executes `cbo.flush` on the PTE before the walk, or when the guest does not load through the old PTE before it stores the new one.

The program under "To Reproduce" runs a VS-mode guest with Sv39 over Sv39x4. It consists of five tests. Each test runs the three steps below with a different setup; test 4 leaves out step 1.

1. The guest loads from a virtual page whose PTE maps it to the physical page OLD.
2. The guest stores a PTE that maps the virtual page to the physical page NEW, and loads the PTE back. A `fence iorw, iorw` follows the store and another follows the load.
3. After a trip to M mode, the guest executes `sfence.vma` and loads from the same virtual page again.

The table shows the memory type that the G-stage PTEs give the pages holding the guest's page tables, and what else differs. Each test uses its own PTE, in its own cache line. The VS-stage PTEs all have `PBMT = 0`. `menvcfg.PBMTE` is 1, which lets the G-stage PTEs use PBMT, and `henvcfg.PBMTE` is 0.

| test | G-stage PBMT of the guest's page tables | what else differs | PTE that the guest reads back in step 2 | page read in step 3 | PTE that M mode loads after step 3, before / after a diagnostic `cbo.flush` |
|---|---|---|---|---|---|
| 0 | PMA (cacheable) | nothing | new | NEW | new / new |
| 1 | NC | nothing | new | **OLD** | old / new |
| 2 | IO | nothing | new | **OLD** | old / new |
| 3 | NC | M mode executes `cbo.flush` on the PTE between steps 2 and 3 | new | NEW | new / new |
| 4 | NC | step 1 is left out | new | NEW | new / new |

- Test 0 shows that the three steps work when the page tables are cacheable.
- In tests 1 and 2 the guest reads its new PTE back in step 2, but step 3 still uses the old one. A cached copy of the old PTE is still there after step 3: M mode reads it with a cacheable load, and reads the new PTE after `cbo.flush`. These M-mode loads are diagnostic only: because they are cacheable, an old value there is not an error in itself.
- Test 3 shows that flushing the copy before step 3 is enough to get the right page.
- In test 4 the guest does not load from the virtual page before the store, and no old copy appears. This suggests that the walk in step 1 left the copy in tests 1 and 2; the runs do not record which access filled the line. Test 4 makes the same store, so a store that reached memory late is an unlikely cause in tests 1 and 2.

With DiffTest on, the same program stops in test 1, after `sfence.vma` commits. DiffTest reports a mismatch on a page-table walker refill: at physical address `0x802020c0`, the refill contains the old PTE (`0x201000c7`), while golden memory contains the new one (`0x201004c7`). A refill comes from outside the MMU. The run ends before the load in step 3 commits; the run without DiffTest, in the table above, shows that this load reads OLD.

Svpbmt [allows loss of coherence](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/svpbmt.adoc#L102-L104) when the same location is accessed with different cacheability. That does not apply here: before the guest starts in each test, M mode runs [the sequence that prevents it](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/svpbmt.adoc#L104-L108) on every cache line of the guest's page tables. From then until the load in step 3, the program accesses the PTE only through the guest's mapping, apart from the `cbo.flush` in test 3. The walker's own reads should have the same memory type as the guest's accesses.

<details>
<summary>More about the program: the flush sequence, the trip to M mode, and the order of the tests</summary>

- **Flush sequence.** M mode writes the guest's page tables with cacheable stores. It then executes `fence iorw, iorw`, `cbo.flush` on every cache line of these tables, and `fence iorw, iorw`. After that it writes `hgatp` and `vsatp`, executes `hfence.gvma`, `hfence.vvma` and `sfence.vma`, and starts the guest.
- **Trip to M mode.** Between steps 2 and 3 every test goes to M mode with `ecall`, comes back, and runs a short delay loop. The specification does not require the delay. During this trip M mode flushes the PTE in test 3 and does not touch it in the other tests.
- **Order.** The program runs test 4 first, so that no other test has filled a cache or trained a predictor before it.

</details>

#### Suspected root cause

This part is from reading the source; we have not run a changed build. The guest's own accesses to a page-table page take its G-stage PBMT, but the walker's reads of the same page do not.

The walker sends every page-table read as a TileLink `Get` without a memory type:

```scala
// https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L567-L575
  val memRead =  edge.Get(
    fromSource = mem_arb.io.out.bits.id,
    // toAddress  = memAddr(log2Up(CacheLineSize / 2 / 8) - 1, 0),
    toAddress  = blockBytes_align(mem_arb.io.out.bits.addr),
    lgSize     = log2Up(l2tlbParams.blockBytes).U
  )._2
  mem.a.bits := memRead
  mem.a.valid := mem_arb.io.out.valid && !flush && !wfiReq
  mem.a.bits.user.lift(ReqSourceKey).foreach(_ := MemReqSource.PTW.id.U)
```

The core reaches L2 through two ports ([`L2Top.scala`, lines 142-144](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/L2Top.scala#L142-L144)): one for cacheable accesses, which the walker shares with the L1 caches ([`XSTile.scala`, lines 66-75](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/XSTile.scala#L66-L75)), and `MMIOBridge` for non-cacheable accesses. A `Get` on the first port is an ordinary cacheable read. When it misses in L2, the request that L2 sends on is marked cacheable:

```scala
// https://github.com/OpenXiangShan/XSCache/blob/5a6ef527d87d05c90dce44ca86815b1c29ee4dd7/src/main/scala/coupledL2/MSHR.scala#L416-L421
    oa.memAttr := MemAttr(
      cacheable = true.B,
      allocate = !release_valid2 || !isEvict && !cmo_cbo,
      device = false.B,
      ewa = true.B
    )
```

The guest's own store to the PTE does take the G-stage PBMT ([`TLB.scala`, lines 654-659](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/cache/mmu/TLB.scala#L654-L659)), and it leaves L2 through `MMIOBridge`, which marks every request non-cacheable:

```scala
// https://github.com/OpenXiangShan/XSCache/blob/5a6ef527d87d05c90dce44ca86815b1c29ee4dd7/src/main/scala/coupledL2/MMIOBridge.scala#L266-L271
  txreq.bits.memAttr := MemAttr(
    allocate = false.B,
    cacheable = false.B,
    device = !isBackTypeMM,
    ewa = if (bufferableNC) (isPageTypeNC || isBackTypeMM) else false.B
  )
```

These lines show only which requests are sent. The tests show the rest: a cached copy of the old PTE is still there after step 3, and the walk in step 3 uses the old PTE. The tests do not show which cache holds the copy; behind L2, `DefaultConfig` also has [a 32 MB last-level cache, OpenLLC](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/top/Configs.scala#L575-L576).

### Expected behavior

The load in step 3 should use the new PTE and return the value stored in NEW.

`SFENCE.VMA`, executed with V=1, orders the guest's store in step 2 before later VS-stage translations of the same virtual machine ([supervisor.adoc, lines 1190-1193](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/supervisor.adoc#L1190-L1193); [hypervisor.adoc, lines 2082-2085](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/hypervisor.adoc#L2082-L2085)).

The walker's reads of the guest's page tables are translated by the G stage only. A non-zero G-stage PBMT overrides the PMA and produces an intermediate set of attributes ([svpbmt.adoc, lines 123-128](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/svpbmt.adoc#L123-L128)). The Svpbmt chapter's note after this rule says that these attributes apply to page-table accesses:

> These final attributes apply to implicit and explicit accesses that are subject to both stages of address translation. For accesses that are not subject to the first stage of address translation, e.g. VS-stage page-table accesses, the intermediate attributes apply instead.
>
> — [svpbmt.adoc, lines 134-137](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/svpbmt.adoc#L134-L137)

The chapter defines both NC and IO as [non-cacheable](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/svpbmt.adoc#L11-L28). So in tests 1 to 4 the walker's reads of the guest's page tables are non-cacheable, like the guest's own accesses to them. The section on coherence and cacheability PMAs says what this means for a read. Svpbmt overrides the PMA here, so the rule applies to the resulting memory type:

> If a PMA indicates non-cacheability, then accesses to that region must be satisfied by the memory itself, not by any caches.
>
> — [machine.adoc, lines 3248-3249](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/machine.adoc#L3248-L3249)

The note after this rule covers a line that is already in a cache, whichever access brought it in:

> For implementations with a cacheability-control mechanism, the situation may arise that a program uncacheably accesses a memory location that is currently cache-resident. In this situation, the cached copy must be ignored. This constraint is necessary to prevent more-privileged modes’ speculative cache refills from affecting the behavior of less-privileged modes’ uncacheable accesses.
>
> — [machine.adoc, lines 3253-3258](https://github.com/riscv/riscv-isa-manual/blob/1b9ca13819259df4b3bc87a7d7dcda06dd2fb6a9/src/priv/machine.adoc#L3253-L3258)

The walker must therefore ignore the cached copy of the old PTE.

### Environment

- Hardware
  - Memory (GB): 110, with 16 cores, for the build and the run.
- Software
  - Operating system: Ubuntu 24.04.4 LTS, in the container the emulator ran in.
  - gcc version: `x86_64-conda-linux-gnu-c++ (conda-forge gcc 15.2.0-19) 15.2.0`, which built the emulator.
  - java version: 17.0.19 (Temurin).
  - mill version: 0.12.17.
  - verilator version: `Verilator 5.048 2026-04-26 rev conda-forge build 0`.
- Repo
  - XiangShan commit id: [`869d375d119a645b0dbb314fb1c9d2403f14053a`](https://github.com/OpenXiangShan/XiangShan/commit/869d375d119a645b0dbb314fb1c9d2403f14053a), without local changes. It pins XSCache at [`5a6ef527d87d05c90dce44ca86815b1c29ee4dd7`](https://github.com/OpenXiangShan/XSCache/commit/5a6ef527d87d05c90dce44ca86815b1c29ee4dd7) and difftest at [`b9b1636a9d59d22d1f9ca4ee3f382cf2b66302f9`](https://github.com/OpenXiangShan/difftest/commit/b9b1636a9d59d22d1f9ca4ee3f382cf2b66302f9).
  - NEMU commit id (if difftest failed with NEMU): the `riscv64-nemu-interpreter-so` of `ready-to-run` commit [`ace0e3f05a272c3ccecd121357e7604cf4e8b664`](https://github.com/OpenXiangShan/ready-to-run/commit/ace0e3f05a272c3ccecd121357e7604cf4e8b664), which the XiangShan commit pins.
- Build & Run
  - Build command: see "To Reproduce"; `DefaultConfig`, one core.
  - Run command (if applicable): see "To Reproduce".

### To Reproduce

1. Build the emulator at the commit under "Environment":

```sh
make emu CONFIG=DefaultConfig NUM_CORES=1 OPT_FAST="-O3 -fno-tree-slp-vectorize" FIRTOOL=/path/to/firtool -j16
```

firtool was version `1.162.0-param`, from [the OpenXiangShan/circt release](https://github.com/OpenXiangShan/circt/releases/tag/firtool-1.162.0-param-20261111). `OPT_FAST` is difftest's default at this commit. We left out the arguments that point to the compiler and its libraries on our machine: `CXX`, `LINK`, `AR`, `PGO_CFLAGS` and `PGO_LDFLAGS`.

2. Assemble and link the program below:

```sh
riscv64-unknown-elf-gcc -march=rv64gch_zicbom -mabi=lp64d -c -o gstage_pbmt_walk.o gstage_pbmt_walk.S
riscv64-unknown-elf-gcc -march=rv64gch_zicbom -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none,--no-relax -T gstage_pbmt_walk.ld -o gstage_pbmt_walk.elf gstage_pbmt_walk.o
```

The ELF we ran was built with `riscv64-unknown-elf-gcc (13.2.0-11ubuntu1+12) 13.2.0`; its sha256 is `16313a48169b8dab2a4ccb0153856f928fb5d3b649239c3921f68bcf39ebbe83`.

3. Run it:

```sh
./build/emu -i gstage_pbmt_walk.elf --no-diff --seed 1 --max-cycles 4000000 --ram-size 256MB
```

It prints one line per test and calls the test a `cell`, as the comments in the source do. The line shows the load in step 1, the PTE loaded back in step 2, the load in step 3, the PTE that M mode loads after step 3, and the PTE that M mode loads again after `cbo.flush`. The page OLD holds `0x01d01d01d01d01d0`, the page NEW holds `0x4e4e4e4e4e4e4e4e`, and `0x5e5e5e5e5e5e5e5e` stands for the load that test 4 leaves out. The program does not check these values, so it ends with `HIT GOOD TRAP` although tests 1 and 2 are wrong. In their lines, the third value is the content of OLD:

```text
cell 4 5e5e5e5e5e5e5e5e 00000000201004c7 4e4e4e4e4e4e4e4e 00000000201004c7 00000000201004c7
cell 0 01d01d01d01d01d0 00000000201004c7 4e4e4e4e4e4e4e4e 00000000201004c7 00000000201004c7
cell 1 01d01d01d01d01d0 00000000201004c7 01d01d01d01d01d0 00000000201000c7 00000000201004c7
cell 2 01d01d01d01d01d0 00000000201004c7 01d01d01d01d01d0 00000000201000c7 00000000201004c7
cell 3 01d01d01d01d01d0 00000000201004c7 4e4e4e4e4e4e4e4e 00000000201004c7 00000000201004c7
done
Core 0: HIT GOOD TRAP at pc = 0x800005f8
```

With DiffTest, the same emulator stops in test 1, at the refill that returns the old PTE:

```sh
./build/emu -i gstage_pbmt_walk.elf --diff ./ready-to-run/riscv64-nemu-interpreter-so --seed 1 --max-cycles 4000000 --ram-size 256MB
```

```text
cacheid=3,mask=ff,realpaddr=0x802020c0: Refill test failed!
addr: 802020c0
Gold: 00000000201004c70000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
Core: 00000000201000c70000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
[31] commit pc 00000000800004cc inst 12000073 wen 0 dst 00 data 0000000000000000 idx 042 <--
```

`cacheid=3` is [the page-table walker](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L715): its `cacheid` is 1 plus the number of DCache channels (2 in `DefaultConfig`). `0x802020c0` is the PTE of test 1. The last line is the last instruction that committed: the `sfence.vma` in step 3.

<details>
<summary><code>gstage_pbmt_walk.S</code></summary>

```asm
/* Does a VS-stage page-table walk use the memory type that the G-stage PTE gives the guest's page table?
 *
 * The guest runs in VS mode with Sv39 over Sv39x4. Its last-level page table is the guest-physical page 0x80202000.
 * Cell k uses its own PTE in that table, PTE_k = 0x80202000 + 8 * (8 + 16 * k), so no two cells share a cache line.
 * PTE_k maps the virtual page X_k = 0x100000000 + 4096 * (8 + 16 * k). The guest reaches the table through the
 * virtual page T = 0x100180000. Every VS-stage PTE has PBMT = 0, so the guest's own loads and stores of the table take
 * the memory type of the table's G-stage PTE.
 *
 *   1. VS mode: load X_k                           PTE_k maps the page OLD
 *   2. VS mode: store to PTE_k, through T, a PTE that maps the page NEW; load it back through T; FENCE
 *   3. VS mode: SFENCE.VMA x0, x0; load X_k again  the walk must see the new PTE
 *
 *   cell  G-stage PBMT of the page tables  difference
 *   0     PMA                              none (control: cacheable tables)
 *   1     NC                               none
 *   2     IO                               none
 *   3     NC                               between 2 and 3, M mode executes CBO.FLUSH on PTE_k
 *   4     NC                               no step 1: the guest does not load X_k before the store
 *
 * The cells run in the order 4, 0, 1, 2, 3, to limit what cell 4 inherits from the other cells.
 *
 * For each cell M mode prints:
 *
 *   cell <k> <step 1> <PTE_k read back in step 2> <step 3> <PTE_k read in M mode> <the same after CBO.FLUSH>
 *
 * The page OLD holds 01d01d01d01d01d0 and the page NEW holds 4e4e4e4e4e4e4e4e; 5e5e5e5e5e5e5e5e means no load. Before
 * each cell M mode writes the page tables with cacheable stores and then executes the sequence that Svpbmt gives for a
 * change of cacheability: FENCE IORW,IORW, CBO.FLUSH on every line, FENCE IORW,IORW.
 */
    .option norvc
    .option norelax
#define VSROOT 0x80200000
#define VSL1   0x80201000
#define VSL0   0x80202000
#define GROOT  0x80210000
#define GL1    0x80214000
#define GL0    0x80215000
#define OLD_PA 0x80400000
#define NEW_PA 0x80401000
#define XBASE  0x100000000
#define TVA    0x100180000
#define NOLOAD 0x5e5e5e5e5e5e5e5e

    .section .text.init,"ax",@progbits
    .globl _start
_start:
    la sp, stack_top
    la t0, trap
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mideleg, zero
    csrw mie, zero
    csrci mstatus, 8
    jal ra, platform_init
    li t0, 1
    slli t0, t0, 42
    csrc mstatus, t0              /* mstatus.MDT = 0 */
    li t0, -1
    srli t0, t0, 10
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0
    li t0, 1
    slli t0, t0, 62
    csrs menvcfg, t0              /* menvcfg.PBMTE = 1: G-stage PTEs may use PBMT */
    csrr a0, menvcfg
    and a0, a0, t0
    beqz a0, no_pbmte
    csrw henvcfg, zero            /* henvcfg.PBMTE = 0: no VS-stage PTE uses PBMT */
    csrw hstatus, zero
    csrw hedeleg, zero
    csrw hideleg, zero
    csrw satp, zero
    li t0, OLD_PA
    li t1, 0x01d01d01d01d01d0
    sd t1, 0(t0)
    li t0, NEW_PA
    li t1, 0x4e4e4e4e4e4e4e4e
    sd t1, 0(t0)
    li t0, VSROOT                 /* clear the tables */
    li t1, VSL0 + 0x1000
1:  sd zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b
    li t0, GROOT
    li t1, GL0 + 0x1000
1:  sd zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b
    li s0, 4
    jal ra, run_cell
    li s0, 0
    jal ra, run_cell
    li s0, 1
    jal ra, run_cell
    li s0, 2
    jal ra, run_cell
    li s0, 3
    jal ra, run_cell
    la a0, text_done
    jal ra, puts
    li a0, 0
    j finish
no_pbmte:
    la a0, text_pbmte
    jal ra, puts
    li a0, 1
    j finish

/* s0 = cell; s1 = PTE_k's physical address; s2 = X_k; s3 = PTE_k through T; s4 = the G-stage PBMT bits;
 * s5 = first load; s6 = read back; s7 = second load; s8 = the PTE that maps NEW; s9 = return address. */
run_cell:
    mv s9, ra
    slli t0, s0, 4
    addi t0, t0, 8                /* the PTE index */
    slli t1, t0, 3
    li s1, VSL0
    add s1, s1, t1
    li s3, TVA
    add s3, s3, t1
    slli t1, t0, 12
    li s2, XBASE
    add s2, s2, t1
    la t0, cell_pbmt
    slli t1, s0, 3
    add t0, t0, t1
    ld s4, 0(t0)
    slli s4, s4, 61
    li s5, NOLOAD
    li s6, NOLOAD
    li s7, NOLOAD

    /* VS stage: root[2] = 1 GiB identity leaf; root[4] -> L1; L1[0] -> L0; L0[384] = the table page */
    li t0, VSROOT
    li t1, (0x80000000 >> 2) | 0xcf
    sd t1, 16(t0)
    li t1, (VSL1 >> 2) | 1
    sd t1, 32(t0)
    li t0, VSL1
    li t1, (VSL0 >> 2) | 1
    sd t1, 0(t0)
    li t0, VSL0 + 384 * 8
    li t1, (VSL0 >> 2) | 0xc7
    sd t1, 0(t0)
    li t1, (OLD_PA >> 2) | 0xc7
    sd t1, 0(s1)
    li s8, (NEW_PA >> 2) | 0xc7
    /* G stage: root[2] -> L1; L1[0] and L1[2] = 2 MiB identity leaves; L1[1] -> L0, 4 KiB identity leaves; the
     * three VS-stage tables' leaves carry the cell's PBMT */
    li t0, GROOT
    li t1, (GL1 >> 2) | 1
    sd t1, 16(t0)
    li t0, GL1
    li t1, (0x80000000 >> 2) | 0xdf
    sd t1, 0(t0)
    li t1, (0x80400000 >> 2) | 0xdf
    sd t1, 16(t0)
    li t1, (GL0 >> 2) | 1
    sd t1, 8(t0)
    li t0, GL0
    li t1, (VSROOT >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 0(t0)
    li t1, (VSL1 >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 8(t0)
    li t1, (VSL0 >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 16(t0)
    fence iorw, iorw
    li t0, VSROOT
    li t1, VSL0 + 0x1000
2:  cbo.flush 0(t0)
    addi t0, t0, 64
    bltu t0, t1, 2b
    fence iorw, iorw

    li t0, (8 << 60) | (GROOT >> 12)
    csrw hgatp, t0
    li t0, (8 << 60) | (VSROOT >> 12)
    csrw vsatp, t0
    csrw vsstatus, zero
    hfence.gvma
    hfence.vvma
    sfence.vma

    la t0, cell_entry
    slli t1, s0, 3
    add t0, t0, t1
    ld t0, 0(t0)
    jal ra, enter_guest           /* returns at the guest's first ECALL: PTE_k is stored */
    li t0, 3
    bne s0, t0, 3f
    fence iorw, iorw
    cbo.flush 0(s1)
    fence iorw, iorw
3:  la t0, guest_again
    jal ra, enter_guest           /* returns at the guest's second ECALL */

    ld s10, 0(s1)
    fence iorw, iorw
    cbo.flush 0(s1)
    fence iorw, iorw
    ld s11, 0(s1)
    la a0, text_cell
    jal ra, puts
    addi a0, s0, 48
    jal ra, putc
    mv a0, s5
    jal ra, puthex
    mv a0, s6
    jal ra, puthex
    mv a0, s7
    jal ra, puthex
    mv a0, s10
    jal ra, puthex
    mv a0, s11
    jal ra, puthex
    li a0, 10
    jal ra, putc
    mv ra, s9
    ret

/* Enter VS mode at t0; the guest's ECALL comes back to ra in M mode. */
enter_guest:
    mv s11, ra
    li t1, 0x1880
    csrc mstatus, t1              /* MPP = U, MPIE = 0 */
    li t1, 0x800
    csrs mstatus, t1              /* MPP = S */
    li t1, 1
    slli t1, t1, 39
    csrs mstatus, t1              /* MPV = 1 */
    csrw mepc, t0
    mret

/* ---- VS mode ---- */
    .balign 64
guest:
    ld s5, 0(s2)                  /* step 1 */
    sd s8, 0(s3)                  /* step 2 */
    fence iorw, iorw
    ld s6, 0(s3)
    fence iorw, iorw
    ecall
1:  j 1b
    .balign 64
guest_no_load:                    /* cell 4: step 2 only */
    sd s8, 0(s3)
    fence iorw, iorw
    ld s6, 0(s3)
    fence iorw, iorw
    ecall
1:  j 1b
    .balign 64
guest_again:
    li t0, 500
2:  addi t0, t0, -1
    bnez t0, 2b
    sfence.vma zero, zero         /* step 3 */
    ld s7, 0(s2)
    ecall

/* ---- M mode ---- */
    .balign 64
trap:
    csrr t0, mcause
    li t1, 10                     /* environment call from VS mode */
    bne t0, t1, unexpected
    li t0, 0x1800
    csrs mstatus, t0              /* MPP = M */
    li t0, 1
    slli t0, t0, 39
    csrc mstatus, t0              /* MPV = 0 */
    li t0, 1
    slli t0, t0, 42
    csrc mstatus, t0              /* MDT = 0 */
    csrw mepc, s11
    mret
unexpected:
    la a0, text_trap
    jal ra, puts
    addi a0, s0, 48
    jal ra, putc
    csrr a0, mcause
    jal ra, puthex
    csrr a0, mepc
    jal ra, puthex
    csrr a0, mtval
    jal ra, puthex
    csrr a0, mtval2
    jal ra, puthex
    li a0, 10
    jal ra, putc
    li a0, 1
    j finish

puts:
    mv a2, ra
    mv a3, a0
1:  lbu a0, 0(a3)
    beqz a0, 2f
    jal ra, putc
    addi a3, a3, 1
    j 1b
2:  mv ra, a2
    ret
puthex:                           /* a space, then a0 as 16 hexadecimal digits */
    mv a2, ra
    mv a3, a0
    li a0, 32
    jal ra, putc
    li a4, 60
1:  srl a0, a3, a4
    andi a0, a0, 15
    li t1, 10
    bltu a0, t1, 2f
    addi a0, a0, 39
2:  addi a0, a0, 48
    jal ra, putc
    addi a4, a4, -4
    bgez a4, 1b
    mv ra, a2
    ret
    .weak platform_init, putc, finish
platform_init:
    csrsi 0x744, 8                /* mnstatus.NMIE = 1 */
    ret
putc:                             /* the UARTLite transmit register */
    li t0, 0x40600004
    sw a0, 0(t0)
    ret
finish:
    .word 0x0000006b              /* the emulator's trap instruction: a0 = 0 is a good trap */
    j finish

    .section .rodata,"a",@progbits
    .balign 8
cell_pbmt:  .dword 0, 1, 2, 1, 1
cell_entry: .dword guest, guest, guest, guest, guest_no_load
text_cell:  .asciz "cell "
text_done:  .asciz "done\n"
text_trap:  .asciz "unexpected trap in cell "
text_pbmte: .asciz "menvcfg.PBMTE is not writable\n"
    .section .bss,"aw",@nobits
    .balign 16
    .zero 1024
stack_top:
```

</details>

<details>
<summary><code>gstage_pbmt_walk.ld</code></summary>

```ld
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text : { *(.text.init) *(.text*) }
  .rodata : { *(.rodata*) }
  . = ALIGN(0x1000);
  .bss : { *(.bss*) }
}
```

</details>

### Additional context

**History.** The walker's reads already had no memory type when [#3404](https://github.com/OpenXiangShan/XiangShan/pull/3404) (`svpbmt: add simplified support`) added Svpbmt, as commit [`002c10a4fe`](https://github.com/OpenXiangShan/XiangShan/commit/002c10a4fe8276bf0c48ff55808d87308a284882). This is from reading the source at that commit; we did not run it.

**Related issues, with a different cause.**

- [#6775](https://github.com/OpenXiangShan/XiangShan/issues/6775) (`kunminghu-v2`): a guest load through an NC mapping returns an old value from memory, according to a contributor's comment. Here memory holds the new PTE, and a cache holds the old one.
- [#7305](https://github.com/OpenXiangShan/XiangShan/issues/7305) (`kunminghu-v2`, fix proposed in [#7316](https://github.com/OpenXiangShan/XiangShan/pull/7316)): a software prefetch through an NC mapping fills L1D. Our program has no software prefetch.

Neither issue is about the page-table walker's reads.

**AI assistance.** This report was prepared with Claude Opus 5.6 (Anthropic) in Claude Code.
