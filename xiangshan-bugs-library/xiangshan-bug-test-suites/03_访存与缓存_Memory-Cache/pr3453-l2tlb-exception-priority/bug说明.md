# #3453 L2TLB: 一个响应只能报一种异常——pf 优先于 ppn_af，onlyStage1 不应做 gpf 检查

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`6962b4ffc13bc76153ccaffad4a64a78fe234efb`（2024-09-12
  23:16:04，“fix(L2TLB): Fix exception generation logic (#3453)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3453
- 改动：4 个文件，+140/−47
  - `src/main/scala/xiangshan/cache/mmu/L2TLB.scala`（11）
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`（17）
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`（139）
  - `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`（20）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-052738a7cd4f154bf5fb0305a633a9849b9e3158`
  （RTL `052738a7`，2024-09-12 19:52；它是修复提交的**直接父提交**，
  `git log -1 --format=%P 6962b4ffc1` = `052738a7cd4…`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-7054ad47a08c09c5074a312664ba78bdc9206e49`
  （`7054ad47` = 修复提交 + 其后的一个无关提交，见“备注”）
- 测试程序：`pr3453_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3453_repro.baseline.log`（改前）、`pr3453_repro.fixed.log`
  （改后；保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`mmu` / `l2tlb` / `page-fault` / `access-fault`（架构可观测）

## 缺陷（来自 diff）

修复提交的说明概括了模型：

> There must be only one type of exception that should occur in each resp
> returned by L2 TLB … pf/gpf 对应 stage1/stage2 … **onlyStage1 不需要
> gpf 检查** … af 有两种：PTW 访问内存前 PMP 查出来的 pmp_af，和 PTW
> 访问内存后发现 PPN 高位非 0 的 ppn_af … for allStage: pf precedes gpf。

改前 `PageTableWalker.scala` 的关键几行（`052738a7`）：

```scala
// :143  onlyStage1 也做了 G-stage 的 gpf 检查，并用它屏蔽 ppn_af
val ppn_af = Mux(enableS2xlate,
                 Mux(onlyS1xlate, pte.isAf() && !pte.isStage1Gpf(io.csr.vsatp.mode),
                     false.B), pte.isAf())
// :198  pf 被 ppn_af 压掉，af 与 pf 可能同时语义成立却只报 af
ptw_resp.apply(Mux(pte_valid, pageFault && !accessFault && !ppn_af, false.B),
               accessFault || ppn_af, ...)
// LLPTW
entries(i).af := Mux(allStage, false.B,
                     Mux(onlyStage1, isAf && !isStage1Gpf, isAf))
entries(i).hptw_resp.gpf := Mux(allStage || onlyStage1, isStage1Gpf, false.B)
```

改后（`6962b4ff`）：

```scala
val ppn_af = Mux(enableS2xlate,
                 Mux(onlyS1xlate, pte.isAf(), false.B), pte.isAf())
ptw_resp.apply(Mux(pte_valid, pageFault && !accessFault, false.B),
               accessFault || (ppn_af && !(pte_valid && (pageFault || guestFault))),
               ..., not_merge = false)
// LLPTW：gpf 只给 allStage；af 不再被 gpf 屏蔽
```

判据（`MMUBundle.scala`，`PteBundle`）：

- `isPf`：V=0，或 W=1 且 R=0，等 → page fault；
- `isAf`：PTE[53:46]（即 PPN[43:36]）≠ 0 且 V=1 → access fault；
- `isStage1Gpf(Sv39)`：`Cat(ppn_high, ppn) >> (GPAddrBitsSv39x4 − 12) ≠ 0`
  且 V=1，即 PPN 超出 Sv39x4 的 41 位 GPA 宽度。

本程序验证其中两条可观测语义：

1. **pf 与 ppn_af 同时成立时 pf 优先**。改前 `ppn_af` 压过 `pf`，报
   access fault；改后报 page fault。
2. **onlyStage1（hgatp=Bare、vsatp=Sv39）不做 gpf 检查，因此也不能用
   isStage1Gpf 屏蔽 ppn_af**。改前把 `ppn_af` 屏蔽成 0，翻译“成功”，
   PPN 的 [43:36] 在写入 TLB 条目（`ppnLen`=36 位）时被静默截掉；
   改后按 `isAf` 报 access fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6 ∧ C7 ∧ C8 ∧ C9 ∧ C10 ∧ C11

共 11 个条件必须同时成立。

- **C1**：PMP 全开（`pmpaddr0=-1`、`pmpcfg0=0x1f`）、`medeleg=mideleg=0`： S/HS 侧的异常全部回 M，方便在 M 侧读 `mcause/mtval`；
- **C2**：阶段 A/B：`satp=Sv39`，S 模式直接 load；
- **C3**：阶段 P/C/D：HS 模式执行 `hlv.d`（`.word 0x6c02c373`）。HLV 的有效 特权是 **U**，因此它走的叶 PTE 必须带 `U=1`；HS 模式下 `hyperinst=1`， `req_s2xlate` 由 hgatp/vsatp 决定：
- **C4**：P：`hgatp=Sv39x4`（G-root）+ `vsatp=Sv39` → allStage；
- **C5**：C/D：`hgatp=Bare` + `vsatp=Sv39` → onlyStage1。
- **C6**：触发 PTE：2 MB 叶，`PPN = 0x1000080400`（bit36 置 1）。
- **C7**：作为 stage-1 PPN：`isAf = 1`（PPN[43:36] = 0x10）；
- **C8**：同时 PPN 超过 41 位 GPA 宽度：`isStage1Gpf(Sv39) = 1`；
- **C9**：阶段 A 再让它带 `flags = V|W`（R=0）→ `isPf = 1`， 于是 pf 与 ppn_af 同时成立；
- **C10**：阶段 C 用合法叶 `V|R|W|X|U|A|D` → 只有 `isAf` 一条异常。
- **C11**：G-root 在 0x80014000（16 KiB 对齐），`hgatp.PPN = Groot >> 12 = 0x80014` （**绝对物理页号**，不需要减 0x80000000 基址）。

### 原始说明

- PMP 全开（`pmpaddr0=-1`、`pmpcfg0=0x1f`）、`medeleg=mideleg=0`：
  S/HS 侧的异常全部回 M，方便在 M 侧读 `mcause/mtval`；
- 阶段 A/B：`satp=Sv39`，S 模式直接 load；
- 阶段 P/C/D：HS 模式执行 `hlv.d`（`.word 0x6c02c373`）。HLV 的有效
  特权是 **U**，因此它走的叶 PTE 必须带 `U=1`；HS 模式下 `hyperinst=1`，
  `req_s2xlate` 由 hgatp/vsatp 决定：
  - P：`hgatp=Sv39x4`（G-root）+ `vsatp=Sv39` → allStage；
  - C/D：`hgatp=Bare` + `vsatp=Sv39` → onlyStage1。
- 触发 PTE：2 MB 叶，`PPN = 0x1000080400`（bit36 置 1）。
  - 作为 stage-1 PPN：`isAf = 1`（PPN[43:36] = 0x10）；
  - 同时 PPN 超过 41 位 GPA 宽度：`isStage1Gpf(Sv39) = 1`；
  - 阶段 A 再让它带 `flags = V|W`（R=0）→ `isPf = 1`，
    于是 pf 与 ppn_af 同时成立；
  - 阶段 C 用合法叶 `V|R|W|X|U|A|D` → 只有 `isAf` 一条异常。
- G-root 在 0x80014000（16 KiB 对齐），`hgatp.PPN = Groot >> 12 = 0x80014`
  （**绝对物理页号**，不需要减 0x80000000 基址）。

## 测试程序

`pr3453_repro.S`：M 模式装好 mtvec/PMP、在 PA 0x80400000 写
`MARKER=0xbadc0de`，按阶段进入 S/HS 执行一次访存，trap 回 M 记录
`{mcause, mepc, mtval}` 后再进入下一段；最后在 M 打印 8 个观测值并做
7 条判定。

| 阶段 | 模式 / 翻译 | 访存 | PTE | 期望（改后 / 改前） |
|---|---|---|---|---|
| A | S，satp=Sv39 | `ld` VA 0x40000000 | 2MB 叶 `PPN_AF`，`V\|W` | cause 0xd / cause 0x5 |
| B | S，satp=Sv39 | `ld` VA 0x40400000 | 2MB 叶 PPN 0x80400，合法 | MARKER / MARKER |
| P | HS，`hlv.d`，hgatp=Sv39x4+vsatp=Sv39（allStage） | VA 0x40800000 | 2MB 叶 PPN 0x80200，合法 | 成功 / 成功 |
| C | HS，`hlv.d`，hgatp=Bare+vsatp=Sv39（onlyStage1） | VA 0x40200000 | 2MB 叶 `PPN_AF`，合法 | cause 0x5 / **成功**（val=MARKER） |
| D | HS，`hlv.d`，hgatp=Bare+vsatp=Sv39（onlyStage1） | VA 0x40600000 | 2MB 叶 PPN 0x80400，合法 | MARKER / MARKER |

阶段 P 的作用是把 HPTW 的响应寄存器“预热”一次：改后 emu 里
`ptw/ptw/ptw/hptw_resp_gaf` 上电为 1（Verilator 未复位，见“波形证据”），
而 onlyStage1 的 `af = perm.af || (hasS2xlate && g_perm.af)` 会把它当成
G 侧访问错误；做一次真实的 allStage 访问后该寄存器被写成 0。
在正确复位的 RTL 仿真里这一步只是多一次普通访存，不影响判定。

页表（`.pt` 段固定从 0x80010000 起）：

- `root` 0x80010000：[1] → `L1t`，[2] → `L1c`；
- `L1t` 0x80011000：[0] A、[1] C、[2] B、[3] D、[4] P；
- `L1c` 0x80012000：[0] 覆盖 0x80000000–0x801fffff 的 2 MB identity
  （代码/数据/栈/页表）；
- `Groot` 0x80014000（16 KiB 对齐）：[2] = 0x80000000–0xbfffffff 的
  1 GiB identity 叶（Sv39x4 的根索引取 GPA[40:30]）。

7 条检查：A 的 cause=0xd、A 的 mtval=VA_A、B 读回 MARKER、C 的
cause=0x5、C 的 mtval=VA_C、D 读回 MARKER、收尾 ecall=0x9；不满足条数
> 0 打印 `BUG pr3453 fails=<n>`。

## 复现结果

| 项目 | 改前 (052738a7) | 改后 (7054ad47) |
|------|-----------------|------------------|
| A cause | `0x5`（load access fault） | `0xd`（load page fault） |
| A stval | `0x40000000` | `0x40000000` |
| B val | `0xbadc0de` | `0xbadc0de` |
| C cause | `0x0`（无异常） | `0x5`（load access fault） |
| C stval | `0x0` | `0x40200000` |
| C val | `0xbadc0de`（翻译“成功”，高 PPN 被截掉） | `0x0`（访存未完成） |
| D val | `0xbadc0de` | `0xbadc0de` |
| E cause（收尾 ecall） | `0x9` | `0x9` |
| 程序判定 | `BUG pr3453 fails=3` | `PASS pr3453` |
| 结束状态 | HIT GOOD TRAP @ `0x800005b8` | HIT GOOD TRAP @ `0x800005b8` |
| instrCnt | 2,466 | 2,400 |
| cycleCnt / IPC | 20,890 / 0.118047 | 20,619 / 0.116397 |
| PERF 计数器条数 | 30,157 | 30,157 |

改前的三条不满足：A 报 0x5 而不是 0xd；C 没有异常（`rec[5]=0`，C 的
cause/stval 都是 0）；C 因此也没有 stval。B、D 两个对照在两版都读回
MARKER，说明 onlyStage1 的普通翻译本身是好的，C 的差异只能来自
exception 生成逻辑。

## 波形证据


（VCD 分析完已删除。）

**1) PTW 的异常生成（路径 `memBlock/ptw/ptw/ptw/`）**

| 周期 | 版本 | 阶段 | pageFault | ppn_af | `ptw_resp_1_pf` | `ptw_resp_1_af` | 结果 |
|------|------|------|-----------|--------|-----------------|-----------------|------|
| 9751 | 改前 | A | 1 | 1 | **0** | **1** | 报 af（ppn_af 压过 pf） |
| 9751 | 改后 | A | 1 | 1 | **1** | 0 | 报 pf（pf 优先） |
| 9770 | 两版 | B | 0 | 0 | 0 | 0 | 翻译成功，ppn=0x80400 |
| 10876 | 改前 | C | 0 | **0** | 0 | **0** | 翻译“成功”（gpf 把 ppn_af 屏蔽） |
| 10876 | 改后 | C | 0 | **1** | 0 | **1** | 报 af |
| 11031/11043 | 两版 | D | 0 | 0 | 0 | 0 | 翻译成功，ppn=0x80400 |

`io_resp_bits_resp_entry_0_{pf,af}`（PTW 发给 L2TLB 的最终响应）与上表
逐位一致：A 在改前是 `af=1,pf=0`、改后是 `af=0,pf=1`；C 在改前
`af=0,pf=0`、改后 `af=1,pf=0`。注意 A 的两次响应里 `pageFault` 和
`ppn_af` **都是 1**——差异只在“一个响应只能带一个异常”的选择上。

波形里 `resp_entry_0_ppn` 是 41 位的扇区粒度字段（= 真实 PPN >> 3）：
A/C 命中 `PPN_AF` 时是 `0x200010080`（0x1000080400 >> 3），B/D 是
`0x10080`（0x80400 >> 3）。改前 C 的响应把 `0x200010080` 交给 TLB 后，
TLB 条目的 `ppn` 字段只有 `ppnLen`=36 位，0x1000080400 被截成 0x80400，
于是实际读 PA 0x80400000 读到 MARKER——这正是 `PteBundle` 里
“access fault will be raised when ppn >> ppnLen is not zero” 想避免的
静默截断。

**2) G-stage 预热的 HPTW 走页（路径 `memBlock/ptw/ptw/hptw/`）**

| 周期 | 两版 | 事件 |
|------|------|------|
| 10343 | 都是 | `idle` 1→0，`level=2`，`gpaddr=0x80010000` |
| 10343 | 都是 | `io_mem_req_bits_addr=0x80014010`（读 G-root 第 2 项），`sent_to_pmp=1`，`io_pmp_resp_mmio=0` |
| 10393 | 都是 | `io_mem_req_bits_addr=0x80000010`，`io_resp_bits_resp_gpf=0`，`pageFault=0`，`resp_valid=1`（1 GiB identity 叶，G 侧成功） |
| 10394 | 都是 | `w_hptw_resp=1`（PTW 采到 HPTW 响应） |
| 10408–10432 | 都是 | stage-1 完成，`resp_entry_0_ppn=0x10040`（0x80200>>3），`io_resp_valid=1` |

**3) `hptw_resp.gaf` 的上电值（模拟器构建特性，不是 RTL 语义）**

| 版本 | 周期 0 的 `ptw/ptw/ptw/hptw_resp_gaf` | 首次被写 |
|------|--------------------------------------|----------|
| 改前 | 0（从不变） | — |
| 改后 | **1** | 10394，HPTW 响应把它写成 0 |

这是 `Reg(new HptwResp)` 没有初值、Verilator 未复位导致的：改后构建
该寄存器位于不同的随机位模式，上电为 1。程序的阶段 P 就是为了让它先
被一次真实响应清零；否则 onlyStage1 的 C/D 都会被伪造成 access fault。
两个版本的 P 阶段都正常完成（gpf=0、pageFault=0），C/D 的差异因此
只能归因于 diff。

## 结论

`reproduced`。同一个 bin：

- 改前 `052738a7`：阶段 A（pf 与 ppn_af 同时成立）报 access fault
  `0x5`；阶段 C（onlyStage1、PPN 高位非 0）翻译“成功”，读回低 36 位
  地址的 MARKER；程序打印 `BUG pr3453 fails=3`。
- 改后 `7054ad47`：阶段 A 改报 page fault `0xd`（pf 优先）；阶段 C 报
  access fault `0x5`（onlyStage1 不再用 gpf 屏蔽 ppn_af）；B/D 两个对照
  在两版都读回 MARKER；程序打印 `PASS pr3453`。

两版都正常走到 `HIT GOOD TRAP @ 0x800005b8`。

## 备注（测试设计上的诚实说明）

- **emu 选择**：bug 版是修复提交的直接父提交 `052738a7`（#3555）。
  仓库里没有恰好落在 `6962b4ff` 上的 emu，改后用 `7054ad47`——它是
  修复提交的下一个提交，两者只差一个无关的 StoreQueue 单行修改
  （“fix bug in updating non-data error into `uncacheUop`”，
  `StoreQueue.scala`，+1/−1），不涉及 MMU/TLB。
- **只覆盖两条语义**：本 PR 还改了 PageTableCache（L0/L1 按 8 条一组
  缓存 PTE，PPN 高位非 0 时整组不回填）和 HPTW 内部的 af/pf 优先级，
  这两部分本程序没有直接构造（PageTableCache 需要同一扇区里 8 条 PTE
  的特定组合；HPTW 的 pmp_af > pf > ppn_af 需要 G 侧 PTE 同时满足
  多个条件）。程序覆盖的是 manifest 判据里“同一响应 pf/gpf/af 只能有
  一个”“onlyStage1 不做 gpf 检查”最直观的两条。
- **为什么用 HLV 而不是 VS 模式**：VS 模式（hgatp=Bare + vsatp=Sv39）
  在这个 emu 上的**取指**也会被翻译，实测一旦进入 VS 就在取指上直接
  page fault（probe 里阶段 P/C/D 全报 0xd），无法区分是程序还是 RTL 的
  问题。HS 模式的 `hlv.d` 同样产生 onlyStage1 的翻译（`hyperinst=1`），
  数据访问可控，所以最终程序用 HLV。HLV 的权限是 U，叶 PTE 必须置 U=1。
- **阶段 P 的预热不是被测行为**：它只用来抵消改后 emu 里
  `hptw_resp_gaf` 上电为 1 的构建特性（见波形第 3 节）。如果换一个
  正确复位的仿真器，把 P 阶段删掉、或者直接把它当普通访存都行；
  判定逻辑不依赖它的结果（P 阶段异常时 handler 仍继续做 C）。
- **改前 C 的“成功”不是没查 PPN**：stage-1 的 `ppn_af` 被
  `pte.isAf() && !pte.isStage1Gpf(vsatp.mode)` 屏蔽成 0，PTW 于是把
  `0x1000080400` 当成合法 PPN 返回；截断发生在下游 TLB 条目
  （`ppnLen`=36 位），读到的就是低 36 位地址 0x80400000。
- **stval 的差异**：改前 C 没有异常，所以 `rec[5]` 全 0、C 的 stval
  为 0；改后 C 是 load access fault，`mtval` 为故障地址 VA_C。
- **日志不是逐字节一致**：两个 emu 构建的 `[PERF ]` 打印顺序/数值不同，
  文本不能 `cmp`；本文数值按“名字 + 数值”逐条比对。
- **波形已删除**：`/tmp/w45b.vcd`、`/tmp/w45f.vcd`（各约 2.75 GB）
  分析完已按约定删除；上表数据可用上面的命令重新抓取。VCD 变量 ID
  每个二进制各自分配，跨二进制比较要按完整 scope 路径重新建索引。
- **rdcycle 绝对值不可信**：本 emu 的 `rdcycle` 高位数是垃圾，波形窗口
  定位以 PTW/HPTW 的事件周期为准（本程序五次访存落在 9.5k–11.1k 周期）。
- **复跑方法**：见 `复现说明.md`。
