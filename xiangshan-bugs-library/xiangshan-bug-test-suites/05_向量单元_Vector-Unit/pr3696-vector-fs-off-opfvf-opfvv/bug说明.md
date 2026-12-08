# #3696 解码：FS=0 时 OPFVV/OPFVF 编码的向量指令必须报非法指令（vfslide*.vf 漏判）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`00cefdff13cb0258fb06ab6a68716d042be4d2e9`
  （2024-10-04 10:50:44 +0800，Xuan Hu，
  “fix(vector, decode): use OPFV[VF] encoded in inst to check if need FS not Off (#3696)”），
  2 个文件、+41/−4：`backend/decode/DecodeUnit.scala`、
  `backend/decode/isa/bitfield/RiscvInst.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3696
- 清单条目（`build/index_101_200.tsv` 序号 114）：
  “出现 Bug 时的 RTL 版本号 `b9a37d2fe0be9b22dea69d20cc0e9e98af5b632e`”
- Bug 版本 emu：`emu-b9a37d2fe0be9b22dea69d20cc0e9e98af5b632e`
  （292,625,416 B，md5 `18acbc283dc50de6fd5c0c6e65665344`）
- 反向验证 emu：`emu-00cefdff13cb0258fb06ab6a68716d042be4d2e9`
  （292,602,760 B，md5 `acdf593bbbdb9c560218236dca2fb03a`）
- 测试程序：`pr3696_repro.S`（另附 `.elf/.bin/.disasm.txt`）
- 运行日志：`pr3696_repro.baseline.log`（改前）、`pr3696_repro.fixed.log`（改后）
- 类别：`decode` / `vector` / `mstatus.FS`

## 缺陷（来自 diff）

改前 `DecodeUnit` 对“FS=Off 时哪些指令非法”的判定用的是 FuType 集合：

```scala
io.fromCSR.illegalInst.fsIsOff && (FuType.FuTypeOrR(decodedInst.fuType, FuType.fpOP ++ Seq(FuType.f2v)) ||
                                   ... || isVecOPF)               // 改前
```

其中 `isVecOPF` 只覆盖 `{vfpu, vfalu, vfma, vfdiv, vfcvt}`。而
`vfslide1up.vf / vfslide1down.vf` 虽然编码是 **OPFVF**（funct3=101，
`VecDecoder` 里 `VFSLIDE1UP_VF -> OPFVF(...)`），却被译到
`FuType.vppu`（向量排列单元），不在 `isVecOPF` 里，于是 FS=0 时被错误地放行。

改后改为直接检查指令编码：

```scala
      inst.isOPFVF || inst.isOPFVV                                    // 改后
```

并在 `RiscvInst.scala` 新增 `isOPIVV/isOPFVV/isOPMVV/isOPIVI/isOPIVX/isOPFVF/isOPMVX`
等按 `OPCODE==VECTOR_ARITH && FUNCT3` 判别的 bitfield，使任何 OPFVV/OPFVF
编码的向量指令在 FS=Off 时都报非法指令异常（cause=2）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：`mstatus.VS=3`（向量状态使能）
- **C2**：`mstatus.FS=0`（浮点状态关闭）
- **C3**：执行 OPFVF 编码的 `vfslide1up.vf`（解码到 `FuType.vppu`）
- **C4**：检查该指令是否产生 `cause=2` 非法指令异常

## 测试程序设计

`pr3696_repro.S` 打开 `mstatus.VS=3`，取 A/B/C 三段：

| 阶段 | mstatus.FS | 指令 | 预期（修复后） |
|------|-----------|------|----------------|
| A | 0 | `vslide1up.vx`（OPIVX，整数） | 合法，out[0]=7 |
| B | 0 | `vfslide1up.vf`（OPFVF） | 非法指令，cause=2 |
| C | 3 | `vfslide1up.vf`（OPFVF） | 合法，out[0]=7 |

- 每条指令后都用标量 load 校验 A/C 的结果；
- B 处用 `vsetvli e32,m1` + `vmv.v.i v4,5` 的向量寄存器，`f0` 只需 FS=3；
- 陷阱处理程序统计 `trap_count` 并跳过出错指令（按 mepc 低位判断 2/4 字节），
  记录最后一次 `mcause`；
- 判据：`A_ERR=0`、`B_TRAPS=1`、`C_VAL=7`、`MCAUSE_LAST=2` → `PASS`；
  否则 `BUG`。

## 复现结果

改前（`baseline.log`）：

```
IN_FS_OFF_SLIDE
A_ERR 0x0000000000000000
B_TRAPS 0x0000000000000000
C_VAL 0x0000000000000007
MCAUSE_LAST 0x0000000000000005
BUG pr3696 vfslide*.vf executed with mstatus.FS=0 (FuType vppu missed by isVecOPF)
Core 0: HIT GOOD TRAP at pc = 0x800002ea
instrCnt = 1,337, cycleCnt = 16,600, IPC = 0.080542
```

改后（`fixed.log`）：

```
IN_FS_OFF_SLIDE
A_ERR 0x0000000000000000
B_TRAPS 0x0000000000000001
C_VAL 0x0000000000000007
MCAUSE_LAST 0x0000000000000002
PASS pr3696 vfslide*.vf illegal when mstatus.FS=0 (OPFVF check via inst encoding)
Core 0: HIT GOOD TRAP at pc = 0x800002ea
instrCnt = 1,352, cycleCnt = 16,645, IPC = 0.081226
```

改前 B 段完全没有陷阱（`B_TRAPS=0`），`MCAUSE_LAST=5` 只是默认陷阱处理里遗留的
上次沿；改后 B 段精确产生一次 cause=2 的非法指令异常，A/C 结果不变。
`instrCnt` 只差 15 条，正是多出的那次陷阱进入/返回路径。

## 结论

`reproduced`：`vfslide1up.vf` 在 `mstatus.FS=0` 下，改前 RTL 直接执行（无陷阱），
改后 RTL 报非法指令（cause=2），其余合法路径（整数 `vslide1up.vx` 与 FS=3 的
`vfslide1up.vf`）两版结果一致。双向运行的 `PASS`/`BUG` 判据明确。

## 备注

- `b9a37d2f` 是 `00cefdff` 的直接父提交，同时是 #3695 的修复提交。
- 测试程序同时验证了 #3689/#3691 引入的 `vfslide1up/down.vf` 解码路径
  （`VecDecoder` 中唯一落到 `FuType.vppu` 的 OPFVF 操作）。
