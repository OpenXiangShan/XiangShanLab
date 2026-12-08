# #3629 TLB 预检用 s1 级翻译使能判断 s0 请求，HLV 后紧跟高地址 load 误报 load access fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`09223e007d6561f4cc9a7e5937676b08eb98eea5`
  （2024-09-24 10:37 +0800，Haoyuan Feng / good-circle，
  “fix(TLB): fix exception judgement condition (#3629)”，1 个文件 +6/−1，
  `src/main/scala/xiangshan/cache/mmu/TLB.scala`）。
  `git log 44f2941b..09223e00` 只有这一个提交，且
  `git rev-parse 09223e00^` = `44f2941b`。
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3629
  （2024-09-23 创建，2024-09-24 合入）。
- 清单条目（`build/manifest.tsv` 第 87 行 / 序号 87）：
  “出现 Bug 时的 RTL 版本号 `44f2941b36bd01d0dea9e5e076949f6438c0014d`”。
- Bug 版本 emu：`emu-44f2941b36bd01d0dea9e5e076949f6438c0014d`
  （291,830,696 B，md5 `c2ea77234856039ea0b615745c68afa5`）。
- 反向对照 emu：`emu-09223e007d6561f4cc9a7e5937676b08eb98eea5`
  （291,970,976 B，md5 `6ddff73ab0eee2d07697a2d4f7dbaa99`）。
  该提交正是 #3629 的 merge commit（修复提交本身），它同时作为序号 88
  （#3633）的 Bug 版本出现在交付的 emu 集里，因此反向对照**直接用交付
  emu**，没有本地编译。两版 RTL 的差异就是本 PR 的 6 行新增 + 1 行修改。
- 测试程序：`pr3629_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3629_repro.baseline.log`、`pr3629_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出与 ANSI 颜色转义，与近期条目一致；
  每份约 4.6 MB）
- 类别：访存 / MMU·TLB / 虚拟化（HLV）预检异常

## 缺陷（来自 diff）

TLB 在真正查表之前先做一次“预检”（pre-fault），根据请求的 `fullva`
判断该请求如果开翻译会不会立刻产生地址错误。改前（`44f2941b`，
`TLB.scala:107-146`）：

```scala
val isHyperInst = (0 until Width).map(i => req_out_v(i) && req_out(i).hyperinst)   // 上一拍(s1)的请求
val virt_out    = req.map(a => RegEnable(csr.priv.virt, a.fire))                    // 上一拍(s1)的 V
val vmEnable    = (0 until Width).map(i => !(isHyperInst(i) || virt_out(i)) && (
  if (EnbaleTlbDebug) (Sv39Enable || Sv48Enable)
  else (Sv39Enable || Sv48Enable) && (mode(i) < ModeM)))
val s2xlateEnable = (0 until Width).map(i => (isHyperInst(i) || virt_out(i)) && (Sv39x4Enable || Sv48x4Enable) && (mode(i) < ModeM))
...
when (req(i).valid && req(i).bits.checkfullva) {        // 判的是本拍(s0)的请求
  when (vmEnable(i) || s2xlateEnable(i)) { ...prepf/pregpf... } .otherwise { preaf(i) := af }
}
```

`vmEnable`/`s2xlateEnable` 里的 `isHyperInst`/`virt_out` 是
`req_out`（s1 级寄存器输出），而 `when` 体里检查的是 `req(i).bits.fullva`
（s0 级当前请求）——**用上一拍的翻译使能去分类本拍的请求**。
`af` 的定义是 `req(i).bits.fullva(XLEN-1, PAddrBits) =/= 0`，即高规范地址
（bit63:48 全 1）会令 `af=1`。

改后（`09223e00`）新增用 s0 输入的使能，并替换分支条件：

```scala
val prevmEnable = (0 until Width).map(i => !(virt_in || req_in(i).bits.hyperinst) && (
  if (EnbaleTlbDebug) (Sv39Enable || Sv48Enable)
  else (Sv39Enable || Sv48Enable) && (mode(i) < ModeM)))
val pres2xlateEnable = (0 until Width).map(i => (virt_in || req_in(i).bits.hyperinst) && (Sv39x4Enable || Sv48x4Enable) && (mode(i) < ModeM))
...
-      when (vmEnable(i) || s2xlateEnable(i)) {
+      when (prevmEnable(i) || pres2xlateEnable(i)) {
```

即：分支选择改用当前请求自己的 `virt_in`/`req_in.hyperinst`，与
`fullva` 同属 s0 级，不再有跨级混用。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5

共 5 个条件必须同时成立。

- **C1**：**预检的分支用错级**。`isHyperInst(i)`/`virt_out(i)` 来自 s1 寄存器， 预检的输入 `req(i)` 是 s0。二者在“同一个 TLB 口上相邻两拍是不同 类型的请求”时不一致。
- **C2**：**消费链**。`preaf` 在 `perm_check` 中被寄存后直接变成响应异常 （`TLB.scala:351-362`）：
- **C3**：**精确触发形态（本程序）**：
- **C4**：在同一个 LDU 的同一个 DTLB load 口上，s1 是 `HLV.D` （`hyperinst=1`，`vsatp=hgatp=Bare`，本应“不翻译”），s0 紧接一条 普通的 S 模式 `LD`（`satp=Sv39`，本应翻译），VA 是高规范地址。
- **C5**：**为什么需要 TLB 预热**：合法的高地址 `LD` 第一次会 TLB miss， `!s1_tlb_miss` 把 `af.ld` 门掉；必须先通过一次正常 PTW refill 让该 2M 页表项命中，后续同地址 load 才能把这个错误异常送到流水线。

### 原始说明

1. **预检的分支用错级**。`isHyperInst(i)`/`virt_out(i)` 来自 s1 寄存器，
   预检的输入 `req(i)` 是 s0。二者在“同一个 TLB 口上相邻两拍是不同
   类型的请求”时不一致。
2. **消费链**。`preaf` 在 `perm_check` 中被寄存后直接变成响应异常
   （`TLB.scala:351-362`）：

   ```scala
   when (RegNext(prepf || pregpf || preaf)) {
     resp(idx).bits.excp(nDups).pf.ld  := RegNext(prepf) && isLd
     ...
     resp(idx).bits.excp(nDups).af.ld  := RegNext(preaf) && TlbCmd.isRead(cmd)
   ```

   `LoadUnit` 再把它变成 `loadAccessFault`（`LoadUnit.scala:809, 905`）：

   ```scala
   val s1_vecActive = RegEnable(s0_out.vecActive, true.B, s0_fire)   // 标量 load 恒 true（:580）
   s1_out.uop.exceptionVec(loadAccessFault) :=
     io.tlb.resp.bits.excp(0).af.ld && s1_vecActive && !s1_tlb_miss && !s1_in.tlbNoQuery
   ```

   注意故障只在 **TLB 命中（`!s1_tlb_miss`）** 时才上报；`tlbNoQuery`
   （硬件预取/快速重放/MMIO）也不上报。
3. **精确触发形态（本程序）**：
   - 在同一个 LDU 的同一个 DTLB load 口上，s1 是 `HLV.D`
     （`hyperinst=1`，`vsatp=hgatp=Bare`，本应“不翻译”），s0 紧接一条
     普通的 S 模式 `LD`（`satp=Sv39`，本应翻译），VA 是高规范地址。
   - 对 s0 的 `LD`，bug 版看到 s1 的 `isHyperInst=1`：
     `vmEnable=0`；而 `vsatp/hgatp` 都是 Bare，`s2xlateEnable=0`。
     分支落到 `.otherwise`，`preaf := af = 1` → 对一条完全合法的
     Sv39 地址误报 load access fault。
   - 修复版 `prevmEnable = !(virt_in || req_in.hyperinst) && Sv39 && mode<M`
     对 s0 的普通 load 求值为 1 → 走翻译分支，`prepf := pf39 = 0`，
     `preaf` 保持 0，load 正常完成。
   - 反过来，HLV 自己这一拍之所以不误报，是因为它的上一拍是普通 load
     （`isHyperInst=0` → `vmEnable=1`），预检走的是翻译分支、算出
     `pf39=0`。于是波形上呈严格的“HLV / LD 交替”。
4. **为什么需要 TLB 预热**：合法的高地址 `LD` 第一次会 TLB miss，
   `!s1_tlb_miss` 把 `af.ld` 门掉；必须先通过一次正常 PTW refill 让该
   2M 页表项命中，后续同地址 load 才能把这个错误异常送到流水线。
5. **为什么只有一部分迭代触发**：需要 HLV 和 LD 落在同一 LDU 的同一
   TLB 口且相邻拍发射。本程序 768 对里实测 366 次命中该形态（其余被
   调度/发射错开）。

## 测试程序

`pr3629_repro.S`：

1. M 模式启动：`mtvec=trap_m`，PMP 全开，在 PA `0x80018000` 写入
   MAGIC `0x5A5AA5A5DEADBEEF`；建立 Sv39 页表（root @`0x80010000`，
   L1 @`0x80011000`）：`VA 0x80000000`→PA `0x80000000`（代码/数据/栈），
   `VA 0x40000000`→PA `0x40000000`（UART），
   `VA 0xFFFFFFC000000000`→PA `0x80000000`（2M 大页）。
2. `satp=Sv39`、`sfence.vma`；`medeleg` 把 load access fault(5) 和
   load page fault(13) 委托给 S；`mstatus.MPP=S`，`mret` 进 S 模式。
3. S 模式：打印 `PR3629 START`；用两次
   `ld a4,0(VA_HIGH)` 预热 DTLB（并校验 MAGIC，失败打印 `FAIL warmup`）。
4. 外层 12 次 × 内层 64 对：

   ```asm
   hlv.d a2, (a3)      # a3 = PA_DATA = 0x80018000，hyperinst=1
   ld    a4, 0(a5)     # a5 = VA_HIGH = 0xFFFFFFC000018000
   ```

5. S 模式 trap 处理：若 `scause=5` 且 `stval=VA_HIGH`，计数 `s4++` 并
   `sepc+=4` 跳过该 load（继续跑）；其他任何 trap 打印 `FAIL ...` 终止。
6. 打印 `TRAVERSE faults <hex>`；计数为 0 打印 `PASS pr3629`，否则打印
   `BUG pr3629 spurious load access fault`，然后 `halt`。

## 复现结果

| 项目 | bug 版 `44f2941b` | 修复版 `09223e00` |
|------|-------------------|-------------------|
| 程序输出 | `PR3629 START` / `TRAVERSE faults 0x000000000000016e` / `BUG pr3629 spurious load access fault` | `PR3629 START` / `TRAVERSE faults 0x0000000000000000` / `PASS pr3629` |
| 误报异常 | **366 次**（全部 `scause=5`、`stval=0xFFFFFFC000018000`，trap 处理里逐条校验） | **0 次** |
| 结束 | `HIT GOOD TRAP` @ `0x8000057e` | 同左 |
| instrCnt / cycleCnt / IPC | 6,527 / 38,285 / 0.170485 | 2,004 / 11,494 / 0.174352 |
| Guest cycle | 38,289 | 11,498 |
| Host time | 20,567 ms | 7,355 ms |

两版同一二进制、同一结束 PC；差异只在误报次数。bug 版多出的约 4,500
条指令正是 366 次 trap 进入/返回/重取的开销，cycleCnt 也因反复
trap+重新取指而涨到 3 倍多。

## 波形证据

同一二进制 `pr3629_repro.bin`，两版 emu 各取 `-b 8950 -e 9260` 窗口。
两版在该窗口内都进入同一个“HLV / LD 交替”循环段（bug 版 9151–9158、
修复版 9149–9185，可以逐拍对照）。看
`TOP.SimTop.l_soc.core_with_l2.core.memBlock.inner_dtlb_ld_tlb_ld` 作用域：

`io_requestor_0_req_valid`、`io_requestor_0_req_bits_fullva`、
`io_requestor_0_req_bits_checkfullva`、`io_requestor_0_req_bits_hyperinst`、
`prepf_0`、`preaf_0`、`io_requestor_0_resp_bits_excp_0_af_ld`
（`_REG` 为寄存后的同值信号）。

**bug 版（`44f2941b`）逐拍**：

| 周期 | 请求 | `fullva` | `checkfullva` / `hyperinst` | `prepf_0` / `preaf_0` | `af.ld` |
|------|------|----------|------------------------------|------------------------|---------|
| 9151 | HLV.D | `0x0000000080018000` | 1 / **1** | 0 / 0 | 0 |
| 9152 | 同上保持 | `0x0000000080018000` | 1 / 1 | 0 / 0 | 0 |
| 9153 | LD | `0xFFFFFFC000018000` | 1 / **0** | 0 / **1** | 0 |
| 9154 | HLV.D | `0x0000000080018000` | 1 / 1 | 0 / 0 | **1** |
| 9155 | LD | `0xFFFFFFC000018000` | 1 / 0 | 0 / **1** | 0 |
| 9156 | HLV.D | `0x0000000080018000` | 1 / 1 | 0 / 0 | **1** |
| 9157 | LD | `0xFFFFFFC000018000` | 1 / 0 | 0 / **1** | 0 |
| 9158 | HLV.D | `0x0000000080018000` | 1 / 1 | 0 / 0 | **1** |

即：每条普通 load 的 s0 拍，`preaf_0` 都因上一拍的 HLV 被置 1，
下一拍 `af.ld` 拉高，与程序里数到的 366 次误报一一对应。整个窗口内
`checkfullva=1 && hyperinst=0 && fullva[63:48]=0xffff` 的请求共采样 12 拍，
其中 9 拍 `preaf_0=1`，`preaf_0` 的 0→1 上升沿 9 次、`af.ld` 0→1
上升沿 9 次。

**修复版（`09223e00`）逐拍**（完全相同的请求流）：

| 周期 | 请求 | `fullva` | `checkfullva` / `hyperinst` | `prepf_0` / `preaf_0` | `af.ld` |
|------|------|----------|------------------------------|------------------------|---------|
| 9149 | HLV.D | `0x0000000080018000` | 1 / 1 | 0 / 0 | 0 |
| 9150 | LD | `0xFFFFFFC000018000` | 1 / 0 | 0 / **0** | 0 |
| 9151 | HLV.D | `0x0000000080018000` | 1 / 1 | 0 / 0 | 0 |
| 9152 | LD | `0xFFFFFFC000018000` | 1 / 0 | 0 / **0** | 0 |
| …（9149–9185 单调重复） | | | | 0 / 0 | 0 |

同一窗口内该类高地址 load 请求采样 52 拍，`preaf_0` 全程为 0，
0 次上升沿，`af.ld` 0 次拉高，`prepf_0` 也保持 0（`pf39=0`）。
两版波形在请求流上逐拍一致，唯一差别就是 `preaf_0`：预检用 s1 级
使能（bug）会置 1，用 s0 级使能（修复）保持 0——直接对应 diff 改动点。

分析完已删除 VCD（bug 版 148,585,197 B、修复版 155,624,126 B），
本目录不保留波形文件。

## 结论

**`reproduced`**。

- 正向：bug 版 emu（`44f2941b`，即修复提交的父提交）上，程序收到
  **366 次** `scause=5`、`stval=0xFFFFFFC000018000` 的 load access fault，
  打印 `BUG pr3629 spurious load access fault`，随后 `HIT GOOD TRAP`。
  这些地址在 Sv39 页表里是合法映射（预热 load 成功读到 MAGIC），
  异常纯属误报。
- 反向：只多出 #3629 这一个修复提交的 emu（`09223e00`，merge commit）
  上，同一二进制误报 0 次、打印 `PASS pr3629`、`HIT GOOD TRAP`。
- 机制：波形上 bug 版 `preaf_0` 恰在“s1 为 HLV、s0 为高地址普通 load”
  的拍被置 1，下一拍 `af.ld` 拉高；修复版同拍保持 0。这与 diff 中
  `vmEnable/s2xlateEnable`（s1）→ `prevmEnable/pres2xlateEnable`（s0）
  的替换完全对应。

## 备注

- **反向 emu 来源**：`09223e00` 就是 #3629 的 merge commit，也是交付
  emu 集里序号 88（#3633）的 Bug 版本，无需本地编译；`git log
  44f2941b..09223e00` 只有一个提交，两版 RTL 差异仅为本 PR 的
  `TLB.scala` +6/−1。
- **HLV 合法性**：程序在 HS 模式（V=0、priv=S）执行 `HLV.D`，按规范
  HS 模式无需 `hstatus.HU`；`vsatp=hgatp=Bare`，HLV 直接访问
  `PA 0x80018000`。
- **为什么不把 `preaf` 直接写进 `LD` 的 trap 里再继续**：trap 处理
  跳过故障 load（`sepc+=4`）后继续跑，是为了在一个程序里累计足够多的
  触发样本；每条故障 load 的 `stval`/`scause` 都在处理里校验，
  非本机制产生的任何 trap 都会打印 `FAIL unexpected S trap` 终止。
- **`TRAVERSE faults 0x16e`** = 366 次；768 对 HLV/LD 中只有约一半
  以“同 LDU、相邻拍”的形态发射，其余被调度到其他 LDU 或错开拍。
- `[PERF ]` 行的先后顺序在不同次运行间会变（perf 表遍历顺序），
  比较/复跑时不要整块 diff；关键输出行与 instrCnt/cycleCnt 稳定。
- 未使用 2024-07 的 July emu。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-44f2941b36bd01d0dea9e5e076949f6438c0014d` | `ABORT` | `mstatus different at pc = 0x008000021c, right= 0x0000000a00000080, wrong = 0x0000000a00000180` |
| 对照版 `emu-09223e007d6561f4cc9a7e5937676b08eb98eea5` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000057e` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3629_repro.baseline.difftest.log`，对照版见
`log/pr3629_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
