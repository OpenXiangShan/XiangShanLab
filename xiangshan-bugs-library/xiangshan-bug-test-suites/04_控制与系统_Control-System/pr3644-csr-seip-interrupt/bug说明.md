# #3644 NewCSR：中断过滤器用 `mip.regOut` 而非 `rdataFields`，来自 PLIC 的 SEIP 无法触发中断

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`e2216eca0e0ca4615994eafcd15445083e968a7f`
  （2024-09-26 20:53 +0800，Xuan Hu，
  “fix(CSR,interrupt): use rdata instead of regOut to produce interrupt (#3644)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3644
- 清单条目（`build/manifest.tsv` 第 97 行 / 序号 96）：
  “出现 Bug 时的 RTL 版本号 `65b2b1ea594f108d91a8c274ce6e8e3f5137ee52`”
- Bug 版本 emu：`emu-65b2b1ea594f108d91a8c274ce6e8e3f5137ee52`
  （291,755,232 B，md5 `d95264e7365fbf247c46aa101ced0e15`）
- 反向对照 emu：`emu-e2216eca0e0ca4615994eafcd15445083e968a7f`
  （291,603,192 B，md5 `e442cec3be6c07983942c1c162622138`）
- 测试程序：`pr3644_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3644_repro.baseline.log`、`pr3644_repro.fixed.log`
- 类别：`csr` / NewCSR / InterruptFilter / `mip.SEIP`（PLIC S context）/
  非委托中断

## 缺陷（来自 diff）

```diff
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRModule.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRModule.scala
-  protected val rdataFields = Wire(bundle)
+  val rdataFields = IO(Output(bundle))
```

```diff
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
-  intrMod.io.in.mip := mip.regOut
+  intrMod.io.in.mip := mip.rdataFields
```

只有两行：把 `CSRModule` 的 `rdataFields` 从内部 `Wire` 提成 `IO(Output)`，
并把中断过滤器的 `mip` 输入从 `mip.regOut` 换成 `mip.rdataFields`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：`regOut.SEIP` 只反映软件通过 `mvip` 写入的位；PLIC S context 的 `platformIRP.SEIP` 只出现在 `rdataFields.SEIP` 里。
- **C2**：已经委托给 S 的 SEI 在两版都能工作：`hsIRVec` 用的是 `hsip = hip | sip`（`InterruptFilter.scala:50`），而 `sip.regOut := mideleg & mip | ...`（`SupervisorLevel.scala:106`）， 其中 `m.mip := mip.rdata`（`NewCSR.scala:606`）——委托路径绕开了这个 bug。 因此测试程序必须令 `mideleg.SEIE=0`，把中断做成 machine-level。
- **C3**：触发条件：`mie.SEIE=1`、`mideleg.SEIE=0`、PLIC 源在 S context 使能且 threshold 放行，然后外部中断到来（`platformIRP.SEIP` 拉高）。

### 原始说明

`mip` 的“读值”和“可写位”在该版本里是两套字段
（`MachineLevel.scala`，bug 版本行号）：

```scala
// 251  mip.SEIP 的可写位：mvien.SEIE=0 时就是 mvip.SEIP 的别名
regOut.SEIP := Mux(!this.mvien.SEIE, this.mvip.SEIP.asUInt, 0.U)
// 252  mip.SEIP 的读值：再 OR 上 PLIC / IMSIC
rdataFields.SEIP := regOut.SEIP || platformIRP.SEIP || aiaToCSR.seip
// 259  MEIP 没有这个问题：regOut 本身就含平台中断
regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip
```

- `regOut.SEIP` 只反映软件通过 `mvip` 写入的位；PLIC S context 的
  `platformIRP.SEIP` 只出现在 `rdataFields.SEIP` 里。
- bug 版本把 `regOut` 喂给 `InterruptFilter`（`NewCSR.scala:303`），
  于是 `mIRVec`（`InterruptFilter.scala:253`）
  `mip & mie & ~mideleg` 里 SEI 恒为 0；`mideleg.SEIE=0` 时也不会走
  S 侧 `hsIRVec` 的 sip 路径，中断根本不会产生。
- 已经委托给 S 的 SEI 在两版都能工作：`hsIRVec` 用的是
  `hsip = hip | sip`（`InterruptFilter.scala:50`），而
  `sip.regOut := mideleg & mip | ...`（`SupervisorLevel.scala:106`），
  其中 `m.mip := mip.rdata`（`NewCSR.scala:606`）——委托路径绕开了这个 bug。
  因此测试程序必须令 `mideleg.SEIE=0`，把中断做成 machine-level。
- 触发条件：`mie.SEIE=1`、`mideleg.SEIE=0`、PLIC 源在 S context 使能且
  threshold 放行，然后外部中断到来（`platformIRP.SEIP` 拉高）。
- 过滤器输出还有 `DelayN(intrVecReg, 5)`（`InterruptFilter.scala:308`），
  所以 SEIP 进入过滤器后要 6 拍 `interruptVec.valid` 才拉高——波形吻合。

## 测试程序

`pr3644_repro.S`：M 模式初始化（mtvec、PMP NAPOT 全放行、`mie.SEIE=1`、
`mideleg=0`、stvec），配置 PLIC source 1（优先级 1、S context 使能、
threshold 0），`mret` 到 S 模式；在 `s_entry` 中写 `0x40070000`
（SimMMIO `AXI4IntrGenerator`）拉高 source 1，然后 1500 次空循环等待。

- bug：中断不会到来 → 打印 `TIMEOUT pr3644` → `ecall`（来自 S，`mcause=9`）
  进入 `m_trap`；
- fix：约 1000 拍后中断到达 → 直接进入 `m_trap`
  （`mcause=0x8000000000000009`）。

`m_trap` 先撤掉中断源，然后记录 6 个值：`mcycle`、`mcause`、`mip`、
`sip`、PLIC pending（`0x3c001000`）、PLIC claim（`0x3c201004`，读完即
complete），逐条打印；最后 `mcause == 0x8000000000000009` 打印
`PASS pr3644`，否则 `BUG pr3644`。

## 复现结果

| 运行 | 程序输出 | 结果 |
|---|---|---|
| bug emu `65b2b1ea` | `TIMEOUT pr3644`，`mcycle=0x82d47ce8979814ff`，`mcause=0x9`，`mip=0x200`，`sip=0x0`，pending=`0x2`，claim=`0x1`，`BUG pr3644` | HIT GOOD TRAP，pc 0x8000030a，instrCnt 4,085 / cycleCnt 15,806 / IPC 0.258446 |
| fix emu `e2216eca` | （无 TIMEOUT）`mcycle=0x82d47ce897981071`，`mcause=0x8000000000000009`，`mip=0x200`，`sip=0x0`，pending=`0x2`，claim=`0x1`，`PASS pr3644` | HIT GOOD TRAP，pc 0x8000030a，instrCnt 2,932 / cycleCnt 14,686 / IPC 0.199646 |

- 两版本跑的是同一个 `pr3644_repro.bin`，唯一差别是中断是否产生。
- bug 版本的 `mip` 读回 `0x200`（SEIP），PLIC pending=`0x2`、claim=`0x1`：
  中断源确实已经挂在 S context 上、软件也“看得到” SEIP，但 `mcause=9`
  是 S 模式 `ecall` 而不是外部中断——即“看得到、触发不了”。
- fix 版本 `mcause=0x8000000000000009`（bit63=1，cause 9），程序走 PASS 分支。

## 波形证据

两版各跑 `--dump-wave -b 8950 -e 10050`（窗口 1101 拍；
fix VCD 370,418,022 B，bug VCD 371,864,113 B，分析后已删除）。
监视 scope：

```
TOP.SimTop.l_soc.core_with_l2.core.backend.inner_intExuBlock.exus_7.csr.csrMod
  .mip.{regOut_SEIP, rdataFields_SEIP, platformIRP_SEIP}
  .intrMod.{io_in_mip_SEIP, io_in_privState_PRVM,
            io_out_interruptVec_valid, io_out_interruptVec_bits}
```

关键拍（两版同一程序、同一窗口）：

| 拍 | 版本 | `mip.platformIRP_SEIP` | `intrMod.io.in.mip.SEIP` | `intrVec.valid` | privState |
|---|---|---|---|---|---|
| 9602 | fix | **1** | **1** | 0 | S (01) |
| 9608 | fix | 1 | 1 | **1**（bit9） | S (01) |
| 9613 | fix | 1 | 1 | 1 | **M (11)** |
| 9765 | fix | 0 | 0 | 0 | M |
| 9602 | bug | **1** | **0** | 0 | S (01) |
| 9608 | bug | 1 | 0 | 0 | S (01) |
| 9613 | bug | 1 | 0 | 0 | S (01) |
| 9765 | bug | 0 | 0 | 0 | S (01) |

- PLIC 的 S context 输出 `platformIRP.SEIP` 在两版都在第 9602 拍拉高；
- fix 版同一拍 `intrMod.io.in.mip.SEIP` 随之为 1，6 拍后
  `interruptVec.valid=1` 且 bit9（SEI）置位，再 5 拍 privilege 由 S 变 M
  （陷入 `mtvec`）；9765 拍中断处理程序撤掉中断源后回落；
- bug 版整个窗口内 `intrMod.io.in.mip.SEIP` 恒为 0，`interruptVec.valid`
  恒为 0，privState 恒为 S——中断从未进入过滤器。
- 网线别名是 diff 的直接硬件证据：bug 版 VCD 中 `intrMod.io.in.mip.SEIP`
  与 `mip.regOut_SEIP` 是同一根网线（net id `I&;`），而 `mip.rdataFields_SEIP`
  不存在于该网表中；fix 版中 `intrMod.io.in.mip.SEIP` 与
  `mip.rdataFields_SEIP` 是同一根网线（net id `B^j`），而
  `mip.regOut_SEIP` 是另一根网线（`>z<`），且全程为 0。

## 结论

**`reproduced`**。

- 正向：bug 版本 emu 在 `-C 30000` 下确定性地打印
  `TIMEOUT pr3644` + `BUG pr3644` 并以 HIT GOOD TRAP 正常结束（不是超时）；
  `mcause=0x9` 说明进入 `m_trap` 的是 `ecall` 而不是中断，
  而 PLIC pending/claim 和 `mip=0x200` 证明中断源一直在。
- 反向：同一个 bin 在含修复的 emu（`e2216eca`）上直接收到
  `mcause=0x8000000000000009`，打印 `PASS pr3644`，HIT GOOD TRAP。
- 波形把 diff 的两行改动逐一对应到硬件网线：过滤器输入从 `regOut`
  （恒 0）换成 `rdataFields`（随 PLIC 拉高）。

## 备注

- 版本链：bug 版本 `65b2b1ea` 同时是清单序号 97（#3647）的 fix emu；
  反向 emu `e2216eca` 同时是清单序号 89（#3634）的 bug 版本，均为正常复用。
- `mcycle` 读值的高 32 位在两版都恒为 `0x82d47ce8`，是该 RTL 版本 CSR
  读路径的既有问题，与 #3644 无关；低 32 位两版相差 `0x48E`=1166 拍，
  与两次运行结束拍数差 15,806−14,686=1120 拍基本一致，可作旁证。
- 程序故意运行在 S 模式且 `mideleg=0`：若把 SEI 委托给 S，`sip` 路径在两版
  都正确，无法暴露这个 bug（见“机制”）。
- SimTop 把 IMSIC 的 `msiInfo` 接 0，本环境 SEIP 的唯一来源是 PLIC S context。
- 探针程序只在 `/tmp/pr3644/`，不归档；波形分析后 VCD 已删除。
