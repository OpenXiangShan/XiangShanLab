# #3442 MMU, RVH: guest-page fault 报 gpaddr 时页内偏移用错——s1 响应是 fake pte 时 mtval2（htval）把 VA 的页内偏移当成了隐式 PTE 读的低位

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`ad8d4021d9297793156e26769f14f3fec4bd68c7`（2024-08-29 21:14:34，
  “fix(MMU, RVH): correct the gpaddr computation in TLB (#3442)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3442
- 改动：3 个文件，+50/−12
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala`（+42/−6）：TLBRead 的
    gpaddr 生成（新增 `level/isLeaf/isFakePte` 随响应传递、`vpn_idx`、
    `gpaddr_offset`、`getVpnn`），以及 ptw bypass 里对应的寄存器
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`（+10/−1）：
    `PtwSectorResp` 新增 `isLeaf()`/`isFakePte()`；`PtwMergeResp` 的
    `ptw_resp.v` 从 `!pf` 改为 `resp_pte.perm.v`
  - `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`（+4/−4）：
    `fake_pte.perm.v := false.B`，`gpf_level` 的 Sv39 初值 2→0 与扣减规则
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-250c01cd0587985d4c48e6e43eae8fec128a6209`
  （RTL `250c01cd`，manifest 序号 34；它是修复提交的**直接父提交**，
  `git log -1 --format=%P ad8d4021` = `250c01cd05…`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-e3ed843c893c828b23ee7fcd704c86ba858798b6`
  （RTL `e3ed843c`，2024-08-30 13:51，“Remove \`RVA23\` prefix and enable CMO
  by default (#3431)”；修复之后**最早可用**的 emu，距修复 5 个提交，
  扰动分析见“备注”）
- 测试程序：`pr3442_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3442_repro.baseline.log`（改前）、`pr3442_repro.fixed.log`
  （改后；保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`mmu` / `rvh` / `tlb`（gpf 的 htval 计算，架构可观测）

## 缺陷（来自 diff）

RISC-V 规定：发生 guest-page fault 时，`htval`（M 模式回填到 `mtval2`，
CSR 0x34b）= **出错的那次 guest 物理访问地址 >> 2**。如果出错的是 stage-1
页表遍历中的一次**隐式 PTE 读**，这个 GPA 是 PTE 自己的地址
= `(表页基址 << 12) | (VPN[level] << 3)`，页内偏移是“第几个 PTE × 8”，
不是被访问 VA 的 `vaddr[11:0]`。

改前 TLB 不管 s1 响应是什么形状，都拿 VA 的页内偏移去拼：

```scala
// 改前 250c01cd，TLB.scala TLBRead
gvpn(d) := Mux(hasGpf(i), Mux(p_hit, p_gvpn, need_gpa_gvpn), 0.U)
...
val gpaddr = Cat(gvpn(d), get_off(req_out(i).vaddr))   // ← 永远取 VA[11:0]

// 改后 ad8d4021
gvpn(d) := Mux(p_hit, p_gvpn, resp_gpa_gvpn)
level(d)     := Mux(p_hit, p_s1_level,     resp_s1_level)
isLeaf(d)    := Mux(p_hit, p_s1_isLeaf,    resp_s1_isLeaf)
isFakePte(d) := Mux(p_hit, p_s1_isFakePte, resp_s1_isFakePte)
val vpn_idx = Mux1H(Seq(
  (isFakePte(d) && vsatp.mode === Sv39) -> 2.U,
  (isFakePte(d) && vsatp.mode === Sv48) -> 3.U,
  (!isFakePte(d)) -> (level(d) - 1.U)))
val gpaddr_offset = Mux(isLeaf(d), get_off(req_out(i).vaddr),
                        Cat(getVpnn(get_pn(req_out(i).vaddr), vpn_idx), 0.U(3.W)))
val gpaddr = Cat(gvpn(d), gpaddr_offset)
```

要让这条修复有意义，L1TLB 还必须知道“这次 s1 响应根本不是一条 VS PTE”——
即 PTW 在翻译 VS 页表页时就 gpf 了、一个 VS PTE 都没读到，回的是 fake
pte。改前这个信息是丢掉的：

```scala
// PageTableWalker.scala
- val fake_pte = 0.U.asTypeOf(new PteBundle())
- fake_pte.perm.v := true.B
+ fake_pte.perm.v := false.B          // tell L1TLB this is fake pte
// Sv39 的 gpf_level 初值
- gpf_level := 2.U
+ gpf_level := 0.U
// 每条 VS PTE 读回后
- gpf_level := Mux(!pte_valid && !(l3Hit || l2Hit), gpf_level, gpf_level - 1.U)
+ gpf_level := Mux(mode === Sv39 && !pte_valid && !(l3Hit || l2Hit),
+                  gpf_level - 2.U, gpf_level - 1.U)
// MMUBundle.scala，PtwMergeResp
- ptw_resp.v := !pf
+ ptw_resp.v := resp_pte.perm.v
// PtwSectorResp 新增
+ def isLeaf()    = (entry.perm.r || entry.perm.x || entry.perm.w) && entry.v
+ def isFakePte() = !pf && !entry.v
```

`gpf_level` 现在表示“**最后一条成功读回的 VS PTE 的 level**，0 = 一条都没读到
（fake）”；fake pte 的 `gvpn` 由 `PtwSectorResp.genPPN` 按 level 拼出，
level=2 时它把 `vpn[17:0]` 塞进 PPN 低位、把真正的表基址（satp.ppn）丢掉，
于是 gpaddr 连基址都错。两层错误叠在一起：

| | 改前 (250c01cd) | 改后 (ad8d4021) |
|---|---|---|
| s1 响应的 `level` | 2（fake pte 的 gpf_level 初值） | 0 |
| `gvpn`（基址<<12） | `genPPN(level=2)` = `vpn[17:0]` = **0x3** | `genPPN(level=0)` = `satp.ppn` = **0x30000** |
| 页内偏移 | `vaddr[11:0]` | `VPN[2] << 3` |
| `gpaddr`（VA 0x40003000 时） | 0x00003000 | 0x30000008 |
| `mtval2` = gpaddr>>2 | **0xC00** | **0xC000002** |

（`genPPN` 用的是 sector 编码：`entry.ppn` 存的是 `ppn >> 3`。fake pte 的
ppn = satp.ppn = 0x30000，所以 entry.ppn = 0x6000；level 0 分支
`Cat(entry.ppn, ppn_low(vpn[2:0]))` 拼回 0x6000<<3 = 0x30000。level 2 分支
`Cat(entry.ppn[高], vpn[17:0])` 在 entry.ppn=0x6000 时高段全 0，只剩
VPN[1:0]=3。）

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：进入 VS 模式（`hgatp` 有效、`vsatp` 有效）；
- **C2**：`vsatp.ppn << 12` 这块 VS 根页表的 GPA 在 G-stage 里**没有映射**；
- **C3**：VS 模式的第一条取指 → PTW 为取 VS 根 PTE 发起 G-stage 翻译 → HPTW 在 第一级就 invalid → `guestFault`，`pte_valid=0` → PTW 返回 fake pte。

### 原始说明

需要一次 **stage-1 页表遍历在第一次隐式 PTE 读上就 gpf**（s1 响应是 fake
pte），且是**取指**触发的（这样才能走 itlb 的 TLBRead 旁路，见备注）：

1. 进入 VS 模式（`hgatp` 有效、`vsatp` 有效）；
2. `vsatp.ppn << 12` 这块 VS 根页表的 GPA 在 G-stage 里**没有映射**；
3. VS 模式的第一条取指 → PTW 为取 VS 根 PTE 发起 G-stage 翻译 → HPTW 在
   第一级就 invalid → `guestFault`，`pte_valid=0` → PTW 返回 fake pte。

改前改后都会在同一个 VA、同一条取指上 trap（`mcause=0x14`，instruction
guest-page fault）；差异只在 `mtval2`（以及它背后的 gvpn/offset）。

## 测试程序

`pr3442_repro.S`：全部 trap 回 M（`medeleg = mideleg = 0`），三段共用一套
静态页表（`.pt` 段固定在 0x80010000）：

- **stage-1**（vsatp，Sv39，根 0x80010000）：0x80000000–0x801FFFFF 内 4K
  叶 identity，flags `0xCF`（V|R|W|X|A|D，U=0，VS 是 S 态）；只有
  `vs_l0[0x15]` 指向 GPA 0x80040000（G-stage 未映射），给 phase B 用。
- **G-stage**（hgatp，Sv39x4，根 0x80018000）：只映射 GPA
  0x80000000–0x801FFFFF（`g_l1[0] -> g_l0`），`g_l0[0x40]`（GPA
  0x80040000）置 0；其余 GPA 在 `g_root` 就没有映射。

| 阶段 | 位置 | 动作 | 期望 |
|------|------|------|------|
| A | VA 0x40003000（VPN2=1,VPN1=0,VPN0=3,off=0） | `mmu_setup(hgatp=0x80018, vsatp=0x30000)` 后进 VS，第一条取指就要读 VS 根 PTE（GPA 0x30000008），G-stage 在该 GPA 未映射 | IGPF（cause 0x14）：mepc=mtval=0x40003000；**mtval2 改前 0xC00 / 改后 0xC000002** |
| B | VA 0x80015000 | `vsatp` 换回 0x80010（G-stage 已映射），VS 代码在 0x80013008 执行 `ld t1,0(t0)`，stage-1 叶 PTE 指向 GPA 0x80040000，G-stage 叶 invalid | LGPF（cause 0x15）：mepc=0x80013008、mtval=0x80015000；**两版 mtval2 都是 0x20010000**（s1 是真叶，offset 就该用 VA[11:0]） |
| C | VA 0x80013040 | VS 模式 `ecall` | cause 0x0a，mtval/mtval2 = 0（两版相同） |

M 侧 `trap_m` 记录 `mcause/mepc/mtval/mtval2`，phase A 的 trap 里搭好
phase B 的页表再进 VS，phase B 的 trap 里进 phase C，最后统一打印并判定
（9 条检查：A 的 4 项、B 的 3 项、C 的 2 项）。

## 复现结果

| 项目 | 改前 (250c01cd) | 改后 (e3ed843c) |
|------|-----------------|-----------------|
| A mcause | `0x14` | `0x14` |
| A mepc / mtval | `0x40003000` / `0x40003000` | `0x40003000` / `0x40003000` |
| **A mtval2** | **`0x0000000000000c00`** | **`0x000000000c000002`** |
| B mcause | `0x15` | `0x15` |
| B mepc / mtval | `0x80013008` / `0x80015000` | `0x80013008` / `0x80015000` |
| B mtval2 | `0x20010000` | `0x20010000` |
| C mcause / mtval2 | `0x0a` / `0` | `0x0a` / `0` |
| 判定 | `BUG pr3442 fails=1` | `PASS pr3442` |
| 结束状态 | HIT GOOD TRAP @ `0x80000458` | HIT GOOD TRAP @ `0x80000458` |
| instrCnt / cycleCnt / IPC | 2,265 / 21,197 / 0.106855 | 2,215 / 20,917 / 0.105895 |

只有 A 的 mtval2 不同，且差的正是这个 PR 的语义：规范值
`0x30000008 >> 2 = 0xC000002` 等于“VS 根页表基址 0x30000000 + 第 1 个
PTE × 8”；改前给的 0xC00 对应 GPA 0x3000，是一个既不是 VA 也不是 PTE 地址
的垃圾值。B 证明修复没有误伤叶 PTE 路径：s1 是真叶时页内偏移本就该取
VA[11:0]，两版都算出 0x80040000>>2 = 0x20010000。C 证明装置本身正常。

两版 instrCnt 差 50 条、cycleCnt 差 280 拍，原因在**报告路径本身**：PASS
分支打印 `"\nPASS pr3442\n"`（13 字符），BUG 分支打印
`"\nBUG pr3442 fails="`（18 字符）再调 `putdec`；`puts` 每字符约 5 条指令，
5 个字符 + putdec + `mv` 约 50 条，正好是 2,265 − 2,215。trap/阶段逻辑
之前两版执行的是同一条指令流。

## 波形证据

在同一 bin 上抓了改前/改后两个 VCD（窗口 8500–8900，`#` 后即 emu 周期号）。


关注 `TOP.SimTop.l_soc.core_with_l2.core.frontend.itlb` 下的
`io_ptw_resp_valid`、`io_ptw_resp_bits_s1_entry_level`、
`io_ptw_resp_bits_s1_entry_ppn`、`readResult_p_gvpn`、
`io_requestor_0/1_resp_bits_gpaddr_0`，以及改后新增的
`readResult_p_s1_level`、`readResult_p_s1_isLeaf`、
`readResult_p_s1_isFakePte`、`readResult_isFakePte_0/1`。

| 周期 | 事件 / 信号 | 改前 250c01cd | 改后 e3ed843c |
|------|-------------|---------------|---------------|
| 8749 | `memBlock.itlbRepeater3` ptw resp valid / s1_entry_ppn / level | 1 / 0x6000 / 2 | 1 / 0x6000 / 2 |
| 8750 | `itlbRepeater2` 同一响应（ppn/level） | 0x6000 / **2** | 0x6000 / **0** |
| 8751 | `itlbRepeater1` 同上 | 0x6000 / **2** | 0x6000 / **0** |
| 8752 | `itlb.io_ptw_resp_valid` / `s1_entry_ppn` / `s1_entry_level` | 1 / 0x6000 / **2**（恒值，窗口内无变化不落盘） | 1 / 0x6000 / **0** |
| 8753 | `itlb.readResult_p_gvpn` | **0x3** | **0x30000** |
| 8753 | `itlb.io_requestor_0_resp_bits_gpaddr_0` | **0x3000** | **0x30000008** |
| 8753 | `itlb.io_requestor_1_resp_bits_gpaddr_0` | **0x3060** | **0x30000008** |
| 8753 | `readResult_isFakePte_0` / `readResult_isFakePte_1_0` | 不存在（无此信号） | **1** / **1**（8754 回 0） |
| 8753 | `readResult_p_s1_level_1/2` | 不存在 | 0（8753 由前值变为 0） |
| 8753 | `readResult_p_s1_isLeaf_*` | 不存在 | 窗口内无变化行；由 gpaddr offset=8 反推该响应 isLeaf=0 |
| 8756 | `itlb.issue_fire_fake`（fake pte 正式交付） | 1（单拍） | 1（单拍） |

要点：

- **两版到 8752 拍完全一致**：同一个请求、同一条 fake pte 响应、同一个
  `s1_entry_ppn = 0x6000`。分叉只发生在对这条响应的解读上：改前 `level=2`、
  改后 `level=0`，对应 diff 里 `gpf_level` 的初值与扣减规则。
- **改前的 gpaddr 明显带着 VA 的页内偏移**：端口 1 是同一取指行里的第二块
  （VA 0x40003060），改前 gpaddr_1 = 0x3060 = `Cat(gvpn=3, 0x060)`；端口 0
  的 VA 页内偏移是 0，所以是 0x3000。改后两端口都是 0x30000008——fake pte
  的 offset 只由 `VPN[2] << 3` 决定，与 VA 页内偏移无关，这正是修复的意图。
- **改前没有 isFakePte/isLeaf/level 这些信号**：`readResult_isFakePte_*`、
  `readResult_p_s1_level*`、`readResult_p_s1_isLeaf*` 只存在于改后 VCD，
  因为它们是这次修复新加的寄存器；`io_ptw_resp_bits_s1_entry_level` 两版都
  有，但改前的值是常量 2（窗口内无变化，VCD 不落变化行），改后在 8752 落
  了一次 `0`。
- 8756 的 `issue_fire_fake` 两版都是单拍 1：fake pte 最终都被交付给取指，
  说明差异不在“是否 fake”，只在“fake 的 gpaddr 怎么算”。

## 结论

`reproduced`（缺陷真实存在、触发路径已用波形逐拍确认、架构结果不同：
同一个 bin、同一条取指、同样的 mcause 0x14，mtval2 从 `0xC00` 变成规范值
`0xC000002`；对照 phase B 的叶 PTE 路径与 phase C 的 ecall 两版完全一致）。

## 备注（测试设计上的诚实说明）

- **这个修复只覆盖 fake pte 情形**：改后仍用
  `resp_gpa_gvpn := ptw.resp.bits.s1.genPPN(need_gpa_vpn)`，而 `genPPN` 对
  “真非叶 PTE”（有 `entry.v`、r/w/x 全 0）同样拼错基址。上游直到 2024-09-15
  的 `2ea10b447b`（#3580 “fix the bug that pf happens because s1 is nonleaf”）
  才补上 `PtwSectorResp.genGVPN`：
  `Mux(isNonLeaf, Cat(entry.ppn, ppn_low(vpn)), genPPN(vpn))`，并在 ptw
  bypass 的 `p_gvpn` 上启用。本目录的 phase A 刻意落在 fake pte 上，
  验证的就是 #3442 的主线；非叶 PTE 的 gpaddr 不在本目录下结论。
- **为什么用取指触发**：改动的两条路径分别是 `TLBRead` 的 comb gpaddr 和
  ptw bypass 寄存器（`p_s1_*`）。itlb 的端口 0/1 是非阻塞读端口
  （`Frontend.scala:110`），icache 的取指都走 `TLBRead`；端口 2 的阻塞端口
  只给 MMIO refetch 用。所以取指 gpf 必然经过被改的这段逻辑，而不会走
  `handle_block`（那里另有一套 gpaddr 生成）。
- **emu 选择**：bug 版 `250c01cd` 是修复提交的直接父提交，隔离度最好。
  修复提交本身没有 emu；改后用修复之后最早的 `e3ed843c`。两者之间夹了 5
  个提交：
  - `0163c5786e` / `a44e2ed406` / `b395248db8` Decode 向 TrapInstMod 传
    illegal inst —— 本程序不产生非法指令 trap（只有 A/B 的页错误和 C 的
    ecall）；
  - `5292223515` AtomicsUnit MMIO access fault —— 本程序不执行原子操作、
    不访问 MMIO；
  - `e3ed843c89` 去掉 `RVA23` 前缀、默认开 CMO —— PTE 的 PBMT 位全 0，
    不执行任何 CMO。
  未使用 2024-07 的 July emu。
- **为什么 stage-1 叶是 0xCF**：VS 模式是 guest 的 S 态，stage-1 叶 U=0、
  A/D=1 才能通过 `perm_check`（VS 的 S 态也要求 U=0）；A/D 置 1 是为了
  不触发 A/D 更新异常，把差异限制在 gpaddr 上。
- **日志不是逐字节一致**：两个 emu 构建的 `[PERF ]` 打印顺序可能不同，
  文本不能 `cmp`；而且由于报告路径不同（PASS vs BUG），指令数差 50 条，
  所有随时间累积的周期型计数器都必然不同，本文只按架构可观测值比较。
  两份日志各 30,156 条 `[PERF ]`、27,552 个名字。
- **波形已删除**：`/tmp/w3442_bug.vcd`、`/tmp/w3442_fix.vcd`、
  `/tmp/w3442_fix2.vcd`、`/tmp/w3442_fix3.vcd` 各约 170–220 MB，分析完已
  按约定删除；上表数据可用本节命令重新抓取（窗口 8500–8900，约 1–2 分钟/个，
  注意 VCD 变量 ID 每个二进制各自分配，跨二进制比较要按完整 scope 路径
  重新建索引）。
- **复跑方法**：见 `复现说明.md`。
