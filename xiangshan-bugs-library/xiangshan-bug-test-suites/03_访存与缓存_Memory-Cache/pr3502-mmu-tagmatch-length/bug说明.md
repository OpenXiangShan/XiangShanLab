# #3502 MMU/L1TLB：sector TLB 的 hit/wbhit 在最大一级 tag 比较里漏掉 vpn[37:36]（GPA[49:48]），两阶段翻译下客户机跨 1GB 页读到错误数据

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`98451f8ca4f72541ebc913e60fa1b2c115145710`
  （2024-09-06 11:02，“fix(L1TLB, RVH): fix the length of tag_match
  about hit in MMUBundle (#3502)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3502
- 清单条目（`index.tsv` 第 49 行 / 序号 49）：
  “出现 Bug 时的 RTL 版本号 `d4078d6edbfb4611ba58c8b0d1d8236c9115dbfc`”
- Bug 版本 emu：`emu-d4078d6edbfb4611ba58c8b0d1d8236c9115dbfc`
  （RTL `d4078d6e`，**就是修复提交的直接父提交**：
  `git log -1 --format='%P' 98451f8ca4` → `d4078d6e`；
  `git log --oneline d4078d6e..98451f8ca4` 只有这 1 个提交）
- 修复版本 emu：`emu-3adbf90601a6660c0cc6011da10967d5843e3a06`
  （RTL `3adbf906`，修复提交后第 3 个提交；中间 3 个提交见“修复提交与
  所用 emu”一节，均不触碰本缺陷路径。修复提交本身没有编 emu）
- 测试程序：`pr3502_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3502_repro.baseline.log`（改前）、`pr3502_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`MMU` / `L1TLB` / `TlbSectorEntry` 的 `hit`、`wbhit` 与
  `PtwRespS2.tag_match` / RVH 两阶段翻译
  （**架构可见**：客户机（VS 模式）访问一个与旧条目只有 GPA[49:48]
  不同的页面时，改前会误命中旧条目、读到旧物理页的数据——静默的跨页
  数据串读）

## 修复提交与所用 emu

`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`，`TlbSectorEntry`
的 `hit` 和 `wbhit` 两个函数改动完全相同（各 6 行），再加
`PtwRespS2.tag_match` 一处：

```diff
   val tmp_level = level.get
   val tag_matchs = Wire(Vec(Level + 1, Bool()))
   tag_matchs(0) := tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth)
-  for (i <- 1 until Level + 1) {
+  for (i <- 1 until Level) {
     tag_matchs(i) := tag(vpnnLen * (i + 1) - sectortlbwidth - 1, vpnnLen * i - sectortlbwidth) === vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
   }
-
+  tag_matchs(Level) := tag(sectorvpnLen - 1, vpnnLen * Level - sectortlbwidth) === vpn(vpnLen - 1, vpnnLen * Level)
   val level_matchs = Wire(Vec(Level + 1, Bool()))
   for (i <- 0 until Level) {
     level_matchs(i) := tag_matchs(i) || tmp_level >= (i + 1).U
   }
   level_matchs(Level) := tag_matchs(Level)

 // PtwRespS2：
   val tag_match = Wire(Vec(4, Bool())) // 512GB, 1GB, 2MB or 4KB
-  for (i <- 0 until 4) {
+  for (i <- 0 until 3) {
     tag_match(i) := vpn(vpnnLen * (i + 1) - 1, vpnnLen * i) === s1vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
   }
-
+  tag_match(3) := vpn(vpnLen - 1, vpnnLen * 3) === s1vpn(vpnLen - 1, vpnnLen * 3)
```

相关参数（`MMUConst.scala` / `Parameters.scala`，2024-09-06 的 emu 配置）：

```
Level         = 3          （EnableSv48）
offLen        = 12
vpnnLen       = 9
tlbcontiguous = 8          → sectortlbwidth = 3
HasHExtension = true       → VAddrBits = GPAddrBitsSv48x4 = 50
vpnLen        = 50 - 12 = 38
sectorvpnLen  = vpnLen - sectortlbwidth = 35
```

**修复版本 emu 的选择**：`98451f8ca4` 到 `3adbf906` 之间只有 3 个提交：

| 提交 | 内容 | 与本缺陷 |
|---|---|---|
| `20dd904fd3` | `scripts/parser.py` 的 bug 修复（#3500） | 纯脚本，无关 |
| `bb946e2e44` | VLSU segment store 进 sbuffer 的条件（#3498） | 向量访存，无关 |
| `3adbf90601` | `TLB.scala` 里 PTE `pbmt` 的覆盖规则（#3504） | 只对 **pbmt ≠ 0** 的页表项改变行为；本程序两级 PTE 的 pbmt 都是 0，改前 `Mux(onlyS1, pbmt, g_pbmt)` 与改后的 `MuxLookup(s2xlate)(…)` 结果相同 |

`git diff 98451f8ca4 3adbf906 -- src/main/scala/xiangshan/cache/mmu/`
只包含 `TLB.scala` 这一个 `pbmt_check` 函数（上面第三条），
`MMUBundle.scala` 在本程序运行的两侧完全一致（就是修复提交后的样子）。

## 缺陷

`TlbSectorEntry` 的 tag 存的是 sector 粒度的 vpn：`sectorvpnLen = 35`
位，即 `tag[34:0] = vpn[37:3]`。命中判断要求所有 `level_matchs` 为真：

```scala
tag_matchs(0) := tag(5, 0)  === vpn(8, 3)        // i=0
for (i <- 1 until Level + 1)                      // 改前 i = 1,2,3
  tag_matchs(i) := tag(9*(i+1)-4, 9*i-3) === vpn(9*(i+1)-1, 9*i)
level_matchs(i)   := tag_matchs(i) || level >= i+1   // i = 0..Level-1
level_matchs(Level) := tag_matchs(Level)             // i = 3，任何 level 都必须成立
```

展开改前的四段：

| 段 | tag 位 | vpn 位 |
|---|---|---|
| `tag_matchs(0)` | `tag[5:0]` | `vpn[8:3]` |
| `tag_matchs(1)` | `tag[14:6]` | `vpn[17:9]` |
| `tag_matchs(2)` | `tag[23:15]` | `vpn[26:18]` |
| `tag_matchs(3)` | **`tag[32:24]`** | **`vpn[35:27]`** |

合起来只比到 `tag[32]`，而 tag 有 35 位：**最高的两位
`tag[34:33]`（= `vpn[37:36]` = 客户机物理地址的 `[49:48]`）
从来不参与比较**。于是任何两个低 35 位 vpn 相同的 GPA，只要落在
level 2 的 1GB 页条目上（`level_matchs(0),(1)` 被 `level >= i+1`
旁路，`level_matchs(2)=tag_matchs(2)`、`level_matchs(3)=tag_matchs(3)`
都比得到），就会**误命中**——第二次访问拿到的仍是第一次访问那页的
翻译结果。

修复后循环只到 `Level-1`，并显式补上

```scala
tag_matchs(Level) := tag(sectorvpnLen - 1, vpnnLen * Level - sectortlbwidth)
                     === vpn(vpnLen - 1, vpnnLen * Level)
```

即 `tag[34:24]` vs `vpn[37:27]`（11 位，含 `vpn[37:36]`）。
`PtwRespS2.tag_match` 是同一个毛病：改前 `i = 0 until 4` 每段 9 位
（`tag_match(3)` 只比 `vpn[35:27]`），改后 `tag_match(3)` 比
`vpn[37:27]`（11 位）。

**为什么必须在两阶段翻译下才架构可见**：`vpnLen = 38` 是因为
H 扩展打开了（`VAddrBits` 取 `GPAddrBitsSv48x4 = 50`）。在单阶段
S 模式（Sv48）里，VA 只有 48 位，`VA[49:48]` 只能是符号扩展位，不能
合法地取 0/1 两种值；而两阶段翻译时，阶段 1 的输出 GPA 是 50 位，
`GPA[49:48]` 可以合法地不同——这正是 PR 标题里 "RVH" 的含义。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：`mstatus.MPP=S` 进 HS，然后 `hstatus.SPV=1` + `sstatus.SPP=1` 的 `sret` 进 VS；`vsatp = Bare`（只有 G-stage 这一级翻译）， `hgatp = (9 << 60) | root_ppn`（Sv48x4，MODE=9）；
- **C2**：两个 GPA 的低 36 位 vpn 完全相同、只有 `vpn[36]` 或 `vpn[37]` 不同 （即 GPA 相差 `2^48` 或 `2^49`）；
- **C3**：页表必须是**静态的**（`.pt` 段里的常数）：L2TLB 的 PTW 有自己的 TL 节点直接访问 L2，看不到 L1 DCache 里的脏行，运行期写出来的页表 它读不到；
- **C4**：G-stage 叶子 PTE 必须 `U|R|W|X|A|D` 全 1（`isGpf` 要求 `U=1`， `A/D=0` 会走 update 路径报 GPF），非叶子 PTE 只能 `V=1` （`u=a=d=0`，`isNext` 的要求）；level-2 叶子（1GB 页）的 PPN 低 18 位必须为 0（`PteBundle.unaligned` 检查），所以叶基址必须 1GB 对齐。

### 原始说明

- `mstatus.MPP=S` 进 HS，然后 `hstatus.SPV=1` + `sstatus.SPP=1` 的
  `sret` 进 VS；`vsatp = Bare`（只有 G-stage 这一级翻译），
  `hgatp = (9 << 60) | root_ppn`（Sv48x4，MODE=9）；
- 两个 GPA 的低 36 位 vpn 完全相同、只有 `vpn[36]` 或 `vpn[37]` 不同
  （即 GPA 相差 `2^48` 或 `2^49`）；
- 先访问 GPA_A 把 G-stage 的 1GB 叶条目填进 L1 DTLB，再访问 GPA_B；
  两次访问之间用数据依赖串起来（`LDG` 宏：第二笔 load 的地址里加了
  由第一笔 load 结果算出的 `t6`，恒为 0），保证条目填充先完成；
- 页表必须是**静态的**（`.pt` 段里的常数）：L2TLB 的 PTW 有自己的
  TL 节点直接访问 L2，看不到 L1 DCache 里的脏行，运行期写出来的页表
  它读不到；
- G-stage 叶子 PTE 必须 `U|R|W|X|A|D` 全 1（`isGpf` 要求 `U=1`，
  `A/D=0` 会走 update 路径报 GPF），非叶子 PTE 只能 `V=1`
  （`u=a=d=0`，`isNext` 的要求）；level-2 叶子（1GB 页）的 PPN
  低 18 位必须为 0（`PteBundle.unaligned` 检查），所以叶基址必须
  1GB 对齐。

## 测试程序

`pr3502_repro.S` 流程：

1. M 模式：打印 `IN_M`，配 PMP（入口 0 TOR 覆盖 `[0, 2^56)`，RWX），
   `medeleg` 把 page fault（12/13/15）委托给 S；`mstatus.MPP=S`，
   `mepc=hs_entry`，`mret`；
2. HS 模式：打印 `IN_HS`，用物理地址预填各页模式值（叶子是 1GB 页，
   预填地址 = 叶基址 + GPA 的低 30 位）；`fence` 后把页表内容逐项
   打印（`ROOT0/ROOT200/ROOT400/T1_2/T1_102/T2_2/T4_2`），再写
   `hgatp`、打印 `HGATP`/`VSATP`；`hstatus.SPV=1`、`sstatus.SPP=1`、
   清 `sstatus.SIE`，`sepc=vs_entry`，`sret`；
3. VS 模式：打印 `IN_VS`，`stvec=vs_trap`，然后按组访问：

| 组 | 内容 | 架构期望 |
|---|---|---|
| 1（触发） | 先读 `GPA5=0x80140000`，再读 `GPA6=0x1_0000_8014_0000`（只差 `vpn[36]`） | `P5`、`P6` |
| 2（触发） | 先读 `GPA1=0x80100000`，再读 `GPA2=0x1_0000_8010_0000`（只差 `vpn[36]`） | `P1`、`P2` |
| 3（触发） | `GPA1` 条目已在，再读 `GPA4=0x2_0000_8010_0000`（只差 `vpn[37]`） | `P1`、`P4` |
| 4（对照） | `GPA1` 条目已在，再读 `GPA3=0x40_8010_0000`（差在 `vpn[26]`，改前也比） | `P1`、`P3` |

   其中 `P1..P6 = 0x1111…` 到 `0x6666…` 六个不同的 64 位模式值，
   每组两个 GPA 的物理页各自预填自己的模式值；
4. 依次打印 8 个读数（`G1_GPA5 … G4_GPA3`），再 `BADCNT` + `PASS pr3502`
   / `BUG pr3502`，`halt`。

关键编码（`pr3502_repro.disasm.txt`）：

```
800002b2: 0003b903   ld  s2,0(t2)     # GPA5 = 0x80140000
800002d4: 0003b983   ld  s3,0(t2)     # GPA6 = 0x1000080140000（只差 vpn[36]）
800002f6: 0003ba03   ld  s4,0(t2)     # GPA1 = 0x80100000
8000031a: 0003ba83   ld  s5,0(t2)     # GPA2 = 0x1000080100000（只差 vpn[36]）
8000033c: 0003bb03   ld  s6,0(t2)     # GPA1（条目已在）
80000360: 0003bb83   ld  s7,0(t2)     # GPA4 = 0x2000080100000（只差 vpn[37]）
80000382: 0003bc03   ld  s8,0(t2)     # GPA1（条目已在）
800003a6: 0003bc83   ld  s9,0(t2)     # GPA3 = 0x4080100000（对照，差在 vpn[26]）
```

## 复现结果

同一份 bin（`pr3502_repro.bin`）、同样参数 `--no-diff -C 300000`；
两侧引导读数一致：`ROOT0 0x20005001`、`ROOT200 0x20005401`、
`ROOT400 0x20005801`、`T1_2 0x200000ff`、`T1_102 0x400000ff`、
`T2_2 0x300000ff`、`T4_2 0x600000ff`、`HGATP 0x9000000000080010`、
`VSATP 0x0`。

| 组 | 改前 emu（`d4078d6e`） | 改后 emu（`3adbf906`） |
|---|---|---|
| `G1_GPA5` / `G1_GPA6` | `0x5555…` / **`0x5555…`（错，应为 P6）** | `0x5555…` / `0x6666…` |
| `G2_GPA1` / `G2_GPA2` | `0x1111…` / **`0x1111…`（错，应为 P2）** | `0x1111…` / `0x2222…` |
| `G3_GPA1` / `G3_GPA4` | `0x1111…` / **`0x1111…`（错，应为 P4）** | `0x1111…` / `0x4444…` |
| `G4_GPA1` / `G4_GPA3`（对照） | `0x1111…` / `0x3333…`（正确） | `0x1111…` / `0x3333…`（一致） |
| 汇总 | **`BADCNT 3`，`BUG pr3502`** | `BADCNT 0`，`PASS pr3502` |

两版都正常结束：`HIT GOOD TRAP at pc = 0x80000718`。改前
`instrCnt 3,718 / cycleCnt 27,685`，改后 `3,710 / 27,779`。

稳定性：改前 emu 连跑 3 次全部 `BADCNT 3` / `BUG pr3502`；改后 emu
连跑 3 次全部 `BADCNT 0` / `PASS pr3502`。

要点：

- 三组触发例在改前**全部**读到了**第一次访问**那页的数据
  （`G1_GPA6`→P5、`G2_GPA2`→P1、`G3_GPA4`→P1），而每组的第一个
  读数（`GPA5`/`GPA1`，即填条目那一笔）两版一致——说明条目本身
  填得没错，错的是第二次访问的命中判断；
- 对照组 `G4_GPA3` 与 `GPA1` 的 vpn 差在 `vpn[26]`（这一位改前也
  参与比较），两版都读回 `P3`，说明所有访问都确实经过了 G-stage
  翻译、页表内容自洽；
- `vpn[36]`（GPA 差 `2^48`，G1/G2）和 `vpn[37]`（差 `2^49`，G3）
  两个方向都能触发，与“`tag[34:33]` 两位都没比”的结论一致。

## 波形证据

本 PR 的证据是**程序侧读数**：同一份 bin 上改前三个触发组的第二笔
读数是第一个物理页的内容，改后是各自物理页的内容；对照组两版一致。
未保留 VCD。

## 结论

**`reproduced`**：

- 改前 emu `d4078d6e` 就是修复提交 `98451f8ca4` 的直接父提交；同一
  份 bin 上 VS 模式（`vsatp=Bare`、`hgatp=Sv48x4`）先读 `GPA_A`、
  再读只差 `GPA[49:48]` 的 `GPA_B`，改前 `GPA_B` 读到 `GPA_A` 物理页
  的数据（3 组全错），`BADCNT 3`，打印 `BUG pr3502`；
- 改后 emu `3adbf906` 只比修复提交多 3 个与本通路无关的提交
  （#3500 脚本、#3498 VLSU、#3504 pbmt=0 时行为不变），同一份 bin
  的 3 个触发组与 2 个对照读数全部正确，`PASS pr3502`；
- 对照组（vpn 差在 `vpn[26]`）两版一致，说明差异恰好来自
  `tag_matchs(Level)` 的比较位数从 9 位（`tag[32:24]` vs
  `vpn[35:27]`）变成 11 位（`tag[34:24]` vs `vpn[37:27]`）。

## 备注

- **为什么用 GP/V 模式而不是直接 S 模式**：见“缺陷”一节末尾——
  `vpn[37:36]` 只有在两阶段翻译的 GPA 上才能合法取不同值；
  在 `onlyStage2` 下 L1 DTLB 条目只填 G-stage 的那一份（tag 就是
  GPA 的 `vpn[37:3]`），所以程序结构最简；
- **为什么 GPA 取 `0x80100` 和 `0x80140` 两套**：G1 和 G2/G3 用不同的
  低 36 位 vpn，避免“G2 的第一笔其实命中了 G1 填的条目”这类混淆；
  实际运行中每组的第一笔都是该组的冷访问（G1 在 G2 之前执行）；
- **为什么对照组选 `vpn[26]`**：`vpn[26]` 落在 `tag_matchs(2)` 的
  9 位里，改前改后都比；它能证明“只要差在会比的位置上就正确 miss”，
  把缺陷范围限定在最高两位；
- **页表为什么要静态**：同前面几份 MMU/CSR 类 PR 的经验——L2TLB 的
  PTW 走自己的 TL 通道直接读 L2，L1 DCache 里未写回的页表行它看不到，
  运行期 `sd` 出来的页表会让 PTW 读到全 0 的 PTE；
- **1GB 叶子的页内偏移**：GPA3 落在 `0x100000000` 这个 1GB 叶里，
  叶内偏移是 `GPA3 & 0x3fffffff = 0x100000`，所以预填地址是
  `0x100100000`；一开始按叶基址 0x100000000 预填，两版都读 0，
  排查后确认是预填地址漏了页内偏移，与缺陷无关；
- **emu 内部断言**：调试别的访问组合时遇到过
  `TemporalPrefetch.scala:262 assert((record_data_in >> 6)(35,30) === 0)`
  （TP 记录的地址必须小于 2^36）和
  `TLBStorage.scala` 的 “duplicate with existing entries” XSError
  （它用到的 `wbhit` 就是这个缺陷函数）。本程序把所有访问的物理
  地址都控制在 2^36 以下（GPA3 的叶基址取 4GB 而不是 5GB），两版
  都能跑完并 `HIT GOOD TRAP`；

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-d4078d6edbfb4611ba58c8b0d1d8236c9115dbfc` | `ABORT` | `     s3 different at pc = 0x00800002bc, right= 0x6666666666666666, wrong = 0x5555555555555555` |
| 对照版 `emu-3adbf90601a6660c0cc6011da10967d5843e3a06` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000718` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3502_repro.baseline.difftest.log`，对照版见
`log/pr3502_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
