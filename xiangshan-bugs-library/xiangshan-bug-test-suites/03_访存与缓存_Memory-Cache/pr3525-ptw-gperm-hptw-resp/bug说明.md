# #3525 PTW：G 阶段“隐式 load”权限失败只进了 guestFault，没有写回 `hptw_resp.gpf`——VS 取指拿到无故障的伪造翻译

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`8deba9968cfd5b9809d0030bbbf73014e90ac49a`
  （2024-09-10 11:19:07，“fix(PTW, RVH): delete the check_g_perm
  reg that is useless (#3525)”，author Xiaokun-Pei）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3525
- 清单条目（`build/manifest.tsv` 第 60 行 / 序号 59）：
  “出现 Bug 时的 RTL 版本号 `0709d54acf9b3f6881b09b7a3062d7adaa991fa0`”
- Bug 版本 emu：`emu-0709d54acf9b3f6881b09b7a3062d7adaa991fa0`
- 反向对照 emu：`emu-65e844f982cc692244731c16817d9ab7f158bfb0`
  （修复提交本身没有 emu，这是**已知最早含该修复的 emu**；`0709d54a → 65e844f9`
  之间共 4 个提交——`8deba996` 本 PR、`0d7009bf` ci 脚本、
  `248b9a04`/`65e844f9` ROB，后三个不碰 MMU。`git diff --stat 0709d54a 65e844f9
  -- src/main/scala/xiangshan/cache/mmu` 的输出恰好只有
  `PageTableWalker.scala | 14 +++++---------`（5 增 9 删），即本 PR）
- 测试程序：`pr3525_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3525_repro.baseline.log`、`pr3525_repro.fixed.log`
- 类别：`MMU` / `PTW` / RVH 两阶段翻译；`PageTableWalker.scala` 的
  G 阶段权限检查与 `hptw_resp` 回填，`TLB.scala` 的 `perm_check`

## 缺陷（来自 diff）

`PTW` 在经 HPTW 取“支撑 VS 页表页的 G 阶段 PTE”时，会把这次隐式访存当成
**load** 检查权限：

```scala
val g_perm_fail = !io.hptw.resp.bits.h_resp.entry.perm.get.r &&
                  !(io.csr.priv.mxr && io.hptw.resp.bits.h_resp.entry.perm.get.x)
```

旧版把它存进单独寄存器 `check_g_perm_fail`，只参与 `guestFault`：

```diff
--- a/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
-  val check_g_perm_fail = RegInit(false.B)
-  val guestFault = hptw_pageFault || hptw_accessFault || check_g_perm_fail || gvpn_gpf
+  val guestFault = hptw_pageFault || hptw_accessFault || gvpn_gpf
@@ when(io.hptw.resp.fire && w_hptw_resp === false.B) {
-    hptw_pageFault := io.hptw.resp.bits.h_resp.gpf
-    hptw_accessFault := io.hptw.resp.bits.h_resp.gaf
-    hptw_resp := io.hptw.resp.bits.h_resp
     w_hptw_resp := true.B
     val g_perm_fail = !...r && !(mxr && ...x)
-    check_g_perm_fail := g_perm_fail
+    hptw_pageFault := io.hptw.resp.bits.h_resp.gpf || g_perm_fail
+    hptw_accessFault := io.hptw.resp.bits.h_resp.gaf
+    hptw_resp := io.hptw.resp.bits.h_resp
+    hptw_resp.gpf := io.hptw.resp.bits.h_resp.gpf || g_perm_fail
```

关键在最后一行：**旧版返回给 L1TLB 的 `hptw_resp.gpf` 里没有这一位**。
`guestFault` 新旧完全相同（`hptw_pageFault` 吸收了 `g_perm_fail`），所以走表
中止时机、`normal_resp`、LLPTW 门控都不变——唯一的语义差异就是
`hptw_resp.gpf`。

## 机制（`0709d54a` 的行号）

1. VS 取指 VA `0x40000000`（`vsatp = Sv39`），VS 走表第一件事是读 VS 根表项
   `vs_root[1]`，GPA `0x90000008`；该 GPA 由 G 阶段（`hgatp = Sv39x4`）翻译到
   PA `0x80013008`。支撑这个 VS 页表页的 G 阶段叶子（`PageTableWalker.scala:307`
   的 `w_hptw_resp === false.B` 块）就是 `g_perm_fail` 检查的对象：它的
   `R=0, X=1, U=1, A=1, D=1`，是**合法的 G 阶段叶子**
   （`isGpf = 0`、`isAf = 0`，HPTW 本身不报错），但 `MXR=0` 时隐式 load 检查
   失败（`r=0`）→ `g_perm_fail = 1`。
2. 旧版：`check_g_perm_fail = 1` → `guestFault = 1`，`normal_resp`
   （`:201`）触发、走表中止；但 `io.resp.bits.resp`（`:205`）在
   `guestFault && !pte_valid` 时返回请求自带的 `stage1`，冷 miss 时就是
   `fake_pte`（`:196-200`：`v=0, r=w=x=a=d=1`，与 `ptw_resp.pf=0`），而
   `io.resp.bits.h_resp`（`:206`）里的 `gpf` 仍是 HPTW 判的 0。
3. L1ITLB 的 `perm_check`（`TLB.scala:274-330`）用这组响应独立检查：
   - stage 1：`instrPermFail = !(modeCheck && perm.x) = 0`（fake_pte `x=1`）；
   - stage 2：`gpf = g_perm.pf = hptw_resp.gpf = 0`，
     `g_instrPermFail = !g_perm.x = 0`（G 叶子 `x=1`）；
   - 于是 `ldPf/stPf/instrPf/instrGpf` 全为 0，翻译被接受，
     `paddr = Cat(stage2.genPPNS2(...), off)`（`TLB.scala:399-404`）=
     `0x80013000 + off`，即 G 叶子指向的物理页。
4. 新版：`hptw_resp.gpf := h_resp.gpf || g_perm_fail = 1` → L1ITLB 看到
   `g_perm.pf = 1` → `instrGpf = 1` → **指令 guest page fault（cause 0x14）**。

**为什么这里能观察到**：本次访问类型是**取指**，只需要 `X`；而 PTW 的隐式
访问按 load 检查，需要 `R`（`MXR=0`）。同一个 X-only G 叶子对“TLB 自己的
取指检查”是通过的，对“PTW 的隐式 load 检查”是失败的——两条检查分叉时，
`hptw_resp.gpf` 就是唯一防线，旧版把它丢了。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6 ∧ C7 ∧ C8

共 8 个条件必须同时成立。

- **C1**：翻译模式 = `vsatp = Sv39`，`hgatp = Sv39x4`，`allStage`，`MXR=0`
- **C2**：访问类型 = VS-S 模式取指（指令，只需 X）
- **C3**：违规 G 叶子 = VS 根页（GPA `0x90000000-0x90000fff`）的 4KB 叶子 `0x20004CD9`：`R=0,W=0,X=1,U=1,A=1,D=1`
- **C4**：`isGpf(0)` / `isAf()` = 都为 0（合法叶子；`U/A/D` 齐、`PPN` 不越界）
- **C5**：PTW 隐式 load 检查 = `!r && !(mxr && x) = 1` → `g_perm_fail = 1`
- **C6**：TLB 自身 stage2 取指检查 = `g_instrPermFail = !x = 0`，`gpf = g_perm.pf`（= 旧 0 / 新 1）
- **C7**：失败位置 = 第 2 级（VS 根页）页表页的 G 阶段翻译，PTW 自身走表（`w_hptw_resp` 通道），`pte_valid = 0`
- **C8**：受害者 = 被映射到 PA `0x80013000` 的 VS 根页；VS 取指实际执行该页内容

### 原始说明

| 条件 | 本程序的取值 |
|---|---|
| 翻译模式 | `vsatp = Sv39`，`hgatp = Sv39x4`，`allStage`，`MXR=0` |
| 访问类型 | VS-S 模式取指（指令，只需 X） |
| 违规 G 叶子 | VS 根页（GPA `0x90000000-0x90000fff`）的 4KB 叶子 `0x20004CD9`：`R=0,W=0,X=1,U=1,A=1,D=1` |
| `isGpf(0)` / `isAf()` | 都为 0（合法叶子；`U/A/D` 齐、`PPN` 不越界） |
| PTW 隐式 load 检查 | `!r && !(mxr && x) = 1` → `g_perm_fail = 1` |
| TLB 自身 stage2 取指检查 | `g_instrPermFail = !x = 0`，`gpf = g_perm.pf`（= 旧 0 / 新 1） |
| 失败位置 | 第 2 级（VS 根页）页表页的 G 阶段翻译，PTW 自身走表（`w_hptw_resp` 通道），`pte_valid = 0` |
| 受害者 | 被映射到 PA `0x80013000` 的 VS 根页；VS 取指实际执行该页内容 |

## 测试程序

`pr3525_repro.S` 用 `_harness/common.inc`，M → HS → VS-S 三级：

- **M**：`pmpaddr0=-1`、`pmpcfg0=0x0F`、`medeleg=0x00B0B004`
  （cause 20/21/23 等委派给 HS，bit 3 断点不委派）、`mideleg=0`，
  `mret` 进 HS；
- **HS**：`satp=0`（恒等映射）、`hgatp = Sv39x4 | root_tbl`、
  `vsatp = Sv39 | 0x90000`，`hfence.gvma` + `sfence.vma`，打印
  `hgatp/vsatp` 和 PA `0x80013000` 处的着陆字；
  `hstatus.SPV=1`、`sstatus.SPP=1`，`sepc=0x40000000`，`sret` 进 VS-S；
- **VS-S**：从 VA `0x40000000` 取指。旧版会执行着陆页里的
  `addi a3,x0,0x525` + `ebreak`（见下），新版第一步就报 cause 0x14；
- **HS trap**：`scause=20` → 打印 `scause/sepc/stval/htval` +
  `PASS pr3525`；其他 → `H_OTHER` + `BUG pr3525`；
- **M trap**：`mcause=3` 且 `mepc ∈ {0x40000000, 0x40000004}`（VS 里执行了
  ebreak）→ 打印 `mcause/mepc/a3` + `BUG pr3525`；其他 → `M_OTHER` +
  `BUG pr3525`。

页表（`.section .pt`，放在 `0x80010000`；`vs_root` 同时充当着陆页）：

| 地址 | 内容 |
|---|---|
| `0x80010000` G 根（Sv39x4，16KB） | `[1]=0x100000DF`（1GB 叶子 → PA `0x40000000`，UART）；`[2]=0x20004401` → `g_l1` |
| `0x80011000` `g_l1` | `[0]=0x200000DF`（2MB 叶子 → PA `0x80000000`）；`[0x80]=0x20004801` → `g_l0`（GPA `0x90000000` 起） |
| `0x80012000` `g_l0` | `[0]=0x20004CD9` → PA `0x80013000`，**X-only（R=0）** 4KB 叶子 |
| `0x80013000` `vs_root`（GPA `0x90000000`） | `+0: addi a3,x0,0x525`（`0x52500693`）；`+4: ebreak`（`0x00100073`） |

VA `0x40000000` 的 `vpn2 = 1`，所以 VS 走表要读的根表项是 `vs_root[1]`
（GPA `0x90000008`，PA `0x80013008`）——这正是修复版 `htval` 指向的地址。
两个 RTL 都在“读这一项”的 G 阶段翻译处失败，VS 根表项本身从未被当作 PTE
使用。

## 复现结果

同一份 bin（`pr3525_repro.bin`）、同样参数 `--no-diff -C 400000`，
两版 emu 各重复跑 2 次（同一 emu 两次运行的程序输出、instrCnt、cycleCnt、
全部约 3.0 万条 perf 计数器逐字节一致）：

| emu | 角色 | VS 侧结果 | 结论行 | instrCnt | cycleCnt |
|---|---|---|---|---|---|
| `emu-0709d54a…` | 清单 bug 版本 | 执行 PA `0x80013000`：`a3=0x525`，随后 `0x80013004` 的 ebreak | `BUG pr3525` | 1,205 | 15,190 |
| `emu-65e844f9…` | 含修复 | 取指被拒：`scause=0x14` | `PASS pr3525` | 1,339 | 15,895 |

两版都 `HIT GOOD TRAP at pc = 0x80000386`（不是超时）。

基线（`pr3525_repro.baseline.log`，节选）：

```text
HGATP 0x8000000000080010
VSATP 0x8000000000090000
LAND 0x0010007352500693        # 0x80013000 的着陆字：低 32 位 addi, 高 32 位 ebreak
VS_RAN 0x0000000000000003      # mcause = 3 (breakpoint, 从 VS 陷入 M)
0x0000000040000004             # mepc
0x0000000000000525             # a3: 着陆页里的 addi 确实执行了
BUG pr3525
Core 0: HIT GOOD TRAP at pc = 0x80000386
Core-0 instrCnt = 1,205, cycleCnt = 15,190, IPC = 0.079329
```

修复版（`pr3525_repro.fixed.log`，节选）：

```text
HGATP 0x8000000000080010
VSATP 0x8000000000090000
LAND 0x0010007352500693
H_GPF 0x0000000000000014       # scause = instruction guest-page fault
0x0000000040000000             # sepc
0x0000000040000000             # stval
0x0000000024000002             # htval = GPA 0x90000008 >> 2（VS 根表项 [1]）
PASS pr3525
Core 0: HIT GOOD TRAP at pc = 0x80000386
Core-0 instrCnt = 1,339, cycleCnt = 15,895, IPC = 0.084240
```

`a3=0x525` 与 `mepc=0x40000004` 一起证明：旧版 VS 取指真的落在 PA
`0x80013000`，顺序执行了着陆页的两条指令。修复版 `htval` 把失败点精确指到
GPA `0x90000008`——即 VS 走表隐式读 VS 根表项 `[1]` 的那次访存。

### 机制证据（perf 计数器）

两版 emu 的 MMU 范围 diff 只有本 PR，下列计数器把差异定位到“TLB 是否看到
gpf”上：

| 计数器 | bug `0709d54a` | 修复 `65e844f9` | 含义 |
|---|---|---|---|
| `frontend.itlb: ptw_resp_count` | **1** | **2** | 修复版收到 gpf 后，L1ITLB 为填 `htval` 重发 `getGpa` 请求 |
| `frontend.itlbRepeater1: ptw_req_count` | 1 | 2 | 同上（repeater 侧） |
| `memBlock.ptw.ptw: req_count0` | 1 | 2 | PTW 收到的请求数 |
| `memBlock.ptw.ptw.ptw: fsm_count` | **1** | **2** | 走表次数：修复版多一次（取 GPA） |
| `memBlock.ptw.ptw: mem_count` | **3** | **3** | 页表内存访问次数**相同**（root→g_l1→g_l0） |
| `memBlock.ptw.ptw: mem_cycle` | 147 | 147 | 页表访存周期相同 |
| `memBlock.ptw.ptw.cache: access` | 3 | 6 | 第二次走表全部命中 cache |
| `memBlock.ptw.ptw.cache: pte_hit` / `l0_hit` | 0 / 0 | **1 / 1** | 取 GPA 的第二次走表命中页表 cache |
| `memBlock.ptw.ptw.cache: l0/l1/l2Refill` | 1/1/1 | 1/1/1 | 两版填表相同 |

即：**走表到失败点为止的两版行为完全一样**（3 次页表访存、147 周期、同样的
refill），差异只在响应里的 `gpf`——修复版 TLB 判定指令 guest page fault 并
为 `htval` 再要一次 GPA，旧版认为翻译成功、不再请求。

## 与 #3512 / #3524 的关系

- `0709d54a` 已含 #3512 的修复（`fffcb38c`）。#3512 的 README 把违规 G 叶子
  放在 **LLPTW 路径**，理由是：#3512 单独存在时，PTW 侧（`w_hptw_resp`）那条
  检查只进 `guestFault`，不写回 `hptw_resp`，要等 #3525 才补上
  （`PageTableWalker.scala:308`）。本程序给出的是这条 PTW 侧路径在
  **“取指 + X-only G 叶子”** 组合下的可见反例：TLB 自己的取指检查通过、
  只有 PTW 的隐式 load 检查失败，缺失的 `gpf` 因此成为唯一防线；
- 两版 LLPTW 分支本来就会写 `entries(i).hptw_resp.gpf`（`0709d54a` 与
  `65e844f9` 的第 696/692 行相同），所以本程序特意把违规叶子放在
  **PTW 自身走表**（`w_hptw_resp === false.B`）的根页上，绕开 LLPTW；
- 与 #3524（`0709d54a` 就是它的修复提交）改动互不重叠：那一个是
  `isAf()/isStage1Gpf()` 不看 V 位，本 PR 是 `hptw_resp.gpf` 回填。

## 结论

**`reproduced`**：

- diff 把“G 阶段隐式 load 权限失败”从独立寄存器并入 `hptw_pageFault`，并新增
  `hptw_resp.gpf := h_resp.gpf || g_perm_fail`；旧版这一位缺失；
- 程序把 X-only 的 G 阶段叶子放在 VS **根页表页**上，用指令取指触发——
  TLB 自己的检查（只需 X）通过，PTW 的隐式 load 检查（需要 R）失败；
  同一个 bin 上 bug 版执行了着陆页（`a3=0x525`、`mepc=0x40000004`、`mcause=3`），
  修复版报 `scause=0x14`、`htval=0x90000008>>2`，正向 `BUG`、反向 `PASS`，
  两版都 `HIT GOOD TRAP`（非超时）；
- 机制侧：两版页表访存（`mem_count=3`、`mem_cycle=147`、refill 1/1/1）完全
  相同，只有修复版在 `gpf` 后多一次 `getGpa` 走表
  （`itlb.ptw_resp_count 1→2`、`ptw.fsm_count 1→2`，且第二次全命中 cache），
  说明差异就是响应里的 gpf 位，而非走表过程；
- 反向对照 emu 的 MMU 范围只含本 PR（其余三个提交不碰 MMU），排除了其他 RTL
  差异的干扰。
