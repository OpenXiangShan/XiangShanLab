# #7132 ICacheMainPipe：s1 停顿后 data-array ECC 检查被跳过

> 复现步骤见 [复现说明.md](复现说明.md)。

- issue：https://github.com/OpenXiangShan/XiangShan/issues/7132
  （“[BUG] ICacheMainPipe: data-array ECC check is skipped whenever s1
  stalls for one or more cycles”）
- 缺陷版本（本目录的 baseline emu）：
  `3c75c53c90d86bcff671db46bfe981d3d2845c6f`
  （`origin/kunminghu-v3` head，2026-12-04）
- 修复版本：**无**。本目录按 issue-only 口径只验证缺陷版，判定由 NEMU
  difftest 完成。上游在 2026-12-07 出现了针对本 issue 的修复 PR #7147
  （`fix(ICache): hold ECC check results on Ifu stall`，未合入），本目录
  不包含它的 emu 和反向日志。
- 报告者环境：自定义 Verilator XSTop testbench（`tb.cpp`），报告者 RTL
  为 `a253c11639`。**不同 SHA 的结论不能互相外推**；本目录只对
  `3c75c53` 负责。
- 类别：前端 / ICache / ECC 与异常上报

## 结论

在 `emu-3c75c53c90…` 上带 NEMU difftest **稳定复现**（重复 3 次逐位一致）：

程序先预热 line1（`0x80010040`）并通过 `ICacheCtrlUnit` 给它的 DataArray
注入 ECC 错误，再从**未预热**的 line0 一侧的 `0x80010038` 取指，形成跨
line0/line1 的 16B fetch block。line0 冷 miss 使 s1 停顿 ≥1 拍；恢复时
`RegEnable(..., s1_fire)` 锁存的 `s2_bankSramValid` 为全 0，
`checkDataEcc` 把所有 bank 掩掉，`io.toIfu.corrupt` 恒为 0。错误数据被
当作正常指令前送，`0x80010040` 处读出 `0x00000000`，后端按 illegal
instruction 处理（`mcause=2`），而不是 issue 描述的 hardware error
（`mcause=19`），BEU 的 `I_ECC` 也不会置起。

difftest 在 `instrCnt=46` 处 `ABORT`：

```text
commit group [15]: pc 0080010038 cmtcnt 2 <--
[30] commit pc 0000000080010038 inst 00150513 wen 1 dst 10 data 0000000000000001
[31] exception pc 0000000080010040 inst 00000000 cause 0000000000000002 <--
...
mepc   different: right = 0x0000000000000000, wrong = 0x0000000080010040
mcause different: right = 0x0000000000000000, wrong = 0x0000000000000002
Core 0: ABORT
```

REF 侧（NEMU）把整段代码当作正常指令执行：`a0=1`、没有 trap
（`mepc=0`、`mcause=0`）。DUT 与 REF 的分叉点就是被跳过检查的毒化取指：
DUT 在 `0x80010040` 执行了毒化数据 `0x00000000`，REF 执行的是该地址上
原本的 `nop`。这就是“检查被跳过、错误数据照常前送执行”的直接可观测
后果。

## 缺陷机制（RTL 定位）

`3c75c53` 的
`src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala`：

- `s1_sramRespValid = RegNext(s0_fire)`（:277）只在 s0→s1 的第一拍有效，
  它决定 `s1_bankSramValid`（:284）；
- s2 级用 `RegEnable(..., s1_fire)` 锁存 `s1_sramDatas`（:486）和
  `s1_bankSramValid`（:490）；
- `checkDataEcc`（调用在 :512）中 `bankValid` 不满足时该 bank 直接不算
  corrupt（`Helpers.scala:79-107`，注释写明 “is valid (not from Mshr)”）；
- 因此 s1 停顿后 `s1_fire` 到来时，锁存进 s2 的 `s2_bankSramValid` 为 0，
  `checkDataEcc` 把所有 bank 掩掉，`io.toIfu.corrupt`（:536）恒 0。

同一拍 `s1` 仍把保持中的数据前送，于是 poisoned data 被当作正常指令执行：

- `corrupt → ExceptionType.fromEcc`（`frontend/Bundles.scala:273`）本应产生
  hardware error（`hardwareError = 19`，`package.scala:712`）；
- `ICacheImp.scala:215` 的 `io.error` 本应驱动 BEU 的 `I_ECC`
  （`L2Top.scala:52` 的 `XSL1BusErrors` 第 0 位），但不会发生；
- `EnableCorruptRefetch = false`（`Parameters.scala:46`，注释为 timing
  issue），即使检查到了 corrupt 也不会自动 refetch。

s1 停顿只需要 1 拍以上；本程序用“line0 冷 miss、line1 热命中 + ECC 注入”
的跨行 fetch 块保证这一点（FTQ fetch block 为 16B：
`0x80010038..0x80010048`）。

## 触发条件

1. ICache 中 line1（`0x80010040` 起的 64B 行）已命中；
2. 通过 `ICacheCtrlUnit` 把 line1 的 DataArray 注入 ECC 错误
   （`0x38022088 = 0x80010040`，`0x38022080 = 0xB`，轮询 ctrl“status”为
   2/Injected）；
3. line0（`0x80010000` 行）**未**预热；
4. 从 `0x80010038` 取指，形成跨 line0/line1 的 16B fetch block；
5. line0 miss 使 s1 停顿，恢复后 `s1_fire` 锁存 `bankSramValid=0`。

`ICacheCtrlUnit` 写寄存器位域（`ICacheCtrlUnit.scala:106-110`，Bundle 低位在
前）：bit0 `enable`、bit1 `inject`、bit2-3 `iTarget`（2=DataArray）、
bit4-6 `iStatus`。`0xB = enable|inject|iTarget=2`。

BEU 寄存器：cause `0x38010000`、value `+0x8`、enable `+0x10`、accrued
`+0x20`（`rocket-chip/.../BusErrorUnit.scala` 的 regmap）。程序对 BEU 的
清零/使能只是保留观测点，判定不依赖它。

## 程序

只有一个程序 `testcase/issue7132_repro.S`（`link.ld` 把 `.text.init` 放在
`0x80000000`）：

1. `_start`（`0x80000000`）设置 PMP，`call line1_warm`（`0x80010040` 的
   `nop; ret`）预热 line1；
2. 写 `ECCIADDR=0x80010040`、`ECCCCTRL=0xB`，轮询到 iStatus==2（Injected）；
3. 清 BEU、使能 `I_ECC` 观测（可选，不影响判定）；
4. `a0=0`，`jr cross_entry`（`0x80010038`：`addi a0,a0,1; nop`），随后
   落入 `0x80010040`。

`cross_entry` 的 16B fetch block `[0x80010038, 0x80010048)` 跨 line0/line1，
且 line0 冷、line1 带毒。程序**没有 trap handler，也没有 magic halt
word**：它只构造激励，判定交给 difftest。

与 `PR_BUG/README.md` 的“一个 PR 只留一个程序”约定一致；不再需要旧的
UART 判定串和两个对照程序。

## 实测（bug emu + NEMU difftest）

- emu：`build/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`，
  md5 `83aff32ece38cce34586efb5e91b2e8d`；
- REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so`；
- 日志：`log/issue7132_repro.baseline.difftest.log`（3 次重复，逐次一致，
  归档第一次）。

| 运行 | difftest | instrCnt | cycleCnt | 关键证据 |
|---|---|---|---|---|
| 1–3 | `ABORT` | 46 | 8,696 | `[31] exception pc 0x80010040 inst 00000000 cause 2`；`mepc` 0x0/0x80010040、`mcause` 0x0/0x2（right/wrong） |

`mstatus` 也有差异（`0x0000000a00000000` → `0x0000040a00001800`），那是 DUT
进入 trap 后置 `MPIE/MDT` 等位的副作用，不是判定依据。

## difftest 判据与边界

- **判据**：带 difftest 运行，出现 `ABORT`，且 DUT 的 exception 记录为
  `pc 0x80010040 inst 00000000 cause 2`，`mepc/mcause` 与 REF 分叉（REF 无
  trap）。这正是“ECC 检查被跳过、毒化数据被当指令执行”的可观测形态。
- **为什么不做修复版对照**：本案例是 issue-only 口径，不需要修复版 emu。
  另外 NEMU 不建模 DataArray ECC 注入，也只在 cause
  12/13/15/20/21/23 时把 DUT 的异常转发给 REF（`difftest.cpp` 的
  `do_exception`）；本 issue 期望的 `mcause=19` 不在其中，所以正确版本
  报 hardware error 时 REF 仍会正常执行、difftest 同样分叉。对注入类 ECC
  缺陷，“修复版 difftest PASS”不是有效判据；有效证据是缺陷版上的分叉
  形态（本目录归档的日志）与 RTL 定位。
- **边界**：结论只对 `3c75c53` 负责，不外推到其它 SHA；判定基于架构可
  观测行为，未加波形级内部信号证据。

## 波形（可选）

本目录不归档 VCD。如需复核，用 `--no-diff` 重新采集（difftest 日志显示
总周期 8,696，跨行取指发生在 `ABORT` 前数拍，窗口取程序末尾）：

```bash
emu=/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f
$emu -i testcase/issue7132_repro.bin --no-diff -C 60000 \
     --dump-wave --wave-path=/tmp/7132.vcd -b 8600 -e 8696
```

关注 `ICacheMainPipe` 的 `s1_fire / s1_sramRespValid / s2_bankSramValid /
checkDataEcc` 与 `io.toIfu.corrupt`：s1 停顿恢复那一拍，
`s1_sramRespValid` 已回到 0，`s2_bankSramValid` 为 0，所有 bank 被掩掉。

## 备注

- 程序由报告者 gist `f1.S` 改写：把自定义 testbench 外设 `0x40600010+`
  的写观察改成“直接构造激励 + difftest 判定”；I-cache 行布局与注入地址
  保持不变。
- 本目录不包含 emu；`emu-3c75c53…` 在仓库 `build/` 下，使用前确认
  `md5sum 83aff32ece38cce34586efb5e91b2e8d`。
