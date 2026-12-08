# #3963 IFU：跨线取指的 mmio/PBMT 不一致异常被同时标到第一条（可取的）cache line 上

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`35850f172eb3c1413f47a6462b00ad04dbda154e`
  （2024-12-02 17:09:17 +0800，xu_zh，
  “fix(IFU): mark mmio mismatch exception only on the second line (#3963)”），
  1 个文件、+13/−10：`frontend/IFU.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3963
- 前置 PR：#3873（`211986abe`，跨线取指的 mmio 一致性检查就是它加进来的；
  `01_前端_Frontend/pr3873-ifu-mmio-doubleline-mismatch/`）
- 清单条目（`build/index_101_200.tsv` 序号 170，`build/desc_101_200.tsv` 第 71 行）：
  “ifetch doubleline from ICache (A) ∧ (pmp_mmio ∨ itlb_pbmt mismatch between
  the two lines ∨ itlb page fault only on second page with wrong paddr in PMP
  check) (B) ⇒ mmio mismatch exception also marked on first cacheline
  (fetchable) ∧ PMP check on wrong paddr gives wrong result;
  temporal relation not specified”
- Bug 版本 emu：`emu-dc4fac130426dbec49b49d778b9105d79b4a8eab`
  （289,190,456 B，md5 `1ad8d2b0b4fb34eacfee8aea901e3b01`）
- 反向对照 emu：`emu-35850f172eb3c1413f47a6462b00ad04dbda154e`
  （289,471,568 B，md5 `9304ce1c3d07117a39ca48caf5d2d787`；2026-11-30 构建完成）
- 测试程序：`pr3963_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建成功）
- 类别：`frontend` / `ifu`（跨线取指的 mmio/PBMT 一致性异常归属）

## 缺陷（来自 diff）

改前（`dc4fac130`，`IFU.scala:397-409`）一致性检查的结果被复制成两份，
分别喂给两条线：

```scala
val f2_mmio_mismatch_exception = VecInit(Seq.fill(2)(Mux(
  // not double-line, skip check
  !fromICache.bits.doubleline || (
    fromICache.bits.pmp_mmio(0) === fromICache.bits.pmp_mmio(1) &&
      fromICache.bits.itlb_pbmt(0) === fromICache.bits.itlb_pbmt(1)
  ),
  ExceptionType.none,
  ExceptionType.af
)))
```

而 `f2_exception_vec`（`IFU.scala:441-448`）按指令落在哪条线上取用
`f2_exception(0)` / `f2_exception(1)`：

```scala
val f2_exception_vec = VecInit((0 until PredictWidth).map(i =>
  MuxCase(ExceptionType.none, Seq(
    !isNextLine(f2_pc(i), f2_ftq_req.startAddr)                   -> f2_exception(0),
    (isNextLine(f2_pc(i), f2_ftq_req.startAddr) && f2_doubleLine) -> f2_exception(1)
  ))))
```

于是跨线且两条线属性不一致时，**第一条线（也就是 ICache 正常取回、
本来可以执行的线）里的每条指令也被标成 access fault**。修复只改这个
向量的第 0 项：

```scala
// 35850f17（IFU.scala:397-412）
val f2_mmio_mismatch_exception = VecInit(Seq(
  ExceptionType.none, // mark the exception only on the second line
  Mux(
    !fromICache.bits.doubleline || (
      fromICache.bits.pmp_mmio(0) === fromICache.bits.pmp_mmio(1) &&
        fromICache.bits.itlb_pbmt(0) === fromICache.bits.itlb_pbmt(1)
    ),
    ExceptionType.none,
    ExceptionType.af
  )
))
```

改后：第一条线照常执行，只有第二条线的指令带 af。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：取指包起点落在 64 B cache line 的上半部分： `crossCacheline = startAddr(blockOffBits-1)`（`FrontendBundle.scala:45`）， 即 `startAddr(5)=1`；FTQ 的 `nextLineAddr = resp.pc(3) + FetchWidth*4*2` （`NewFtq.scala:108`）给出第二条线的 ITLB 端口地址；
- **C2**：ICache 两条线各自翻译，`s2_mmio(i) = s2_pmp_mmio(i) || Pbmt.isUncache(s2_itlb_pbmt(i))`（`ICacheMainPipe.scala:479-481`）， 并把 `pmp_mmio(i)/itlb_pbmt(i)` 原样送给 IFU （`ICacheMainPipe.scala:544-547`）；
- **C3**：两条线属性不一致：`pmp_mmio` 由可编程 PMA/PMP 决定，emu 里没有软件 可控的 PMA 变化；但 `itlb_pbmt` 是 **Svpbmt 的 PTE 属性**，软件可写： `Pbmt.nc = "b01"`、`Pbmt.io = "b10"`、`Pbmt.isUncache = nc || io` （`MMUBundle.scala:378-387`），PTE 的 `pbmt` 字段就是 PTE[62:61] （`PteBundle`，`MMUBundle.scala:666-669`）；
- **C4**：PBMTE 使能：普通 S 模式 `satp` 翻译的 s2xlate 是 `noS2xlate` （`TLB.scala:94-98`），L2TLB 的 `pbmte = Mux(s2xlate === onlyStage1 || allStage, hPBMTE, mPBMTE)` （`L2TLB.scala:560`），`mPBMTE := RegNext(menvcfg.PBMTE)` （`NewCSR.scala:1289`）；不为 1 时 `isPf` 会把 PBMT≠0 的 PTE 当 page fault（`MMUBundle.scala` 的 `isPf`）。程序里同时置 `menvcfg.PBMTE` 与 `henvcfg.PBMTE`（bit62），两条路径都覆盖。

### 原始说明

1. 取指包起点落在 64 B cache line 的上半部分：
   `crossCacheline = startAddr(blockOffBits-1)`（`FrontendBundle.scala:45`），
   即 `startAddr(5)=1`；FTQ 的 `nextLineAddr = resp.pc(3) + FetchWidth*4*2`
   （`NewFtq.scala:108`）给出第二条线的 ITLB 端口地址；
2. ICache 两条线各自翻译，`s2_mmio(i) = s2_pmp_mmio(i) ||
   Pbmt.isUncache(s2_itlb_pbmt(i))`（`ICacheMainPipe.scala:479-481`），
   并把 `pmp_mmio(i)/itlb_pbmt(i)` 原样送给 IFU
   （`ICacheMainPipe.scala:544-547`）；
3. 两条线属性不一致：`pmp_mmio` 由可编程 PMA/PMP 决定，emu 里没有软件
   可控的 PMA 变化；但 `itlb_pbmt` 是 **Svpbmt 的 PTE 属性**，软件可写：
   `Pbmt.nc = "b01"`、`Pbmt.io = "b10"`、`Pbmt.isUncache = nc || io`
   （`MMUBundle.scala:378-387`），PTE 的 `pbmt` 字段就是 PTE[62:61]
   （`PteBundle`，`MMUBundle.scala:666-669`）；
4. PBMTE 使能：普通 S 模式 `satp` 翻译的 s2xlate 是 `noS2xlate`
   （`TLB.scala:94-98`），L2TLB 的
   `pbmte = Mux(s2xlate === onlyStage1 || allStage, hPBMTE, mPBMTE)`
   （`L2TLB.scala:560`），`mPBMTE := RegNext(menvcfg.PBMTE)`
   （`NewCSR.scala:1289`）；不为 1 时 `isPf` 会把 PBMT≠0 的 PTE 当 page
   fault（`MMUBundle.scala` 的 `isPf`）。程序里同时置 `menvcfg.PBMTE`
   与 `henvcfg.PBMTE`（bit62），两条路径都覆盖。

本测试把两条线所在的 4 KiB 页分别映射成 PBMT=PMA(0) 与 PBMT=NC(1)，
于是 `itlb_pbmt(0) !== itlb_pbmt(1)`，改前改后行为不同：

- 改前：`f2_exception(0)=af`，第一条线第一条指令（`0x8000FFF8`）就触发
  instruction access fault（mcause=1），`s11` 仍为 0；
- 改后：第一条线两条 `addi s11,s11,1` 执行（`s11=2`），到第二条线
  `0x80010000` 才触发 af（mcause=1，mepc≥`0x80010000`）。

## 测试程序

`pr3963_repro.S`：

1. M：`mtvec=m_trap`、`medeleg=0`；PMP entry0 TOR [0, 2^46) R/W/X
   （S 模式取指需要）；
2. M：在 `0x80200000` 构造 identity Sv39 页表：
   root[2]=`0x20080401`（→`0x80201000`）、L1[0]=`0x20080801`
   （→`0x80202000`）、L0[15]=`0x20003CCF`（VA `0x8000F000`，PBMT=0）、
   L0[16]=`0x20000000200040CF`（VA `0x80010000`，PBMT=NC(1)）；
   `satp = (8<<60) | ppn(0x80200)`；
3. M：在 `0x8000FFF8` 写 4 条 `addi s11,s11,1`（`0x001D8D93`）：
   `0xFF8/0xFFC` 在第一条线，`0x1000/0x1004` 在第二条线；`fence.i`；
4. M：`menvcfg.PBMTE = henvcfg.PBMTE = 1`，读出并打印；
   `sfence.vma`；`mstatus.MPP=S`；`s11=0`；`mret` 到 S 模式 `0x8000FFF8`；
5. M handler：打印 `mcause/mepc/s11`，要求 `mcause=1`、`s11≥2`、
   `mepc≥0x80010000` → `PASS pr3963`；`s11<2` 或 `mepc<0x80010000`
   → `BUG pr3963`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `dc4fac13` | `MENVCFG 0xc0000000000000f0`、`HENVCFG 0xc0000000000000f0`、`MCAUSE 0x0000000000000001`、`SEPC 0x000000008000fff8`、`S11 0x0000000000000000`、`BUG pr3963 mmio/pbmt mismatch faulted the first (fetchable) cache line` | HIT GOOD TRAP，pc 0x8000032e，instrCnt=1,362，cycleCnt=16,580 |
| fix emu `35850f17` | `MENVCFG 0xc0000000000000f0`、`HENVCFG 0xc0000000000000f0`、`MCAUSE 0x0000000000000001`、`SEPC 0x0000000080010000`、`S11 0x0000000000000002`、`PASS pr3963 first line of a pbmt-mismatch doubleline fetch executed, fault only on the second line` | HIT GOOD TRAP，pc 0x8000032e，instrCnt=1,505，cycleCnt=17,665 |

`mepc=0x8000fff8` 正是跨线取指包的起点，`s11=0` 说明第一条线的两条
`addi` 一条都没执行；`menvcfg/henvcfg` 回读确认 PBMTE 已置位。
修复版预期 `mepc=0x80010000`、`s11=2`（第一条线先执行，第二条线才报 af）。

## 结论

**`reproduced`**（已复现）。

- 改前 `dc4fac13`：双行取指的第一行（可自 `0x8000_FFF8` 取到指令的那一行）
  就按 MMIO/PBMT 不匹配报了 access fault，`SEPC=0x8000_FFF8`、
  `S11=0`（第二次取指未发生）；
- 改后 `35850f17`：第一行正常取指并执行，只有第二行 `0x8010_0000`
  才报告 fault，`SEPC=0x8010_0000`、`S11=2`，与 issue 期望一致；
- 两版 `MENVCFG/HENVCFG/MCAUSE` 和结束 pc 相同，仅 fault 地址与
  取指进度不同，正是该 PR 修复的行为。

## 备注（测试设计上的诚实说明）

- **为什么第二条线用 PBMT=NC 而不是 IO**：`Pbmt.isUncache` 对 nc 和 io
  都为真，两者都能制造不一致；NC 页仍是普通主存，第二条线的数据和
  页表访问不经过 IO 通路，减少与设备模型相关的变量；
- **第一条线的指令被选成两条 `addi` 而不是一条 `ecall`**：`ecall` 方案
  （前置 PR #3873 的测试）在改前同样有效（整包 af 时 ecall 不执行，
  mcause=1），但 `s11` 计数能同时给出“第一条线执行了几条”的直接证据，
  区分度更高；
- **第二条线的数据无关紧要**：ICache 不会为 mmio 线发 MSHR 请求
  （`s2_should_fetch(1)` 要求 0..1 端口都非 mmio，`ICacheMainPipe.scala:492-497`），
  第二条线 32 B 数据是无关内容；af 在指令提交时触发，不依赖这部分数据；
- **页表不覆盖本程序自身代码页**：mret 直接跳到 `0x8000FFF8`，M 模式
  取指不经过 satp，S 模式只会在 `0x8000F000/0x80010000` 两页取指，
  因此不需要映射 `0x80000000`。
