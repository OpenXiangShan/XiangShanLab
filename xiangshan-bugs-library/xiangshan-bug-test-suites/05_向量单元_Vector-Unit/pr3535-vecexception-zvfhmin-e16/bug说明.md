# #3535 VecExceptionGen：SEW=16 时 Zvfhmin 的 f16 转换指令被误判为非法指令

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`3e3345d7582cc5c42471fdb1b41a6087f679e5ed`
  （2024-09-12 17:13，“fix(vecException): fix float exception generate when
  sew <= 16 (#3535)”，author Ziyue Zhang）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3535
- 清单条目（`build/manifest.tsv` 第 64 行 / 序号 63）：
  “出现 Bug 时的 RTL 版本号 `e592da42ce5adf59f3dba09c92d6ecd5a4dfa63e`”
  （该提交正是修复提交的父提交：`git log --oneline e592da42..3e3345d7`
  只有本 PR 一个提交）
- Bug 版本 emu：`emu-e592da42ce5adf59f3dba09c92d6ecd5a4dfa63e`
- 反向对照 emu：`emu-052738a7cd4f154bf5fb0305a633a9849b9e3158`
  （含 `3e3345d7`；其上只有一个提交 `052738a7c fix(StoreUnit): pass gpaddr
  from StoreUnit to MisalignBuffer (#3555)`，只改 `StoreUnit.scala` 的
  misalign gpaddr 传递（+2/−1），与向量 FP 译码/异常生成无关）
- 测试程序：`pr3535_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3535_repro.baseline.log`、`pr3535_repro.fixed.log`
- 类别：`backend/decode`（`VecExceptionGen.scala`，向量非法指令生成）

## 缺陷（来自 diff）

修复只有一个文件的一行（`VecExceptionGen.scala:188`）：

```diff
-  private val fpEewIllegal = isFp && (((!doubleFpInst || !ZvfhminInst) && (SEW === 1.U)) || SEW === 0.U)
+  private val fpEewIllegal = isFp && (((!doubleFpInst && !ZvfhminInst) && (SEW === 1.U)) || SEW === 0.U)
```

上下文（`e592da42`）：

```scala
private val SEW = io.vtype.vsew(1, 0)              // 0=e8, 1=e16, 2=e32, 3=e64
// 3. EEW Illegal
private val doubleFpInst = Seq(
  VFWCVT_F_X_V, VFWCVT_F_XU_V, VFNCVT_RTZ_X_F_W, VFNCVT_RTZ_XU_F_W,
  VFNCVT_X_F_W, VFNCVT_XU_F_W
).map(_ === inst.ALL).reduce(_ || _)
//Zvfhmin Inst
private val ZvfhminInst = Seq(VFWCVT_F_F_V, VFNCVT_F_F_W)
  .map(_ === inst.ALL).reduce(_ || _)
// funct3 of OPFVV is 001, funct3 of OPFVF is 101
private val isFp = (inst.FUNCT3 === BitPat("b?01")) && (inst.OPCODE7Bit === OPCODE7Bit.VECTOR_ARITH)
private val fpEewIllegal = isFp && (((!doubleFpInst || !ZvfhminInst) && (SEW === 1.U)) || SEW === 0.U)
```

两组指令的含义：

| 集合 | 指令 | 在 SEW=16 时是否合法 |
|---|---|---|
| `doubleFpInst` | `vfwcvt.f.x.v`、`vfwcvt.f.xu.v`、`vfncvt.rtz.x.f.w`、`vfncvt.rtz.xu.f.w`、`vfncvt.x.f.w`、`vfncvt.xu.f.w` | 合法：这类定点↔浮点扩/缩窄转换的浮点侧是 f32/f64，SEW=16 只决定整数侧宽度，不需要半精度 FP 运算 |
| `ZvfhminInst` | `vfwcvt.f.f.v`、`vfncvt.f.f.w` | 合法：这两个正是 Zvfhmin 定义的一半↔单精度转换 |
| 其余 `isFp` | `vfadd.vv` 等普通 FP 运算 | 非法：SEW=16 需要 Zvfh（本核未实现） |

旧式 `(!doubleFpInst || !ZvfhminInst)` 在 SEW=16 时对 `ZvfhminInst` 求值为
`(!false || !true)` = **true**，于是这两条 Zvfhmin 指令被当成非法指令；又因
两组集合互斥，`doubleFpInst && ZvfhminInst` 恒为假，旧条件实际等价于
“SEW=16 时所有 FP 运算都非法”，只有 `doubleFpInst` 的六条指令靠 `!true`
侥幸放行。新式改成 AND 后，只有“既不是 `doubleFpInst` 也不是
`ZvfhminInst`”的普通 FP 运算在 SEW=16 时才非法，与 Zvfhmin 的语义一致。

这条判断经 `DecodeUnit.scala:848-856` 的 `vecException.io.illegalInst`
进入 `exceptionII`，即在译码级产生 illegal instruction 异常（cause=2），
故障 PC 就是该向量指令本身、`mtval` 为其 32 位编码。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：指令 = `vfwcvt.f.f.v`（f16→f32 扩宽）与 `vfncvt.f.f.w`（f32→f16 缩窄）
- **C2**：`vtype` = `vsew=e16`（SEW=16），`LMUL=m1`，`vl=4`，掩码关闭（`ta, ma`）
- **C3**：寄存器约束 = 扩宽的 `vd`、缩窄的 `vs2` 需按 2 倍 EMUL 对齐到偶数号寄存器（程序用 v2/v6、v4）
- **C4**：`mstatus` = `FS` 与 `VS` 都要非 Off（FP 与向量状态使能）

### 原始说明

| 条件 | 本程序的取值 |
|---|---|
| 指令 | `vfwcvt.f.f.v`（f16→f32 扩宽）与 `vfncvt.f.f.w`（f32→f16 缩窄） |
| `vtype` | `vsew=e16`（SEW=16），`LMUL=m1`，`vl=4`，掩码关闭（`ta, ma`） |
| 寄存器约束 | 扩宽的 `vd`、缩窄的 `vs2` 需按 2 倍 EMUL 对齐到偶数号寄存器（程序用 v2/v6、v4） |
| `mstatus` | `FS` 与 `VS` 都要非 Off（FP 与向量状态使能） |
| Bug 版本结果 | 第一条转换 `vfwcvt.f.f.v` 在译码级报非法指令（cause=2），程序打印 `FAIL pr3535` |
| 修复版本结果 | 两条转换都正确执行（8 个结果全部吻合），并验证对照组 `vfadd.vv` 在 e16 下**仍然**报非法（两个版本行为一致） |

## 测试程序

`pr3535_repro.S`（M-mode，使用 `_harness/common.inc`）：

1. 设置 `mtvec`、PMP（全放行）、`mstatus.FS=3 / VS=3`；
2. 在 `0x80180000` 放 f16 源 `[1.0, -2.5, 0.5, 3.0]`，在 `0x80180100`
   放 f32 源 `[1.0, -2.5, 0.5, 3.0]`；
3. `vsetivli zero, 4, e16, m1, ta, ma` + `vle16.v v1` +
   `vfwcvt.f.f.v v2, v1` + `vse32.v v2`，期望 f32
   `[0x3F800000, 0xC0200000, 0x3F000000, 0x40400000]`；
4. 同样以 e16 做 `vle32.v v4` + `vfncvt.f.f.w v6, v4` + `vse16.v v6`，
   期望 f16 回到 `[0x3C00, 0xC100, 0x3800, 0x4200]`；
5. 用标量 `lwu`/`lhu` 逐项比对，打印 `MISMATCH n`；
6. 对照组：在 e16 下执行 `vfadd.vv v2, v1, v1`，要求它仍然产生一次
   illegal instruction（trap 处理程序校验 `mcause=2` 且 `mepc` 指向该
   `vfadd`，然后 `mepc+4` 返回，计数为 1）；
7. 全部满足才打印 `PASS pr3535`，否则打印 `FAIL pr3535`；
   任何非预期的 trap 打印 `M_TRAP <cause> <pc> <mtval>`。

选用的值都在 f16/f32 中精确可表示（1.0、-2.5、0.5、3.0），不存在舍入
差异，比对是逐位的。

## 复现结果

同一份 bin（`pr3535_repro.bin`）、同样参数 `--no-diff -C 50000`：

| emu | 角色 | 结果 | instrCnt | cycleCnt |
|---|---|---|---|---|
| `emu-e592da42…` | 清单 bug 版本 | 第一条 `vfwcvt.f.f.v` 处 `M_TRAP cause=2, mepc=0x800000d0, mtval=0x4a161157`，随后 `FAIL pr3535` | 643 | 11,641 |
| `emu-052738a7…` | 含修复 | `MISMATCH 0`、`CTRL_ILLEGAL_TRAPS 1`、`PASS pr3535` | 476 | 10,671 |

基线（`pr3535_repro.baseline.log`，全文）：

```text
emu-e592da42ce5adf59f3dba09c92d6ecd5a4dfa63e compiled at Nov 26 2026, 06:30:54
[WARNING] /nfs/home/yaoliping/xs-env/XiangShan/build/constantin.txt does not exist, so all constants default to initialized values.
Using simulated 32768B flash
Using simulated 8192MB RAM
The image is testcase/pr3535_repro.bin
IN_M
M_TRAP 0x0000000000000002
0x00000000800000d0
0x000000004a161157

FAIL pr3535
Core 0: HIT GOOD TRAP at pc = 0x800001f4
Core-0 instrCnt = 643, cycleCnt = 11,641, IPC = 0.055236
Seed=0 Guest cycle spent: 11,645 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 5,236ms
```

修复版（`pr3535_repro.fixed.log`，全文）：

```text
emu-052738a7cd4f154bf5fb0305a633a9849b9e3158 compiled at Nov 26 2026, 00:48:18
[WARNING] /nfs/home/yaoliping/xs-env/XiangShan/build/constantin.txt does not exist, so all constants default to initialized values.
Using simulated 32768B flash
Using simulated 8192MB RAM
The image is testcase/pr3535_repro.bin
IN_M
MISMATCH 0

CTRL_ILLEGAL_TRAPS 1

PASS pr3535
Core 0: HIT GOOD TRAP at pc = 0x800001f4
Core-0 instrCnt = 476, cycleCnt = 10,671, IPC = 0.044607
Seed=0 Guest cycle spent: 10,675 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 4,978ms
```

说明：

- `mepc=0x800000d0` 正是第一条转换 `vfwcvt.f.f.v`（`disasm.txt` 中
  `800000d0: 4a161157 vfwcvt.f.f.v v2,v1`），`mtval=0x4a161157` 是该
  指令的原始编码，说明异常就由“这条合法指令被译成非法”产生；
- 该 emu 对自定义 halt 指令不区分 a0 的取值，失败路径也会打印
  `HIT GOOD TRAP`，因此日志里的 PASS/FAIL 以程序自己打印的
  `FAIL pr3535` / `PASS pr3535` 为准；
- 反向对照 emu 与 bug 版之间只有 `3e3345d7` 一个语义提交，外加
  `052738a7c`（StoreUnit 的 misalign gpaddr 传递），本程序不产生任何
  misalign store，这唯一的额外提交不可见。

## 结论

`reproduced`（非法指令误报型）：

- 正向：bug 版在同一 bin 上对合法的 `vfwcvt.f.f.v`（SEW=16，Zvfhmin）
  在译码级报 illegal instruction（cause=2，`mtval` 为该指令编码），
  程序走 `FAIL pr3535`；
- 反向：修复版两条 Zvfhmin 转换全部执行且 8 个结果逐位正确
  （`MISMATCH 0`），同时对照组的 `vfadd.vv` 在 e16 下仍按预期报非法
  （`CTRL_ILLEGAL_TRAPS 1`），说明修复只放开了 Zvfhmin 转换，没有把
  SEW=16 的普通 FP 运算一起放开；
- 机制：`fpEewIllegal` 的 `||` 写反成 `&&` 的等价错误，使
  `ZvfhminInst` 在 SEW=16 时被 `(true) && SEW==1` 误判，异常经
  `DecodeUnit` 的 `exceptionII` 直接变成译码级非法指令；
- 反向对照 emu 与 bug 版之间只有一个与本指令无关的 StoreUnit 提交，
  排除了其它 RTL 差异的干扰。
