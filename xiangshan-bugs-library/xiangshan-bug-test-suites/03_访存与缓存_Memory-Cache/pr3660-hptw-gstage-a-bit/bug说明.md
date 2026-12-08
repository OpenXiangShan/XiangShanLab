# #3660 HPTW：G-stage 叶项用于 VS 页表页时必须检查 A 位

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`7543e8e36a73014e3a81c68f6e0408315c7d1930`
  （2024-09-27 10:49:58 +0800，Xiaokun-Pei，
  “fix(PTW, RVH): add the check A bit in HPTW when G-stage is for VS-stage (#3660)”），
  1 个文件、+6/−2：`cache/mmu/MMUBundle.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3660
- 清单条目（`build/index_101_200.tsv` 序号 101）：
  “出现 Bug 时的 RTL 版本号 `46e9ee74b05bff567ec23c58a1dde7151176258f`”
- Bug 版本 emu：`emu-46e9ee74b05bff567ec23c58a1dde7151176258f`
  （291,656,984 B，md5 `653c4a7029c42d50724e68c0fcd1f9b6`）
- 反向对照 emu：`emu-7543e8e36a73014e3a81c68f6e0408315c7d1930`
  （291,780,656 B，md5 `ffa9852df01d6da40d436f974f3eeea5`）
- 测试程序：`pr3660_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3660_repro.baseline.log`、`pr3660_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mmu` / HPTW（两阶段翻译的 G-stage walker） / RVH 两阶段翻译（VS Sv39 over G Sv39x4）

## 缺陷（来自 diff）

`PteBundle.isGpf` 决定 HPTW 读到的 G-stage PTE 是否要报 guest page fault。
改前（`46e9ee74`）：

```scala
}.elsewhen (!perm.v || (!perm.r && perm.w)) { gpf := true.B
}.elsewhen (!perm.u) { gpf := true.B          // 只要求 U=1
}.elsewhen (n =/= 0.U && ppn(3, 0) =/= 8.U) { gpf := true.B
}.otherwise{ gpf := unaligned(level) }
```

改后（`7543e8e3`）：

```scala
}.elsewhen (!perm.u) { gpf := true.B          // 保留
}.elsewhen (n =/= 0.U && ppn(3, 0) =/= 8.U) { gpf := true.B
}.elsewhen (unaligned(level)) { gpf := true.B // 由 otherwise 提为显式分支
}.elsewhen (!perm.a) { gpf := true.B          // 新增：A 位检查
```

提交在代码里加了注释：“G-stage which for supporting VS-stage is LOAD type,
only need to check A bit. The check of D bit is in L1TLB”。含义是：HPTW 为了
继续 VS-stage walk 而读 VS 页表项，这次访存对 G-stage 来说是一次 **load**，
G-stage 叶项的 A（访问）位必须为 1；D 位则交给 L1TLB 对最终访存检查。改前
的 `isGpf` 用 `!perm.u` 当“叶子合法性”判据（要求 U=1），完全没有看 A 位，
所以 G-stage 叶项 A=0 时 HPTW 照样把 VS 页表页读出来，walk 继续，VS 翻译
“成功”。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：**故障要落在 walk 的第一节 HPTW 请求**：此时 PTW 还没读过任何 VS 表项 （`pte_valid=0`），响应里 `resp.pte` 用 `fake_pte`（`perm.v=false`）， L1TLB 能直接把它变成异常；落在第二节及以后会 livelock（见 [[ptw-s2-walk-probe-findings]]）。 因此把 A=0 放在**映射 VS 根页**的 G 叶项上，用 VS 代码页的第一次取指触发。
- **C2**：该 G 叶项只会被 HPTW 使用，不会进入 TLB 的 `g_perm`，所以 L1TLB 自己的 G-stage A/D 检查（`g_instrUpdate = !g_perm.a`）不会抢先产生异常——这正是 该 bug 只能由 HPTW 侧修掉的原因。

### 原始说明

| 条件 | 旧值 | 新值 | 可观测输出 |
|---|---|---|---|
| 两阶段翻译（allStage，`hgatp.mode = Sv39x4`），HPTW 读某个 VS 页表页时，映射该页的 G-stage **叶项** U=1、A=0、D=1、R/W/X=1、V=1（即 `0x...9F`）；故障落在 walk 的**首节** HPTW 请求（VS 根页，`pte_valid=0`） | `!perm.u` 不成立、`unaligned(0)`=0 → 不报 gpf，walk 继续，VS 代码被取到并执行 | 新增 `!perm.a` → 报 gpf，L1TLB 用 fake PTE 直接产生异常 | `scause`（0x14 vs 0x0a）、`htval`、程序输出 |

几个必须同时满足的细节：

1. **G 叶项必须保持 U=1**：改前的 `isGpf` 有 `!perm.u → gpf` 分支，改后也保留
   了它。U=0 的叶项在两版上都会报 gpf，不能区分（实测确认，见“备注”）。
2. **故障要落在 walk 的第一节 HPTW 请求**：此时 PTW 还没读过任何 VS 表项
   （`pte_valid=0`），响应里 `resp.pte` 用 `fake_pte`（`perm.v=false`），
   L1TLB 能直接把它变成异常；落在第二节及以后会 livelock（见 [[ptw-s2-walk-probe-findings]]）。
   因此把 A=0 放在**映射 VS 根页**的 G 叶项上，用 VS 代码页的第一次取指触发。
3. 该 G 叶项只会被 HPTW 使用，不会进入 TLB 的 `g_perm`，所以 L1TLB 自己的
   G-stage A/D 检查（`g_instrUpdate = !g_perm.a`）不会抢先产生异常——这正是
   该 bug 只能由 HPTW 侧修掉的原因。

## 测试程序

`pr3660_repro.S`（M → HS → VS；VS Sv39，G Sv39x4）：

1. M：设 `mtvec`、PMP（全放行）、`medeleg = 0x00A0B4AC | (1<<20)`
   （委派 ld/st af、ld/st/instr pf、ld/st gpf、ecall-from-VS，以及
   instruction guest page fault 0x14），进 HS；
2. HS：裸跑（`satp=0`），把 4 字节的 VS stub（`ecall`）拷到 PA 0x80400000，
   建 VS 表：根页 PA 0x80200000，`root[1] → L1_code`（GPA 0x80201000），
   `L1_code[0x40] = 0x201000CF`（2MB 叶，PPN 0x80400 → GPA 0x80400000）；
3. G 表（Sv39x4，根表 2048 项）：
   - `l1_tbl[0] = 0x200000CF`：GPA 0x80000000–0x801FFFFF → PA 同名（HS 代码）；
   - `l1_tbl[1] = 0x20005401` → `l0_tbl`；
   - `l1_tbl[2] = 0x201000FF`：GPA 0x80400000–0x805FFFFF → PA 同名（VS 代码页）；
   - `l0_tbl[0] = 0x2008009F`：GPA 0x80200000（VS 根页），**U=1、A=0**；
   - `l0_tbl[1] = 0x200804FF`：GPA 0x80201000（VS L1 页），A=1；
4. 设 `hgatp`（Sv39x4）、`vsatp`（Sv39），`hstatus.SPV=1`、`sstatus.SPP=1`，
   `sepc=0x48000000`，`sret` 进 VS；
5. VS 的第一次取指必须读 VS 根页 `root[1]`（GPA 0x80200008），它由 A=0 的
   G 叶项 `l0_tbl[0]` 映射：
   - 修复版：HPTW 报 gpf → instruction guest page fault（`scause 0x14`），
     HS handler 打印 `PASS …`；
   - bug 版：A 被忽略，取指成功，stub 的 `ecall`（来自 VS，cause 10）进 HS，
     打印 `BUG …`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `46e9ee74` | `G_L0_0 0x2008009f`；`H_TRAP scause 0xa`，`sepc 0x48000000`，`stval 0x0`，`htval 0x0`；`BUG pr3660 A=0 G-stage leaf for a VS page-table page did not fault: VS code was fetched` | HIT GOOD TRAP，pc 0x800003ee，instrCnt 2,021 / cycleCnt 20,482 / IPC 0.098672 |
| fix emu `7543e8e3` | `G_L0_0 0x2008009f`；`H_TRAP scause 0x14`，`sepc 0x48000000`，`stval 0x48000000`，`htval 0x20080002`；`PASS pr3660 A=0 G-stage leaf raised guest page fault 0x14` | HIT GOOD TRAP，pc 0x800003ee，instrCnt 1,868 / cycleCnt 19,203 / IPC 0.097276 |

- 同一个 `pr3660_repro.bin`，两版打印的 HS 阶段寄存器（`G_L0_0`、`VS_ROOT1`、
  `VS_L1C`）完全相同，差异只出现在进 VS 后的第一次取指；
- 修复版 `htval = 0x20080002` = 出错 GPA 0x80200008 >> 2（VS 根页里 `root[1]`
  这一项），`stval = 0x48000000`，与 `scause 0x14` 自洽；
- bug 版 `scause 0x0a` 是 VS 里 `ecall` 的协商原因（程序刻意用它当“取指成功”
  的证据），`stval/htval` 全 0，说明没有任何 G-stage 故障；
- `instrCnt` 差 153 = 打印串长度差 `(88−58)×5 = 150`（`puts` 每字符 5 条指令）
  + bug 路径多执行的 `ecall` 1 条与判定分支 `li/beq` 2 条。

## 波形证据

本项没有取波形：可观测输出（`scause`）就是 diff 改动点的直接结果。信号路径是
HPTW 的 `pageFault = pte.isGpf(level, mpbmte) || …` → `HptwResp.gpf`
→ PTW 的 `hptw_pageFault` → `io.resp.bits.h_resp`（`pte_valid=0` 时 s1 为
`fake_pte`）→ L1TLB 的 `gpf.instr` → `TrapEntry.scause`。改前 `isGpf` 里没有
`!perm.a` 分支，`0x9F` 的 U=1 让 `!perm.u` 也不成立，`unaligned(0)=0`，于是
`gpf=0`；改后 `!perm.a` 成立，`gpf=1`。

## 结论

**`reproduced`**（已复现）。

- bug 版本：G-stage 叶项（映射 VS 根页）A=0 时 HPTW 不报故障，VS 取指成功、
  执行到 `ecall`（`scause 0x0a`）；
- 修复版本：同一个 bin，`!perm.a` 让 HPTW 在 walk 首节就报 gpf，第一次 VS
  取指即 `scause 0x14`（instruction guest page fault）；
- 机制与 diff 逐字对应：`isGpf` 从“只查 U”变成“U 之外再查 A”，A=0 的
  G-stage 叶项在修复版被拒绝、在 bug 版被放行。

## 备注

- `46e9ee74..7543e8e3` 之间只有这一个提交，`46e9ee74` 即其父提交。
- **PTE 权限位序是 D A G U X W R V（bit7..0）**，构造时先按
  “U=bit5/G=bit4” 的错位试了 `0x...AF/0x...CF/0x...EF/0x...FF` 四组：
  - `0x...FF`（U=1,A=1）：两版都放行，VS 代码执行（对照组，`scause 0x0a`）；
  - `0x...EF`（U=0,A=1）：两版都报 gpf（`0x14`）——改前的 `!perm.u`
    分支，与 A 无关；
  - `0x...9F`（U=1,A=0）：bug 版放行、修复版报 gpf，**唯一能区分的组合**；
  - `0x...0F`（U=0,A=0）：两版都报 gpf。
  这组探针留在 `/tmp/p3660`（不归档）。
- 最初的版本把 A=0 放在**数据页**的 VS 表路径上（VS Sv39 的 2MB 叶 + G 2MB 叶），
  在 DTLB 侧遇到 allStage 全量 walk 不收敛（PTW 反复响应 2563 次但 L1TLB
  永不命中，只有 3 次访存，说明后续响应都走 page-cache），换到 **ITLB 首节
  HPTW 请求** 后用 fake-PTE 路径稳定拿到异常；这也与 PR #3657 探针的结论一致。
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出。
