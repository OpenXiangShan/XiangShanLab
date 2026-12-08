# #3812 InterruptFilter：M 级中断 pending 时先投递了 HS 中断

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`c51689402ce33821de23a4d86f85fb72476a71e9`
  （2024-11-05 14:46:19 +0800，sinceforYy，
  “fix(intr): set the sequence of interrupt in different mode”）
  1 个文件、+3/−1：`src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3812
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-b32e951807a1f3ece28c958fa22f08e5a12e8384`
  （291,083,992 B，md5 `b830ac3822986675777ae741033fe7c7`；修复提交的直接父提交）
- 已修复 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-c51689402ce33821de23a4d86f85fb72476a71e9`
  （291,257,104 B，md5 `2d06fb52becbf02a2756d4f7a8d99942`）
- 测试程序：`pr3812_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3812_repro.baseline.log`、`pr3812_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend/csr`（`NewCSR/InterruptFilter.scala`，中断优先级/委托）

## 缺陷（来自 diff）

修复前，三个特权级的中断向量被直接按位或合并成一个向量，谁最先被选中
完全由后面的“中断种类优先级表”决定，和中断属于哪一级无关：

```scala
val normalIntrVec = mIRVec | hsIRVec | vsMapHostIRVec
val intrVec = VecInit(Mux(io.in.nmi, io.in.nmiVec, normalIntrVec).asBools
  .map(IR => IR && !disableAllIntr)).asUInt | debugInterupt
```

默认优先级表（`InterruptBundle.scala` 的 `interruptDefaultPrio`）里
SSI 排在 COI（自定义计数器溢出）之前，于是当 M 级 LCOFI 与 HS 级 SSI
同时 pending 时，合并向量中的最高优先级是 SSI，被委托给 HS：

修复后改成嵌套 Mux——只要 `mIRVec` 非空，就完全屏蔽 HS/VS 向量：

```scala
val normalIntrVec = Mux(mIRVec.orR, mIRVec,
                      Mux(hsIRVec.orR, hsIRVec,
                        Mux(vsMapHostIRVec.orR, vsMapHostIRVec, 0.U)))
```

语义即提交标题的 Debug > NMI > M > HS > VS。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：`mip.LCOFIP`（bit 13，自定义“计数器溢出”，RW）→ M 级中断；
- **C2**：`mip.SSIP`（bit 1，RW）且 `mideleg.SSI=1` → HS 级中断；
- **C3**：两个 pending 位都可软件直接写，因此可以同拍置位；
- **C4**：进入 HS（`mstatus.SIE=1`）时两个中断都“可见”：
- **C5**：HS 级 SSI 由 `sstatus.SIE` 使能；
- **C6**：M 级 LCOFI 在 `privState < ModeM` 时无视 `MIE` 就进入 `mIRVec` （`InterruptFilter.scala:259-263`），且 `mnstatus.NMIE` 复位为 1， `disableAllIntr` 为 0。

### 原始说明

1. `mip.LCOFIP`（bit 13，自定义“计数器溢出”，RW）→ M 级中断；
2. `mip.SSIP`（bit 1，RW）且 `mideleg.SSI=1` → HS 级中断；
3. 两个 pending 位都可软件直接写，因此可以同拍置位；
4. 进入 HS（`mstatus.SIE=1`）时两个中断都“可见”：
   - HS 级 SSI 由 `sstatus.SIE` 使能；
   - M 级 LCOFI 在 `privState < ModeM` 时无视 `MIE` 就进入 `mIRVec`
     （`InterruptFilter.scala:259-263`），且 `mnstatus.NMIE` 复位为 1，
     `disableAllIntr` 为 0。

修复前：SSI 先赢 → 取 HS trap（`scause=1`）；HS handler 自旋期间
仍未处理的 LCOFI 再抢占到 M（`mcause=13`）。
修复后：`mIRVec` 屏蔽 HS 向量 → 直接取 M trap（`mcause=13`），
HS trap 从未发生（`scause` 保持复位值 0）。

## 测试程序

`pr3812_repro.S`，M 模式：

| 步骤 | 内容 |
|------|------|
| 1 | `mtvec=m_trap`、`stvec=hs_trap`、PMP 全开、`medeleg=hideleg=0` |
| 2 | `mideleg.SSI=1`；`mie = LCOFI|SSI`；`mip = LCOFI|SSI` |
| 3 | `mstatus.SIE=1`、`MPP=S`，`mret` 进 HS |
| 4 | HS 入口先打印 `IN_HS` 再自旋；若中断在 `IN_HS` 之前就到达，
   会直接进 `hs_trap` 自旋 |
| 5 | M handler 读 `mcause`/`scause`/`mepc`，把 `mcause`、`scause`
   的低 63 位（去掉 interrupt 标志位）与期望值比对 |

判据（在 M handler 中）：`mcause==13` 且 `scause==0` → PASS；
`mcause==13` 且 `scause==1` → BUG；其它 → ERROR。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `b32e9518` | `MIP 0x2002`、`MIE 0x2002`、`MCAUSE 0x800000000000000d`、`SCAUSE 0x8000000000000001`、`MEPC 0x800000e0`、`BUG pr3812 HS SSI delivered first while an M-level interrupt was pending` | HIT GOOD TRAP，pc `0x800002d2`，instrCnt 1,387，cycleCnt 16,640，Host 18,209 ms |
| fix emu `c5168940` | `MIP 0x2002`、`MIE 0x2002`、`MCAUSE 0x800000000000000d`、`SCAUSE 0x0000000000000000`、`MEPC 0x800000d0`、`PASS pr3812 M-level interrupt takes priority over a pending HS interrupt` | HIT GOOD TRAP，pc `0x800002d2`，instrCnt 1,385，cycleCnt 16,621，Host 16,895 ms |

两版都最终落在 M handler 且 `mcause=13`（LCOFI 总要被处理），差别只在
此前是否已经投递过 HS trap：bug 版 `scause=1` 证明 HS SSI 先被取走；
fix 版 `scause=0`（从未写过）证明 HS 中断被 M 向量屏蔽。`MEPC` 不同
（bug 为 HS 侧地址 `0x800000e0`，fix 为 `0x800000d0`）也与“bug 版先进入
HS 再被抢占”一致。

## 预期输出

- bug 版：`BUG pr3812 HS SSI delivered first while an M-level interrupt was pending`
- fix 版：`PASS pr3812 M-level interrupt takes priority over a pending HS interrupt`
- 其它输出：`ERROR pr3812 unexpected mcause/scause`

## 结论

`reproduced`：bug 版实测 `scause=1`（HS 先赢），fix 版 `scause=0`
（M 先赢），与 diff 的 OR→嵌套 Mux 修正完全对应。
