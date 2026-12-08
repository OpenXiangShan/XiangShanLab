# #3658 VFALU：vl = 0 时仍写 fflags（向量浮点归约污染异常标志）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`97e37a223733159f1551ec3dee630e30dd95387a`
  （2024-09-27 12:28:29 +0800，Ziyue Zhang，
  “fix(rv64v): not modify fflags when vl is zero (#3658)”），
  1 个文件、+1/−1：`backend/fu/wrapper/VFALU.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3658
- 清单条目（`build/manifest.tsv` 第 101 行 / 序号 100）：
  “出现 Bug 时的 RTL 版本号 `d275ad0e9bed4639b9d94649852ffcc602605481`”
- Bug 版本 emu：`emu-d275ad0e9bed4639b9d94649852ffcc602605481`
  （291,701,512 B，md5 `6943358e2277d9a94e33e466e77d697e`）
- 反向对照 emu：`emu-97e37a223733159f1551ec3dee630e30dd95387a`
  （291,602,024 B，md5 `e3538d9eb93e323919ab48b12e8e0f58`）
- 测试程序：`pr3658_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3658_repro.baseline.log`、`pr3658_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / VFALU（向量浮点） / 架构态 `fflags` CSR

## 缺陷（来自 diff）

`VFALU.scala` 里，`fflags` 在同一个 `outFFlags` 组合式之后立即写出：

```scala
val outFFlags = allFFlagsEn.zip(allFFlags).map{
  case(en,fflags) => Mux(en, fflags, 0.U(5.W))
}.reduce(_ | _)
io.out.bits.res.fflags.get := outFFlags        // <- 改前（第 416 行附近）
```

改后删掉这一行，在 `notModifyVd` 定义之后、与 `res.data` 同一处写出：

```scala
val notUseVl = outVecCtrl.fpu.isFpToVecInst || (outCtrl.fuOpType === VfaluType.vfmv_f_s)
val notModifyVd = !notUseVl && (outVl === 0.U)
...
io.out.bits.res.data := Mux(notModifyVd, outOldVd, Mux(outVecCtrl.isDstMask, mgtu.io.out.vd, mgu.io.out.vd) & resultFpMask)
+ io.out.bits.res.fflags.get := Mux(notModifyVd, 0.U(5.W), outFFlags)
```

注意改前的赋值点位于 `notModifyVd`（第 474 行）**之前**，所以原代码根本
用不上这个「不写目的寄存器」的条件，只能无条件写 `outFFlags`。

关键是归约指令（`vfredusum` 等）的 `outVlFix` 是 VLMAX 而不是架构 `vl`：
`mgu.io.in.info.vl := outVlFix`（第 480 行），即 `vl = 0` 时数据通路仍按
满 VLMAX 条 lane 折叠（用 `outOldVd` 兜住结果），浮点加法照常产生
NV/NX 等标志，`outFFlags` 非零，于是架构 `fflags` 被写脏——而 vt 规范要求
「没有活跃元素」的向量浮点指令不得修改 `fflags`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：执行向量浮点归约指令，架构 `vl = 0`
- **C2**：按 VLMAX 折叠的 lane 上浮点运算会产生标志（如 `+inf + -inf` 产生 NV）
- **C3**：执行前清 `fflags`，执行后用 `csrr` 回读
- **C4**：比较两版 `fflags` 是否被错误 OR 进 NV/NX

### 原始说明

| 条件 | 旧值 | 新值 | 可观测输出 |
|---|---|---|---|
| 向量浮点归约指令，架构 `vl = 0`，且按 VLMAX 折叠的 lane 上浮点运算产生标志（如 +inf + −inf） | `fflags` 被 OR 进 NV/NX | `fflags` 保持 0 | `csrr fflags` 读回值不同 |

不需要特权态、不需要异常：`fflags` 是 U 态可读写的架构 CSR，程序里直接
`csrw fflags, zero` → 执行指令 → `csrr` 回读即可。

## 测试程序

`pr3658_repro.S`：

1. `mstatus.FS=3, VS=3`，`vl = 4` 装载 `v1 = +inf × 4`、`v2 = −inf × 4`；
2. 置 `vl = 0`，三组测量，每组先 `csrw fflags, zero`：
   - `ADD0`：`vfadd.vv v4, v1, v2`（vl=0）→ 期望 0（两版都过，阴性对照）；
   - `RED0`：`vfredusum.vs v3, v1, v2`（vl=0）→ **目标**：bug 版非零，修复版 0；
   - `RED4`：恢复 `vl = 4` 再做 `vfredusum.vs` → 期望 NV（0x10），两版都有，
     证明这条指令在该数据上确实会产生标志（阳性对照）；
3. 判定：`RED0` 的 `fflags[4:0] == 0` → `PASS pr3658`，否则 `BUG pr3658`。

## 复现结果

| 运行 | 程序输出 | 结果 |
|---|---|---|
| bug emu `d275ad0e` | `ADD_VL0 0x0`，`REDU_VL0 0x1`，`REDU_VL4 0x10`，`BUG pr3658` | HIT GOOD TRAP，pc 0x80000212，instrCnt 674 / cycleCnt 12,146 / IPC 0.055492（Host 6,937 ms） |
| fix emu `97e37a22` | `ADD_VL0 0x0`，`REDU_VL0 0x0`，`REDU_VL4 0x10`，`PASS pr3658` | HIT GOOD TRAP，pc 0x80000212，instrCnt 679 / cycleCnt 12,184 / IPC 0.055729（Host 6,506 ms） |

- 同一个 `pr3658_repro.bin`，两版结束 pc 相同（0x80000212 = `halt`）；
- 唯一差异是 `REDU_VL0`：bug 版 `fflags = 0x1`（NX），修复版 `0x0`——与 diff
  目标完全一致；
- 两条对照都符合预期：`ADD_VL0 = 0`（vl=0 的普通向量浮点加法本来就不算
  lane，两版一致），`REDU_VL4 = 0x10`（NV，两版一致，说明 +inf/−inf 折
  确实产生标志，RED0 的差异不是「数据选错」造成的）；
- `instrCnt` 差 5 是打印串长度差 1 个字符（`BUG pr3658` 10 字符 vs
  `PASS pr3658` 11 字符，`puts` 每字符 5 条指令），不是执行路径差异。

## 波形证据

本项没有取波形：可观测输出就是 diff 改动点本身——`VFALU` 的写回包里
`io.out.bits.res.fflags` 直接进后端 `fflags` 状态，`csrr fflags` 读回的
就是这条信号；两版日志已经给出同一条 `vfredusum.vs`（vl=0）在同一个
`bin` 上的 0x1 / 0x0 对比，无需再锚定内部信号。

## 结论

**`reproduced`**（已复现）。

- bug 版本：`vfredusum.vs` 在 `vl = 0` 时把 NX 写进 `fflags`（0x1），程序打印
  `BUG pr3658`；
- 修复版本：同一个 bin 下 `fflags` 保持 0（`PASS pr3658`）；
- 机制与 diff 一致：归约的 `outVlFix = VLMAX` 使数据通路在 vl=0 时仍算出
  标志，修复用 `notModifyVd` 把 `res.fflags` 屏蔽为 0；
- 两个对照（`ADD_VL0`、`REDU_VL4`）在两版上相同，排除了「数据/指令不对」
  的干扰。

## 备注

- `d275ad0e..97e37a22` 之间只有这一个提交（`git log` 只有
  `97e37a223`），其父提交即 bug 版本。
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-d275ad0e9bed4639b9d94649852ffcc602605481` | `ABORT` | `   fcsr different at pc = 0x0080000064, right= 0x0000000000000000, wrong = 0x0000000000000001` |
| 对照版 `emu-97e37a223733159f1551ec3dee630e30dd95387a` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000212` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3658_repro.baseline.difftest.log`，对照版见
`log/pr3658_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
