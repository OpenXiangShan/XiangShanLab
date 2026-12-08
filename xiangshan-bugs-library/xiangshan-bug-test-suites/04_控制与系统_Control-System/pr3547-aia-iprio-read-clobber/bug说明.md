# #3547 AIA CSR：读 `mireg`/`sireg` 会破坏所选 iprio 寄存器（缺 `wen` 门控）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`bf652b44938d589a2cbab79a8b890c4e3d22b640`
  （2024-09-13 09:49:38，NewPaulWalker，
  “fix(aia): fix permit check for aia and fix wen for aia csr. (#3547)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3547
- 清单条目（`build/manifest.tsv` 第 68 行 / 序号 67）：
  “出现 Bug 时的 RTL 版本号 `f018fe86fcd3ec4a66e67ed400d9cea2a008f7af`”
  （该提交正是修复提交的父提交：`git rev-parse bf652b449^` = `f018fe86`，
  提交为 “fix(DM): remove useless signal `hartResetReq`”）
- Bug 版本 emu：`emu-f018fe86fcd3ec4a66e67ed400d9cea2a008f7af`
- 反向对照 emu：`emu-cfebab2ae0aafb54e77d54334a0836151bb54f06`
  （含 `bf652b449`；98 个基线 emu 中离修复最近的一个，只比修复多 1 个提交：
  `cfebab2ae fix(VSegmentUnit): wait for data from the sbufferOut to sbuffer
  (#3554)`，2024-09-13 10:17，只改向量段存储路径
  `xiangshan/mem/vector/VSegmentUnit.scala`（+9/−2），本程序不含任何向量指令）
- 测试程序：`pr3547_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3547_repro.baseline.log`、`pr3547_repro.fixed.log`
- 类别：`csr/AIA`（`xiangshan/backend/fu/NewCSR/CSRAIA.scala`、
  `CSRPermitModule.scala`、`NewCSR.scala`）

## 缺陷（来自 diff）

修复共 3 个文件、+12/−14 行，分成两块：

### 1. iprio 写使能缺少 `wen` 门控（本用例复现的部分）

```diff
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -427,12 +427,12 @@
   miregiprios.foreach { mod =>
-    mod.w.wen := (addr === mireg.addr.U) && (miselect.regOut.ALL.asUInt === mod.addr.U)
+    mod.w.wen := wen && (addr === mireg.addr.U) && (miselect.regOut.ALL.asUInt === mod.addr.U)
     mod.w.wdata := wdata
   }
 
   siregiprios.foreach { mod =>
-    mod.w.wen := (addr === sireg.addr.U) && (siselect.regOut.ALL.asUInt === mod.addr.U)
+    mod.w.wen := wen && (addr === sireg.addr.U) && (siselect.regOut.ALL.asUInt === mod.addr.U)
     mod.w.wdata := wdata
   }
```

提交信息原话：“prevents writting sireg/mireg when read from sireg/mireg”。

### 2. AIA 选择寄存器与 sireg 许可检查（本 emu 上架构不可观测）

```diff
--- a/.../CSRAIA.scala
-    inIMSICRange := value >= 0x70.U && value < 0x100.U && value(0) =/= 1.U
+    inIMSICRange := value >= 0x70.U && value < 0x100.U
     isIllegal :=
       value < 0x30.U ||
+      value >= 0x30.U && value < 0x40.U && value(0) === 1.U ||
       value >= 0x40.U && value < 0x70.U ||
-      value >= 0x100.U ||
-      value(0) === 1.U
+      value >= 0x100.U
```
（`miselect`、`siselect` 改法相同；`vsiselect` 删掉 `value(0) === 1` 一项，
阈值仍是 `< 0x70 || >= 0x100`。）

```diff
--- a/.../CSRPermitModule.scala
-    (privState.isModeVS && vsiselect > 0x1FF.U)) && addr === CSRs.sireg.U
-  private val rwSireg_EX_VI = csrAccess && (privState.isModeVS && (vsiselect >= 0x30.U && vsiselect <= 0x3F.U) || 
-    privState.isModeVU) && addr === CSRs.sireg.U
+    (privState.isModeVS && (vsiselect < 0x30.U || (vsiselect >= 0x40.U && vsiselect < 0x70.U) || vsiselect > 0xFF.U))) && addr === CSRs.sireg.U
+  private val rwSireg_EX_VI = csrAccess && (privState.isModeVS && (vsiselect >= 0x30.U && vsiselect <= 0x3F.U)) && addr === CSRs.sireg.U
```

## 机制

### iprio 寄存器与 `mireg` 的共享备用寄存器

AIA 的优先级寄存器不是独立 CSR，而是 `miselect`/`siselect` 间接访问：

- `miprio0/2/…/14` 对应 select 地址 `0x30, 0x32, …, 0x3E`，
  每个各是一个 `CSRModule`（`miregiprios`），写入由上面的循环驱动；
- `mireg` 本身是一个普通 `CSRModule`（`NewCSR.scala` 里
  `Module(new CSRModule("Mireg") with HasIregSink { rdata := iregRead.mireg }).setAddr(CSRs.mireg)`），
  默认 bundle 是 `OneFieldBundle`，`regOut := reg`——即一个**备用寄存器**，
  复位值为 0；
- `mireg` 的读数据由 `Mux1H(miregiprios.map(prio => (miselect === prio.addr) -> prio.rdata))`
  选出；
- `csrRwMap` 包含整个 `aiaCSRMap`，因此通用循环仍会给 `mireg` 本体
  分配 `wenLegal && addr === mireg.addr` 的写使能，把 `wdata` 写进它的备用寄存器。

于是这个备用寄存器保存着**最后一次合法写 `mireg` 的数据**。`wrapper/CSR.scala`
里 `wdata` 由 `LookupTree` 按 `func` 决定：

| 指令 | `csrWen` | `wdata` |
|---|---|---|
| `csrrw` | 1 | `src1` |
| `csrrs/set` | `rs1 != 0` | `regOut \| src1` |
| `csrrc/clr` | `rs1 != 0` | `regOut & ~src1` |
| `csrrs rs1=x0`（**纯读**） | **0** | `regOut` |

而 `csrRen = valid && ((isCSRRW && rd != 0) || isCSRRSorRC)`，纯读时 `csrRen=1`、
`csrWen=0`。也就是说，有没有写意图，`wdata` 总有一个（读时为 `regOut`）值。

bug 版的 iprio 循环只看 `addr === mireg && miselect === prio.addr`，不看 `wen`：
**任何一次 mireg 访问（包括纯读）都会把 `wdata` 写进当前选中的 iprio**。
纯读时 `wdata = mireg` 备用寄存器 = 上一次写 mireg 的数据，所以效果是：
“用上一次写 mireg 的值覆盖所选 iprio”。

### 复现序列

```
csrw miselect, 0x30        # 选中 iprio0
csrw 0x351, 0x5A000000     # 写 mireg：iprio0.PrioMSI=0x5A，同时备用寄存器 = 0x5A000000
csrr s2, 0x351             # rd0：纯读，bug 版用备用寄存器值(=0x5A000000)重写 iprio0
csrw miselect, 0x32        # 选中 iprio2
csrw 0x351, 0x00001100     # 写 mireg：iprio2=0x1100，备用寄存器 = 0x00001100
csrw miselect, 0x30        # 回到 iprio0
csrr s3, 0x351             # rd1：纯读 iprio0
csrr s4, 0x351             # rd2：纯读 iprio0
```

修复版：`s2 = s3 = s4 = 0x5A000000`。
bug 版：`s2 = 0x5A000000`（此时备用寄存器恰好等于 iprio0，覆盖无效果），
写 iprio2 后备用寄存器变为 `0x00001100`，之后再读 iprio0 的 `s3/s4`
都被覆盖成 **`0x1100`**。`sireg`/`siprio` 完全对称，`s6/s7/s8` 在 bug 版
变成 `0x2200`。程序对两个方向各做一遍并打印三次读值，最后打印
`UNEXPECTED_TRAPS`、`PASS pr3547`/`FAIL pr3547`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：访问路径 = `miselect/mireg`（0x350/0x351）与 `siselect/sireg`（0x150/0x151）
- **C2**：关键动作 = 先写 `mireg` 改变备用寄存器，再对**另一个** iprio 做**纯读**（`csrr`，`rs1=x0`）
- **C3**：特权级 = M 模式即可（siselect/sireg 在 M 模式可访问）
- **C4**：需读出的危害 = 被读的 iprio 值被替换为“上一次 mireg 写的数据”

### 原始说明

| 条件 | 本程序的取值 |
|---|---|
| 访问路径 | `miselect/mireg`（0x350/0x351）与 `siselect/sireg`（0x150/0x151） |
| 关键动作 | 先写 `mireg` 改变备用寄存器，再对**另一个** iprio 做**纯读**（`csrr`，`rs1=x0`） |
| 特权级 | M 模式即可（siselect/sireg 在 M 模式可访问） |
| 需读出的危害 | 被读的 iprio 值被替换为“上一次 mireg 写的数据” |
| Bug 版本结果 | `A_M_RD2 = 0x1100`、`A_S_RD2 = 0x2200`，`FAIL pr3547` |
| 修复版本结果 | 三次读值均稳定，`PASS pr3547`，无意外 trap |

## 测试程序

`pr3547_repro.S`（M 模式，`#include "common.inc"`）：

1. 设置 `mtvec`、PMP 全放行，初始化 `s11`（意外 trap 计数）、`s10`（最后 mcause）；
2. A 组：按上面序列操作 `miselect/mireg`，把 `rd0/rd1/rd2` 存入 `s2/s3/s4`；
3. B 组：对 `siselect/sireg` 做同样的事，存入 `s6/s7/s8`；
4. 打印 `A_M_RD0/1/2`、`A_S_RD0/1/2`、`UNEXPECTED_TRAPS`；
5. 判定：`s2==s3==s4==0x5A000000 && s6==s7==s8==0x33000000 && s11==0`
   → `PASS pr3547`，否则 `FAIL pr3547`；随后自定义 halt。

`m_trap` 只在真出现意外 trap 时记录 `mcause`、跳过 `mepc+4` 并计数，
便于诊断；本程序在两版上 `UNEXPECTED_TRAPS` 都是 0。

## 复现结果

同一份 bin（`pr3547_repro.bin`，md5 `ceddd6c53b2018dcfd7e93e3fa93b5dc`）、
同样参数 `--no-diff -C 50000`：

| emu | 角色 | A 组三读 | B 组三读 | 结论 | instrCnt | cycleCnt |
|---|---|---|---|---|---|---|
| `emu-f018fe86…` | 清单 bug 版本 | `0x5A000000 / 0x5A000000 / 0x1100` | `0x33000000 / 0x33000000 / 0x2200` | `FAIL pr3547` | 1,394 | 16,234 |
| `emu-cfebab2ae…` | 含修复 | `0x5A000000` ×3 | `0x33000000` ×3 | `PASS pr3547` | 1,400 | 16,236 |

基线（`pr3547_repro.baseline.log`，全文）：

```text
emu-f018fe86fcd3ec4a66e67ed400d9cea2a008f7af compiled at Nov 26 2026, 04:05:13
[...]
The image is testcase/pr3547_repro.bin
IN_M
A_M_RD0 0x000000005a000000
A_M_RD1 0x000000005a000000
A_M_RD2 0x0000000000001100
A_S_RD0 0x0000000033000000
A_S_RD1 0x0000000033000000
A_S_RD2 0x0000000000002200
UNEXPECTED_TRAPS 0
FAIL pr3547
Core 0: HIT GOOD TRAP at pc = 0x800002da
Core-0 instrCnt = 1,394, cycleCnt = 16,234, IPC = 0.085869
[...]
Host time spent: 9,208ms
```

修复版（`pr3547_repro.fixed.log`，只列有差异的行）：

```text
A_M_RD2 0x000000005a000000
A_S_RD2 0x0000000033000000
UNEXPECTED_TRAPS 0
PASS pr3547
Core-0 instrCnt = 1,400, cycleCnt = 16,236, IPC = 0.086228
```

说明：

- bug 版第一次读 `mireg`（`rd0`）时备用寄存器恰为 `0x5A000000`，覆盖后读值
  不变；`rd2` 才暴露出 `0x1100`，说明危害是“上一次写 mireg 的数据”而不是
  某个固定值——这正是缺少 `wen` 门控的签名；
- 两版指令数差 6（1,394 vs 1,400），来自读回路径少量控制差异，不影响判定；
  日志里的 PASS/FAIL 以程序自己打印的为准（该 emu 对自定义 halt 不检查 a0，
  两版都会打印 `HIT GOOD TRAP`）；
- 反向对照 emu 与 bug 版之间除本修复外只有 `cfebab2ae`（VSegmentUnit），
  本程序不含向量指令，可排除干扰。

## 两侧被掩盖的改动

diff 里第 2 块（`miselect`/`siselect`/`vsiselect` 的 `isIllegal`、`inIMSICRange`
与 `CSRPermitModule` 的 sireg 许可）在测试平台提供的 emu 上**架构不可观测**：

1. **两个 emu 的 `aia` 子模块都钉在 `475284c5c2e5ea5744aa5ed71ea29d2cf5a9b8cd`**
   （`git ls-tree` 在 `bf652b449` 与 `cfebab2ae` 上验证相同）。该版本的
   `src/main/resources/aia/src/rtl/imsic/imsic_csr_reg.sv` 对未列举的
   select 走 `default: csr_rd_illegal <= 1'b1; default: csr_wr_illegal <= 1'b1;`，
   奇数的 EIP/EIE（0x80–0xBF/0xC0–0xFF 奇数）也显式报非法（XLEN=64 时
   0x30–0x3F 只接受偶数）。后续 aia 提交 `cf8d723`（“access to csr
   0x71,0x73-0xff,no illegal report”）与 `9464aee` **都不在这两个 emu 里**。
   因此对旧 permit 检查新放开的那些 select（奇数 0x70–0xFF），IMSIC 黑盒
   仍然报非法，trap 由 `imsic_EX_II` 产生；修复前后 mcause 都是 2、
   故障指令相同，架构行为一致。
2. 侧探针（`/tmp`，不归档）验证：`miselect=0x71` 后 `csrr s5, mireg`，
   两版都是 `TRAPS 1`、`CAUSE 0x…02`、`MEPC 0x0000000080000050`（即该
   `csrr`），`s5` 保持哨兵值 `0xdeadbeef`。
3. `rwSireg_EX_VI` 里 VU 模式相关的修正需要两级虚拟化（M→HS `mret`、
   HS→VS/VU `sret` 配 `hstatus.SPV`）才能触发，本程序不覆盖；`vsiselect`
   相关的许可也只在 VS/VU 模式下有意义。

这些部分不影响本用例的 `reproduced` 判定：第 1 块的 iprio 破坏是架构状态
的确定性错误，前后证据完整。

## 结论

`reproduced`（AIA iprio 读破坏型）：

- 正向：bug 版上对 `mireg`/`sireg` 的纯读（`csrr`，`rs1=x0`）会用 `mireg`
  备用寄存器里的“上一次写 mireg 的数据”覆盖当前选中的 iprio，读回值从
  `0x5A000000`/`0x33000000` 变成 `0x1100`/`0x2200`，程序 `FAIL pr3547`；
- 反向：含修复的 emu 上三次读值全部稳定，`PASS pr3547`，无意外 trap；
- 机制：`miregiprios`/`siregiprios` 的写使能缺少 `wen &&`，使读操作也触发
  iprio 写；
- 反向对照 emu 与 bug 版之间只有一个与本程序无关的 VSegmentUnit 提交，
  排除了其它 RTL 差异的干扰；
- diff 中的许可检查部分在本 emu 的 IMSIC 子模块版本下被掩盖，已单列说明。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-f018fe86fcd3ec4a66e67ed400d9cea2a008f7af` | `ABORT` | `     s4 different at pc = 0x0080000074, right= 0x000000005a000000, wrong = 0x0000000000001100` |
| 对照版 `emu-cfebab2ae0aafb54e77d54334a0836151bb54f06` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002da` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3547_repro.baseline.difftest.log`，对照版见
`log/pr3547_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
