# #3557 InterruptFilter：asTypeOf 把 UInt 当 CSRBundle，vstopi 的 VS 外部中断候选恒为 0

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`7e1c60713ca89547c9de69860422bf0441f1e4d2`（2024-09-14 22:15:37 +0800，
  “fix(vstopi): wrong API usage in InterruptFilter (#3557)”，Xuan Hu；
  `InterruptFilter.scala`/`NewCSR.scala` 共 2 文件 +32/−39）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3557
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-8e93c8f6627b24bf600af40f26ae8f72d2f0cd48`
  （RTL `8e93c8f662`，`bugs_from_pr` 序号 70；`git log -1 --format='%P' 7e1c60713c`
  确认它就是修复提交的直接父提交，即修复前的精确状态）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-90d824ceae19fdf6217c6c5e61328ba5986da57a`
  （RTL `90d824ceae`；`git rev-list --count 7e1c60713c..90d824ceae` = 1，
  两者之间只有 `90d824ceae fix(ROB): set basicDB false … (#3582)`，只改 ROB 的
  perf 统计开关，不触及 CSR/中断过滤器）
- 测试程序：`pr3557_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3557_repro.baseline.log`（FAIL）、`pr3557_repro.fixed.log`（PASS）
- 类别：`csr/aia`（`backend/fu/NewCSR/InterruptFilter.scala` 的 `Candidate1/2/3`
  + `NewCSR.scala` 的 `vsip/vsie` 连线）

## 缺陷（来自 diff）

修复前，`InterruptFilter` 的 64 位中断输入一律用 `asTypeOf` 转成 CSRBundle：

```scala
// InterruptFilter.scala:47-55（改前）
val mipFields = mip.asTypeOf(new MipBundle)
...
val vsipFields = vsip.asTypeOf(new VSipBundle)
val vsieFields = vsie.asTypeOf(new VSieBundle)
val hidelegFields = hideleg.asTypeOf(new HidelegBundle)
...
// :185-187（改前）VS 外部中断（IID=9）的三个候选
val Candidate1: Bool = vsipFields.VSEIP.asBool && vsieFields.VSEIE.asBool && (hstatus.VGEIN =/= 0) && (vstopei =/= 0)
val Candidate2: Bool = vsipFields.VSEIP.asBool && vsieFields.VSEIE.asBool && (hstatus.VGEIN === 0) && (hvictl.IID === 9) && (hvictl.IPRIO =/= 0)
val Candidate3: Bool = vsipFields.VSEIP.asBool && vsieFields.VSEIE.asBool && !Candidate1 && !Candidate2
```

而 `asTypeOf` 在 chisel3 3.4.3（本提交 `build.sbt` 的 `chiselVersion`）里的实现是
`thatCloned.connectFromBits(this.asUInt())`（`Data.scala` 的 `do_asTypeOf`），
`Aggregate.connectFromBits` 对 Bundle **按声明顺序、从 bit0 起紧凑拼接**做重解释，
完全不看每个字段自己声明的 `lsb`（`Aggregate.scala`，`connectFromBits` 里
`var i = 0; for (x <- flatten) { x.connectFromBits(bits(i+width-1, i)); i += width }`）。
这正是提交信息说的“CSRBundle 的 assign 规则和普通 chisel3.Data 不同”。

`InterruptPendingBundle` 的字段是稀疏的：bit 0/4/8 不存在，只有 61 个 1 bit 字段。
于是 64 位输入被截成 61 位、整个字段表向下错位 3 位：

| 字段（声明序） | 正确 lsb | `asTypeOf` 实际取的原始位 |
|---|---|---|
| SEIP | 9 | 6 |
| **VSEIP** | **10** | **7** |
| MEIP | 11 | 8 |
| SGEIP | 12 | 9 |
| LCOFIP … | 13 … | 10 … |

`vsip` 的 bit7 是 `MTIP`、`vsie` 的 bit7 是 `MTIE`：`VSipBundle`/`VSieBundle`
都把 `getM` 硬连 0（`VirtualSupervisorLevel.scala:272-285`），而且 `vsip` 的
`shiftedIP` 映射里 bit7 本来就是保留位，所以 `vsipFields.VSEIP` 和
`vsieFields.VSEIE` 恒为 0 —— **Candidate1/2/3 恒假**，vstopi 永远看不到
VS 外部中断（IID=9）候选。

还有第二层错误：AIA 规范（`riscv-aia`，VS-level 章节，vstopi 候选列表）要求的
条件是“**bit 9** 在 vsip 和 vsie 中同时为 1”。在本设计里 `vsip[10]`（VSEIP）
按 H 扩展是只读 0（`regOut.getVS.foreach(_ := 0.U)`），即使正确按 lsb 取下
`VSEIP` 字段也仍然是 0；正确来源只能是 bit9（SEIP/SEIE）。

修复把这两点一起改掉：

```scala
// 改后 InterruptFilter.scala:47-48：不再 asTypeOf，CSRBundle 之间直连
val vsipFields = Wire(new VSipBundle); vsipFields := vsip
val vsieFields = Wire(new VSieBundle); vsieFields := vsie
// :178-180：直接用 bundle 字段（bit 9）
val Candidate1: Bool = vsip.SEIP && vsie.SEIE && ...
val Candidate2: Bool = vsip.SEIP && vsie.SEIE && ...
val Candidate3: Bool = vsip.SEIP && vsie.SEIE && !Candidate1 && !Candidate2
```

同时 `InterruptFilterIO` 的 `mip/mie/…/vsip/vsie` 从 `UInt(64.W)` 改成对应
CSRBundle；`NewCSR.scala` 的连线从 `xxx.rdata.asUInt` 改成 `xxx.regOut`
（`intrMod.io.in.vsip := vsip.regOut` 等 17 处）。

## 机制

本设计里 VS 视角的 SEIP/SEIE 来自“VS 级中断向下移 1 位”的别名：

```scala
// VirtualSupervisorLevel.scala（vsip 模块）
val originIP  = mideleg & hideleg & mip | (~mideleg & hideleg & mvien & mvip) | (~hideleg & hvien & hvip)
val shiftedIP = Cat(originIP(63, COI), 0.U(1.W), originIP(SGEI, SSI))  // bit k = originIP(k+1), k<=11
regOut := shiftedIP
regOut.getVS.foreach(_ := 0.U)   // vsip.VSEIP(10) 等只读 0
```

所以 `vsip.SEIP`（bit9）= `originIP` 的 bit10 = `mip.VSEIP` 路径；`vsie.SEIE`
（bit9）同理来自 `originAliasIE` 的 bit10 = `(hideleg & mideleg & mie)[10]`。
`mideleg` 的 bit2/6/10 是硬件只读 1（`MidelegBundle`：VS 级中断总是越过 M 直接
委派给 HS），因此只要 `hideleg.VSEI=1`、`mie.VSEIE=1`、`hvip.VSEIP=1`，
HS 侧就能读到 `vsip=vsie=0x200`（bit9），这就是本程序的前置条件。

修复前后，**过滤器的输入完全相同**（两边打印的 vsip/vsie 都是 `0x200`），
差异只在于过滤器怎么解释这两个 64 位值：

- bug 版：`Candidate1/2/3` 恒 0；`Candidate4` 的掩码是
  `0xffff_ffff_ffff_fdff`（**排除** bit9），只有别的位置有挂起位才会置位，
  所以本场景下 `CandidateNoValid=1`，`vstopi.IID=vstopi.IPRIO=0`。
- fix 版：`Candidate3=1` → `vstopi.IID=9`；IPRIO 依 hvictl 走三种分支
  （Candidate3 的 256 被饱和成 255、Candidate2 用 hvictl.IPRIO、
  Candidate1 用 vstopei.IPRIO）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5

共 5 个条件必须同时成立。

- **C1**：`mie.VSEIE`（bit10） = 1
- **C2**：`hideleg.VSEI`（bit10） = 1
- **C3**：`hvip.VSEIP`（bit10） = 1
- **C4**：`mideleg` bit10 = 硬件只读 1，无需写
- **C5**：`hvictl` / `hstatus.VGEIN` = 按每个用例设置

### 原始说明

全部在 M 模式完成（`mstatus.MIE=0`，不开中断），只读写 CSR：

| 设置 | 值 |
|---|---|
| `mie.VSEIE`（bit10） | 1 |
| `hideleg.VSEI`（bit10） | 1 |
| `hvip.VSEIP`（bit10） | 1 |
| `mideleg` bit10 | 硬件只读 1，无需写 |
| `hvictl` / `hstatus.VGEIN` | 按每个用例设置 |

| 用例 | 设置 | fix 期望 | bug 实测 |
|---|---|---|---|
| A | hvictl=0（VGEIN=0, IID=0） | `vstopi=0x0009_00ff`（Candidate3，IPRIO=255） | `0` |
| B | hvictl.IID=9, IPRIO=0x40 | `vstopi=0x0009_0040`（Candidate2） | `0` |
| C | hvictl.VTI=1, IID=5, IPRIO=0x22 | `vstopi=0x0005_0001`（Candidate5；IPRIOM=0 时 IPRIO 恒 1） | 同左（对照） |
| D | 清 `hvip.VSEIP` | `vsip=0`, `vstopi=0` | 同左 |
| E | 恢复 hvip、清 `mie.VSEIE` | `vsip=0x200`, `vsie=0`, `vstopi=0` | 同左 |

C/D/E 是隔离对照：说明 fix 版并没有“无脑让 vstopi 非 0”，而只是把
SEIP&SEIE 这一路候选补了回来；A/B 的差异完全来自 Candidate1/2/3。

## 测试程序

`pr3557_repro.S` 单文件、单程序，5 个用例顺次执行：

- 复位后设置 `mtvec`（只记录意外 trap）、PMP 全开、`medeleg=mideleg=0`、
  `mstatus.MIE=0`，全程不进入 HS/VS，不会真的收到中断。
- CSR 编号：`mie=0x304`、`hideleg=0x603`、`hvictl=0x609`、`hvip=0x645`、
  `vsip=0x244`、`vsie=0x204`、`vstopi=0xeb0`（与 rocket-chip
  `Instructions.scala` 一致）。全部用 `csrw/csrr` 助记符即可，本机 binutils
  认识这些名字。
- 每个用例打印一行 `vstopiX 0x…`；A 之前额外打印 `vsip`/`vsie` 证明两边
  输入相同。判定在程序内完成：A/B 不等于期望、或 C/D/E 与两版共有行为不符，
  都会清掉通过标志，最后打印 `PASS pr3557` / `FAIL pr3557`。
- 一个坑：**不要**在 M 模式下打开 `mstatus.MIE`。`hvip.VSEIP=1` 会让
  `intrMod.interruptVec.valid=1`，M 模式开中断后会提前进 trap，打乱后续用例；
  本程序靠 `MIE=0` 只做 CSR 观测。

## 复现结果

baseline（`emu-8e93c8f662`，bug）：

```
vsip    0x0000000000000200
vsie    0x0000000000000200
vstopiA 0x0000000000000000
vstopiB 0x0000000000000000
vstopiC 0x0000000000050001
vsipD   0x0000000000000000
vstopiD 0x0000000000000000
vsipE   0x0000000000000200
vsieE   0x0000000000000000
vstopiE 0x0000000000000000
FAIL pr3557
HIT GOOD TRAP at pc = 0x80000342
instrCnt = 2,025, cycleCnt = 19,536, IPC = 0.103655
```

fixed（`emu-90d824ceae`，含 `7e1c60713c`）：

```
vsip    0x0000000000000200
vsie    0x0000000000000200
vstopiA 0x00000000000900ff
vstopiB 0x0000000000090040
vstopiC 0x0000000000050001
vsipD   0x0000000000000000
vstopiD 0x0000000000000000
vsipE   0x0000000000000200
vsieE   0x0000000000000000
vstopiE 0x0000000000000000
PASS pr3557
HIT GOOD TRAP at pc = 0x80000342
instrCnt = 2,027, cycleCnt = 19,547, IPC = 0.103699
```

两边都是正常 `HIT GOOD TRAP`，不是超时；A/B 两行是唯一的差异。

## 波形证据

用最终 bin 在两边同一窗口采波形（`-b 8000 -e 9500`，VCD 时间戳是周期的 2 倍，
即 `#16000–#19000`；每个约 440 MB，分析后已删除）。信号路径：

- `TOP.SimTop.l_soc.core_with_l2.core.backend.intExuBlock.exus_7.csr.csrMod.intrMod.Candidate1/2/3`
- `…csr.csrMod.intrMod.Candidate123`
- `…csr.csrMod.vstopi.topIR_vstopi_IID` / `_IPRIO`
- `…csr.csrMod.intrMod.io_in_vsip` / `io_in_vsie`（bug 版为原始 UInt 输入）

| 时刻（emu cycle） | bug `emu-8e93c8f662` | fix `emu-90d824ceae` |
|---|---|---|
| 8411 | `io_in_vsie=0x200` | — |
| 8420 | `io_in_vsip=0x200`，`Candidate1/2/3=0`、`Candidate123=0`、`vstopi.IID=0` | `Candidate3=1`、`Candidate123=1`、`vstopi.IID=9`、`vstopi.IPRIO=0xff` |

也就是说：同一个周期里 vsip 的 bit9 已经拉高，fix 版立刻给出 IID=9 的候选，
bug 版三个候选线在整个窗口一直是 0、`vstopi.IID` 一直是 0。波形里看不到
`vsipFields` 这组中间线——Verilator 把 `asTypeOf` 出来的 bundle 内联掉了，
能直接观测的是候选和 vstopi 输出；这与 RTL 分析（错位 3 位后 VSEIP 取到
恒 0 的 bit7）一致。

## 结论

判定：**reproduced**。

- 正向：bug 版 emu 上程序打印 `FAIL pr3557`，A/B 的 `vstopi=0`，
  正常 `HIT GOOD TRAP`；
- 反向：同一 bin 在含修复的 `emu-90d824ceae` 上打印 `PASS pr3557`，
  A/B 变为 `0x0009_00ff` / `0x0009_0040`；
- 机制：波形显示两版 vsip/vsie 输入相同（0x200），差异只发生在
  `Candidate1/2/3` 与 vstopi 输出，与 diff 的 asTypeOf/CSRBundle 误用吻合；
  C/D/E 三个对照说明修复没有改变其它候选与“无挂起时 vstopi=0”的行为。

可观察面说明：本版 RTL 里真正触发 VS 中断的是 `vsIRVec`（直接用
`vsip & vsie` 的 bit1/5/9 再做 +1 映射），它不经过 Candidate1/2/3，两版一致；
因此本缺陷的直接表现是 **Smaia 的 `vstopi` CSR 读数（以及 hvictl 注入路径的
优先级比较 `SelectCandidate5`）**，而不是“VS 中断收不到”。本程序据此用
`vstopi` 读数判定。
