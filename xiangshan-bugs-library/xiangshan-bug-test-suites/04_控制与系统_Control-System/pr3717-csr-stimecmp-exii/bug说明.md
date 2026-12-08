# #3717 CSRPermitModule：非 M 模式访问 stimecmp/vstimecmp 时漏报 EX_II

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`533ad426ec90f52c81290a47a6fbb498f6ff064d`（2024-10-11，
  “fix(csr): fix read/write stimecmp raise EX_II”）
- 合入提交（表里的 fix_sha）：`753370f821626522a7ae8843cd4dbca41cc3a44a`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3717
- **表格异常**：`desc_101_200.tsv` 序号 125 的 bug_sha 写的是 `533ad426`，
  但这正是本 PR 的修复提交本身；它和合入提交 `753370f8` 都含修复后的代码。
  真正“改前”的 RTL 是它的父提交 `ecac006d5`（只改了一个文件）。
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9acb8f93974f1f43af1c4a14b15b47f94bc502fb`
  （RTL `9acb8f93`，是 `ecac006d5` 的直接父提交；已确认两者
  `CSRPermitModule.scala` 完全相同，整棵树只差 `ready-to-run` 子模块 1 行）。
  没有 `ecac006d5` 的 emu，因此用 `9acb8f93` 作为改前基线。
- 已修复 emu：`emu-533ad426ec90f52c81290a47a6fbb498f6ff064d`（修复提交）、
  `emu-753370f821626522a7ae8843cd4dbca41cc3a44a`（合入提交）
- 测试程序：`pr3717_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3717_repro.baseline.log`（`9acb8f93`）、
  `pr3717_repro.fixed.log`（`753370f8`，同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`csr`（`backend/fu/NewCSR/CSRPermitModule.scala`，权限判定功能缺陷）

## 缺陷（来自 diff）

改前（`ecac006d5`）：

```scala
private val rwStimecmp_EX_II = csrAccess && ((privState.isModeHS && !mcounterenTM || !privState.isModeM && !menvcfgSTCE) && addr === CSRs.vstimecmp.U ||
  ((privState.isModeHS || privState.isModeVS) && !mcounterenTM || !privState.isModeM && !menvcfgSTCE) && addr === CSRs.stimecmp.U)
```

改后（`533ad426`）：

```scala
private val rwStimecmp_EX_II = csrAccess && !privState.isModeM && (!mcounterenTM || !menvcfgSTCE) &&
  (addr === CSRs.vstimecmp.U || addr === CSRs.stimecmp.U)
```

把布尔式按 `&&` 优先于 `||` 展开（`B = !mcounterenTM`，`D = !menvcfgSTCE`，
`addrV/addrS` 分别是 vstimecmp/stimecmp）：

| 模式 | 地址 | 改前 EX_II | 改后 EX_II |
|---|---|---|---|
| HS | stimecmp | `B \|\| D` | `B \|\| D` |
| HS | vstimecmp | `B \|\| D` | `B \|\| D` |
| VS/VU | stimecmp | `B \|\| D` | `B \|\| D` |
| **VS/VU** | **vstimecmp** | **`D`** | **`B \|\| D`** |

也就是说，唯一有架构差异的组合是：**V 模式下访问 H 级 CSR vstimecmp（0x24D），
且 `mcounteren.TM=0`、`menvcfg.STCE=1`**。

这条访问本来就过不了特权表（VS/VU 不能访问 H CSR），所以改前/改后都会陷入：

- 改前：`EX_II` 只由 `menvcfg.STCE` 项决定（=0），只有特权表给出的
  `EX_VI`（virtual instruction），`scause=22`；
- 改后：`EX_II=1` 且 `EX_VI=1`，`ExceptionNO.priorities` 中
  `illegalInstr(2)` 排在 `virtualInstr(22)` 之前，`highestPrioEX` 只留下
  非法指令，`scause=2`。

`menvcfg.STCE` 在 `CSRConfig.EXT_SSTC=true` 时是 RW、复位值 1
（`MEnvCfg`），复位后的 `mcounteren.TM` 本来就是 0，所以这正是默认配置下
VS 直接执行 `csrr x, 0x24d` 的行为。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：`mcounteren.TM = 0`（复位值，程序再显式清零）；
- **C2**：`menvcfg.STCE = 1`（复位值，程序再显式置位）；
- **C3**：`medeleg` 委派 illegal instruction（位 2）和 virtual instruction（位 22） 给 HS，`hedeleg = 0`；
- **C4**：`hgatp = Sv39x4`，根表 `[2]` 放一个 1GB 恒等叶（GPA 0x8000_0000 → PA 0x8000_0000），`vsatp = Bare`，VS 代码就在自己的物理地址上取指；
- **C5**：`hstatus.SPV=1`、`sstatus.SPP=1`，`sret` 进 VS；
- **C6**：VS 桩执行 `csrr t0, 0x24d`（vstimecmp）。

### 原始说明

- `mcounteren.TM = 0`（复位值，程序再显式清零）；
- `menvcfg.STCE = 1`（复位值，程序再显式置位）；
- `medeleg` 委派 illegal instruction（位 2）和 virtual instruction（位 22）
  给 HS，`hedeleg = 0`；
- `hgatp = Sv39x4`，根表 `[2]` 放一个 1GB 恒等叶（GPA 0x8000_0000 →
  PA 0x8000_0000），`vsatp = Bare`，VS 代码就在自己的物理地址上取指；
- `hstatus.SPV=1`、`sstatus.SPP=1`，`sret` 进 VS；
- VS 桩执行 `csrr t0, 0x24d`（vstimecmp）。

## 测试程序

`pr3717_repro.S`：

1. M 模式：PMP 全放行；`medeleg = (1<<2)|(1<<22)`；`hedeleg=0`；
   `mcounteren=0`；`menvcfg.STCE=1`；打印 `MENVCFG`/`MCOUNTEREN` 以便核对；
   `MPP=S`，`mret` 进 HS。
2. HS：装 `stvec`；建 Sv39x4 恒等 G 表并写 `hgatp`；`vsatp=0`；
   `hstatus.SPV=1`、`sstatus.SPP=1`；`sepc=vs_stub`；`sret` 进 VS。
3. VS 桩：`csrr t0, 0x24d`；若没陷入再执行 `ecall`（兜底）。
4. HS trap：打印 `H_TRAP scause sepc stval htval`，按 `scause` 判定：
   `2` → 修复行为（flag=1），`22` → 故障行为（flag=0），其它 → error（flag=2）；
   然后 `ecall` 进 M。
5. M trap：`mcause==9` 进判定，打印 `SCAUSE/SEPC/RESULT`，输出 `PASS pr3717`
   或 `BUG pr3717`。

## 复现结果

两版同一份 `.bin`（`-C 3000000`），`vs_stub = 0x80000144`：

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `9acb8f93` | `MENVCFG 0x8000000000000000`、`MCOUNTEREN 0x0`、`HGATP 0x8000000000080010`、`H_TRAP 0x16`、`SEPC 0x80000144`、`RESULT 0`、`BUG pr3717 … (scause 22), EX_II missing` | HIT GOOD TRAP，pc 0x800003a6 |
| fix emu `753370f8` | 同上页表/模式输出、`H_TRAP 0x2`、`SEPC 0x80000144`、`RESULT 1`、`PASS pr3717 … (scause 2)` | HIT GOOD TRAP，pc 0x800003a6 |

- 两版陷入点完全一致（`sepc=0x80000144` 即 `vs_stub` 的 `csrr`，
  `stval=0`、`htval=0`），差异只在 `scause`：
  - 改前 `0x16`（22，virtual instruction）：`EX_II` 只由 `menvcfg.STCE`
    项决定（=1→不报），只剩特权表给的 `EX_VI`；
  - 改后 `0x2`（2，illegal instruction）：`EX_II` 对任何非 M 模式、
    `mcounteren.TM=0` 的 stimecmp/vstimecmp 访问都成立，且优先级高于
    `EX_VI`。
- 两版结束 pc 相同（`0x800003a6`）。

## 结论

**`reproduced`**（已复现）：同一个 bin 在改前 emu `9acb8f93` 上
`scause=22`（报 `BUG pr3717`），在已修复 emu `753370f8` 上 `scause=2`
（报 `PASS pr3717`）。

补充说明：本 PR 之后上游还有 `94a4b91ae`（2026-06，
“menvcfg.sstc shouldn't control an attempt to access vstimecmp”）进一步
缩小了 `menvcfg.STCE` 对 vstimecmp 的作用范围，与本 PR 的判定无关，仅作参考。

测试设计上的两个坑（首轮实测已遇到并在本程序中修正）：

- G-stage 的 PTE 在 XiangShan 里要求 `U=1`
  （`MMUBundle.scala:isGpf` 中 `!perm.u → gpf`），所以 1GB 叶必须是
  `0xDF`（V|R|W|X|U|A|D）。写成 `0xCF`（U=0）时 VS 取指直接报
  `mcause=20`（instruction guest page fault），到不了 `csrr`；
- HS 模式写 `hcounteren`（CSR 0x60E）在这版 RTL 上本身就会报非法指令
  （`stval` 为指令编码 `0x60e01073`，HS 在 `0x800000d4` 就 trap），
  因此删掉了这条与本场景无关的写。
