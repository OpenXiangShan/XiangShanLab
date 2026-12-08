# #3422 DebugModule: Debug Mode 中发生的 trap 不应改写 M 态 trap CSR（mepc / mcause / mtval）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`3f525d7294d74eaf345df1f1ea0d9b3cb4a264d8`（2024-08-26 17:35，
  “DebugModule: fix bug, trap don't take place in dmode. (#3422)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3422
- 改动：1 个文件 +3/−3
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
    - `trapEntryMEvent .valid := hasTrap && entryPrivState.isModeM && !entryDebugMode`
      → 末尾追加 `&& !debugMode`
    - `trapEntryHSEvent` / `trapEntryVSEvent` 同样追加 `&& !debugMode`
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-a4f8608979d4443282967ebff195da5f4a71a62c`
  （RTL `a4f86089`，2024-08-26 16:15，“Bump nemu ref in ready-to-run (#3414)”；
  它是修复提交的直接父提交，`git log -1 --format=%P 3f525d72` = `a4f86089`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3f525d7294d74eaf345df1f1ea0d9b3cb4a264d8`
  （RTL `3f525d72`，即修复提交本身；manifest 第 25 行（#3420）把它标成“缺陷版”，
  那是相对 #3420 而言，对 #3422 它就是修复版）
- 测试程序：`pr3422_repro.S`（`.elf/.bin/.disasm.txt` 同目录），配合主机侧
  JTAG/DMI 客户端 `tools/jtag_dmi_client.py`，用 `tools/run_jtag_test.sh` 运行
- 运行日志：`pr3422_repro.baseline.log`（改前）、`pr3422_repro.fixed.log`（改后）
- 类别：`debug` / `trap-entry`（Debug Mode 下的 CSR 写入屏蔽）

## 缺陷（来自 diff）

```scala
// NewCSR.scala 改前
trapEntryMEvent .valid := hasTrap && entryPrivState.isModeM && !entryDebugMode
trapEntryHSEvent.valid := hasTrap && entryPrivState.isModeHS && !entryDebugMode
trapEntryVSEvent.valid := hasTrap && entryPrivState.isModeVS && !entryDebugMode

// 改后：三个事件都追加 !debugMode
trapEntryMEvent .valid := hasTrap && entryPrivState.isModeM && !entryDebugMode && !debugMode
trapEntryHSEvent.valid := hasTrap && entryPrivState.isModeHS && !entryDebugMode && !debugMode
trapEntryVSEvent.valid := hasTrap && entryPrivState.isModeVS && !entryDebugMode && !debugMode
```

Debug 规范：**Debug Mode 中不发生 trap**。执行 program buffer 时遇到的异常
（ebreak 走 DebugEntry，ecall/非法指令等走 DebugException）只是结束 program
buffer、hart 继续留在 Debug Mode，不得更新 `mepc`、`mcause`、`mtval`、
`mtval2`、`mtinst`，也不得更新 HS/VS 的对应寄存器（修复提交说明即此意）。

改前的判据只有 `entryDebugMode`——它的含义是“**本条 trap 是进入 Debug Mode 的
那一条**”。当 hart 已经在 Debug Mode 里执行 program buffer 时，
`entryDebugMode = 0` 而 `debugMode = 1`，这个判据失效；同时 `entryPrivState`
默认是 M 态（`isModeM = 1`），于是 `trapEntryMEvent.valid` 在不该触发时触发，
trap 入口把 mepc/mcause/mtval 覆盖成 debug ROM 里的 trap 现场。修复后该事件被
`!debugMode` 屏蔽；注意 `trapEntryDEvent`（debug 入口本身）不受影响，program
buffer 仍然照常结束。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：进入 Debug Mode 只能靠 Debug Module（DMI haltreq、触发器）；
- **C2**：`dcsr` 只有 Debug Mode 可访问，复位值也不是 step 态；
- **C3**：M 态 `ebreak` 只是普通断点异常（cause 3，正常 trap 到 M），与 debug 无关。

### 原始说明

`debugMode = 1`（hart 已在 Debug Mode）时执行任何会置 `hasTrap` 的指令。
裸机程序里无法构造这个状态：

- 进入 Debug Mode 只能靠 Debug Module（DMI haltreq、触发器）；
- `dcsr` 只有 Debug Mode 可访问，复位值也不是 step 态；
- M 态 `ebreak` 只是普通断点异常（cause 3，正常 trap 到 M），与 debug 无关。

所以本用例 = 测试程序 + 主机侧 JTAG/DMI 客户端：客户端通过 DTM/DMI 让 hart
halt，再往 DM program buffer 写小程序执行，在 program buffer 里制造 ebreak 和
ecall。这两条都是确定性触发（不依赖时序）。

## 测试程序

`pr3422_repro.S`：程序本身**不写**结果区，只轮询 `+0x18` 的 done（DRAM 上电为
0，结果区 0x80080000 在镜像之外）；结果区全部由 debugger 的 program buffer
写入，因此 hart 无论被停在哪一步都不会和客户端互相覆盖。`_start` 是 .text 第一
条（emu 从 0x80000000 取指，不读 ELF 入口），`common.inc` 放在 `_start` 之后；
`mtvec` 经 4 字节对齐的 trampoline 指到 `m_trap_default`。

主机侧流程（`tools/jtag_dmi_client.py`）：

1. TAP reset → IR=DMI → `dmcontrol.dmactive=1`；读 `dmstatus`
   （运行 `0x00030ca2` / halt 后 `0x000303a2`）、`abstractcs`
   （`0x10000002`：progbufsize=16、datacount=2）。
2. 写 `dmcontrol.haltreq`，轮询 `allhalted`。
3. 依次写 PROGBUF 并下发 `command = 0x340000`（aarsize=3、postexec、regno=0）：

| 步骤 | 字数 | program buffer 内容 | 作用 |
|------|------|---------------------|------|
| P0 | 5 | `mscratch = 0x80080000`，ebreak | 告诉后续小程序结果区地址 |
| PA | 9 | `csrw mepc/mcause/mtval` 写哨兵，ebreak | 制造“debug mode 中的 ebreak”并留下可辨认的 CSR 基准 |
| PB | 11 | 读 mepc/mcause/mtval → 结果区 +0x40/+0x48/+0x50、s3/s4/s5，ebreak | 抓拍 PA 的 ebreak 之后 CSR 有没有被改写 |
| PC | 2 | `ecall; ebreak` | 制造“debug mode 中的 DebugException”（cause 11） |
| PD | 11 | 读 mepc/mcause/mtval → 结果区 +0/+8/+16、s0/s1/s2，ebreak | 抓拍 ecall 之后 CSR 有没有被改写 |
| PE | 4 | 结果区 +0x18 = 1 | 通知主程序可以判定 |

4. 用 abstract 命令（`command = 0x320000 | 0x1000 | regno`）读回 s0..s5
   （主机侧证据），然后 `dmcontrol.resumereq`，保持连接空转直到 emu 退出。
5. 主程序看到 done 后打印两组抓拍，按 phase2（ecall 那次）判 PASS/BUG；
   phase1 的数值同样打印在日志里。

哨兵值：`mepc=0x10123450`、`mcause=0x2B`、`mtval=0x0AFEB123`（与 debug ROM
地址、真实异常 cause 都不重合）。

debug ROM 相关事实（从波形/日志确认）：abstract memory 基址 0x38020000，
program buffer 从 0x38020340 开始（PA 的 ebreak 在 +0x20 = 0x38020360，
ecall 在 +0x00 = 0x38020340）；s0/s1 在 debug session 中被 ROM 用
`dscratch0/dscratch1` 保存，所以 program buffer 里可以放心用 s0/s1；
ecall 产生的 DebugException 会让 `abstractcs.cmderr = 3`（正常），
客户端在下一个命令前用 W1C 写 `0x700` 清掉。

## 复现结果

| 项目 | 改前 (a4f86089) | 改后 (3f525d72) |
|------|-----------------|-----------------|
| dmstatus 运行 / halt 后 | `0x00030ca2` / `0x000303a2` | 同左 |
| abstractcs | `0x10000002`（progbufsize=16, datacount=2） | 同左 |
| P0/PA/PB/PD/PE 的 cmderr | 全 0 | 全 0 |
| PC（ecall）的 cmderr | 3（DebugException） | 3（DebugException） |
| phase1：PA 的 ebreak 之后 mepc | **`0x38020360`** | **`0x10123450`** |
| phase1：mcause | **`0x3`** | **`0x2b`** |
| phase1：mtval | **`0x38020360`** | **`0x0afeb123`** |
| phase2：ecall 之后 mepc | **`0x38020340`** | **`0x10123450`** |
| phase2：mcause | **`0xb`** | **`0x2b`** |
| phase2：mtval | **`0x0`** | **`0x0afeb123`** |
| 程序判定 | `BUG pr3422` | `PASS pr3422` |
| instrCnt / cycleCnt / IPC | 4,467 / 139,975 / 0.031913 | 4,486 / 140,018 / 0.032039 |
| 重复 3 次 | 3/3 相同（139,975） | 3/3 相同（140,018） |

phase1/phase2 的两组数值语义一致：改前 ebreak 和 ecall 都把哨兵值冲掉，
mepc/mtval 变成 debug ROM 里 trap 现场的地址、mcause 变成 3/11；改后两次抓拍
都还是 `0x10123450 / 0x2b / 0x0afeb123`。改后多 19 条指令、多 43 拍，是
program buffer 执行路径不变而 CSR 写路径消失带来的微小差异（同一个 bin、
同一套 DMI 命令序列；两条记录在 3 次重复中完全一致）。

## 波形证据（证明两版在同一次 trap 上分叉，只在 CSR 写入口分叉）

窗口：emu 周期 32000–35250（`--dump-wave -b 32000 -e 35250`）。信号都在
`TOP.SimTop.l_soc.core_with_l2.core.backend.intExuBlock.exus_7.csr.csrMod`：

```
mepc.rdata, mepc.reg_epc
mcause.reg_ExceptionCode
mtval.reg_ALL
trapEntryMEvent.out_mepc_valid
trapEntryMEvent.in_causeNO_ExceptionCode
trapEntryDEvent.in_hasTrap
debugMode, entryDebugMode
mepc.trapToM_mepc_bits_epc, mcause.trapToM_mcause_bits_ExceptionCode,
mtval.trapToM_mtval_bits_ALL
```

```
事件                                改前 a4f86089                改后 3f525d72
窗口起点 (32000) mepc/mcause/mtval  0x38020350 / 3 / 0x38020350  0 / 0 / 0
debugMode / entryDebugMode         1 / 0（窗口内不变）          1 / 0（窗口内不变）
PA 写哨兵                           mepc.w_wen@34856             mepc.w_wen@34856
                                    mcause.w_wen@34924           mcause.w_wen@34924
                                    mtval.w_wen@35026            mtval.w_wen@35026
PA 的 ebreak 起 trap                @35067，cause=3，epc=0x38020360（两版相同）
trapEntryDEvent.in_hasTrap          **1 @35067**                 **1 @35067**
trapEntryMEvent.out_mepc_valid       **1 @35067**（单拍）          恒 0
mepc.rdata                          0x10123450 → **0x38020360**   保持 0x10123450
mcause.reg_ExceptionCode            0x2b → **0x3**                保持 0x2b
mtval.reg_ALL                       0xafeb123 → **0x38020360**    保持 0xafeb123
```

- 两版窗口起点即已分叉：改前 P0 的 ebreak（program buffer +0x10）已经把
  mepc/mcause/mtval 写成 `0x38020350 / 3 / 0x38020350`；改后同一时刻三个
  CSR 仍是 0（P0 的 ebreak 没有写 CSR）。
- PA 的 ebreak 在 35067 触发同一次 debug 事件：两版 `in_hasTrap = 1`、
  `in_causeNO_ExceptionCode = 3`、epc 都是 0x38020360，program buffer 都
  正常结束；区别只在改前 `trapEntryMEvent.out_mepc_valid` 拉高一拍，35068
  三个 CSR 被覆盖，改后该 valid 恒 0、CSR 保持哨兵值。
- `debugMode = 1`、`entryDebugMode = 0` 在整个窗口内为常量，正是 `!debugMode`
  这一项要屏蔽的组合；改后事件输入照样算出 cause=3/epc=0x38020360，但不再
  写入寄存器，与 diff 的语义完全对应。VCD 已按要求删除。

## 结论

`reproduced`。缺陷真实存在：Debug Mode 中执行 program buffer 的 ebreak/ecall
会改写 `mepc/mcause/mtval`（实测分别为 `0x38020360/3/0x38020360`、
`0x38020340/0xb/0`），修复版保持哨兵值；同一个 bin 在改前打印 `BUG pr3422`、
改后打印 `PASS pr3422`，两版都走到 good trap；波形在同一次 debug 事件上确认
分叉点就是 `trapEntryMEvent` 的 valid/CSR 提交，且 `trapEntryDEvent` 两版
一致（debug 入口本身没被破坏）。重复 3 次两版各自完全一致。

## 备注（测试设计上的诚实说明）

- **为什么必须用主机侧 JTAG/DMI**：#3422 的缺陷状态只能由 Debug Module
  构造，本环境没有 OpenOCD，所以自写了一个最小 RBB → TAP → DTM → DM 客户端
  （`tools/jtag_dmi_client.py`，配套 `tools/run_jtag_test.sh`）。它是本任务
  环境里的通用工具，不只是本用例的一部分；`--enable-jtag` 打开的 remote
  bitbang 服务端每消费一个字符推进若干拍，因此这类用例是 JTAG 驱动的，
  不用重复 `-C` 的值去解释周期数（必须给足够大的 `-C`，程序会一直空转到
  debugger 收工）。
- **客户端不能先关连接**：remote bitbang 在 EOF 后会忙等
  “No Command Received.”，把仿真线程卡死；所以 resume 之后客户端保持连接
  空转，等程序 halt、emu 自己退出。也绝不能发 `Q`（会永久毒化 quit 状态）。
- **`-C` 太小会误判**：`-C 3000` 时任何程序（包括已知正常的 #3420）都会停在
  半路并给出垃圾 PC/instrCnt，这是 emu 预热期的正常现象，不是程序问题。
- **程序判定只看 phase2**：PASS/BUG 的判据是 ecall 之后那组值；phase1
  （ebreak 之后）同样打印在日志里、两版也干净分离，但没参与判定。两组抓拍
  的语义相同，结论不依赖哪一组。
- **emu 的 CSR 写入口**：这些寄存器进入陷阱时走的是 `trapToM_*_valid`，不是
  软件 `w_wen`；波形的 `trapToM_*_bits` 在 35067 两版都变化（事件输入照常
  计算），改前 `trapEntryMEvent.out_mepc_valid` 拉高并真正提交，改后被屏蔽。
- **选 emu 的原则**：bug 版本恰好是修复的直接父提交，隔离度最好；修复版本
  就是修复提交本身，所以这一对里不存在其它 PR 的干扰。
- 基线/修复两版 emu 都只用于本 PR 的对比；未使用 2024-07 的 July emu。
- **复跑方法**：见 `复现说明.md`。
