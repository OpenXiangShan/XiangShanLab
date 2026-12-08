# #3342 MMU/RVH：G-stage 在 stage-1 根级叶上 fault 时回错 S1 响应（fake_pte 的 A=0 把 guest-page fault 变成 page fault）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`cc72e3f5545e8d353b941655033aa634bceb00a2`（2024-08-06 12:57，
  “PTW, RVH: fix the error S1 resp when gpf happened and s1_level == 0 (#3342)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3342
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3174481be8623649d45fd8c63c59a7bfadd3bbc3`
  （RTL `3174481b`，`bugs_from_pr` 序号 7；已用 `git merge-base --is-ancestor`
  确认它是修复提交的**直接父提交**，也就是修复前的精确状态）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-1c6572a60e0280d38a76fba88d647f136635e60c`
  （RTL `1c6572a6`，manifest 序号 8；修复提交 `cc72e3f55` 是它的祖先）
- 测试程序：`pr3342_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3342_repro.baseline.log`（FAIL）、`pr3342_repro.fixed.log`（PASS）
- 类别：`mmu`（`cache/mmu/PageTableWalker.scala` 的 PTW 响应内容，功能缺陷）

## 缺陷（来自 diff）

修复前，PTW 在 **G-stage 翻译 fault 且 stage-1 walk 停在 level 0**
（本代码 `level` 从根往下数，0 = Sv39 的 1GB 根级叶）时，无论是否已经取到
真正的 stage-1 PTE，都无条件把 `fake_pte` 放进响应：

```scala
// PageTableWalker.scala（改前）
val fake_pte = 0.U.asTypeOf(pte)
fake_pte.perm.v := true.B
fake_pte.perm.r := true.B
fake_pte.perm.w := true.B
fake_pte.perm.x := true.B
ptw_resp.apply(..., Mux(guest_fault && level === 0.U, fake_pte, pte), ...)

// 改后：只有真的没取到 PTE 时才用 fake_pte
val pte_valid = RegInit(false.B)
ptw_resp.apply(..., Mux(pte_valid, pte, fake_pte), ...)
// req 进 PTW 时 pte_valid := false.B；mem_addr_update（PTE 已返回）时 pte_valid := true.B
```

`fake_pte` 是“权限全开（V/R/W/X=1）、但 **A=0、D=0**、PPN=0”的占位 PTE。
下游 `TLB.scala` 对 A=0 的 stage-1 条目会走“软件更新 A/D”的路径：

```scala
// TLB.scala（bug 版本 3174481b）
val ldUpdate = !perm.a && TlbCmd.isRead(cmd) && !TlbCmd.isAmo(cmd)   // :235
val hasPf = (ldPf || ldUpdate || ...) && s1_valid && !af              // :263
resp(idx).bits.excp(nDups).pf.ld  := (ldPf || ldUpdate) && s1_valid && !af   // :264
resp(idx).bits.excp(nDups).gpf.ld := (ldGpf || g_ldUpdate) && s2_valid && !af && !hasPf // :271
```

于是改前：`fake_pte` 的 A=0 → `ldUpdate=1` → `hasPf=1`，**把真正的 G-stage fault
压掉**，报 stage-1 page fault（`mcause=13`）。改后：响应里是真实的叶 PTE
（A=D=1），`hasPf=0`，正确报 guest-page fault（`mcause=21`）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
- **C2**：stage-1 页表在**根级**就是叶（Sv39 的 1GB 页，本代码 `s1_level == 0`）；
- **C3**：该叶 PTE 的 PPN 对应的 GPA 在 G-stage 中**未映射**（G-stage walk fault）；

### 原始说明

1. VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
2. stage-1 页表在**根级**就是叶（Sv39 的 1GB 页，本代码 `s1_level == 0`）；
3. 该叶 PTE 的 PPN 对应的 GPA 在 G-stage 中**未映射**（G-stage walk fault）；
4. 改前 PTW 在这一拍回 `fake_pte`（A=0、D=0、PPN=0），而不是取到的真实 PTE。

| 项 | 值 |
|---|---|
| VA（触发） | `0x40006000`（vpn = 1/0/6，`s1_entry_tag = vpn>>3 = 0x8000`） |
| stage-1 页表 | `vs_root[1]` 就是叶（`0x80010008`，PTE=`0x100000CF`，PPN=`0x40000`，R/W/X/A/D 全 1）→ GPA `0x40000000+0x6000` |
| G-stage | `g_root`（Sv39x4，`0x80018000`）只映射 `[2]`（`0x80000000` 起的 1GB）；`[1]`（GPA `0x40000000`）保持无效 → gpf |
| 改前 | PTW 回 `fake_pte`：perm r/w/x=1、**a=0/d=0**、ppn=0 → TLB `ldUpdate=1`、`hasPf=1` → `mcause=13`（load page fault） |
| 改后 | PTW 回真实 PTE：perm a=1/d=1、ppn=`0x40000` → `hasPf=0` → `mcause=21`（load guest-page fault） |

## 测试程序

`pr3342_repro.S` 在 VS 模式发两个 load，用 `mcause` 区分：

| case | VA | stage-1 PTE | 期望 |
|---|---|---|---|
| case1（对照） | `0x80006000` | `vs_l0_code[6]`，普通 4K identity 叶（PPN `0x80006`） | 两版都 load 成功，`ecall` 回 M 打印 `PASS case1 normal-4k-stage1-load`，再重入 VS |
| case2（触发） | `0x40006000` | `vs_root[1]` 根级 1GB 叶，PPN `0x40000`；GPA `0x40000000` 在 G-stage 未映射 | 改前 `FAIL ... misreported as stage-1 page fault, mcause=0xd`；改后 `PASS ... correctly reported as guest-page fault, mcause=0x15` |

`trap_m` 按 `mcause` 分支：10 → 核对 `mepc == ecall1_site` 后打印 case1 PASS 并重入
VS；21 → 打印 PASS + `mcause`；13 → 打印 FAIL + 说明 + `mcause`；其他 → 打印 FAIL
+ `mcause/mepc/mtval`。打印后 `j halt`，两版都正常 HIT GOOD TRAP。

页表布局（`.pt` 段由 `_harness/link.ld` 固定到 `0x80010000`）：

| 地址 | 内容 |
|---|---|
| `0x80010000` | `vs_root`（Sv39）：`[1]` 是 1GB 叶（PPN `0x40000`），`[2]` → `vs_l1` |
| `0x80011000` | `vs_l1`：`[0]` → `vs_l0_code` |
| `0x80012000` | `pad1`（占位，保证下面的地址） |
| `0x80013000` | `vs_l0_code`：512 个 identity 4K 叶（覆盖 VS 代码与 case1 数据） |
| `0x80014000` | `pad2`（占位，保证 `g_root` 落在 `0x80018000`） |
| `0x80018000` | `g_root`（Sv39x4，16 KiB）：`[2]` 是 1GB identity 叶；`[1]` 无效 |

**三个坑（都踩过）：**

- `.pt` 段的页必须显式占位：最初没有 `pad1/pad2` 时，`vs_l1[0]` 指向的
  `0x80013000` 实际是空洞、`g_root` 也落到了 `0x80014000` 而不是 `mmu_setup`
  传入的 `0x80018000`，导致**第一次进 VS 取指就 instruction access fault**
  （两版都是 `mcause=1, mepc=mtval=0x80000040`）——这与缺陷无关，是程序的页表布局
  写错；补上两个占位页后一次通过；
- `trap_m` 必须 4 字节（这里 64 字节）对齐：`mtvec` 低两位是 MODE；
- `puts`/`puthex` 会踩 `t0`：进 trap 后先把 `mcause/mtval/mepc` 存到 `s2/s4/s5`
  再打印。


## 复现结果


| emu | 含 cc72e3f55 | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `3174481b` | 否（恰为修复的父提交） | 1,265 | 16,679 | `PASS case1 normal-4k-stage1-load` + **`FAIL pr3342 G-stage unmapped leaf misreported as stage-1 page fault (fake_pte A=0), mcause=0x000000000000000d`** / `mepc=0x80000086` / `mtval=0x40006000` | BUG |
| `1c6572a6` | 是 | 1,210 | 16,319 | `PASS case1 normal-4k-stage1-load` + **`PASS pr3342 G-stage unmapped leaf correctly reported as guest-page fault, mcause=0x0000000000000015`** / 同一 `mepc`/`mtval` | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x800002ee`），不是超时。`mepc=0x80000086`
正是 `vs_case2` 的 `ld t1,0(t0)`（见 disasm）。

## 波形证据

直接用最终 bin 采波形，窗口 `10250–10560`：


（`#N` 即仿真周期；每个 VCD 约 146 MB/310 周期，分析完已删除。）

| emu | t | 实例.信号 | 值 | 含义 |
|---|---|---|---|---|
| 两版 | — | `ptw.ptw.ptw.io_resp_bits_resp_entry_0_tag` / `_s2xlate` | `0x8000` / `0x3` | 同一笔请求：VPN `0x40006`（tag=vpn>>3），allStage |
| 改前 | **10480** | `ptw.ptw.ptw.io_resp_bits_resp_entry_0_{perm_a,perm_d,perm_r,perm_w,perm_x,ppn}` | `0/0/1/1/1/0` | **PTW 输出了 fake_pte**：权限全开但 A=D=0、PPN=0 |
| 改后 | 10475 / 10494 | 同上 | `1/1/1/1/1/0x8000` | **PTW 输出真实叶 PTE**：A=1、D=1、PPN=`0x40000>>3`=`0x8000` |
| 改前 | 10482 | `memBlock.dtlb_ld_tlb_ld.io_ptw_resp_bits_s1_entry_{perm_a,perm_d,ppn}` + `_s2_gpf` | `0 / 0 / 0` + `1` | 合并响应把 fake_pte 送进 DTLB，同时带 gpf |
| 改后 | 10477 / 10496 | 同上 | `1 / 1 / 0x8000` + `1` | 真实 PTE 送进 DTLB，同样带 gpf |
| 改前 | **10486** | `memBlock.LoadUnit_2.io_tlb_resp_bits_excp_0_{pf_ld,gpf_ld}` | **`1 / 0`** | 最终交给 load 的是 stage-1 page fault |
| 改后 | **10481 / 10500** | 同上 | **`0 / 1`** | 最终交给 load 的是 guest-page fault |
| 改前 | 10490 后（CSR） | `csrMod.mcause` | `13` | `mcause=0xd` |
| 改后 | 10509（CSR） | `csrMod.mcause` | `21` | `mcause=0x15` |

结论对应关系：

- **改动点取错误值**：两版 PTW 响应携带的 stage-1 条目在同一请求（tag `0x8000`、
  allStage、s2_gpf=1）上分别为 fake_pte（a=d=0, ppn=0）和真实 PTE（a=d=1,
  ppn=`0x40000`）——差异精确落在 `PageTableWalker.scala` 的
  `Mux(pte_valid, pte, fake_pte)` 这一行；
- **因果**：改前 A=0 → TLB `ldUpdate=1` → `hasPf=1`，`gpf.ld` 被
  `&& !hasPf` 压掉（`TLB.scala:263/271`），LoadUnit_2 收到 `pf_ld=1, gpf_ld=0`，
  提交时 `mcause=13`；改后 A=1 → `hasPf=0`，`gpf_ld=1`，`mcause=21`；
- **排除“G-stage 没 fault”**：两版合并响应的 `s2_gpf` 都是 1，说明 G-stage
  walk 确实 fault，问题只在 stage-1 响应内容；
- **排除恒错**：case1（普通 4K 叶、A=D=1）两版都 PASS；只有“根级叶 + G-stage
  fault”这一组合出现差异。

## 结论

**`reproduced`**：

- 正向：`3174481b`（修复的父提交，不含修复）上打印
  `FAIL pr3342 ... mcause=0xd`（`mtval=0x40006000`），正常 `HIT GOOD TRAP`；
- 反向：`1c6572a6`（含 `cc72e3f55`）上同一个 bin 打印
  `PASS pr3342 ... mcause=0x15`，正常 `HIT GOOD TRAP`；
- 机制：波形显示 PTW 在 G-stage fault 但 `s1_level==0` 时改前回 fake_pte
  （A=D=0），下游 TLB 的 `ldUpdate`/`hasPf` 把 gpf 改写成 pf；
- 版本归属：bug emu `3174481b` 是修复提交 `cc72e3f55` 的**直接父提交**；
  `1c6572a6` 与它之间另有 5 个提交（IFU/ICache/ROB/NoC/Backend），都
  `git show --stat` 过，没有一条触及 `cache/mmu/`，且观测到的
  “fake_pte vs 真实 PTE”差异与 diff 的改动行逐位对应。

## 备注（测试设计上的诚实说明）

- 本程序把 stage-1 叶放在**根级**（1GB），是为了让 `guest_fault` 发生在
  `level === 0.U`——旧代码只在此时用 `fake_pte`；更深层级的叶不会触发这条路径。
- 触发 PTE 故意不在 G-stage 里映射，因此**不应该**读回任何数据；两版都停在
  翻译阶段（`mtval` 是 VA，`mepc` 是那条 `ld`），区别只在异常号。
- 改后 emu 上 PTW 有两拍有效响应（10475、10494）：前一次带 `miss=1`，
  后一次 `miss=0` 才是最终交付；两拍内容一致（真实 PTE），不影响结论。
