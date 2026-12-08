# #3524 mmu：PTE 的 V=0 但 PPN 高位非零时，`isAf()` 不看 V 位，把 page fault 误报成 access fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`0709d54acf9b3f6881b09b7a3062d7adaa991fa0`
  （2024-09-10 11:18:47，“fix(MMU, RVH): fix the bug that wrong trap when
  high bits is nonzero and pte.v is invalid (#3524)”，author Xiaokun-Pei）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3524
- 清单条目（`build/manifest.tsv` 第 59 行 / 序号 58）：
  “出现 Bug 时的 RTL 版本号 `27ba10c156ac2e99705e6dfabc50f90e2693c2f6`”
- Bug 版本 emu：`emu-27ba10c156ac2e99705e6dfabc50f90e2693c2f6`
  （`27ba10c1` 恰好是修复提交的**直接父提交**，改前/改后严格一一对应；
  它就是 #3523 的修复提交，两行改动之外没有别的 RTL 差异）
- 反向对照 emu：`emu-0709d54acf9b3f6881b09b7a3062d7adaa991fa0`
  （即修复提交本身；`git diff --stat 27ba10c1 0709d54a` 只有
  `MMUBundle.scala` 一个文件、2 行增 2 行删）
- 测试程序：`pr3524_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3524_repro.baseline.log`、`pr3524_repro.fixed.log`
- 类别：`MMU` / `PteBundle` 谓词（`MMUBundle.scala` 的 `isAf()` /
  `isStage1Gpf()`；涉及 `PTW` / `L2TLB` / `PageTableCache` 的故障判定与
  refill 门控）

## 缺陷（来自 diff）

`PteBundle` 里两个“PPN 高位是否为 0”的谓词都只看 PPN、不看 PTE 的 V 位：

```diff
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
   def isAf(): Bool = {
-    !(ppn_high === 0.U)
+    !(ppn_high === 0.U) && perm.v
   }
   def isStage1Gpf(mode: UInt) = {
     val sv39_high = Cat(ppn_high, ppn) >> (GPAddrBitsSv39x4 - offLen)
     val sv48_high = Cat(ppn_high, ppn) >> (GPAddrBitsSv48x4 - offLen)
-    !(Mux(mode === Sv39, sv39_high, Mux(mode === Sv48, sv48_high, 0.U)) === 0.U)
+    !(Mux(mode === Sv39, sv39_high, Mux(mode === Sv48, sv48_high, 0.U)) === 0.U) && perm.v
   }
```

位宽（`MMUConst.scala`）：`PAddrBits = 48` → `ppnLen = 36`，`ptePPNLen = 44`，
`ppnHignLen = 8`（即 PPN[43:36]）。所以：

- `isAf()` ⇔ PPN ≥ 2^36（PA ≥ 2^48），规范里是“物理地址越界 → access fault”；
- `isStage1Gpf(Sv39)` ⇔ PPN ≥ 2^29（GPA ≥ 2^41，`GPAddrBitsSv39x4 = 41`），
  规范里是“VS 阶段 GPA 越界 → guest page fault”。

这两个谓词在 **V=0** 的 PTE 上是没有意义的：规范规定 PTE 的 V=0 只产生
**page fault**，其余字段（包括 PPN）全部忽略。旧代码不看 V 位，于是
“V=0 且恰好 PPN 高位非零”的 PTE 被判成 access fault / guest page fault，
异常类型错了；同时 `PageTableCache` 的 refill 门控也用这两个谓词，
导致这类 V=0 的故障项进不了页表 cache。

### 机制（S 模式 satp=Sv39，无两阶段）

`PageTableWalker.scala`（`27ba10c1`）里 `ppn_af` 直接决定返回的异常类型：

```scala
:133  val pageFault = pte.isPf(level)                 // V=0 时恒为 true
:143  val ppn_af   = Mux(enableS2xlate, ..., pte.isAf())   // 只看 PPN 高位
:144  val find_pte = pte.isLeaf() || ppn_af || pageFault

:199  ptw_resp.apply(
        Mux(pte_valid, pageFault && !accessFault && !ppn_af, false.B),   // pf
        accessFault || ppn_af,                                          // af
        ...)
```

- 改前：V=0 + PPN[43:36] ≠ 0 → `ppn_af = 1` → 响应 `af = 1, pf = 0`，
  经 `PtwMergeResp` → L1TLB 的 `TlbPermBundle.af`
  （`TLB.scala:280` 的 `val af = perm.af || ...`）→
  `scause = 5`（load access fault）；
- 改后：`isAf()` 带 `&& perm.v` → `ppn_af = 0` → 响应 `pf = 1, af = 0`
  → `scause = 0x0d`（load page fault）。

`find_pte` 在两种情况下都为真（`ppn_af` 或 `pageFault` 任一个），所以
**走表过程和级数完全相同，只有最终故障分类不同**——这也正是
“wrong trap”的含义。`L2TLB.scala:562`
（`ptw_resp.af := ... && (af || pte_in.isAf())`）和
`PageTableCache.scala:686/716/745/787/831` 的门控都调用同一个
`isAf()`，所以一处修复同时改掉了响应侧与缓存侧。

`isStage1Gpf()` 那半在 onlyStage1 的主路径上被
`isAf() && !isStage1Gpf()` 抵消（V=0、PPN∈[2^29,2^36) 时新旧都得
`ppn_af = 0`），它的可见差异在 `PageTableCache` 的 allStage/onlyStage1
refill 门控和 LLPTW 的 `hptw_resp.gpf`（只影响“V=0 故障项能否进 cache”
以及内部 gpf 标志，而 TLB 侧 `pf` 优先级高于 `gpf`，不改变架构异常）。
本程序复现的是**架构可见的 `isAf()` 那一半**。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：翻译模式 = `satp = Sv39`（S 模式，`hgatp = 0`，`s2xlate = noS2xlate`）
- **C2**：用例 A 的 PTE = 根表（level-2）`root[3] = 1<<46`：V=0，PPN[43:36]=1（PPN=2^36）
- **C3**：用例 B 的 PTE = `root[1]` 合法非叶 → `L1_B`，`L1_B[0] = 1<<46`（level-1 上同样 V=0 + PPN 高位）
- **C4**：`isAf()`（V=0，旧） = 两者都为 true → `ppn_af=1` → access fault
- **C5**：`isPf(level)` = 两者都为 true（`!perm.v` 分支）→ 修复版返回 page fault
- **C6**：`isLeaf()` = false（需要 V=1），所以走表在 PTE 所在级停止

### 原始说明

| 条件 | 本程序的取值 |
|---|---|
| 翻译模式 | `satp = Sv39`（S 模式，`hgatp = 0`，`s2xlate = noS2xlate`） |
| 用例 A 的 PTE | 根表（level-2）`root[3] = 1<<46`：V=0，PPN[43:36]=1（PPN=2^36） |
| 用例 B 的 PTE | `root[1]` 合法非叶 → `L1_B`，`L1_B[0] = 1<<46`（level-1 上同样 V=0 + PPN 高位） |
| `isAf()`（V=0，旧） | 两者都为 true → `ppn_af=1` → access fault |
| `isPf(level)` | 两者都为 true（`!perm.v` 分支）→ 修复版返回 page fault |
| `isLeaf()` | false（需要 V=1），所以走表在 PTE 所在级停止 |

## 测试程序

`pr3524_repro.S` 用 `_harness/common.inc`，M 模式引导、S 模式执行，
`medeleg = 0`（所有 trap 回 M 记录），不依赖 difftest：

- **M 阶段**：`pmpaddr0=-1`、`pmpcfg0=0x1F`、`medeleg=0`、`mideleg=0`；
  直接写好 `satp = Sv39 | root(0x80010)` 并 `sfence.vma`，然后
  `mret` 进 S 模式（S 模式代码/数据都在 identity 映射的 2MB 页里）；
- **S 阶段**三段：
  - A：`ld t1, 0(0xC0000000)` —— 根表 `root[3]` 是 V=0 + PPN 高位的 PTE；
  - B：`ld t1, 0(0x40000000)` —— `root[1]` 合法非叶，`L1_B[0]` 是同样
    非法 PTE（level-1 位置）；
  - C（对照）：`la t0, magic; ld t1, 0(t0)`，读 identity 映射的正常叶子，
    两版都必须成功，读回 `0x3524c0de`；
  - 最后 `ecall`（cause 0x09）把结果带回 M 模式；
- **M trap 处理**：按 `phase` 把 `mcause/mtval` 记进 `rec[]`，再
  `enter_s` 回到下一段；`phase == 3`（ecall）时进入报告；
- 报告打印 A/B/C 的 cause 与 stval、C 的读回值、ecall 的 cause；只有
  A/B cause 都是 `0x0d`、stval 正确、C 成功、ecall 为 `0x09` 才
  `PASS pr3524`，否则 `BUG pr3524 fails=N`。

页表（`.section .pt`，`link.ld` 放在 `0x80010000`）：

| 地址 | 内容 |
|---|---|
| `0x80010000` `root` | `[1]=(0x80011<<10)\|1`→`L1_B`（合法非叶）；`[2]=(0x80012<<10)\|1`→`L1c`；`[3]=1<<46`（**A：V=0，ppn_high=1**） |
| `0x80011000` `L1_B` | `[0]=1<<46`（**B：level-1 上 V=0，ppn_high=1**）；其余 0 |
| `0x80012000` `L1c` | `[0]=(0x80013<<10)\|1`→`L0c` |
| `0x80013000` `L0c` | 512 个 identity 叶子 `((0x80000+k)<<10)\|0xCF`，覆盖 VA/PA `0x80000000-0x801fffff` |

A、B 的 PTE 值与所在扇区的其余项完全独立（其余项为 0），都是冷页，必然
走 PTW；A 在 level-2、B 在 level-1，覆盖根表项与中间层表项两种位置。

## 复现结果

同一份 bin（`pr3524_repro.bin`）、同样参数 `--no-diff -C 400000`，
两版 emu 各重复跑 2 次（同一 emu 两次运行的程序输出、instrCnt、
cycleCnt、全部约 2.75 万条 perf 计数器逐字节一致）：

| emu | 角色 | A cause | B cause | 结论行 | instrCnt | cycleCnt |
|---|---|---|---|---|---|---|
| `emu-27ba10c1…` | 清单 bug 版本（修复父提交） | **0x05** | **0x05** | `BUG pr3524 fails=2` | 1,642 | 17,294 |
| `emu-0709d54a…` | 含修复（修复提交本身） | **0x0d** | **0x0d** | `PASS pr3524` | 1,593 | 17,013 |

两版都 `HIT GOOD TRAP at pc = 0x8000047e`（不是超时），差异只在异常类型。

基线（`pr3524_repro.baseline.log`，节选）：

```text
A cause=0x0000000000000005      # load access fault —— 错的 trap
A stval=0x00000000c0000000
B cause=0x0000000000000005
B stval=0x0000000040000000
C cause=0x0000000000000000      # 对照正常
C value=0x000000003524c0de
E cause=0x0000000000000009      # ecall from S
BUG pr3524 fails=2
Core 0: HIT GOOD TRAP at pc = 0x8000047e
Core-0 instrCnt = 1,642, cycleCnt = 17,294, IPC = 0.094946
```

修复版（`pr3524_repro.fixed.log`，节选）：

```text
A cause=0x000000000000000d      # load page fault —— 规范要求的 trap
A stval=0x00000000c0000000
B cause=0x000000000000000d
B stval=0x0000000040000000
C cause=0x0000000000000000
C value=0x000000003524c0de
E cause=0x0000000000000009
PASS pr3524
Core 0: HIT GOOD TRAP at pc = 0x8000047e
Core-0 instrCnt = 1,593, cycleCnt = 17,013, IPC = 0.093634
```

### 机制证据（perf 计数器）

两版 emu 之间只差本 PR 一个提交（`27ba10c1 → 0709d54a`），下面这些
计数器把差异精确指到 `ppn_af` 这一条路径上：

| 计数器（`core.memBlock.…`） | bug `27ba10c1` | 修复 `0709d54a` | 含义 |
|---|---|---|---|
| `ptw.ptw.ptw: ptw_ppn_af` | **2** | **0** | `io.resp.fire && ppn_af`（`PageTableWalker.scala:445`）——两次响应把 V=0 的 PTE 判成 AF |
| `ptw.ptw: access_fault1` | **2** | **0** | L2TLB 发回 `s1.af=1` 的响应次数（`L2TLB.scala:627`） |
| `dtlb_ld_tlb_ld: ptw_resp_pf_count` | **0** | **2** | L1 load TLB 收到的 `s1.pf=1` 响应次数（`TLB.scala:494`） |
| `ptw.ptw.cache: spRefill`（及 `SPRefillIndex0/8`） | **0** | **2**（各 1） | “super & invalid”项的页表 cache 写入；旧版被 `!memPte.isAf()` 挡掉（`PageTableCache.scala:829-831`） |
| `ptw.ptw.cache: l0Refill / l1Refill / l2Refill` | 1 / 1 / 2 | 1 / 1 / 2 | 其他级 refill 完全相同 |
| `ptw.ptw.ptw: fsm_count` / `mem_count` | 3 / 5 | 3 / 5 | 三次走表、五次页表访存完全相同 |
| `dtlb_ld_tlb_ld: ptw_resp_count` | 3 | 3 | A/B/C 三次翻译都返回了响应 |

即：**走表次数与访存次数完全一致，唯一变化是 `ppn_af` 为 1 的两次
响应变成了 `pf=1`**。同时旧版因为 `isAf()` 为真，连 V=0 的故障项都
进不了页表 cache（`spRefill = 0`），修复后可以缓存
（`spRefill = 2`，并以“invalid 项”形式存入）。

## 与 #3523 的关系

- 同一作者的相邻两个提交，`27ba10c1`（#3523，删掉 L2TLB 的
  “同一地址不重复访存”断言）就是本 PR 的父提交；
- #3523 的程序用的是 **V=1** 的叶子（PPN=2^29，落在
  `isStage1Gpf` 窗口但不在 `isAf` 窗口）；本 PR 改的是 **V=0** 的 PTE，
  两者互补：`&& perm.v` 对 V=1 的 PTE 不改变任何判定，所以 #3523 的
  行为不受影响；
- 这也解释了为什么两行改动能让 `spRefill` 从 0 变 2：
  `PageTableCache` 的同一组门控本来就会把 V=0 的项误挡掉。

## 结论

**`reproduced`**：

- diff 是对 `isAf()` / `isStage1Gpf()` 加 `&& perm.v`，两个谓词都只看
  PPN 高位、不看 V 位；V=0 的 PTE 按规范只能产生 page fault；
- 程序用 S 模式 Sv39 在根表项（level 2）和中间层表项（level 1）各放了
  一个 `V=0、PPN=2^36` 的 PTE：bug 版本两次都返回
  `scause = 0x05`（load access fault），修复版本两次都是
  `scause = 0x0d`（load page fault），同一个 bin 正向打 `BUG`、
  反向打 `PASS`，两版都 `HIT GOOD TRAP`（非超时）；
- 机制侧由 `ptw_ppn_af 2→0`、`access_fault 2→0`、
  `ptw_resp_pf_count 0→2`、`spRefill 0→2` 四个计数器直接定位到
  `ppn_af` 分支，且走表次数（`fsm_count=3`、`mem_count=5`）两版相同，
  证明不是“多走/少走一级”，而就是故障分类错了；
- 阴性对照 C（正常叶子）与 ecall 在两版上完全一致，排除了程序自身或
  trap 框架的干扰。
