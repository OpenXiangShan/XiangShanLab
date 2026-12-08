# #3434 NewCSR: menvcfg.STCE=0 时 henvcfg.STCE 不是只读零，普通读/写都会“生效”

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`8dd837d83ad8bbf105093aabde7a0073fa694dfe`（2024-09-02 11:48:36，
  “NewCSR: when STCE in menvcfg is zero, STCE in henvcfg is read-only zero”，
  PR #3434；该提交信息本身没有带 `(#3434)` 后缀）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3434
- 改动：1 个文件，+1/−1
  - `src/main/scala/xiangshan/backend/fu/NewCSR/HypervisorLevel.scala`
    （`henvcfg` 模块的 `regOut.STCE` 屏蔽条件）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-8966a895c9652ae49e4a40de98391f8647322290`
  （RTL `8966a895`，manifest 序号 31；它是修复提交的**直接父提交**，
  `git log -1 --format=%P 8dd837d8` = `8966a895c9…`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-753d2ed8eaacc6da6126bdb726209b5c0ca2c0e1`
  （RTL `753d2ed8`，修复提交之后**最早可用**的 emu，距修复 2 个提交，
  见“备注”的扰动分析）
- 测试程序：`pr3434_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3434_repro.baseline.log`（改前）、`pr3434_repro.fixed.log`（改后；
  保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`csr` / `hypervisor`（NewCSR，Sstc 的 STCE 权限位）

## 缺陷（来自 diff）

`henvcfg` 的读数据（`regOut`）在改前只在“非 M 模式访问 stimecmp”这一条窄路径
上把 STCE 清 0：

```scala
// 改前 8966a895
val henvcfg = Module(new CSRModule("Henvcfg", new HEnvCfg) with HasHypervisorEnvBundle {
  when (!menvcfg.STCE.asBool && !privState.isModeM && accessStimecmp) {
    regOut.STCE := 0.U
  }
}).setAddr(CSRs.henvcfg)

// 改后 8dd837d8
  when (!menvcfg.STCE.asBool) {
    regOut.STCE := 0.U
  }
```

`accessStimecmp` 的定义（`NewCSR.scala`）：

```scala
m.accessStimecmp := (ren || wen) && (addr === CSRs.stimecmp.U || addr === CSRs.vstimecmp.U)
```

也就是说，只有“当前 CSR 访问的地址是 stimecmp/vstimecmp”时才为真。普通读写
`henvcfg` 本身（addr=0x60a）时 `accessStimecmp=0`，改前的屏蔽条件整体不成立，
`regOut.STCE` 直接等于寄存器里真实存的值。

而本 RTL 打开了 Sstc：

```scala
// CSRConfig.scala
final val EXT_SSTC = true
// HypervisorLevel.scala / MachineLevel.scala
if (CSRConfig.EXT_SSTC) { this.STCE.setRW().withReset(1.U) }
```

所以 `menvcfg.STCE` 和 `henvcfg.STCE` 都是 RW、复位值 **1**。特权规范要求：
menvcfg.STCE=0 时 henvcfg.STCE 是**只读零**（读必须得 0，写不生效，且与访问
模式无关）。改前的实际行为：

- M 或 S 模式普通 `csrr henvcfg`，只要之前没清过 henvcfg 寄存器，读回 bit63=1；
- M 模式把 menvcfg.STCE 清 0 之后，S 模式仍能读到 henvcfg.STCE=1；
- S 模式 `csrw henvcfg` 写 bit63=1 也真正写进了寄存器，再读回仍是 1。

固定后只要 menvcfg.STCE=0，任何模式、任何 CSR 访问下读 henvcfg.STCE 都是 0
（注意改后也去掉了 `!isModeM`，M 模式读同样被屏蔽）。

至于“关掉 STCE 后是否就能走 stimecmp 这条路”：不能。`CSRPermitModule` 的
`rwStimecmp_EX_II` 直接看 menvcfg.STCE：

```scala
private val rwStimecmp_EX_II = csrAccess &&
  (((privState.isModeHS && !mcounterenTM || !privState.isModeM && !menvcfgSTCE) && addr === CSRs.vstimecmp.U) ||
   (((privState.isModeHS || privState.isModeVS) && !mcounterenTM || !privState.isModeM && !menvcfgSTCE) && addr === CSRs.stimecmp.U))
```

menvcfg.STCE=0 时 S 模式访问 stimecmp 一律 EX_II，与 henvcfg.STCE 寄存器值
无关。本程序把这条也测了（见 case5），两版都触发 mcause=2，说明 #3434 的
可观测面就是 henvcfg 的读值（和“写是否生效”），不是 stimecmp 可用性。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：M 模式写 `menvcfg`（0x30a）把 bit63（STCE）清 0；
- **C2**：不涉及任何 trap：S 模式访问 henvcfg 的合法性由 `mstateen0.ENVCFG` 控制， 其复位值为 1（`StateEnBundle.scala:18`），本程序未改动它。

### 原始说明

- M 模式写 `menvcfg`（0x30a）把 bit63（STCE）清 0；
- 之后任意模式用 `csrr henvcfg`（0x60a）读回 bit63——改前为 1（寄存器复位值），
  改后为 0；
- 或者 S 模式先 `csrw henvcfg` 写 bit63=1，再读回——改前为 1（写生效），
  改后仍为 0；
- 不涉及任何 trap：S 模式访问 henvcfg 的合法性由 `mstateen0.ENVCFG` 控制，
  其复位值为 1（`StateEnBundle.scala:18`），本程序未改动它。

## 测试程序

`pr3434_repro.S`（M 模式启动；`mtvec=trap_m`；pmp 全开；两个 S 模式阶段）：

| case | 地址 | 动作 | 规范期望 | 用途 |
|------|------|------|----------|------|
| 0 | `0x8000004a` | S 模式读 henvcfg（menvcfg.STCE=1 复位值） | bit63=1 | 对照：读通路正常 |
| 1 | `0x8000006c` | M 模式读 henvcfg（menvcfg.STCE 已清 0） | bit63=0 | **触发** |
| 2 | `0x8000008c` | S 模式读 henvcfg（menvcfg.STCE=0） | bit63=0 | **触发** |
| 3 | `0x80000090/94` | S 模式先写 henvcfg.STCE=0，读回 | 0 | 对照（把寄存器清 0） |
| 4 | `0x8000009e/a2` | S 模式再写 henvcfg.STCE=1，读回 | bit63=0 | **触发**（写应不生效） |
| 5 | `0x800000b0` | S 模式读 stimecmp（0x14d） | EX_II（mcause=2） | 对照：stimecmp 仍被拒 |

流程：阶段 A 在 menvcfg.STCE=1（复位值）下进 S 模式读 henvcfg（case0），
`ecall` 回 M；M 模式清 menvcfg.STCE 并读 menvcfg/henvcfg（case1）；再进 S 模式
依次做 case2–case5，最后 `ecall` 回 M 打印 9 个观测值并判定。case3 先写 0
再读、case4 再写 1 后读，因此改前 case4 读到的 1 只能来自这次写（而不是
复位残留）。所有观测值都等于上表规范期望时打印 `PASS pr3434`，否则
`BUG pr3434`。stimecmp 的 EX_II 由 `trap_m` 捕获（校验 mepc 必须是那条 csrr，
mcause=2），记录后回到 `s_resume` 继续，不会把无关异常误判成 case5。

## 复现结果

| 项目 | 改前 (8966a895) | 改后 (753d2ed8) |
|------|-----------------|-----------------|
| case0 henvcfg(S, STCE=1) | `0x8000000000000000` | `0x8000000000000000` |
| case1 henvcfg(M, STCE=0) | **`0x8000000000000000`** | `0x0000000000000000` |
| case2 henvcfg(S, STCE=0) | **`0x8000000000000000`** | `0x0000000000000000` |
| case3 henvcfg(S, 写 0 后读) | `0` | `0` |
| case4 henvcfg(S, 写 1 后读) | **`0x8000000000000000`** | `0x0000000000000000` |
| case5 stimecmp trap / mcause | 0 / 2（被拒） | 0 / 2（被拒） |
| menvcfg 复位 / 清后 | `0x8000…` / `0` | `0x8000…` / `0` |
| 程序判定 | **`BUG pr3434`** | `PASS pr3434` |
| 结束状态 | HIT GOOD TRAP @ 0x800003ee | HIT GOOD TRAP @ 0x800003ee |
| instrCnt / cycleCnt / IPC | 2,230 / 21,285 / 0.104769 | 2,243 / 21,324 / 0.105187 |
| 重复 2 次 | 2/2 完全相同 | 2/2 完全相同 |

改前在 menvcfg.STCE=0 后从 M/S 模式读 henvcfg 都得到 bit63=1；S 模式先写 0
读回 0、再写 1 读回 1，说明写确实作用于寄存器（这个 1 不是复位残留）。
改后四路全部为 0。case0 和 case3 两版一致，说明 henvcfg 读写通路本身没有
问题，差异只来自 menvcfg.STCE 的屏蔽条件。case5 两版都拒绝 stimecmp，
说明该缺陷不会真的打开 stimecmp。

instrCnt 差 13 条来自末尾判定/打印路径不同：改前在 case1 检查处就跳去 `bug`，
跳过了后面 5 项检查；改后把 9 项检查全部走完再打印，且 `PASS pr3434` 比
`BUG pr3434` 多 1 个字符。这些指令都在全部观测点之后执行，与判定无关。

## 波形证据

本目录没有抓 VCD，理由：

- 这是**架构可见**的差异——同一个 bin 在改前打印 BUG、改后打印 PASS，寄存器
  读值直接不同，不需要靠波形证明“路径被走过”；
- 修复版 emu 距修复提交 2 个提交（`499d276` Zimop 解码、`753d2ed8`
  LDU/HYU 低耦合重构），都不碰 NewCSR/CSR 文件；本程序除取指和末尾 UART 外
  只执行 CSR 指令，不执行 mop、也不执行 HLV/HSV 或任何 load/store，
  两条扰动提交在程序里没有可执行的代码路径；
- 程序内部自带对照：menvcfg.STCE=1 时同一读指令（case0）两版都返回 1，
  清 0 后同一读指令（case2）改前 1、改后 0，差异与 menvcfg.STCE 严格同步。

## 结论

`reproduced`。缺陷真实存在且架构可见：menvcfg.STCE=0 时，改前 henvcfg.STCE
没有按只读零屏蔽——普通读返回寄存器里的 1，S 模式写 1 也真正生效；改后同一
bin 在 M/S 模式的四路读值全部为 0。两版都 HIT GOOD TRAP、重复 2 次结果完全
一致；case0/case3 对照和 stimecmp 陷阱对照排除了读写通路与异常路径的替代
解释。

## 备注（测试设计上的诚实说明）

- **emu 选择**：manifest 序号 31 的 `8966a895` 是修复提交的直接父提交，
  缺陷版就是它；修复提交 `8dd837d8` 本身没有 emu，改后用修复之后最早的可用
  emu `753d2ed8`（manifest 外的额外构建），中间隔 2 个提交：`499d276`
  （DecodeUnit/Instructions 加 Zimop）和 `753d2ed8`（LoadUnit/HybridUnit
  重构）。两者都不修改 `backend/fu/NewCSR`，本程序也不执行它们涉及的指令。
  未使用 2024-07 的 July emu。
- **修复提交与 PR 的对应**：本地仓库里 `8dd837d8` 的提交信息没有 `(#3434)`，
  但标题与 `bugs_from_pr.xlsx` 序号 31 的标题逐字一致，且它的直接父提交正是
  manifest 序号 31 给出的 bug RTL `8966a895`（`git log -1 --format=%P`），
  三者互相印证。
- **复位值是 1，不是 0**：`EXT_SSTC=true` 让 MenvCfg/HEnvCfg 的 STCE 变成 RW
  且复位 1。所以触发程序必须先在 M 模式清 menvcfg.STCE；若只测复位状态，
  两版都会读到 1。程序里的 case0 正是用复位状态做对照。
- **M 模式读也纳入了判定**：改后把 `!privState.isModeM` 从条件里去掉了，
  因此 menvcfg.STCE=0 时 M 模式读 henvcfg 也被屏蔽为 0（改前为 1）。
  规范说“henvcfg.STCE 是只读零”没有模式限定，所以本程序把 case1 也按
  规范值要求 0；这是修复 diff 的直接结果，不是额外的行为猜测。
- **stimecmp 对照的判定**：case5 期望陷入 mcause=2；如果哪天 RTL 改成不陷入，
  程序会打印 BUG（s4=1）。trap_m 用 mepc 与 `s_stimecmp` 比较，只接受这条
  指令的 EX_II，S 模式其它 CSR 若意外陷入会走 `bad` 分支，不会被误当成
  case5 通过。
- **日志**：两个 emu 构建的 `[PERF ]` 打印顺序不同，文本不能逐字节比较；
  本文数值均按 `名字, 数值` 提取。日志已去掉 ANSI 颜色转义。
- **没有波形**：见上一节；如需补充，可在 `csrr henvcfg` 前后抓
  `TOP.SimTop.l_soc.core_with_l2.core.backend.ctrlBlock.csr.henvcfg.regOut_STCE`
  一类的网络（具体名字取决于 Verilator 合并结果），用 `-b/-e` 截取
  case2/case4 所在周期。
- **复跑方法**：见 `复现说明.md`。
