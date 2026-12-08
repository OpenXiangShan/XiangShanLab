# #3577 CSR：mstatus.MPP / mnstatus.MNPP 未做 WARL 合法化，保留非法编码 2

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`cb36ac0f37d64c496ebf443ea86082c516f12938`
  （2024-09-21 01:21:48，“fix(CSR): Add legalization code for mstatus.MPP,
  mnstatus.MNPP and dcsr.PRV (#3577)”，author Xuan Hu）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3577
- 清单条目（`build/manifest.tsv` 第 78 行 / 序号 77）：
  “出现 Bug 时的 RTL 版本号 `9402431e2920d4fad5de788390f859dc120fbeb3`”
  （注意：manifest 里这一列的 `9402431e` 是 **bug 侧** 的 RTL 版本，不是修复提交；
  修复提交是 `cb36ac0f`，`git rev-parse cb36ac0f^` = `9402431e`，即它的直接父提交）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9402431e2920d4fad5de788390f859dc120fbeb3`
- 反向对照 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-45def856378a84ed7e93df3e1bf73537cb5c91e3`
  （`cb36ac0f` 本身没有现成 emu；`45def856` = `cb36ac0f` + `a4c587d3`
  （#3621 CoupledL2 bump）+ `45def856`（#3622 Pmem `Seq` 重构）两个后续提交。
  `git diff cb36ac0f..45def856 -- src/main/scala/xiangshan/backend/fu/NewCSR`
  为空，全部 9 个改动文件都在 L2 子模块 / PMA-Pmem 物理地址描述一侧，
  与本缺陷无关）
- 测试程序：`pr3577_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3577_repro.baseline.log`、`pr3577_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`CSR` / WARL 合法化；`NewCSR` 一族的字段写条件
  （`CSRDefines.scala` / `CSRFields.scala` / `CSRModule.scala` / `MachineLevel.scala`）
- **判定：`reproduced`**——bug 版把保留编码 2 写进 `mstatus.MPP` 与
  `mnstatus.MNPP` 并回读出 2；修复版拒绝该写入、字段保持原值，两版在
  同一程序上的回读结果不同，属于架构可见差异（见“实测”“波形证据”）。

## 缺陷（来自 diff）

`MstatusBundle.MPP` 与 `MnstatusBundle.MNPP` 都是 `PrivMode` 类型的字段
（`MachineLevel.scala`，`9402431e`）：

```scala
// MachineLevel.scala:447
val MPP  = PrivMode (12, 11).withReset(PrivMode.U)
// MachineLevel.scala:506
val MNPP = PrivMode (12, 11).withReset(PrivMode.U)
```

`PrivMode` 只有三个合法编码（`CSRDefines.scala:255-259`）：

```scala
object PrivMode extends CSREnum with RWApply {
  val U = Value(0.U)
  val S = Value(1.U)
  val M = Value(3.U)     // 2 是保留编码
}
```

按 RISC-V 特权规范，`MPP`/`MNPP` 是 WARL 字段：写入非法编码时实现必须**保持原值**。
但改前 `CSREnum.isLegal` 的默认实现恒为真（`CSRFields.scala:357`）：

```scala
def isLegal(enumeration: CSREnumType): Bool = true.B
```

而且 `PrivMode` 走 `RWApply` → `rwType` 是 `RWType()`，`CSRModule` 的字段写回路
对 `RWType` **根本不看 `isLegal`**（`9402431e` 的 `CSRModule.scala:29-45`）：

```scala
reg.elements.foreach { case (str, field: CSREnumType) =>
  val wfield = wdata.elements(str).asInstanceOf[CSREnumType]
  field.rwType match {
    case WARLType(wfn, _) => when(wen && wfield.isLegal)(field := wdata.elements(str))
    case WLRLType(wfn, _) => when(wen && wfield.isLegal)(field := wdata.elements(str))
    case RWType()         => when(wen)(field := wdata.elements(str))   // <- 无合法化
    ...
```

即便 `isLegal` 改成有意义的判断，`RWType` 这一支也绕不过去。修复提交同时改了两处：

1. 给 `PrivMode` 一个真正的合法性判断（`CSRDefines.scala`，新增 2 行）：

```scala
override def isLegal(enumeration: CSREnumType): Bool = enumeration.isOneOf(U, S, M)
```

2. 重写写回路：每个枚举字段带一个 `otherUpdateSeq`，所有写源（普通写、sstatus
   等别名写、trap/xret 事件写）都通过 `addOtherUpdate(cond, value)` 登记，最后由
   `wfnField` 统一产生寄存器的 next 值，且**写条件统一带上 `wfield.isLegal`**
   （`CSRModule.scala`）：

```scala
private def wfnField(field: CSREnumType, str: String): Unit = {
  val wfield: CSREnumType = wdata.elements(str).asInstanceOf[CSREnumType]
  when (wen && wfield.isLegal || field.otherUpdateSeq.map(_._1).fold(false.B)(_ || _)) {
    field := Mux1H(
      field.otherUpdateSeq.map { case (valid, data) => valid -> data } :+
      (wen -> wdata.elements(str)),
    )
  }.otherwise {
    field := field          // 非法写：字段保持
  }
}
```

`MstatusModule` 里 sstatus 别名的写也从 `wfn(reg)(Seq(wAliasSstatus))` 改成
先在 `reg` 字段上 `addOtherUpdate(wAliasSstatus.wen && field.isLegal, ...)` 再
`reconnectReg()`；`Mret/Sret/Dret/MNret` 与各 `TrapEntry*` 事件同样迁到这个机制
（`CSREvent.scala` 新增 `addUpdateBundleInCSREnumType`）。顺带把
`MnstatusBundle.MNPELP`（bit 9，LPE 相关）从 `CSRRWField` 改成 `RO`。

## 机制

本程序只观察**直接 CSR 写**这一条路径，机制链很短：

1. `csrw mstatus, t0`（t0 的 bits 12:11 = 2）在写回阶段给出
   `wen=1`, `wdataFields.MPP=2`。
2. **bug 版**：`RWType()` 分支只看 `wen`，直接 `MPP := 2`；下次 `csrr` 读回 2。
3. **修复版**：`wfnField` 的门是 `wen && wfield.isLegal`，`PrivMode.isLegal(2)`
   = `isOneOf(U,S,M)` = false，`when` 不成立走 `else field := field`，字段保持
   原值（复位值 U=0）；下次 `csrr` 读回 0。
4. 合法值 1（S）两版都满足门条件，正常写入——作为对照，证明差异确实来自
   “合法性判断”而不是写通路本身坏了。

`mstatus.MPP` 与 `mnstatus.MNPP` 是同一机制（同一个 `PrivMode` 枚举、
同一个 `wfnField` 写门），所以一个程序同时测两处。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：在 M 模式（或对该 CSR 有写权限的模式）下写 `mstatus`/`mnstatus`
- **C2**：写入使 `MPP`/`MNPP`（bits 12:11）= 2 的非法编码
- **C3**：随后读回该字段，或执行 `mret`/`mnret` 依赖该字段
- **C4**：比较两版回读值和返回特权级

合法编码 0/1/3 是对照，不参与触发。

### 原始说明

- 在 M 模式（或任何对该 CSR 有写权限的模式）下，向 `mstatus`（0x300）或
  `mnstatus`（0x744）写入使 bits 12:11 = 2 的值；
- 随后从同一 CSR 读回该字段，或 `mret`/`mnret` 依赖该字段决定返回特权级。
  非法编码 2 会让 bug 版的 CSR 回读值与规范不符（也意味着随后 `mret` 会尝试
  进入不存在的特权级 2）；
- 合法编码 0/1/3 不触发，两版行为一致。

注意 `mnstatus` 的 bit 3（NMIE）是独立的 RW 位。为了让 MNPP 的差异不被
“整字段比较”掩盖，程序写 `0x1008`（MNPP=2, NMIE=1）后比较 bits 12:11，
另外核对 NMIE 在两版都保持 1。

## 测试程序

`pr3577_repro.S`，单文件，M 模式运行：

1. 初始化 `mtvec`、PMP（全放行），打印 START；
2. 读初始 `mstatus`、`mnstatus`（`MST0`/`MNS0`，两版都应是
   `0x0a00000000` / `0x8`，即 MPP=U、MNPP=U、NMIE=1）；
3. `wave_begin`（`rdcycle` 打点，见“备注”）；
4. `csrw mstatus, (2<<11)` → 读回，打印 `MST2`；
5. `csrw mstatus, (1<<11)` → 读回，打印 `MST1`（合法值对照）；
6. `csrrw zero, 0x744, (2<<11)|(1<<3)` → 读回，打印 `MNS2`；
7. `csrrw zero, 0x744, (1<<11)|(1<<3)` → 读回，打印 `MNS1`（合法值对照）；
8. `wave_end`，然后逐项检查 bits 12:11：
   `MST2==0 && MST1==1 && MNS2==0 && MNS1==1` → PASS，否则 BUG；
9. 任何 trap 走 `m_trap`，打印 `MTRAP mcause mepc mtval` 后判 BUG；
10. 以 `HIT GOOD TRAP`（`_harness` 的 `halt`：`li a0,0; .word 0x0000006b`）结束。

## 复现结果

| 项目 | bug 版 `emu-9402431e` | 修复版 `emu-45def856` |
|---|---|---|
| `MST0`（初始 mstatus） | `0x0000000a00000000` | `0x0000000a00000000` |
| `MNS0`（初始 mnstatus） | `0x0000000000000008` | `0x0000000000000008` |
| `MST2`（写 MPP=2 后读回） | **`0x0000000a00001000`（MPP=2）** | **`0x0000000a00000000`（MPP=0）** |
| `MST1`（写 MPP=1 后读回） | `0x0000000a00000800`（MPP=1） | `0x0000000a00000800`（MPP=1） |
| `MNS2`（写 MNPP=2 后读回） | **`0x0000000000001008`（MNPP=2）** | **`0x0000000000000008`（MNPP=0）** |
| `MNS1`（写 MNPP=1 后读回） | `0x0000000000000808`（MNPP=1） | `0x0000000000000808`（MNPP=1） |
| 结论行 | `BUG pr3577 (illegal MPP/MNPP=2 stored)` | `PASS pr3577 (illegal MPP/MNPP=2 rejected, legal 1 kept)` |
| 结束 | `HIT GOOD TRAP at pc = 0x800002c6` | `HIT GOOD TRAP at pc = 0x800002c6` |
| `instrCnt` / `cycleCnt` / IPC | 1,714 / 17,876 / 0.095883 | 1,809 / 18,535 / 0.097599 |

两版 `MST1`/`MNS1` 一致（合法值 1 都被接受），`MST2`/`MNS2` 不同（非法值 2
只被 bug 版写入）——差异精确落在 PR 修的两条字段上。`instrCnt` 的不同仅因为
bug 版在第一个失败的检查（`MST2.MPP!=0`）就跳到 `bad`，少执行了后面的检查
和 `wave_end` 之后的部分；这不影响判定。

`dcsr.PRV`（0x7B0）是同一个 `PrivMode` 合法化机制的第三个受益字段，但 `dcsr`
只能在调试模式（D 模式）下访问，M 模式下 `csrr dcsr` 两版都直接触发
illegal instruction（`mcause=2`），因此**无法在普通程序里观测**，本程序不含该项。

## 波形证据

VCD 范围（bug 版与修复版分别抓取，`-b/-e` 窗口覆盖 11500–16000 周期）；
探针只放在 `/tmp/pr3577/w/`，分析完已删除（约 1.2GB）。

观察的层次：

- `TOP.SimTop.l_soc.core_with_l2.core.backend.inner_intExuBlock.exus_7.csr.csrMod.mstatus`：
  `w_wen`、`w_wdata`、`reg_MPP`、`reg_MIE`
- 同前缀 `...csrMod.mnstatus`：`w_wen`、`w_wdata`、`reg_MNPP`、`reg_NMIE`
- 交叉核对提交值：`...core.backend.diffCSRState_module.dpic.io_mstatus`
  （difftest 提交的架构 mstatus）

| 周期（两版相同） | 写入 | `w_wdata` | bug 版下一周期寄存器 | 修复版下一周期寄存器 |
|---|---|---|---|---|
| 11611 | `mstatus`，`m_wen=1` | `0x1000`（MPP=2） | 11612 `reg_MPP` 00→10 | `reg_MPP` 保持 00 |
| 12601 | `mstatus`，`m_wen=1` | `0x0800`（MPP=1） | 12602 `reg_MPP`→01 | 12602 `reg_MPP`→01 |
| 13558 | `mnstatus`，`n_wen=1` | `0x1008`（MNPP=2, NMIE=1） | 13559 `reg_MNPP` 00→10，`reg_NMIE`→1 | `reg_MNPP` 保持 00，`reg_NMIE`→1 |
| 14513 | `mnstatus`，`n_wen=1` | `0x0808`（MNPP=1, NMIE=1） | 14514 `reg_MNPP`→01 | 14514 `reg_MNPP`→01 |

关键点：

- **写使能与写数据两版完全相同**（同样的周期号、同样的 `w_wdata`），说明程序
  执行时序没有差异，差异只在“这一拍该不该更新寄存器”；
- 修复版在 11611/13558 两拍 `wen=1`、`isLegal=0`，`when` 门关闭，走
  `else field := field`，`reg_MPP`/`reg_MNPP` 原地保持——与上面 `wfnField`
  修复后的代码逐行对应；
- 两处合法写（12601/14513）两版都更新，证明 `reg_*` 探针没有接错、写通路本身
  正常。

## 结论

- bug 版：`csrw mstatus`/`mnstatus` 写入保留编码 2 后，`MPP`/`MNPP` 回读为 2，
  违反 RISC-V WARL 语义（也意味着 `mret`/`mnret` 会进入不存在的特权级 2）；
  程序打印 `BUG pr3577`。
- 修复版：同一 `.bin` 上非法编码 2 被丢弃、字段保持原值，合法编码 1 正常写入，
  程序打印 `PASS pr3577`，两版都以 `HIT GOOD TRAP` 正常结束。
- 波形把差异定位到 `csrMod` 内部同一拍同一笔写：写使能/写数据一致，只有
  `reg_MPP`/`reg_MNPP` 的更新与否不同。**判定 `reproduced`。**

## 备注

- manifest 第 78 行的 hash 是 **bug 侧 RTL**（`9402431e`），不要当成修复提交；
  修复提交是 `cb36ac0f`，且 `9402431e` 的提交信息是 #3610，与 #3577 无关。
- 修复提交本身没有现成 emu，反向对照用的是 4 个提交之后的 `45def856`
  （`cb36ac0f` + #3621 + #3622），这两笔提交不碰 `backend/fu/NewCSR`
  （`git diff --stat cb36ac0f..45def856 -- .../NewCSR` 为空），对照有效。
- `dcsr.PRV` 与 MPP/MNPP 是同一合法化机制，但普通程序（非 D 模式）无法写
  `dcsr`，本提交只验证了 MPP/MNPP。
- `_harness` 的 `wave_begin/wave_end` 用 `rdcycle` 打点，本构建上 `rdcycle`
  返回固定伪值（两版相同），只用于在日志里定位触发点，不作为周期证据；
  周期比较一律以 VCD 为准。
- 修复版顺带把 `MNPELP` 改成 RO、把 trap/xret 事件写迁到 `addOtherUpdate`
  机制；这些是为了让所有写源都共用同一个合法性门，行为上不改变本程序的
  观测点。
- 波形文件已删除；探针脚本只在 `/tmp/pr3577/` 下，未归档。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-9402431e2920d4fad5de788390f859dc120fbeb3` | `ABORT` | `mstatus different at pc = 0x0080000070, right= 0x0000000a00000000, wrong = 0x0000000a00001000` |
| 对照版 `emu-45def856378a84ed7e93df3e1bf73537cb5c91e3` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002c6` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3577_repro.baseline.difftest.log`，对照版见
`log/pr3577_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
