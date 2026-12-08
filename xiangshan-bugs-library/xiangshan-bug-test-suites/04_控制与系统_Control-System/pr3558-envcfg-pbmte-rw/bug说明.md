# #3558 menvcfg/henvcfg 的 PBMTE 被硬连成只读 1，复位值也不对

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`39db506b0cd4cd68def8cc1ae1c5937f91ded85d`（2024-09-13 14:02:07 +0800，
  “fix(Svpbmt): let PBMTEs in [mh]envcfg be RW and have reset value 0 (#3558)”，
  Xuan Hu；3 文件 +4/−6）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3558
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-903ff891b56ad2e3c215299cda19daa09f4111ca`
  （RTL `903ff891`，`bugs_from_pr` 序号 71；`git log -1 --format='%P' 39db506b`
  确认它是修复提交的直接父提交）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-21a17f353bc04fbaa4540810d02b930bde3b65f5`
  （RTL `21a17f35`；`git rev-list --count 39db506b..21a17f35` = 2，中间只有
  `468d6533 feat(IMSIC): change tl source width to 4 (#3529)` 和
  `21a17f35 feat(PMA): increase memory size to 8TB (#3562)`，都不涉及
  envcfg/PBMTE；本程序只访问 0x80200000 内存和 CSR，不受 PMA 容量变化影响）
- 测试程序：`pr3558_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3558_repro.baseline.log`（FAIL）、`pr3558_repro.fixed.log`（PASS）
- 类别：`csr/svpbmt`（`backend/fu/NewCSR/MachineLevel.scala`、`HypervisorLevel.scala`
  的字段定义 + `NewCSR.scala` 的 TLB 连线）

## 缺陷（来自 diff）

`EnvCfg` 基类里 PBMTE 本来是“RO + 复位 0”，由子类按需覆盖
（`CSRBundles.scala:45-48`）：

```scala
abstract class EnvCfg extends CSRBundle {
  val STCE  = RO(63).withReset(0.U)
  val PBMTE = RO(62).withReset(0.U) // Svpbmt Enable
  ...
}
```

但 `MEnvCfg`/`HEnvCfg` 把它重新声明成只读 1：

```scala
// MachineLevel.scala:625（改前，MEnvCfg）；HypervisorLevel.scala:342（改前，HEnvCfg）
// Always enable PBMT
this.PBMTE.setRO().withReset(1.U)
```

于是：

1. menvcfg（0x30A）、henvcfg（0x60A）的 bit62 复位后读到 1；
2. 对 bit62 的写被 RO 掩掉，软件无法关闭 Svpbmt；
3. `HypervisorLevel.scala:68-69` 的门控

   ```scala
   when (!menvcfg.PBMTE) { regOut.PBMTE := 0.U }
   ```

   本意是 menvcfg.PBMTE=0 时 henvcfg.PBMTE 强制为 0，但 menvcfg.PBMTE
   恒 1，这条门控永远不生效。

修复把两处都改成 `setRW().withReset(0.U)`（MachineLevel.scala:624、
HypervisorLevel.scala:341），并把

```scala
// NewCSR.scala:1163-1164（改前）
io.tlb.mPBMTE := menvcfg.regOut.PBMTE.asBool
io.tlb.hPBMTE := henvcfg.regOut.PBMTE.asBool
```

改成 `RegNext(...)`（新增一级寄存器，切断 CSR→TLB 的组合路径；这一条只是
时序优化，不是本缺陷的可观察点）。

## 机制

PBMTE 决定 PTE 里的 PBMT 字段是否生效：

- `cache/mmu/MMUBundle.scala`：`isPf`/`isGpf` 里
  `pbmt === 3.U || (!pbmte && pbmt =/= 0.U)` → 页错误；
- `cache/mmu/TLB.scala` `pbmt_check`：`val pbmtRes = Mux(hPBMTE, pbmt, 0.U)`、
  `val gpbmtRes = Mux(mPBMTE, g_pbmt, 0.U)`。

所以 bug 版“PBMTE 恒 1”意味着：软件没有办法让带 PBMT 的叶子 PTE 报页错误，
所有内存类型提示都被无条件接受；同时复位后的架构状态（envcfg bit62）
本身就与规范不符。修复后默认关闭，软件显式写 1 才启用。

本程序直接校验 envcfg 的架构契约（复位值、RW、henvcfg 门控），这是本提交
diff 的全部内容。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：全程 M 模式、`mstatus.MIE=0`，只读写 CSR
- **C2**：访问 `menvcfg`/`henvcfg` 的 PBMTE（bit 62）
- **C3**：覆盖写 1、写 0、再读，以及 `menvcfg.PBMTE=0` 时对 `henvcfg` 的门控
- **C4**：比较两版读回值和写入是否被忽略

### 原始说明

全程 M 模式（`mstatus.MIE=0`），只读写 CSR：

| 用例 | 操作 | 修复版期望 | bug 版实测 |
|---|---|---|---|
| A | 复位后读 menvcfg / henvcfg | bit62 = 0 / 0 | 1 / 1 |
| B | menvcfg 写 bit62=1，读；再写 0，读 | 1；0 | 1；1（写被忽略） |
| C | menvcfg.PBMTE=1 后，henvcfg 写 0、读；写 bit62=1、读；写 0、读 | 0；1；0 | 1；1；1 |
| D | 先置 henvcfg.PBMTE=1，再清 menvcfg，读 henvcfg | 0（被门控） | 1 |

C 的第一/三次和 D 依赖 henvcfg 的 RW；D 同时验证 `when (!menvcfg.PBMTE)`
门控。B 的“写 1 再读”两版都是 1，作为阳性对照（bug 版只是因为 RO 恰好为 1）。

注：复位时 STCE（bit63）两版都是 1（`CSRConfig.EXT_SSTC = true`，
`NewCSR.scala:68`），所以复位值分别是 bug `0xC000…`（STCE+PBMTE）、
修复版 `0x8000…`（只有 STCE）。写 `0x4000…` 只置 PBMTE，同时把 RW 的
STCE 清 0——两版一致，不影响判别。

## 测试程序

`pr3558_repro.S` 单文件：

- 复位后设 `mtvec`（只记录意外 trap）、PMP 全开、`medeleg=mideleg=0`、
  `mstatus=0`。
- 依次执行 A→B→C→D，每个观测点用 `puthex` 打印完整 64 位值；
  bit62 的检查在程序内完成，任一不符就清通过标志，最后打印
  `PASS pr3558` / `FAIL pr3558`。
- CSR 编号：menvcfg=0x30A、henvcfg=0x60A（与 rocket-chip `CSRs` 一致；
  henvcfg 的 CSR 编码位 9:8 是 HS，M 模式可访问）。

## 复现结果

baseline（`emu-903ff891`，bug）：

```
menvcfg0 0xc000000000000000
henvcfg0 0xc000000000000000
menvcfg1 0x4000000000000000
menvcfg2 0x4000000000000000
henvcfg1 0x4000000000000000
henvcfg2 0x4000000000000000
henvcfg3 0x4000000000000000
henvcfg4 0x4000000000000000
FAIL pr3558
HIT GOOD TRAP at pc = 0x80000326
instrCnt = 1,686, cycleCnt = 17,705, IPC = 0.095227
```

fixed（`emu-21a17f35`，含 `39db506b`）：

```
menvcfg0 0x8000000000000000
henvcfg0 0x8000000000000000
menvcfg1 0x4000000000000000
menvcfg2 0x0000000000000000
henvcfg1 0x0000000000000000
henvcfg2 0x4000000000000000
henvcfg3 0x0000000000000000
henvcfg4 0x0000000000000000
PASS pr3558
HIT GOOD TRAP at pc = 0x80000326
instrCnt = 1,691, cycleCnt = 17,708, IPC = 0.095494
```

两者都是正常 `HIT GOOD TRAP`，不是超时；bit62 的全部行为（复位值、menvcfg
RW、henvcfg RW、父级门控）只在修复版上符合规范。

## 结论

判定：**reproduced**。

- 正向：bug 版 emu 上 `FAIL pr3558`，menvcfg/henvcfg 的 PBMTE 复位即为 1，
  写 0 无效，henvcfg 门控不可达；
- 反向：同一 bin 在含修复的 `emu-21a17f35` 上 `PASS pr3558`，
  PBMTE 复位为 0、可写、随 menvcfg 门控；
- 机制：diff 只有三处——两个字段从 `RO/1` 改为 `RW/0`，一条 CSR→TLB 连线
  加 `RegNext`；前者正是本程序观测到的全部差异。

可观察面说明：本缺陷的下游后果是 PTE 的 PBMT 位在 bug 版被无条件接受
（`isPf`/`pbmt_check` 中的 `pbmte` 恒 1），而在修复版默认为 0 时报页错误；
本程序没有构造页表，因为 envcfg 的架构状态差异本身就是该提交的修复目标，
且判定不依赖 TLB 实现细节。波形未采集：PBMTE 寄存器被 Verilator 内联，
VCD 中只剩 TLB 侧的延迟副本（`tlbCsr_delay.io_out_mPBMTE`），CSR 读回值
（上面的日志）是更直接的状态证据。
