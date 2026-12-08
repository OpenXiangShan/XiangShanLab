# #4064 NewCSR/TrapHandleModule：VS 态中断向量入口 PC 用错中断号

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交（即清单 `fix_sha`）：`74fd4f5996126320321ac8aace972037ee11835c`
  （2024-12-20 11:48:20 +0800，Zehao Liu，
  “fix(NewCSR): fix the error of trap entry PC in vs mode interrupts
  (#4064)”），1 个文件、+6/−1：
  `backend/fu/NewCSR/TrapHandleModule.scala`
- 缺陷基线（即清单 `bug_sha`）：`22b25a0ea78ed299756f961337aef8666f970f0f`
  （2024-12-20 11:48:06 +0800，Guanghui Cheng，
  “timing(Rob): modify selection from robentries to robDeqGroup (#4067)”），
  已验证它是 `74fd4f59` 的直接父提交
  （`git log --oneline 22b25a0e..74fd4f59` 恰为 1 个提交，
  `git merge-base --is-ancestor 22b25a0e 74fd4f59` 成立），即含旧代码的树。
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4064
- 清单条目（`build/desc_101_200.tsv` 序号 188）：
  “VS-mode VSSIP/VSTIP/VSEIP interrupt (A) ∧ xtvec.mode=Vectored
  (hasIR=1) (B) ∧ vector entry offset computed from unmapped VS interrupt
  number instead of vscause after mapping (C) ⇒ trap entry PC jumps to
  wrong address; temporal relation not specified”
- 两个 emu 均已产出（`build/` 目录）：
  - `emu-22b25a0ea78ed299756f961337aef8666f970f0f` 254,481,712 B，
    md5 `ab991ef3b971597b682bbbff821b94e9`（旧代码）；
  - `emu-74fd4f5996126320321ac8aace972037ee11835c` 254,391,280 B，
    md5 `7fa7fce9705ef41c5bf78af7e864daa3`（含修复）。
- 类别：`csr` / TrapHandleModule / 虚拟化中断向量入口

## 缺陷（来自 diff）

`TrapHandleModule.scala` 中向量模式（`xtvec.mode = Vectored`）的入口偏移
直接用了 `interruptNO`——中断向量表里的**宿主编号**（VSSIP = 2、
VSTIP = 6、VSEIP = 10）。但 `TrapEntryVSEvent.scala` 写 `vscause` 时已经
把 VS 中断映射成 VS 视角的编号（减 1：VSSIP → SSIP = 1、VSTIP → STIP = 5、
VSEIP → SEIP = 9）。于是偏移与 `vscause` 不一致，软件按
`vstvec.base + 4*vscause` 跳转就会落到错误地址：

```scala
// 改前
private val pcFromXtvec = Cat(xtvec.addr.asUInt +
  Mux(xtvec.mode === XtvecMode.Vectored && hasIR, interruptNO(5, 0), 0.U), 0.U(2.W))

// 改后
private val adjustinterruptNO = Mux(
  InterruptNO.getVS.map(_.U === interruptNO).reduce(_ || _) && vsHasIR,
  interruptNO - 1.U, // map VSSIP, VSTIP, VSEIP to SSIP, STIP, SEIP
  interruptNO,
)
private val pcFromXtvec = Cat(xtvec.addr.asUInt +
  Mux(xtvec.mode === XtvecMode.Vectored && hasIR, adjustinterruptNO(5, 0), 0.U), 0.U(2.W))
```

相关上下文：`vsHasIR = hasIR && irToVS && !hasNMI`；
`handleTrapUnderVS = privState.isVirtual && vsHasTrap`；
`xtvec = MuxCase(io.in.mtvec, Seq(traptoVS -> io.in.vstvec, trapToHS -> io.in.stvec))`；
`InterruptNO.getVS = Seq(VSSIP, VSTIP, VSEIP)`（2/6/10）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：VS 态下收到一个被委托到 VS 的中断（VSSIP/VSTIP/VSEIP）， 且 `vstvec.mode = Vectored`（即 `hasIR = 1`）；
- **C2**：架构后果：VS 态向量入口 PC 落到错误地址（本例 `base+8` 而非 `base+4`）， 偏离 RISC-V H 扩展规定的 `base + 4 * vscause`。

### 原始说明

1. VS 态下收到一个被委托到 VS 的中断（VSSIP/VSTIP/VSEIP），
   且 `vstvec.mode = Vectored`（即 `hasIR = 1`）；
2. 改前入口偏移取宿主编号 `interruptNO`，而 `vscause` 已映射为
   `interruptNO - 1` ⇒ 改前跳 `base + 4*2`，改后跳 `base + 4*1`；
3. 架构后果：VS 态向量入口 PC 落到错误地址（本例 `base+8` 而非 `base+4`），
   偏离 RISC-V H 扩展规定的 `base + 4 * vscause`。

## 程序与复现结果

`pr4064_repro.S`（`.elf/.bin/.disasm.txt` 同目录）：用最简单的 VS 中断
VSSIP 直接检验向量入口 PC。

- M 态：PMP 全放行；`mstatus.MPP = S` 后 `mret` 进 HS；
  `mie.VSSIE = 1`（`mideleg[2]` 硬连 1，VS 中断总是绕过 M）。
- HS 态：`hideleg.VSSIE = 1`（二次委托到 VS）、`hvip.VSSIP = 1`（挂起）、
  `hstatus.SPV = 1`、`sstatus.SPP = 1 / SIE = 0`，`sret` 进 VS。
- VS 态：`vstvec = vstvec_base | 1`（Vectored），`sstatus.SIE = 1`，
  随后在 500 次空转窗口内等待 VSSIP 送达。
- `vstvec_base`（`.text.vstvec_tbl`，`.option norvc`、64 字节对齐，保证
  每项恰 4 字节）含三个跳板：
  `base+0 → vs_entry_other`、`base+4 → vs_entry_off1`、
  `base+8 → vs_entry_off2`；跳板把偏移值（0/4/8）存入 `s9`。
- 判定：读 VS 视角 `scause/sepc/stval`（即 `vscause/vsepc/vstval`），
  要求 `vscause == 0x8000000000000001`（Interrupt=1, code=SSIP=1）
  且入口偏移 `s9 == 4` ⇒ `PASS pr4064 …`；否则打印 `BUG …`。若窗口内
  中断从未送达，打印 `BUG pr4064 VSSIP was never delivered to VS mode`。

运行日志：`pr4064_repro.baseline.log`（`emu-22b25a0e`，旧代码）、
`pr4064_repro.fixed.log`（`emu-74fd4f59`，含修复），串行运行，flag 与其余
各行一致：

```
env EMU_TRACE=1 emu-<sha> --no-diff -C 3000000 -i pr4064_repro.bin
```

| 运行 | 关键输出 | 结果 |
|---|---|---|
| `emu-22b25a0e`（bug_sha，旧代码） | `VSTVEC 0x0000000080000381`、`ENTRY_OFFSET 8`、`VSCAUSE 0x8000000000000001`、`VSEPC 0x0000000080000180`、`VSTVAL 0x0`、`BUG pr4064 VS interrupt vectored entry PC used host interrupt number` | HIT GOOD TRAP，pc 0x800002e8；instrCnt 2,661 / cycleCnt 26,158 |
| `emu-74fd4f59`（fix_sha，含修复） | 同上，仅 `ENTRY_OFFSET 4`、`PASS pr4064 VS interrupt vectored entry PC = base + 4*vscause` | HIT GOOD TRAP，pc 0x800002e8；instrCnt 2,626 / cycleCnt 25,847 |

两版在中断真正送达、`vscause = 0x8000000000000001`、`vsepc`、`vstval`、
`vstvec` 及全部 CSRs（MIDELEG 0x1444、MIE 0x4、HIDELEG 0x4、HVIP 0x4、
VS_SIE 0x2、VS_SIP 0x2、VS_SSTATUS 0x200000000)上逐位相同，差异只有

1. 入口偏移：`8`（旧，= 4 × 宿主中断号 2）vs `4`（修复，= 4 × vscause 1）；
2. 由此得到 BUG vs PASS 的判定；
3. 指令/周期数的自然动态差异（2,661 / 26,158 vs 2,626 / 25,847）。

这不是随机噪声：同一个已映射的 `vscause = 1` 在两版中完全相同，唯独硬件
选择的入口偏移不同，正是 diff 描述的行为差异，构成确定性的 A/B 复现。

## 结论

**`reproduced`**（架构可见、确定性复现）。

- 清单 `bug_sha = 22b25a0e` 是修复提交 `74fd4f59` 的直接父提交，两版 emu
  形成真正的 A/B；
- 旧代码：VSSIP 送达 VS，`vscause = 0x8000000000000001`，但向量入口偏移
  为 8（按未映射的宿主中断号 2 计算），程序打印 `BUG`；
- 新代码：同一场景入口偏移为 4（= 4 × vscause 1），程序打印 `PASS`；
- 其它所有架构状态同前一致，差异仅来自 diff 所述入口 PC 计算。

## 备注

- 同目录的 `pr4064_repro.check-9c5487c4.log`（13:27，`emu-9c5487c4`，非本
  清单的 per-PR emu）是早期预检日志，同样显示 `ENTRY_OFFSET 8` / `BUG`；
  以 `pr4064_repro.baseline.log`、`pr4064_repro.fixed.log` 为准。
- 本用例只覆盖 VSSIP；VSTIP/VSEIP 的映射（6→5、10→9）由同一
  `adjustinterruptNO` 统一处理，diff 逻辑相同。
