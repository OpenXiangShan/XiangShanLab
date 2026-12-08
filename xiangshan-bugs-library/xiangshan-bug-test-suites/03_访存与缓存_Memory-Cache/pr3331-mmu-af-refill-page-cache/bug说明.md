# #3331 MMU/RVH：两段翻译时把 stage-1 PTE 的 `ppn_high != 0` 误判成 access fault（af）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`4ed5afbd5d9535cb0a55df8ad0235fb58ef5c287`（2024-08-08 16:26，
  “MMU, RVH, fix the af refill error when refilling page cache (#3331)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3331
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-62014f7ccc3618e0df367376a68c369e68ab7f53`
  （RTL `62014f7c`，`bugs_from_pr` 序号 6；已用 `git merge-base --is-ancestor`
  确认 `62014f7c` 是修复提交的祖先）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-4ed5afbd5d9535cb0a55df8ad0235fb58ef5c287`
  （RTL `4ed5afbd` **就是修复提交本身**；它同时是 manifest 序号 12 中 #3360 的
  bug 基线版本）
- 测试程序：`pr3331_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3331_repro.baseline.log`（FAIL）、`pr3331_repro.fixed.log`（PASS）
- 类别：`mmu`（`cache/mmu/L2TLB.scala` 的合并响应、`PageTableCache.scala` 的
  refill、`MMUBundle.scala` 的 PtwEntries、`PageTableWalker.scala` 的
  refill `s2xlate`，功能缺陷）

## 缺陷（来自 diff）

修复前，MMU 把“PTE 的 `ppn_high != 0`”（`isAf()`）一律当成非法物理地址
（access fault）。这在**单段**翻译时是对的（PAddrBits=36，ppn 只有 24+… 位），
但在 **RVH 两段翻译**（`s2xlate === allStage`）下，stage-1 PTE 的 PPN 是
**GPA**（GPAddrBits=41），`ppn_high` 非零完全合法，不能再当 af。修复的核心是
把这条“allStage 下 `isAf` 无意义”的知识传到三个地方：

```scala
// L2TLB.scala，合并 LLPTW/PTW 响应时
// 改前
ptw_resp.af := (if (!af_first) pte_in.isPf(2.U) else true.B) && (af || pte_in.isAf())
// 改后
ptw_resp.af := (if (!af_first) pte_in.isPf(2.U) else true.B) &&
               (af || Mux(s2xlate === allStage, false.B, pte_in.isAf()))

// MMUBundle.scala，page cache 条目
// 改前  ps.af(i) := pte.isAf()           // 命中条件里还要 !af(...)
// 改后  ps.af(i) := Mux(s2xlate === allStage, false.B, pte.isAf())

// PageTableCache.scala
//  - PageCacheMergePespBundle 新增 af 向量；toHptw.resp.gaf / stage1.entry(i).af
//    改为取 cache 条目里的 af
//  - refill 条件 !memPte.isAf() 改为 Mux(allStage, true.B, !memPte.isAf())
//  - l1h/l2h/l3h/sph 存 refill_h = Mux(allStage, onlyStage1, s2xlate)

// PageTableWalker.scala
//  - io.refill.req_info.s2xlate := req_s2xlate（原为强制 onlyStage1）
//  - LLPTW io.mem.refill.s2xlate := entries(...).req_info.s2xlate
```

对架构的可观测差别：`TLB.scala` 里 af 优先于 pf，且 af 直接产生异常。一个
合法的两段翻译 load，只要其 stage-1 叶 PTE 的 `PTE[53:34] != 0`，改前合并响应里
`s1_af = 1`，DTLB 给出 `excp.af_ld`，最终 `mcause=5`（access fault）；改后
`s1_af = 0`，load 正常完成。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
- **C2**：该 load 的 stage-1 叶 PTE 满足 `isAf()`，即 `PTE[53:34] != 0`（本程序用 `PTE[34] = 1`）；
- **C3**：合并响应路径上 `ptw_resp.af` 用 `pte_in.isAf()` 重新推导 af。

### 原始说明

1. VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
2. 该 load 的 stage-1 叶 PTE 满足 `isAf()`，即 `PTE[53:34] != 0`（本程序用
   `PTE[34] = 1`）；
3. 该 stage-1 walk 的最后一级 PTE 由 **LLPTW** 批量取回（LLPTW 自己的输出
   `af = 0`、`gaf = 0`，故障只在 L2TLB 合并响应时才被“造”出来）；
4. 合并响应路径上 `ptw_resp.af` 用 `pte_in.isAf()` 重新推导 af。

| 项 | 值 |
|---|---|
| VA（触发） | `0x80208800`（vpn = 2/1/8，页内偏移 `0x800`） |
| stage-1 页表 | `vs_root[2]` → `vs_l1[1]`（`0x80011000`）→ `vs_l0_test`（`0x80014000`） |
| stage-1 PTE | `vs_l0_test[8] = (1<<34) \| (0x80014<<10) \| 0xCF`，PPN=`0x80014`（GPA `0x80014000`），`PTE[34]=1`；PTE 地址 `0x80014040` |
| G-stage | `g_root[2]` 是 1G identity 叶（ppn `0x80000`），GPA `0x80014800` → PA `0x80014800`；该 PA（`vs_l0_test[0x100]` 未用槽位）预置 `MAGIC = 0xA5A5DEADBEEF1234` |
| 改前 | LLPTW 输出 `af=0/gaf=0`，但合并响应 `s1_af=1` → DTLB `af_ld=1` → `mcause=5` |
| 改后 | 合并响应 `s1_af=0` → load 正常完成，读回 `MAGIC` |

## 测试程序

`pr3331_repro.S` 在 VS 模式发两个 load，用 `mcause`/`mepc` 区分：

| case | VA | stage-1 PTE | 期望 |
|---|---|---|---|
| case1（对照） | `0x80006000` | `vs_l0_code[6]`，普通 4K identity 叶（`ppn_high=0`） | 两版都 load 成功，`ecall` 回 M 打印 `PASS case1 normal-4k-stage1-load`，再重入 VS |
| case2（触发） | `0x80208800` | `vs_l0_test[8]`，`PPN=0x80014`、`PTE[34]=1` | 改前 `FAIL pr3331 phantom af ... mcause=0x5`；改后 `PASS pr3331 ... val=0xa5a5deadbeef1234` |

`trap_m` 按 `mcause` 分支：10 → 用 `mepc` 核对是 case1 还是 case2 的 `ecall`
（case1 打印后重入 VS；case2 打印 PASS + 读回值）；其他 cause（即 5）→ 打印
`FAIL ... mcause=` / ` mtval=`。打印后 `j halt`，两版都正常 HIT GOOD TRAP。

页表布局（`.pt` 段由 `_harness/link.ld` 固定到 `0x80010000`）：

| 地址 | 内容 |
|---|---|
| `0x80010000` | `vs_root`（Sv39）：`[2]` → `vs_l1` |
| `0x80011000` | `vs_l1`：`[0]` → `vs_l0_code`，`[1]` → `vs_l0_test` |
| `0x80012000` | `scratch`（本程序未用，仅占位保持地址一致） |
| `0x80013000` | `vs_l0_code`：512 个 identity 4K 叶（覆盖代码与 case1 数据） |
| `0x80014000` | `vs_l0_test`：`[8]` 是触发 PTE，`[0x100]` 放 `MAGIC` |
| `0x80018000` | `g_root`（Sv39x4，16 KiB）：`[2]` 是 1G identity 叶 |

**两个坑（都踩过）：**

- `trap_m` 必须 4 字节（这里 64 字节）对齐：`mtvec` 低两位是 MODE，放在
  `0x...8e` 之类会跳飞；
- `puts`/`puthex` 会踩 `t0`：进 trap 后先把 `mcause`/`mtval` 存到 `s2`/`s4`
  再打印。


## 复现结果


| emu | 含 4ed5afbd | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `62014f7c` | 否 | 906 | 14,597 | `PASS case1 normal-4k-stage1-load` + **`FAIL pr3331 phantom af on legal high-ppn stage1 PTE, mcause=0x0000000000000005`** / `mtval=0x0000000080208800` | BUG |
| `4ed5afbd` | 是 | 766 | 13,880 | `PASS case1 normal-4k-stage1-load` + **`PASS pr3331 high-ppn stage1 leaf translated (no phantom af), val=0xa5a5deadbeef1234`** | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x800002b0`），不是超时。`0x800002b0` 是
`not_ecall` 分支打印完后的 `halt` 循环（`0x8000008e` 才是 case2 的 `ld`）。

## 波形证据

直接用最终 bin 采波形（不是探针），窗口 `10380–10570`：


（`#N` 即仿真周期；VCD 体积约 120 MB/190 周期，分析完已删除。）

| emu | t | 实例.信号 | 值 | 含义 |
|---|---|---|---|---|
| 两版 | 10454 | `ptw.ptw.llptw.io_in_valid` | 1 | case2（VA `0x80208800`）的 stage-1 walk 进入 LLPTW |
| 两版 | 10460 | `core.auto_memBlock_ptw_to_l2_buffer_out_a_bits_address` | `0x80014040` | 取 PTE：`vs_l0_test[8]` 的地址 |
| 两版 | 10511 | `ptw.ptw.llptw.io_mem_resp_valid` | 1 | PTE 返回 |
| 两版 | **10512** | `llptw.io_out_valid` / `io_out_bits_af` / `io_out_bits_h_resp_gaf` / `io_out_bits_req_info_vpn` / `io_out_bits_req_info_s2xlate` | `1 / 0 / 0 / 0x80208 / 0x3` | **LLPTW 自己认定无故障**（af=0, gaf=0），allStage |
| 两版 | **10514** | `memBlock.dtlb_ld_tlb_ld.io_ptw_resp_valid` / `io_ptw_resp_bits_s2xlate` | `1 / 0x3` | 合并后的响应送达 load 的 DTLB，仍是 allStage |
| 两版 | 10514 | `dtlb_ld.io_ptw_resp_bits_s1_entry_ppn` / `s1_ppn_low_0` | `0x10002 / 0x4` | 合并响应里 stage-1 PPN = `0x80014`（GPA `0x80014000`） |
| 两版 | 10514 | `dtlb_ld.io_ptw_resp_bits_s2_gaf` | `0` | **G-stage 没有 fault**，af 不可能来自 s2 |
| 改前 | **10514** | **`dtlb_ld.io_ptw_resp_bits_s1_af`** | **1** | **缺陷：从 stage-1 PTE 的 `ppn_high` 重新推出 af** |
| 改后 | 10514 | 同上 | **0** | 修复后 allStage 下不再看 `isAf()` |
| 改前 | 10517 | `memBlock.LoadUnit_2.io_tlb_resp_bits_excp_0_af_ld` | 1 | af 传到 load 的异常标志（改后该信号在窗口内不变） |
| 两版 | 10519 | `backend.io_mem_writebackLda_2_bits_debug_paddr` | `0x80014800` | 地址通路本身是对的：GPA `0x80014000+0x800` 经 1G identity 叶 |
| 改前 | 10527 | `csrMod.mcause` / `mepc` / `mtval` | `5 / 0x8000008e / 0x80208800` | `mepc` 正是 `vs_case2` 的 `ld t1,0(t0)`（见 disasm） |
| 改后 | — | 无 trap | — | load 读回 `0x80014800` 的 `MAGIC`，随后 `ecall` 进 case2 分支打印 PASS |

结论对应关系：

- **改动点取错误值**：同一拍（t=10512）LLPTW 输出 `af=0`、`gaf=0`，两版完全一致；
  两拍后的合并响应（t=10514）在改前变成 `s1_af=1`，改后保持 0——差异精确落在
  `L2TLB.scala` 那条 `ptw_resp.af := ... pte_in.isAf()` 上；
- **因果**：改前 t=10517 `af_ld=1`，t=10527 提交时 `mcause=5`、`mepc=0x8000008e`、
  `mtval=0x80208800`；改后 load 在 t=10517 正常 valid、t=10519 写回 PA
  `0x80014800`，程序打印 `val=0xa5a5deadbeef1234`；
- **排除 G-stage 故障**：两版 `s2_gaf=0`，说明这不是 #3298 那类 last-stage
  fault，而是纯 stage-1 PTE 位解释错误；
- **排除恒错**：case1（普通叶，`ppn_high=0`）两版都 `PASS case1`；`s1_af`
  不是恒 1，只在触发 PTE 上出现差异。

## 结论

**`reproduced`**：

- 正向：`62014f7c`（不含修复）上打印
  `FAIL pr3331 ... mcause=0x5`（mtval=`0x80208800`），正常 `HIT GOOD TRAP`；
- 反向：`4ed5afbd`（就是修复提交）上同一个 bin 打印
  `PASS pr3331 ... val=0xa5a5deadbeef1234`，正常 `HIT GOOD TRAP`；
- 机制：波形显示 LLPTW 的输出 `af=0/gaf=0`，故障由合并响应阶段
  `pte_in.isAf()` 注入 `s1_af=1`，再经 DTLB 变成 `af_ld` 和 `mcause=5`；
- 版本归属：`git log 62014f7c..4ed5afbd` **只有 1 个提交**，即 `4ed5afbd`
  本身（改 `cache/mmu/` 下 4 个文件：L2TLB、MMUBundle、PageTableCache、
  PageTableWalker），范围干净，不可能混入其它改动。

## 备注（测试设计上的诚实说明）

修复后 `LLPTW` 对 `isAf` 的 stage-1 PTE 仍然会**跳过** last-stage G-stage walk
（这是 #3298 引入、#3331 没有改的条件）。为了不让这个未修复的旁路干扰观测，
本程序的触发 PTE 特意让 `PPN` 等于它自己所在 L0 页表页的 PPN（`0x80014`），
于是“跳过 G-stage、直接用 PTE 的 PPN 当物理地址”和“正确做 G-stage 翻译”得到的
地址恰好相同（都是 `0x80014800`）。因此本程序验证的是 **af 这一个架构可见位**
的误判，而不是地址通路；改前 load 的 `debug_paddr` 同样是 `0x80014800`，
异常来自 af 标志而非取错地址。
