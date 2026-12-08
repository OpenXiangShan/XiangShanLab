# #3343 MMU/RVH：LLPTW 的 `llptw_stage1` 只有一份寄存器，被后来的入队覆盖后把别的请求的 stage-1 拼进 G-stage fault 响应

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`0ede9a3377a2717b328a5df7b9a198601a36b156`（2024-08-07 15:23，
  “LLPTW, RVH: fix the bug that llptw resp wrong stage1 when first s2xlate has gpf in LLPTW (#3343)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3343
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-1c6572a60e0280d38a76fba88d647f136635e60c`
  （RTL `1c6572a6`，`bugs_from_pr` 序号 8；已用 `git rev-parse 0ede9a337^` 确认它
  **就是修复提交的直接父提交**）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9d9be651a1c2d555298b680527bf4525b5fcefc1`
  （RTL `9d9be651`，2024-08-09，比修复晚 20 个提交，含修复）
- 测试程序：`pr3343_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3343_repro.baseline.log`（FAIL）、`pr3343_repro.fixed.log`（PASS）
- 类别：`mmu`（`cache/mmu/L2TLB.scala` 的 LLPTW 响应合并，功能缺陷）

## 缺陷（来自 diff）

LLPTW 是“先做 stage-1 的 L0 批量预翻译、再由 PTW 逐条做 G-stage”的结构。当某条
请求的 **G-stage 翻译先 fault**（`first_s2xlate_fault=1`）时，合并响应需要把该请求
此前从 page cache 拿到的 stage-1 结果放进 `s1`。改前这份结果只存在**一个**寄存器里，
任何一次 `llptw.io.in.fire` 都会覆盖它：

```scala
// L2TLB.scala:231（改前）
val llptw_stage1 = RegEnable(cache.io.resp.bits.stage1, llptw.io.in.fire)

// L2TLB.scala:491（改前）
mergeArb(i).in(outArbMqPort).bits.s1 :=
  Mux(llptw_out.bits.first_s2xlate_fault, llptw_stage1,
      contiguous_pte_to_merge_ptwResp(resp_pte_sector(llptw_out.bits.id).asUInt, ...))

// 改后：按 llptw 槽位存，按响应自己的 id 取
val llptw_stage1 = Reg(Vec(l2tlbParams.llptwsize, new PtwMergeResp()))
when (llptw.io.in.fire) { llptw_stage1(llptw.io.mem.enq_ptr) := cache.io.resp.bits.stage1 }
...
Mux(llptw_out.bits.first_s2xlate_fault, llptw_stage1(llptw_out.bits.id), ...)
```

LLPTW 的入队源不止用户请求：`L2TlbPrefetch` 的 `next_line` 预取也会入队
（`source=2`）。于是“A 的 stage-1 → 预取入队覆盖 → A 的 gpf 响应带上预取的
stage-1”，就成了一条确定的单发射触发链。

被拼错的 `s1` 里有两样东西是架构可见的：

1. **`entry.tag`（`vpn[26:3]`）**——决定这条（fault）响应“属于哪个 VPN”；
2. **`perm`**——l2 命中时 `perm` 取 `sp.perm`（sp 只缓存叶子/页 fault PTE，此处
   未命中，读出 0），于是 TLB 的 `perm_check` 先报 stage-1 page fault，把真正的
   `gpf` 用 `&& !hasPf` 压掉（这与 #3342 是同一段下游逻辑）。

如果拼进来的是**另一个 2MB 页**的 stage-1（本例：A 在 `vpn1=1`，预取跨到了
`vpn1=2`），这条 fault 响应就会匹配到那个页里的另一个在飞请求：它被 TLB 无条件
refill（`TLB.scala: refill := ptw.resp.fire && ...`），随后该请求重放时命中这条
被污染的条目，报出一个本不该有的 page fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5

共 5 个条件必须同时成立。

- **C1**：VS 模式两段翻译（`s2xlate === allStage`）；
- **C2**：请求 A 的 stage-1 walk 在 page cache l2 命中（`llptw.io.in.valid` 要求 `toFsm.l2Hit`），其 stage-1 进入 LLPTW；A 的下一级页表（L0 表）所在 GPA 在 G-stage 未映射，最终 `llptw.io.out.bits.first_s2xlate_fault=1`；
- **C3**：在 **A 入队之后、A 的 LLPTW 响应出队之前**，LLPTW 又发生一次入队——本程序用 `L2TlbPrefetch` 的 `next_line`：A 位于其 2MB 页最后一个 32KB 组 （`vpn[8:3]=0x1F`），`get_next_line` 正好跨进**下一个 2MB 页**的第一个 32KB 组；
- **C4**：预取的 `cache.io.resp.bits.stage1` 覆盖了 `llptw_stage1`，A 的 fault 响应于是 带上预取请求的 `tag` 与 `perm`；
- **C5**：被拼错的 `tag` 所在的 2MB 页里有一个**在飞的用户请求 B2**（且 B2 比 A 老）， 它接收/命中这条响应，得到 `perm=0` 的 stage-1 → load page fault。

### 原始说明

1. VS 模式两段翻译（`s2xlate === allStage`）；
2. 请求 A 的 stage-1 walk 在 page cache l2 命中（`llptw.io.in.valid` 要求
   `toFsm.l2Hit`），其 stage-1 进入 LLPTW；A 的下一级页表（L0 表）所在 GPA 在
   G-stage 未映射，最终 `llptw.io.out.bits.first_s2xlate_fault=1`；
3. 在 **A 入队之后、A 的 LLPTW 响应出队之前**，LLPTW 又发生一次入队——本程序用
   `L2TlbPrefetch` 的 `next_line`：A 位于其 2MB 页最后一个 32KB 组
   （`vpn[8:3]=0x1F`），`get_next_line` 正好跨进**下一个 2MB 页**的第一个 32KB 组；
4. 预取的 `cache.io.resp.bits.stage1` 覆盖了 `llptw_stage1`，A 的 fault 响应于是
   带上预取请求的 `tag` 与 `perm`；
5. 被拼错的 `tag` 所在的 2MB 页里有一个**在飞的用户请求 B2**（且 B2 比 A 老），
   它接收/命中这条响应，得到 `perm=0` 的 stage-1 → load page fault。

| 项 | 值 |
|---|---|
| A（触发） | VA `0x803F8000`，vpn `0x803f8`（vpn1=1 的最后一个 32KB 组）；stage-1 L1 项 `vs_l1[1]`（PPN `0x40010`，指向 GPA `0x40010000`）→ G-stage `[1]` 无效 |
| A 的预取 | `get_next_line(0x803f8) = vpn 0x80400`（vpn1=2 的第 0 个 32KB 组），`source=2` |
| B2（受害者） | VA `0x80410000`，vpn `0x80410`（vpn1=2，与预取同一 2MB 页）；`vs_l1[2]` → `vs_l0_B`，叶子 PPN `0x8001D`（MMIO 前的 `magic_page`） |
| 污染条目 | tag `0x10080`（`0x80400>>3`）、level 1、PPN 取 `vs_l1[2]` 的 `0x8001C`、perm=0；2MB 粒度命中忽略 `vpn[8:0]`，覆盖 B2 |
| 改前 | A 的响应 s1 tag = `0x10080`（预取的），B2 命中后 `pf_ld=1`、`paddr=0x10000` → `mcause=13` |
| 改后 | A 的响应 s1 tag = `0x1007f`（A 自己的），B2 走自己的响应（tag `0x10082`、`s2_gpf=0`）正常完成 |

## 测试程序

`pr3343_repro.S` 进入 VS 后先发一个**较老的** region-B load（B2），再发 A；
trap 处理按 `mepc` 分支：

| 步骤 | 指令 | 期望 |
|---|---|---|
| ep1 | `ld s0,0(t0)`，VA `0x80410000`（B2，较老） | 两版都应正常 |
| ep1 | `ld t1,0(t0)`，VA `0x803F8000`（A） | 两版都在此 trap（stage-1 L0 表的 GPA 未映射）；改前的坏处是它把 B2 也拖下水 |
| trap | `mepc==b2_ld` | 改前打印 `FAIL pr3343 spurious fault on region-B load, mcause=...` |
| trap | `mepc==a_ld` | 重新进入 VS 的 `vs_ep2`，读 VA `0x80420000`（region B 的受害者页），打印 `PASS ... val=0xa5a5deadbeef1234` |
| trap | `mepc==v_ld` / `ecall2` | 分别打印 victim fault / PASS |

页表布局（`.pt` 段由 `_harness/link.ld` 固定到 `0x80010000`）：

| 地址 | 内容 |
|---|---|
| `0x80010000` | `vs_root`（Sv39）：`[2]` → `vs_l1` |
| `0x80011000` | `vs_l1`：`[0]` → code L0，`[1]` → GPA `0x40010000`（region A，G 未映射），`[2]` → `vs_l0_B` |
| `0x80012000` | `pad1`（占位） |
| `0x80013000` | `vs_l0_code`：512 个 identity 4K 叶（代码页） |
| `0x80014000` | `pad2`（占位，保证 `g_root` 落在 `0x80018000`） |
| `0x80018000` | `g_root`（Sv39x4，16 KiB）：`[2]` 是 1GB identity 叶；`[1]` 无效（A 的 L0 表所在 GPA 在此） |
| `0x8001C000` | `vs_l0_B`：512 个 4K 叶，PPN 全是 `0x8001D` |
| `0x8001D000` | `magic_page`：`0xA5A5DEADBEEF1234` |

**三个坑（都踩过）：**

- 最初只发 A + 一个受害者 load 时，bug emu 直接 `Assertion failed at
  PTWFilterEntry.sv:2012`（`Filter 3 doesn't recv resp in time`，18,924 周期）：
  被拼错 tag 的 fault 响应匹配不到 A 自己那条在飞请求，A 的 filter 项永远收不到
  响应，10,000 周期后超时 abort。补上**更老的** B2 load 后，错误响应有了合法的
  接收者，架构故障先提交，程序在超时前正常 `HIT GOOD TRAP`；
- `trap_m` 必须 4 字节（这里 64 字节）对齐：`mtvec` 低两位是 MODE；
- `puts`/`puthex` 会踩 `t0`：进 trap 后先把 `mcause/mepc/mtval` 存到
  `s4/s5/s11` 再打印。


## 复现结果


| emu | 含 0ede9a337 | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `1c6572a6` | 否（恰为修复的父提交） | 845 | 13,689 | **`FAIL pr3343 spurious fault on region-B load, mcause=0x000000000000000d`** / `mepc=0x80000048`（=b2_ld）/ `mtval=0x80410000` | BUG |
| `9d9be651` | 是 | 495 | 11,860 | **`PASS pr3343 victim load in region B ok, val=0xa5a5deadbeef1234`** | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x8000034a`），不是超时。`0x80000048` 正是
`b2_ld` 的 `ld s0,0(t0)`（见 disasm）。

## 波形证据

直接用最终 bin 采波形，窗口 `8850–9300`：


（`#N` 即仿真周期；每个 VCD 约 180 MB/450 周期，分析完已删除。）

| emu | t | 实例.信号 | 值 | 含义 |
|---|---|---|---|---|
| 两版 | 8932 | `ptw.llptw.io_in_valid` / `io_in_bits_req_info_vpn` / `_source` | `1 / 0x80410 / 1` | B2（VA `0x80410000`）的 L1-PTE 命中 page cache，入 LLPTW |
| 改前 | 8933 | `ptw.llptw_stage1_entry_0_{tag,ppn,ppn_low}` | `0x10082 / 0x10003 / 4` | 单一寄存器 ← B2 自己的 stage1（`vs_l1[2]`，PPN=`0x8001C`） |
| 改后 | 8933 | `ptw.llptw_stage1_0_entry_0_*` | 同上 | Vec 的 slot 0 收到 B2 的 stage1 |
| 改前 | 8934 | `ptw.llptw_stage1_entry_0_{tag,ppn,ppn_low}` | `0x1007f / 0x8002 / 0` | **同一寄存器被 A 的 stage1 覆盖**（`vs_l1[1]`，PPN=`0x40010`） |
| 改后 | 8934 | `ptw.llptw_stage1_1_entry_0_*` | 同上 | Vec 的 slot 1 收到 A 的 stage1 |
| 两版 | 8937 | `ptw.llptw.io_in_bits_req_info_vpn` / `_source` | `0x80400 / 2` | A 的 `L2TlbPrefetch`（`get_next_line`）入队 |
| 改前 | **8938** | `ptw.llptw_stage1_entry_0_{tag,ppn,ppn_low}` | **`0x10080 / 0x10003 / 4`** | **单一寄存器被预取覆盖**；tag=`0x80400>>3`，落在 region B 的 2MB 页 |
| 改后 | 8938 | `ptw.llptw_stage1_2_entry_0_*` | 同上 | 只写进 slot 2，slot 1 仍是 A 的 stage1 |
| 两版 | 8956 | `ptw.llptw.io_out_valid` / `_bits_id` / `_bits_req_info_vpn` / `_bits_first_s2xlate_fault` | `1 / 1 / 0x803f8 / 1` | A 的 LLPTW 响应出队（id=1），G-stage fault 已发生 |
| 改前 | **8958** | `dtlb_ld_tlb_ld.io_ptw_resp_bits_s1_entry_tag` / `_s1_entry_level` / `_s2xlate` | **`0x10080` / 1 / 0x3** | **合并响应把预取的 stage1 当成 A 的**（本应是 `0x1007f`） |
| 改后 | 8958 | 同上 | `0x1007f` / 1 / 0x3 | 取 `llptw_stage1(1)`，A 自己的 stage1；`s2_gpf` 仍为 1 |
| 改前 | 8962 | `dtlb_ld_tlb_ld.io_requestor_0_resp_{valid,miss,paddr_0_0,excp_0_pf_ld_0}` | `1 / 0 / 0x10000 / 1` | B2 重放命中被污染条目：错地址 + page fault |
| 改前 | 8971/8972 | `csrMod.mcause` / `mepc` / `mtval` | `13 / 0x80000048 / 0x80410000` | 提交 load page fault（mepc=b2_ld） |
| 改后 | 8997 | `dtlb_ld_tlb_ld.io_ptw_resp_bits_s1_entry_tag` / `_s1_entry_level` / `_s2_gpf` | `0x10082` / 2 / 0 | B2 自己的响应到达（4K 叶，无 G-stage 故障） |
| 改后 | 9001 | `LoadUnit_0.io_tlb_resp_{valid,paddr_0,excp_0_pf_ld}` | `1 / 0x8001d000 / 0` | B2 正常翻译到 `magic_page` |

结论对应关系：

- **改动点取错误值**：两次入队（A 8934、预取 8938）在改前写同一个
  `llptw_stage1_entry_0` 寄存器，改后写的是 `llptw_stage1_1`/`_2` 两个不同槽位；
  同一拍（8958）A 的合并响应 s1 tag 分别是 `0x10080`（预取的）和 `0x1007f`
  （A 自己的）——差异精确落在 diff 的两行上；
- **因果**：改前被污染的条目 tag `0x10080`、level 1、perm=0，2MB 粒度命中忽略
  `vpn[8:0]`，覆盖同在 vpn1=2 的 B2；B2 重放（8962）拿到 `pf_ld=1`、`paddr=0x10000`，
  8971 提交 `mcause=13`、`mtval=0x80410000`；改后 B2 收到自己的响应（8997），
  9001 正常读 `0x8001d000`；
- **排除“A 没 fault”**：两版 A 的 LLPTW 响应 `first_s2xlate_fault=1`、
  `io_out_bits_h_resp_gpf=1`（8954/8955），A 确实触发 G-stage fault；差别只在
  响应携带的 stage-1；
- **排除恒错**：改后同一程序走完受害者 load 并打印 PASS；错误只在“A 的 gpf 响应
  之前有一次其它入队”这一组合下出现。

## 结论

**`reproduced`**：

- 正向：`1c6572a6`（修复的直接父提交）上打印
  `FAIL pr3343 spurious fault on region-B load, mcause=0xd`（`mepc`=b2_ld，
  `mtval=0x80410000`），正常 `HIT GOOD TRAP`；
- 反向：`9d9be651`（含 `0ede9a337`）上同一个 bin 打印
  `PASS pr3343 victim load in region B ok, val=0xa5a5deadbeef1234`，正常
  `HIT GOOD TRAP`；
- 机制：波形显示改前单一 `llptw_stage1` 寄存器被预取入队覆盖，A 的 gpf 响应带上
  了预取请求的 `s1`（tag `0x10080`），污染了 region B 的 TLB 条目，使 B2 的
  load 得到 `perm=0` 的 stage-1 并提交 page fault；
- 版本归属：bug emu `1c6572a6` 是修复提交 `0ede9a337` 的**直接父提交**；
  与改后 emu `9d9be651` 之间有 20 个提交，其中 3 个触及 `cache/mmu/`
  （#3343 本身、#3357 的 PTW stage1 pf/af x 态、#3331 的 page cache af refill），
  观测到的差异（单寄存器 vs 按 id 索引的 Vec、合并响应 tag `0x10080` vs
  `0x1007f`）与 #3343 的 diff 逐行对应，不是另外两个提交的语义。

## 备注（测试设计上的诚实说明）

- **为什么受害者是 B2 而不是 A 自己**：被拼错的 tag 如果仍在 A 自己的 2MB 页内
  （例如同页相邻 32KB 组），2MB 粒度命中本来就忽略这些位，架构上看不出差别；
  必须让覆盖者（预取）**跨进另一个 2MB 页**，才会把 fault 归到别人头上。
- **为什么需要“更老的” B2**：A 自己的在飞请求匹配不上被拼错 tag 的响应，没有
  B2 时 PTWFilter 会在 10,000 周期后超时 abort（见“三个坑”第一条）。B2 同时
  满足“在同一个 2MB 页里”和“比 A 老（先提交）”，让 bug 以架构异常而不是
  assertion 的形式暴露。
- **为什么 mcause 是 13 而不是 21**：l2 命中时合并响应的 `perm` 取
  `sp.perm`（未命中 → 0），TLB 的 `perm_check` 先报 stage-1 page fault，
  `&& !hasPf` 把真正的 `gpf` 压掉——A 自身在两版上都是这个行为，本程序只关心
  “谁会 fault”；改前的错误是把 B2 也变成了 fault。
- **为什么 `paddr=0x10000`**：污染条目的 level=1 且 `pteidx/addr_low=0`，
  `genPPN` 得到 `Cat(ppn 高位, tag[8:0])`，低 9 位正好为 0，只剩 VA 的页内偏移
  `0x10000`；这个错误地址不是程序依赖的观测量，只是机制佐证。
