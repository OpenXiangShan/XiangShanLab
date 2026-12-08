# #3512 PTW/RVH：G 阶段支撑 VS 阶段页表访问的翻译应按“隐式 load”检查权限——G 阶段叶子 R=0 时 VS 取指仍然成功（执行流错误）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`fffcb38c7c6e94cbef89c65b72c233f2c553b70b`
  （2024-09-09 11:56，“fix(PTW, RVH): the pte of G-stage supporting
  VS-stage is load rather than original access type (#3512)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3512
- 清单条目（`build/manifest.tsv` 第 52 行 / 序号 51）：
  “出现 Bug 时的 RTL 版本号 `f0a51ebb6fbc6783613355431efe348ada857978`”
- Bug 版本 emu：`emu-f0a51ebb6fbc6783613355431efe348ada857978`
  （RTL `f0a51ebb`，**就是修复提交的直接父提交**：
  `git log -1 --format='%P' fffcb38c7c` → `f0a51ebb`）
- 修复版本 emu：`emu-37e0d55e65a10cc9f9095de41a6ccf93da4b520b`
  （RTL `37e0d55e65`，在修复提交之后只有两个无关提交：
  `7ab4517357` IssueQueue #3507、`37e0d55e65` CSR 的 VS 中断断言；
  `git log f0a51ebb..37e0d55e65` 共 3 个提交）
- 测试程序：`pr3512_repro.S`（`.elf/.bin/.disasm.txt` 同目录，
  `pr3512_repro.bin` md5 `5a9ced9ccb94cbc531140a5ca2407a9b`）
- 运行日志：`pr3512_repro.baseline.log`（改前）、`pr3512_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`MMU` / `PTW` / `LLPTW` 的 G 阶段权限检查 +
  RVH 全阶段翻译（**架构可见**：G 阶段页表项对“VS 页表页”的访问
  不可读（R=0，仅 X=1）时，改前版本仍然读出了该页并成功取指执行）

## 修复提交与所用 emu

`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`，28 行新增 /
21 行删除，两处关键改动：

**(1) PTW 侧（`w_hptw_resp` 路径，给 L1TLB 的最终 G 阶段响应）**

```diff
   when(io.hptw.resp.fire && w_hptw_resp === false.B) {
     hptw_pageFault := io.hptw.resp.bits.h_resp.gpf
     hptw_accessFault := io.hptw.resp.bits.h_resp.gaf
     hptw_resp := io.hptw.resp.bits.h_resp
     w_hptw_resp := true.B
+    val g_perm_fail = !io.hptw.resp.bits.h_resp.entry.perm.get.r && !(io.csr.priv.mxr && io.hptw.resp.bits.h_resp.entry.perm.get.x)
+    check_g_perm_fail := g_perm_fail
+    when(!(g_perm_fail || io.hptw.resp.bits.h_resp.gpf || io.hptw.resp.bits.h_resp.gaf)) {
       s_pmp_check := false.B
     }
   }
```

**(2) LLPTW 侧（页表页的 G 阶段翻译响应，给 L2TLB 的返回）**

```diff
   when (io.hptw.resp.fire) {
     for (i <- state.indices) {
       when (state(i) === state_hptw_resp && io.hptw.resp.bits.id === entries(i).wait_id && io.hptw.resp.bits.h_resp.entry.tag === entries(i).ppn) {
-        when (io.hptw.resp.bits.h_resp.gaf || io.hptw.resp.bits.h_resp.gpf) {
+        val check_g_perm_fail = !io.hptw.resp.bits.h_resp.entry.perm.get.r && !(io.csr.priv.mxr && io.hptw.resp.bits.h_resp.entry.perm.get.x)
+        when (check_g_perm_fail || io.hptw.resp.bits.h_resp.gaf || io.hptw.resp.bits.h_resp.gpf) {
           state(i) := state_mem_out
           entries(i).hptw_resp := io.hptw.resp.bits.h_resp
+          entries(i).hptw_resp.gpf := io.hptw.resp.bits.h_resp.gpf || check_g_perm_fail
```

提交信息引用了 RISC-V 特权级规范：为支撑 VS 阶段翻译而做的
G 阶段内存访问（例如读写 VS 页表）“权限检查按隐式 load/store 进行，
而不是按原始访问类型（取指/load/store）；但异常仍按原始访问类型报告”。

**与时序相关的两个后续提交（复现时必须知道）**

- `8deba9968c` #3525（2024-09-10，“delete the check_g_perm reg that is
  useless”）：把 PTW 侧的 `check_g_perm_fail` 寄存器删掉，改成
  `hptw_pageFault := gpf || g_perm_fail`、
  `hptw_resp.gpf := hptw_resp.gpf || g_perm_fail`。也就是说，
  **#3512 单独存在时，PTW 侧那条检查只影响 `guestFault`/`normal_resp`，
  并不会把 `gpf` 写进返回给 L1TLB 的 `hptw_resp`**——真正能在架构上
  看到“访存被拒”的只有 LLPTW 那条路径。本程序因此把违规叶子放在
  **VS 的 L0 页表页**上（由 LLPTW 取第 0 级 PTE），而不是放在
  VS root/L1 页表页上。
- `1cbe3869e6` #4754（2025-05-30，“fix(LLPTW): first_s2xlate_fault
  should be true when check_g_perm_fail”）：#3512 的 LLPTW 分支只把
  `entries(i).hptw_resp.gpf` 置 1，`entries(i).first_s2xlate_fault`
  仍只取 `gaf || gpf`。于是下游把这条目的 s1 PTE 当作“正常第一级
  PTE”去取块数据（该目的块数据并不存在，读出 0），第 1 级
  page fault（V=0）先命中，**报告成 `scause=12`（instruction page
  fault）而不是架构上应有的 `scause=20`（instruction guest-page
  fault）**。本程序的改后 emu（2024-09）没有 #4754，所以实测
  `scause=0xc`；两种 cause 都表示“这条取指被拒、VS 页没有执行”。

## 缺陷机制

RVH（`hgatp = Sv39x4`、`vsatp = Sv39`）时，VS 的三级页表本身位于
客户机物理地址（GPA），每次读页表项都要先做一次 G 阶段翻译：

1. VIPT 的 L1ITLB miss 后，L2TLB 向 PTW 发请求（本程序 VA
   `0x40000000`，VPN = {1, 0, 0}）。
2. root/L1 级的 VS 页表页由 PTW 的 `hptw` 端口做 G 阶段翻译
   （`s_hptw_req`/`s_last_hptw_req` 两级）。
3. 第 0 级 PTE 所在页（本程序 GPA `0x90001000`，PA `0x80018000`）
   由 **LLPTW** 批量取（一次 8 个 PTE 的 512 位块），它先对
   “页表页 GPA”发一次 `hptw` 请求。
4. 改前版本的 HPTW 自身的 `pageFault = pte.isGpf(level)` 只看
   V/保留位/U/A/D 等编码合法性，**不做 R/W/X 权限检查**
   （`MMUBundle.scala` 的 `PteBundle.isGpf`）：
   `!v || (!r && w)`、`!u`、`unaligned(level)` 全不成立时直接放行，
   R=0、X=1 的叶子也不例外。
5. 权限检查本应由 TLB 的 `perm_check` 拿“最终 G 阶段响应”按
   访问类型做；但 LLPTW 的这条响应是**中间结果**，只用来取 VS
   页表块，没人对它做权限检查——于是 G 阶段页表项 R=0 被无视，
   LLPTW 照常从 PA `0x80018000` 读出 VS 第 0 级 PTE。
6. 取出的 PTE（`vs_l0[0] = 0x201800CB`，V|R|X|A|D，指向 GPA
   `0x80600000`）合法，VS 取指按正常翻译继续，从 PA `0x80600000`
   取到预先写入的 `ebreak`——**取指成功，执行流进入了一个
   G 阶段明确禁止读取的页**。

修复后第 4/5 步变成：LLPTW 收到 `hptw` 响应时检查
`!perm.r && !(mxr && perm.x)`，成立则
`entries(i).hptw_resp.gpf := 1`、状态置 `state_mem_out`，这一条
不再去取块数据；返回给 L2TLB 的响应带 gpf，L1ITLB 因此对
`0x40000000` 报访存错误而不是执行它（改后实测 `scause=12`，
见上节 #4754 的说明；架构上应为 20）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：`hgatp = Sv39x4` 且至少覆盖到 VS 页表页的 3 个 GPA 区间； `vsatp = Sv39`（全阶段翻译，`allStage`），VS 代码本身可执行。
- **C2**：VS 的 **L0 级页表页**（第 0 级 PTE 所在的那个 4KB 页）的 G 阶段叶子满足：`U=1`、`X=1`、**`R=0`**（且 `mxr=0`，W 任意但 不能 `R=0 && W=1` 否则 `isGpf` 自己就报错了）。
- **C3**：目标 VA 的 VS 第 0 级 PTE 必须落在该页内，且该 PTE 本身合法、 VS 叶子可执行——这样缺陷才表现为“取指成功”，而不是被 VS 自己的一级页错误挡住。
- **C4**：为了让“取指成功”在架构上可判读，目标 VA 映射到的 GPA `0x80600000` 处预先写入 `ebreak`（`0x00100073`）：本 RTL 上 VS 的 breakpoint 不按 `medeleg[3]` 委派到 HS，会以 `mcause=3`、 `mepc=VS VA` 直接进 M，M 处理器据此打印 `VS_RAN` + `BUG`。

### 原始说明

1. `hgatp = Sv39x4` 且至少覆盖到 VS 页表页的 3 个 GPA 区间；
   `vsatp = Sv39`（全阶段翻译，`allStage`），VS 代码本身可执行。
2. VS 的 **L0 级页表页**（第 0 级 PTE 所在的那个 4KB 页）的
   G 阶段叶子满足：`U=1`、`X=1`、**`R=0`**（且 `mxr=0`，W 任意但
   不能 `R=0 && W=1` 否则 `isGpf` 自己就报错了）。
3. 目标 VA 的 VS 第 0 级 PTE 必须落在该页内，且该 PTE 本身合法、
   VS 叶子可执行——这样缺陷才表现为“取指成功”，而不是被 VS
   自己的一级页错误挡住。
4. 为了让“取指成功”在架构上可判读，目标 VA 映射到的 GPA
   `0x80600000` 处预先写入 `ebreak`（`0x00100073`）：本 RTL 上
   VS 的 breakpoint 不按 `medeleg[3]` 委派到 HS，会以 `mcause=3`、
   `mepc=VS VA` 直接进 M，M 处理器据此打印 `VS_RAN` + `BUG`。

## 测试程序

VS 侧（Sv39，`vsatp` PPN = `0x80016`，root 表在 PA/GPA `0x80016000`）：

```
vs_root[1]  = 0x20005C01  非叶 -> GPA 0x80017000 (vs_l1，由 G 阶段 g_l1[0] 2MB 叶映射回 PA 0x80017000)
vs_l1[0]    = 0x24000401  非叶 -> GPA 0x90001000 (vs_l0，由 G 阶段 g_l0[1] 映射到 PA 0x80018000)
vs_l0[0]    = 0x201800CB  4KB 叶 -> GPA 0x80600000 (VA 0x40000000 的最终翻译)
```

G 阶段（Sv39x4，root 在 PA `0x80010000`，16KB 对齐）：

```
root[1]      1GB 叶  -> PA 0x40000000        (UART)
root[2]    -> g_l1 @0x80014000
  g_l1[0]    2MB 叶  -> PA 0x80000000        (代码/栈/页表)
  g_l1[3]    2MB 叶  -> PA 0x80600000        (VS 目标页，预写 ebreak)
  g_l1[0x80]-> g_l0 @0x80015000              (GPA 0x90000000-0x901FFFFF)
    g_l0[0]  4KB 叶  -> PA 0x80016000  RWXU  (VS root 页)
    g_l0[1]  4KB 叶  -> PA 0x80018000  X only, R = 0   <-- 违规项
```

- 程序先在 M 模式建 `medeleg`（bit 2/12/13/15/20/21/23 → HS）、
  PMP、`mtvec`，转 HS；HS 在 PA `0x80600000` 写入 `ebreak`，建立
  `hgatp`/`vsatp`，执行 `hfence.gvma` + `sfence.vma`，再用
  `hstatus.SPV=1`、`sepc=0x40000000`、`sret` 进入 VS。
- 进入 VS 前 HS 回显 `HGATP 0x8000000000080010`、
  `VSATP 0x8000000000080016`，两次运行完全一致。
- 陷阱判定：
  - `scause=20`（gpf）或 `scause=12`（本 emu 上 #4754 缺失的等价
    报法）→ `PASS pr3512`；
  - `mcause=3 && mepc=0x40000000` → 说明 VS 取指真的执行到了
    PA `0x80600000` 的 `ebreak` → `VS_RAN` + `BUG pr3512`；
  - `scause=2`（illegal，若目标页字节为 0）→ `H_ILL` +
    `BUG pr3512`（本版本目标页写的是 ebreak，不会走这里）；
  - 其它 → `H_BAD`/`M_TRAP` 详情。

## 复现结果

同一份 bin（`pr3512_repro.bin`）、同样参数 `--no-diff -C 400000`：

| emu | VS 取指 `0x40000000` | 陷阱/输出 | 结果 |
|---|---|---|---|
| `emu-f0a51ebb…`（改前） | **成功**，执行 PA `0x80600000` 的 `ebreak` | `VS_RAN 0x3` `0x40000000` → `BUG pr3512` | `HIT GOOD TRAP`，instrCnt 889 |
| `emu-37e0d55e65…`（改后） | **被拒** | `H_PF 0xc` `sepc=0x40000000` → `PASS pr3512` | `HIT GOOD TRAP`，instrCnt 1,025 |

两次运行的 `HIT GOOD TRAP` 落点相同（`pc = 0x800003c2`，即 `halt`），
都不是超时或断言中止。改后 `scause=12` 而不是 20 的原因见上文
#4754 的说明（`first_s2xlate_fault` 未随 `check_g_perm_fail` 置位）；
在含 #4754 的 RTL 上同一条目会报 `scause=20`。

## 机制证据

1. 分岔点之前的输出完全一致：`IN_M`、`IN_HS`、相同的
   `HGATP`/`VSATP` 回显。
2. 改前运行打印 `VS_RAN 0x0000000000000003` +
   `0x0000000040000000`：`mcause=3`（breakpoint）、`mepc` 是 VS VA，
   证明 **`0x40000000` 这条取指通过了完整的 VS+G 两级翻译**，
   并从 GPA `0x80600000`（PA `0x80600000`）取到了 HS 预先写入的
   `ebreak`。这与“G 阶段叶子 R=0”矛盾，只能由“权限检查用的是原始
   访问类型——取指（X=1 允许）而不是隐式 load（R=0 拒绝）”解释。
3. 改后运行在**同一条取指**上得到 `scause=12 sepc=0x40000000`，
   说明修复后的 LLPTW 把该 G 阶段叶子判成故障，取指被拒。
4. 结构上，违规叶子只在 **LLPTW 路径**上生效：改前版本 PTW 侧的
   `PteBundle.isGpf` 不做 R 检查，而 #3512 的 PTW 侧修复（`check_g_perm_fail`
   只进 `guestFault`）要等 #3525 才把 `gpf` 写进 `hptw_resp`，
   因此本程序把违规页放在 VS 第 0 级页表页，确保观察到的差异来自
   #3512 本身。

## 结论

**`reproduced`**：

- 正向：改前 emu 上同一份 bin 打印 `VS_RAN`/`BUG pr3512`，并正常
  到达 `HIT GOOD TRAP`（不是超时、不是断言中止）；且 `VS_RAN`
  证明取指确实执行了 G 阶段 R=0 的页面。
- 反向：同一份 bin 在含修复的 emu `37e0d55e65` 上打印
  `PASS pr3512`，同样到达 `HIT GOOD TRAP`。
- 机制：分岔只发生在 VS 第 0 级页表页的 G 阶段翻译上——改前 LLPTW
  不检查该中间响应的 `perm.r`，改后被拒。

## 备注

- 复现稳定：改前/改后各重复跑 3 次，输出与统计完全一致（确定性）。
- 本 RTL 上 VS 模式的 breakpoint 不按 `medeleg[3]` 委派到 HS
  （实测 `mcause=3` 直接进 M，`mepc=0x40000000`），所以 `BUG` 的
  判定放在 M 的 trap 处理器里；`medeleg` 故意不置 bit 3。这与缺陷
  本身无关。`medeleg = 0x00B0B004`（bit 2/12/13/15/20/21/23）。
- HS 自身运行在 `satp = Bare`、`hgatp` 已设但 HS 取指不走 G 阶段，
  因此 PTW 请求序列完全由 VS 的这次取指决定，便于归因。
- 改前版本能“读” R=0 页的根因有两层：HPTW 的 `isGpf` 不做权限
  检查，且 LLPTW 的中间响应没有 TLB 那样的 `perm_check` 兜底；
  #3512 在 LLPTW/PTW 两处补的正是“按隐式 load 检查 R”。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-f0a51ebb6fbc6783613355431efe348ada857978` | `ABORT` | `   mode different at pc = 0x0080000130, right= 0x0000000000000001, wrong = 0x0000000000000003` |
| 对照版 `emu-37e0d55e65a10cc9f9095de41a6ccf93da4b520b` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800003c2` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3512_repro.baseline.difftest.log`，对照版见
`log/pr3512_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
