# #3496 NewCSR/H 扩展：hvictl.VTI 注入的虚拟中断被算进 vstopi，却没有任何路径让它投递——VS 里的客户机永远等不到这个中断

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9205730d4e`（2024-09-04 18:16，
  “fix(csr): add support virtual interrupt for hvictl csr injection”）。
  PR #3496 合并时对应的 merge commit 是
  `c8581ad66ee1f8d5533418ab4132e1053a841c2f`（2024-09-05），它只做了一件事：
  **bump difftest 子模块**（`c66788be32` → `8aff29bc32`），把
  `virtualInterruptIsHvictlInject` 带给参考模型；RTL 本体就是 `9205730d4e`。
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3496
  （PR 的 base 是 `0e43419882`=#3494，head `609016537a`；diff 里还包含
  `InterruptNO.getHS → getLocal` 的断言修正，但那部分在合入主线前已经
  作为 `37e0d55e`“fix(csr): fix assert condition when interrupt entry VS
  event”单独落地了）
- 清单条目（`index.tsv` 第 48 行 / 序号 48）：
  “出现 Bug 时的 RTL 版本号 `37e0d55e65a10cc9f9095de41a6ccf93da4b520b`”
- Bug 版本 emu：`emu-37e0d55e65a10cc9f9095de41a6ccf93da4b520b`
  （RTL `37e0d55e`，**就是 `9205730d4e` 的直接父提交**：
  `git log --oneline 37e0d55e65..9205730d4e` 只有 1 个提交）
- 修复版本 emu：`emu-69652e6ed74d9f8f7b958f6bc393f8af79f3bae9`
  （RTL `69652e6e`，修复提交后第 7 个提交；中间 6 个提交见“修复提交与
  所用 emu”一节，均不触碰本缺陷路径。修复提交本身没有编 emu）
- 测试程序：`pr3496_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3496_repro.baseline.log`（改前）、`pr3496_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`NewCSR` / H 扩展（hypervisor 虚拟中断）/
  `hvictl.VTI` 注入 / 中断投递
  （**架构可见**：注射给 VS 的虚拟中断应当进入 `vstvec`、`vscause` =
  `{Interrupt=1, code=hvictl.IID}`；改前这个中断根本不会发生）

## 修复提交与所用 emu

`InterruptFilter.scala`（37e0d55e）里关于 VS 级中断的五条候选路径：

```scala
val Candidate1: Bool = vsipFields.VSEIP && vsieFields.VSEIE && hstatus.VGEIN =/= 0 && vstopei =/= 0
val Candidate2: Bool = vsipFields.VSEIP && vsieFields.VSEIE && hstatus.VGEIN === 0 && hvictl.IID === 9 && hvictl.IPRIO =/= 0
val Candidate3: Bool = vsipFields.VSEIP && vsieFields.VSEIE && !Candidate1 && !Candidate2
val Candidate4: Bool = hvictl.VTI === 0 && (vsie & vsip & "hfffffffffffffdff").orR
val Candidate5: Bool = hvictl.VTI === 1 && hvictl.IID =/= 9
```

Candidate1..5 被折算成 `vstopi.IID/IPRIO`（AIA 的虚拟 topi CSR），但
**真正让中断投递的只有 `normalIntrVec`**：

```scala
val mIRVec        = ... mip & mie & ~mideleg ...
val hsIRVec       = ... hsip & hsie & ~hideleg ...
val vsIRVec       = ... vsip & vsie ...
val normalIntrVec = mIRVec | hsIRVec | vsMapHostIRVec | debugInterupt
val intrVec       = ... normalIntrVec ...
io.out.interruptVec.valid := delayedIntrVec.orR     // ← 改前
```

`vsIRVec = vsip & vsie` 对应的是 Candidate4（VTI=0 的普通虚拟中断）；
`Candidate5`（VTI=1 时由 `hvictl.IID` 注入）只影响了 `vstopi` 这个
只读观测口，**没有任何一项进入 `normalIntrVec`**。于是当 hypervisor 按
AIA 规范用 `hvictl.VTI=1` + `hvictl.IID` 注入虚拟中断、且 `vsip/vsie`
里没有别的挂起中断时，`interruptVec.valid` 恒为 0，CPU 永远不陷入。

修复（9205730d4e）：

```diff
+  val vsIRModeCond = privState.isModeVS && vsstatusSIE || privState < PrivState.ModeVS
+  val SelectCandidate5 = Candidate123LowCandidate45 && Candidate5
+  val viIsHvictlInjectReg = RegInit(false.B)
+  viIsHvictlInjectReg := vsIRModeCond && SelectCandidate5
   val delayedIntrVec = DelayN(intrVecReg, 5)
+  val delayedVIIsHvictlInjectReg = DelayN(viIsHvictlInjectReg, 5)
-  io.out.interruptVec.valid := delayedIntrVec.orR
+  io.out.interruptVec.valid := delayedIntrVec.orR || delayedVIIsHvictlInjectReg
   io.out.nmi := delayedNMI
+  io.out.virtualInterruptIsHvictlInject := delayedVIIsHvictlInjectReg & !delayedNMI
```

配套改动：

- `TrapHandleModule.scala`：
  `vsHasIR = (vsIRVec.orR || hasIR && virtualInterruptIsHvictlInject) & !hasNMI`
  ——注入中断时 `intrVec` 是 0，没有这个或项就落不到 VS；
- `TrapEntryVSEvent.scala`：
  `out.vscause.bits.ExceptionCode := Mux(virtualInterruptIsHvictlInject, hvictlIID, highPrioTrapNO)`，
  并且注入时跳过“VS only handles VSEI/VSTI/VSSI/local”的断言；
- `NewCSR.scala`：`virtualInterruptIsHvictlInject` 用
  `RegEnable(..., intrMod.io.out.interruptVec.valid)` 锁存后送给
  TrapHandle/TrapEntry，同时写进 difftest 的 arch event（对应 difftest bump）；
- `InterruptFilterIO` 增加 `virtualInterruptIsHvictlInject` 输出。

**修复版本 emu 的选择**：`37e0d55e` 到 `69652e6e` 之间共 7 个提交：

| 提交 | 内容 | 与本缺陷 |
|---|---|---|
| `9205730d4e` | 本 PR 的 RTL 修复 | — |
| `c8581ad66e` | difftest 子模块 bump（同 PR） | 只影响 difftest 模式 |
| `abc4432b39` | PTWCache SRAM 拆分（#3503） | 无关 |
| `a9becb0d13` | 只读 csrr 流水化 | 只改 CSR 读延迟 |
| `253db1a4cf` | rename 阶段不 block_backward csrr | 同上 |
| `14d856d964` | LCOFIP 不再随 hpmevent.OF 更新 | AIA 局部中断，与 Candidate5 无关 |
| `60b1c0814f` | vsip.LocalIP 别名条件的 typo | AIA 局部中断，同上 |
| `69652e6ed7` | XSNoCTop noc_clock（#3516） | 无关 |

`git diff 37e0d55e65 69652e6ed7 -- src/main/scala/xiangshan/backend/fu/NewCSR/`
里除本 PR 的 5 个文件外，只有 `MachineLevel.scala`（3 行）和
`VirtualSupervisorLevel.scala`（10 行），即上面两个 AIA 局部中断提交；
`InterruptFilter.scala` 的全部改动就是上面那段 diff，没有第三方改动混入
`Candidate5` / `vsIRVec` 路径。

`hvictl` 字段布局（`HypervisorLevel.scala`，`HIIDWidth = 12`）：

```
VTI = bit30；IID = bits[27:16]；DPR = bit9；IPRIOM = bit8；IPRIO = bits[7:0]
```

## 缺陷

- hypervisor（HS 模式）写 `hvictl = VTI=1 | IID=5`（IID=5 即 VSTI，≠9，
  正好走 Candidate5；VSEIP 相关的 Candidate1..3 全不成立）；
- 进入 VS 模式后置 `vsstatus.SIE=1`：此时
  `vsIRModeCond = VS && vsstatusSIE = 1`，`SelectCandidate5 = 1`，
  改后 `interruptVec.valid` 被拉高；改前它仍然等于 `delayedIntrVec.orR=0`；
- 改前：VS 客户机永远等不到注入的虚拟中断（本程序超时，打印 `NO_TRAP`）；
- 改后：下一次指令边界就陷入 `vstvec`，`vscause = {Interrupt=1, code=5}`，
  `sepc` 指着等待循环的第一条指令，`vstval=0`。

注意 `vsIRModeCond` 还包含 `privState < PrivState.ModeVS`（U 模式），
但那不是本程序走的路径：本程序在 VS 模式、靠 `vsstatus.SIE` 打开门控，
这也正好用作“SIE=0 时不注入”的对照（相位 A）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：M 模式启动：需要先配 PMP —— S/VS 模式的访存/取指在没有匹配 PMP 条目时 按规范被拒绝（本 RTL 的 `pmp_match_res`：`passThrough = mode > 1`， S 模式且无匹配条目时默认 r=w=x=0）。程序设置入口 0 为 TOR、 `pmpaddr0 = 0x3FFFFFFFFFFF`（覆盖全部物理地址）、`pmpcfg0 = 0x0F`（RWX）；
- **C2**：`mstatus.MPP=S`，`mret` 进 HS；HS 里写 `hvictl = 0x40050000` （VTI=1、IID=5），`hstatus.SPV=1`、`sstatus.SPP=1`、`sstatus.SIE=0`， `sret` 进 VS；
- **C3**：VS 里写 `vstvec`；先以 `vsstatus.SIE=0` 空转（不应陷入），再 `csrsi sstatus,2` 置 SIE=1，等注入中断；

### 原始说明

- M 模式启动：需要先配 PMP —— S/VS 模式的访存/取指在没有匹配 PMP 条目时
  按规范被拒绝（本 RTL 的 `pmp_match_res`：`passThrough = mode > 1`，
  S 模式且无匹配条目时默认 r=w=x=0）。程序设置入口 0 为 TOR、
  `pmpaddr0 = 0x3FFFFFFFFFFF`（覆盖全部物理地址）、`pmpcfg0 = 0x0F`（RWX）；
- `mstatus.MPP=S`，`mret` 进 HS；HS 里写 `hvictl = 0x40050000`
  （VTI=1、IID=5），`hstatus.SPV=1`、`sstatus.SPP=1`、`sstatus.SIE=0`，
  `sret` 进 VS；
- VS 里写 `vstvec`；先以 `vsstatus.SIE=0` 空转（不应陷入），再
  `csrsi sstatus,2` 置 SIE=1，等注入中断；
- 全程 `vsip/vsie = 0`，Candidate1..4 都不成立，只有 Candidate5 可能
  让中断发生——所以改后一旦陷入，cause 一定来自 `hvictl.IID`。

## 测试程序

`pr3496_repro.S` 流程：

1. M 模式：打印 `IN_M`，配 PMP；`mstatus.MPP=S`、`mepc=hs_entry`、`mret`；
2. HS 模式：打印 `IN_HS`，写 `hvictl=0x40050000`、读回打印
   （`HVICTL 0x0000000040050000`）；读 `hstatus` 打印；置
   `hstatus.SPV=1`、`sstatus.SPP=1`、清 `sstatus.SIE`，`sepc=vs_entry`，
   `sret`；
3. VS 模式：打印 `IN_VS`、读 `sstatus`（即 vsstatus）、`scause`（vscause）；
   写 `vstvec=vs_handler` 并读回打印（`STVEC 0x80000164`）；
   - **相位 A**（`s11=0`，`vsstatus.SIE=0`）：空转 2000 次，打印
     `PHASE_A_DONE`；若此时陷入，handler 会因 `PHASE 0` 判 BAD；
   - **相位 B**（`s11=1`）：`csrsi sstatus,2` 后空转 2000 次；
     若 2000 次内没陷入，打印 `NO_TRAP` + `BUG pr3496`；
4. `vs_handler`（vstvec，运行在 VS）：打印 `VS_TRAP`、`SCAUSE`、`SEPC`、
   `STVAL`、`PHASE`；检查 `PHASE==1` 且 `SCAUSE==0x8000000000000005`
   → `PASS pr3496`，否则 `BUG pr3496`；`halt`。

关键编码（`pr3496_repro.disasm.txt`）：

```
80000072: 60929073   csrw  hvictl,t0        # 0x40050000
800000c4: 10200073   sret
8000013c: 10016073   csrsi sstatus,2        # 相位 B：开 vsstatus.SIE
80000140: 7d000d13   li    s10,2000          # ← 改后 sepc 就停在这里
```

## 复现结果

同一份 bin（`pr3496_repro.bin`）、同样参数 `--no-diff -C 300000`；
两侧引导读数一致：`HVICTL 0x0000000040050000`、`HSTATUS 0x0000000200000000`、
`SSTATUS 0x0000000200000000`、`SCAUSE 0x0000000000000000`、
`STVEC 0x0000000080000164`。

| 组 | 改前 emu（`37e0d55e`） | 改后 emu（`69652e6e`） |
|---|---|---|
| 相位 A（`vsstatus.SIE=0`） | `PHASE_A_DONE`，未陷入 | `PHASE_A_DONE`，未陷入（一致） |
| 相位 B（`vsstatus.SIE=1`） | **`NO_TRAP`**（2000 次空转结束，注入中断从未发生） | **`VS_TRAP`**：`SCAUSE 0x8000000000000005`、`SEPC 0x0000000080000140`、`STVAL 0x0`、`PHASE 1` |
| 汇总 | `BUG pr3496` | `PASS pr3496` |

两版都正常结束：`HIT GOOD TRAP at pc = 0x8000033a`。改前
`instrCnt 9,273 / cycleCnt 19,908`，改后 `5,886 / 21,092`。

稳定性：改前 emu 连跑 3 次全部 `NO_TRAP` / `BUG pr3496`；改后 emu
连跑 3 次全部 `SCAUSE 0x8000000000000005` / `SEPC 0x80000140` /
`PASS pr3496`。

要点：

- 改后 `sepc = 0x80000140` 正好是 `csrsi sstatus,2`（`0x8000013c`）的
  下一条指令，即“SIE 一开、中断立刻在下一个指令边沿生效”，说明注入
  中断确实是 `vsstatus.SIE` 门控下、由 `hvictl` 驱动产生的；
- `vscause` 的 ExceptionCode 是 `hvictl.IID`=5（VSTI），而不是任何
  `vsip/vsie` 位对应值——**全程 `vsip/vsie=0`**，Candidate1..4 都不成立；
- 相位 A 两版都不陷入，说明门控行为两版一致，差异只出现在
  “VTI 注入被当作真实中断投递”这一步。

## 波形证据

本 PR 的证据是程序侧读数：同一份 bin 上改前相位 B 等满 2000 次仍
`NO_TRAP`；改后同一相位立刻进入 `vstvec`，`vscause=0x8000000000000005`、
`sepc=0x80000140`、`vstval=0`，且 `vsip/vsie` 全程为 0。未保留 VCD。

## 结论

**`reproduced`**：

- 改前 emu `37e0d55e` 就是修复提交 `9205730d4e` 的直接父提交；同一份
  bin 上 HS 写 `hvictl.VTI=1/IID=5`、VS 置 `vsstatus.SIE=1` 后，
  **注入的虚拟中断从不投递**（2000 次空转超时，`NO_TRAP`，`BUG pr3496`）；
- 改后 emu `69652e6e` 只比修复提交多 6 个与 Candidate5/vsIRVec 无关的
  提交，同一份 bin 在相位 B 立即陷入 `vstvec`，`vscause = {Interrupt,
  hvictl.IID}`，`PASS pr3496`；
- 相位 A（SIE=0）两版一致、`vsip/vsie` 全程为 0，差异恰好对应
  `io.out.interruptVec.valid := delayedIntrVec.orR || delayedVIIsHvictlInjectReg`
  这一行与 `TrapHandleModule/TrapEntryVSEvent` 的配套改动。

## 备注

- **这不是“算错一个值”，而是“整条路径没接上”**：改前 `hvictl` 注入
  的 IID/IPRIO 其实已经被算进只读的 `vstopi`（软件 `csrr vstopi` 能看到），
  但中断请求位 `interruptVec.valid` 只看 `normalIntrVec`，所以 CPU 不会
  陷入。测试如果是“读 vstopi”而非“等中断”，两版都看不出差别；
- **为什么 IID 取 5**：Candidate5 用 `IID != 9` 排除 VSEIP 那条路径；
  IID=5 是 VSTI，标准 `InterruptNO.getVS` 成员，改后 `vscause` 直接可读；
- **为什么必须真进 VS 模式**：`viIsHvictlInjectReg` 受
  `vsIRModeCond = (VS && vsstatusSIE) || U模式` 门控；在 HS/M 模式里
  写 hvictl 不会产生任何中断。本程序用 `mret`（M→HS）+ `hstatus.SPV=1`
  的 `sret`（HS→VS）走完整特权链；
- **PMP 是隐藏前提**：M 模式下不配 PMP 也能跑，但一进 S/VS 模式，
  “无匹配 PMP 条目则 S/U 访问失败”会让取指/打印立刻出异常。程序在
  M 模式里预先设好 TOR 全覆盖条目；
- **本程序不使用 `vsip/vsie`**：如果测试里顺手置了 `vsip`，Candidate4
  （VTI=0）或 Candidate1..3（VSEIP）路径可能在两版都产生中断，就区分
  不出这个缺陷了；
- **超时长度**：相位 A/B 各 2000 次空转。改后实测中断在
  `csrsi sstatus,2` 的下一条指令就生效（`sepc=0x80000140`），2000 次
  余量极大；改前同样 2000 次稳定不陷入；
