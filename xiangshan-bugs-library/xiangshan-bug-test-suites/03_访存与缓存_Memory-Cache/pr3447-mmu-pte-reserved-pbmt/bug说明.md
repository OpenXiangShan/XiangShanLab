# #3447 MMU, RVH: stage-1 页表遍历不检查 PTE 的 reserved / PBMT / N——非法 PTE 被当合法映射接受，page fault 漏报

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`5ec7c9214c4a96bc2a2608cbe74dd6a64d24004f`（2024-08-30 17:05:48，
  “fix(MMU, RVH): add the check of reserverd, n & pbmt of pte (#3447)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3447
- 改动：1 个文件，+6/−2
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`（`PteBundle.isPf`）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-8c57174eee702a858d5291c93f8ae2dae2755096`
  （RTL `8c57174e`，manifest 序号 35 的 bug 版本；它同时是修复提交的
  **直接父提交**，`git log -1 --format=%P 5ec7c921` = `8c57174eee…`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-c1a1e23225dea97ffa481ce024f9636dcb8fd682`
  （RTL `c1a1e232`，2024-08-30 19:12，“fix(HPTW): addr & s_pmp_check should be
  valid on same cycle (#3449)”；它是修复提交之后**紧邻的下一个提交**，
  见“备注”）
- 测试程序：`pr3447_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3447_repro.baseline.log`（改前）、`pr3447_repro.fixed.log`
  （改后；保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`mmu` / `rvh` / `pte`（stage-1 页错误判定，架构可观测）

## 缺陷（来自 diff）

Sv39 的 PTE 位域：

```
63=N | 62:61=PBMT | 60:54=reserved | 53:46=ppn_high | 45:10=ppn | 9:8=RSW |
7=D | 6=A | 5=G | 4=U | 3=X | 2=W | 1=R | 0=V
```

规范要求：非 Svnapot 的 PTE 的 N 位必须为 0；PBMT 编码 3 是保留值
（Svpbmt）；reserved 位必须为 0；**非叶**（指针）PTE 不允许带 N/PBMT。
违反任何一条都必须在 stage-1 遍历时报 page fault。改前的 `isPf` 只看
V/R/W/U/A/D：

```scala
// 改前 8c57174e，MMUBundle.scala PteBundle.isPf
def isPf(level: UInt) = {
  val pf = WireInit(false.B)
  when (isNext()) {
    pf := (perm.u || perm.a || perm.d )          // 非叶：不看 n / pbmt
  }.elsewhen (!perm.v || (!perm.r && perm.w)) {
    pf := true.B
  }.otherwise{
    pf := unaligned(level)                       // 叶：不看 reserved / pbmt=3
  }
  pf
}

// 改后 5ec7c921，+6/−2
def isPf(level: UInt) = {
  val pf = WireInit(false.B)
  when (reserved =/= 0.U){ pf := true.B }        // 新增：保留位非零
  .elsewhen(pbmt === 3.U){ pf := true.B }        // 新增：PBMT 保留编码
  .elsewhen (isNext()) {
    pf := (perm.u || perm.a || perm.d || n =/= 0.U || pbmt =/= 0.U)  // 新增 n/pbmt
  }.elsewhen (!perm.v || (!perm.r && perm.w)) {
    pf := true.B
  }.otherwise{
    pf := unaligned(level)
  }
  pf
}
```

`isPf` 不是随便一个旁路逻辑，而是 **stage-1 遍历唯一的页错误判据**：

- `PageTableWalker.scala:133`：`val pageFault = pte.isPf(level)`（遍历器
  每一级读完 PTE 后用它的返回值决定发不发 `pf`）；
- `L2TLB.scala:561`：`contiguous_pte_to_merge_ptwResp` 里
  `ptw_resp.pf := … && (pte_in.isPf(0.U) || !pte_in.isLeaf())`，紧接着
  `ptw_resp.v := !ptw_resp.pf`——所以改后 pf 的 PTE 回给 TLB 时 `v=0`；
- `PageTableCache.scala:678/708/737/823/834`：PTW cache refill 的合法性
  判断同样用 `isPf`；`MMUBundle.scala:920` 的 `ps.vs(i) := !pte.isPf(...)`
  也用它。

改前三条漏检分别对应三个可直接观测的后果：

| 非法 PTE | 规范 | 改前 | 改后 |
|----------|------|------|------|
| 叶 PTE，reserved bit60 = 1 | page fault | 翻译成功，load 正常返回 | `pf=1`，load page fault |
| 叶 PTE，PBMT = 3（保留编码） | page fault | 翻译成功 | `pf=1`，load page fault |
| 非叶 PTE，N ≠ 0 或 PBMT ≠ 0 | page fault | 当合法指针页继续走下一级 | `pf=1`，load page fault |

manifest 里该行的判据写作：`PTE reserved bits != 0 ∨ PTE.pbmt=3 ∨ PTE.N
illegal (A) ⇒ no page fault raised ⇒ illegal PTE used for translation`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：S 模式、`satp` = Sv39（MODE=8，根 PPN = 0x80010）；
- **C2**：`medeleg = mideleg = 0`：S 模式的 page fault 全部升级到 M，便于在 M 侧 读 `mcause/mtval`；
- **C3**：PMP 全开（`pmpcfg0 = 0x1f`、`pmpaddr0 = -1`）；
- **C4**：三个非法 PTE 各占一个独立的 64 B 扇区，且扇区内其余项全无效（冷页）， 保证每次 load 都真的走一遍 PTW 而不是撞上 L1TLB/PTW cache 的旧项；

以下条目是对照/排除项，不参与 Trigger：

- 第四个（对照）PTE 是普通 `0xCF` 叶，两版都必须翻译成功。

### 原始说明

- S 模式、`satp` = Sv39（MODE=8，根 PPN = 0x80010）；
- `medeleg = mideleg = 0`：S 模式的 page fault 全部升级到 M，便于在 M 侧
  读 `mcause/mtval`；
- PMP 全开（`pmpcfg0 = 0x1f`、`pmpaddr0 = -1`）；
- 三个非法 PTE 各占一个独立的 64 B 扇区，且扇区内其余项全无效（冷页），
  保证每次 load 都真的走一遍 PTW 而不是撞上 L1TLB/PTW cache 的旧项；
- 第四个（对照）PTE 是普通 `0xCF` 叶，两版都必须翻译成功。

## 测试程序

`pr3447_repro.S`：M 模式搭好 satp/PMP/mtvec，`enter_s` 经 mret 进 S 模式；
S 模式按 `phase` 变量分四段，每段发一次 `ld`，成功后把 `phase` 加一；
ppage fault 时 `trap_m` 把 `{mcause, mtval}` 记到 `rec[phase]`，再按
phase 分派回 `s_after_a/b/c` 继续；最后 `ecall`（cause 0x09）回 M 报告。

| 阶段 | VA | 页表项 | 内容 | 期望（改后 / 改前） |
|------|----|--------|------|---------------------|
| A | `0x40040000` | `L0t[0x40]` | `0x10000000200080cf`：叶 + reserved bit60 | cause 0x0d / load 成功 |
| B | `0x40048000` | `L0t[0x48]` | `0x60000000200120cf`：叶 + PBMT=3 | cause 0x0d / load 成功 |
| C | `0x60000000` | `L1t[0x100]` | `0x2000000020005401`：非叶 + PBMT=1 | cause 0x0d / load 成功 |
| D | `0x400c0000` | `L0t[0xc0]` | `0x200300cf`：普通叶 | load 成功，随后 ecall（0x09） |

页表布局（`.pt` 段固定在 0x80010000）：

```
root @0x80010000: [1] -> L1t(0x80013)   [2] -> L1c(0x80011)   （其余全 0）
L1c  @0x80011000: [0] -> L0c(0x80012)
L0c  @0x80012000: VA 0x80000000-0x801fffff 全部 identity 0xCF（代码/数据/页表）
L1t  @0x80013000: [0] -> L0t(0x80014)；[0x100] = 非叶 + PBMT=1 -> L0b(0x80015)
L0t  @0x80014000: [0x40]=A  [0x48]=B  [0xc0]=D（各独占 64B 扇区，其余 0）
L0b  @0x80015000: [0] -> PA 0x80060000（普通叶）
```

S 模式代码映射在 VA 0x80000...：root[2]→L1c[0]→L0c 的 identity 映射。
PTE 的地址（VA_C 等）经 L1t[0]→L0t 走 A/B/D 的扇区。

程序末尾 7 条检查：A/B/C 的 cause（0x0d）与 stval（各自 VA）共 6 条，加
D 的 cause（0x09）；不满足条数 > 0 就打印 `BUG pr3447 fails=<n>`。

## 复现结果

| 项目 | 改前 (8c57174e) | 改后 (c1a1e232) |
|------|-----------------|-----------------|
| A | `cause=0x0` `stval=0x0` | `cause=0xd` `stval=0x40040000` |
| B | `cause=0x0` `stval=0x0` | `cause=0xd` `stval=0x40048000` |
| C | `cause=0x0` `stval=0x0` | `cause=0xd` `stval=0x60000000` |
| D（对照） | `cause=0x9` | `cause=0x9` |
| 程序判定 | `BUG pr3447 fails=6` | `PASS pr3447` |
| 结束状态 | HIT GOOD TRAP @ `0x80000474` | HIT GOOD TRAP @ `0x80000474` |
| instrCnt | 1,932 | 1,962 |
| cycleCnt / IPC | 18,642 / 0.103637 | 18,862 / 0.104019 |
| PERF 计数器条数 | 30,157 | 30,157 |

改前 A/B/C 的 load 全部成功返回（`rec` 里 cause/stval 都是 0），只有 D 之后
的 ecall 触发一次 trap，所以 6 条 stage-1 检查全不满足；改后每个非法 PTE
各触发一次 cause 0x0d、`mtval` 恰为各自 VA，D 的对照 load 仍然成功，
7 条检查全过。

改后多 220 个周期、多 30 条指令，来自三次 page fault 的 trap 往返
（trap_m 记录 → enter_s → sret 重入）与 BUG/PASS 两条报告路径的字符数差异。

## 波形证据


（`#` 后面的数字就是 emu 周期号。VCD 分析完已删除。）

**1) PTW cache 的 refill 数据流两版逐位相同**——证明两个 emu 看到的是同一批
PTE，差别只在 `isPf` 的判定。关注
`memBlock/ptw/ptw/cache/io_refill_bits_{level,req_info_dup_0_vpn,sel_pte_dup_0}`：

| 周期 | level | refill vpn | `sel_pte` | 对应 |
|------|-------|------------|-----------|------|
| 9691 | 0 | `0x40040` | `0x10000000200080cf` | A：叶 + reserved bit60 |
| 9693 | 0 | `0x40048` | `0x60000000200120cf` | B：叶 + PBMT=3 |
| 9697 | 1 | `0x60000` | `0x2000000020005401` | C：非叶 + PBMT=1 |
| 9701 | 0 | `0x400c0` | `0x200300cf` | D：普通叶 0xCF |

改前/改后这四个时刻、四个值完全一致。

**2) PTW 遍历器的响应 `pf`**：

| 周期 | 信号 | 改前 | 改后 |
|------|------|------|------|
| 9697 | `ptw/ptw/ptw/io_resp_bits_resp_entry_0_pf` | 保持 0 | 0 → 1 |
| 9697 | `ptw/ptw/ptw/ptw_resp_1_pf` | 保持 0 | 0 → 1 |

（改后窗口起点 9700 时 `io_resp_bits_resp_entry_0_pf` 已为 1；改前整段为 0。）

**3) L1 DTLB 给 load 的 PTW 响应**（`memBlock/dtlb_ld_tlb_ld/`，
`entry_tag = VPN >> 3`）：

| 周期 | 请求 | 关键位 | 改前 `s1_pf` | 改后 `s1_pf` |
|------|------|--------|--------------|--------------|
| 9693 | A，tag `0x8008` | 叶，reserved | 0（`entry_v=1`） | 1（`entry_v=0`） |
| 9695 | B，tag `0x8009` | `entry_pbmt=3` | 0 | 1 |
| 9699 / 9757 | C，tag `0xc000` | `entry_level=1`、`entry_pbmt=1` | 0（改前首次 C 响应在 9757） | 1 |
| 9703 | D，tag `0x8018` | 普通叶 | 0（`entry_v=1`） | 0（`entry_v=1`） |

改后 `io_ptw_resp_bits_s1_pf` 从 9693 一直保持 1 到 9702（覆盖 A/B/C 三个
响应），9703 的 D 响应把它拉回 0；改前从 9565 起整段都是 0。`entry_v`
在改后为 0 正对应 `L2TLB.scala:563` 的 `ptw_resp.v := !ptw_resp.pf`。

（改前 9693/9695/9703 是四个 load 的**投机首轮**响应，9715/9717/9725 是
重新执行时的第二轮；改后 A 的 fault 在 9706 先落地，年轻人指令被冲掉，
所以只看到首轮这一组。）

**4) M 模式 trap（`csrMod/mcause`、`mtval`、`io_fromRob_trap_bits_pc`）**：

| 周期 | pc | mcause | mtval | 版本 |
|------|----|--------|-------|------|
| 9706 | `0x800000d2`（A 的 `ld`） | 0x0d | `0x40040000` | 改后 |
| 9889 | `0x800000e8`（B 的 `ld`） | 0x0d | `0x40048000` | 改后 |
| 10090 | `0x800000fe`（C 的 `ld`） | 0x0d | `0x60000000` | 改后 |
| 10288 | `0x80000126`（`ecall`） | 0x09 | 0 | 改后 |
| 9840 | `0x80000126`（`ecall`） | 0x09 | 0 | 改前（没有 0x0d） |

（`mepc` 寄存器里存的是 `pc >> 1`，例如 A 的 trap 时
`mepc/trapToM_mepc_bits_epc = 0x40000069 = 0x800000d2 >> 1`；上表的 pc 取自
`io_fromRob_trap_bits_pc`。）

## 结论

`reproduced`。同一个 bin：

- 改前 `8c57174e`：三个非法 PTE 都被当合法翻译接受（PTW 响应 `pf=0`、
  `entry_v=1`），A/B/C 的 load 全部成功，只有 D 后的 ecall 触发 trap，
  程序打印 `BUG pr3447 fails=6`；
- 改后 `c1a1e232`：PTW 对同样四个 PTE 中的 A/B/C 给出 `pf=1`，DTLB 响应
  `s1_pf=1`、`entry_v=0`，A/B/C 各触发一次 load page fault
  （cause 0x0d，`mtval` = 各自 VA），D 的对照 load 不受影响，程序打印
  `PASS pr3447`。

两版都正常走到 `HIT GOOD TRAP @ 0x80000474`。

## 备注（测试设计上的诚实说明）

- **emu 选择**：bug 版 `8c57174e` 就是修复提交的父提交；改后使用紧邻的
  `c1a1e232`（#3449）。#3449 只改 HPTW（`PageTableWalker.scala` 里
  `s_pmp_check` 与 addr 的对齐），不碰 `isPf`/stage-1 路径，本程序
  （只在 S 模式、`hgatp=0`）不会经过它。
- **只覆盖 stage-1**：本 PR 只改了 `isPf`；HPTW 的 stage-2 判据是另一个
  函数 `isGpf`（`MMUBundle.scala:711`），本 PR 没动，所以程序只做
  satp=Sv39 的 S 模式访存，不测 VS/两阶段。
- **PTW cache refill 信号两版相同**：`io_refill_*` 是遍历器发给 cache 的
  refill 请求；cache 内部对 l1/l2 层的写使能还会再用 `isPf`
  （`PageTableCache.scala:678/708/737`）过滤，本文没有逐位核对内部阵列写
  使能，只以“两版同一时刻、同一 PTE 数据进入判定”作为同输入的证据。
- **投机执行**：四个 load 在 S 模式直线代码里会一起被取指/执行，PTW 可以
  先服务后面的请求；9700 前后的一组响应是投机首轮，trap 之后的重新执行
  命中 PTW cache，所以 9889/10090 的 trap 比对应 walk 晚很多个周期。
  这不影响判定：每个 trap 的 `mtval` 与程序里的 VA 一一对应。
- **`mtval` 的取值**：page fault 升级到 M 时，`mtval` 是出错的 **VA**
  （不是 GPA），所以 A/B/C 的 `stval` 检查用 `0x40040000/0x40048000/
  0x60000000`。D 的对照 PTE 物理页 0x800c0000 在 8 GiB 仿真 RAM 内。
- **日志不是逐字节一致**：两个 emu 构建的 `[PERF ]` 打印顺序/数值不同，
  文本不能 `cmp`；本文数值按“名字 + 数值”逐条比对（各 30,157 条）。
- **波形已删除**：`/tmp/w3447_wide.vcd`（约 476 MB）、`/tmp/w3447_b.vcd`
  （约 321 MB）、`/tmp/w3447_base.vcd`（约 308 MB）分析完已按约定删除；
  上表数据可用上面的命令重新抓取。VCD 变量 ID 每个二进制各自分配，
  跨二进制比较要按完整 scope 路径重新建索引。
- **复跑方法**：见 `复现说明.md`。
