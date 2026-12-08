# #3424 PMA/MMU: 放开 PA48（48 位物理地址），不再把 PA≥2^36 的访问判成 access fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`4e811ad72de9932e9ced0b284b4b334430eae3b4`（2024-08-27 09:51:35，
  “PMA, MMU: Fix bug of PA48 (#3424)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3424
- 改动：2 个文件，+7/−17
  - `src/main/scala/xiangshan/backend/fu/PMA.scala`：默认区间
    `addPMA(0x0, range = 0x1000000000L)` → `0x1000000000000L`（2^36 → 2^48）
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`：
    `PteBundle.isAf(mode)` 改为无参的 `isAf()`，只判 `ppn_high != 0`
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3fbc86fc20820062090467b8fb4ee77c2adf9173`
  （RTL `3fbc86fc`，2024-08-27 09:27，“RVA23 CMO (#3426)”；它是修复提交的
  **直接父提交**，`git log -1 --format=%P 4e811ad7` = `3fbc86fc`；manifest 序号 27）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-0b1b8ed1f4f2c0a8aae55b56e03455c2a80b9d16`
  （RTL `0b1b8ed1`，2024-08-27 10:28）。**没有任何 emu 恰好构建在 4e811ad7 上**，
  这是修复之后最早的可用 emu：`git merge-base --is-ancestor 4e811ad7 0b1b8ed1`
  为真，中间只隔 3 个提交——#3425 `2a363ba4`（LoadUnit ifetchPrefetch 时序）、
  #3423 `d15c2433`（fake pte 的 A/D/PPN 初始化）、本 emu 自己的 #3427
  `0b1b8ed1`（sv48 high gpaddr 检查）；三者都不改 PMA，也不改本程序用到的
  Sv39 路径
- 测试程序：`pr3424_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3424_repro.baseline.log`（改前）、`pr3424_repro.fixed.log`（改后；
  日志保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`pma` / `mmu`（物理内存属性 + 页表翻译对 PA48 的支持）

## 缺陷（来自 diff）

```scala
// PMA.scala：默认可访问区间只有 2^36
-    addPMA(0x0L, range = 0x1000000000L,   c = true, atomic = true, a = 3, x = true, w = true, r = true)
+    addPMA(0x0L, range = 0x1000000000000L, c = true, atomic = true, a = 3, x = true, w = true, r = true)

// MMUBundle.scala：3fbc86fc 上 EnableSv48 = true（Parameters.scala:91 默认值）
-  def isAf(mode: UInt = Sv39): Bool = {
-    val af = WireInit(false.B)
-    if (EnableSv48) {
-      when (mode === Sv39) {
-        af := !(ppn_high === 0.U && ppn(ppnLen - 1, vpnnLen * 3) === 0.U)   // Sv39 额外要求 PPN[35:27]=0
-      } .otherwise { af := !(ppn_high === 0.U) }
-    } else { af := !(ppn_high === 0.U) }
-    af
-  }
+  def isAf(): Bool = !(ppn_high === 0.U)   // 只有 PPN[43:36] != 0（PA >= 2^48）才 fault
```

相关常量：`PAddrBits = 48` → `ppnLen = PAddrBits - offLen = 36`，`ptePPNLen = 44`，
`vpnnLen = 9`；`ppn_high = ppn(ptePPNLen-1, ppnLen) = PPN[43:36]`（PA 位 [47:40]）。

改前有两层“物理地址不够长”的限制：

1. **PMA**：默认 DDR 区间只有 `[0, 2^36)`。PA ∈ [2^36, 2^48) 的 load/store 在
   `PMA` 查表时直接得到 access fault（load cause 5 / store cause 7），与页表无关；
2. **MMU（只影响 Sv39 翻译）**：`EnableSv48 = true` 时，`isAf` 在 Sv39 模式下
   额外要求 `PPN[35:27] = 0`，即翻译出的 PA 必须 < 2^39；否则叶 PTE 在 PTW
   阶段就被判成 af，翻译失败。也就是说 Sv39 页表把 VA 映射到 PA ∈ [2^39, 2^48)
   这种完全合法的映射会被误判。

改后：PMA 默认区间扩到 `[0, 2^48)`；`isAf()` 只看 `PPN[43:36]`，与 Sv39/Sv48
无关。两者合起来的效果是：**PA 在 [2^36, 2^48) 内的访问（M 模式直接访问、
以及 Sv39 翻译后的访问）都应正常完成；PA ≥ 2^48 才 fault**（本程序不覆盖
PA≥2^48 的截断行为）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：PMA 路径：M 模式直接 load/store 到 PA ≥ 2^36 的地址
- **C2**：MMU 路径：S 模式 + Sv39 页表，叶 PTE 的 `PPN[35:27] ≠ 0`（PA ≥ 2^39）
- **C3**：MMU 访问必须是真正的 S 模式（写 `satp` 后 `mret`），不能依赖 MPRV
- **C4**：比较两版的 `mcause`（改前 slot0 cause 5、slot2/3 cause 7；改后全部正常）

slot1（低 PPN）和 slot4（M 模式低地址）是对照，不参与触发。

### 原始说明

- PMA 部分（slot2/3）：M 模式直接访问 PA ≥ 2^36 的地址（load/store 均可）；
- MMU 部分（slot0）：S 模式 + Sv39 页表，叶 PTE 的 PPN[35:27] ≠ 0（即 PA ≥ 2^39）。
  需要真正的 S 模式（写 satp + mret），M 模式的 MPRV 不适合做多次翻译访问：
  每次 trap 后硬件把 MPP 改成 M，MPRV 立即失效，只有陷入前的第一次访问被翻译。

两版对同一程序的期望（见“实测”）：改前 slot0 cause 5、slot2/3 cause 7；
改后五个 slot 全部正常完成。slot1（同一条 walk、低 PPN）和 slot4（M 模式
低地址）作为对照，两版都必须成功——它们证明翻译通路和存储器通路本身没坏，
分叉只来自“物理地址高位”这一条判据。

## 测试程序

`pr3424_repro.S`（M 模式启动；PMP 打开 `pmpaddr0=-1, pmpcfg0=0x1f`；
`satp = Sv39 | PPN(0x80010000) = 0x8000000000080010`；`.pt` 段由 link.ld
固定在 0x80010000）：

| slot | 模式/路径 | 地址 | 说明 | 改前期望 | 改后期望 |
|------|-----------|------|------|----------|----------|
| 0 | S + Sv39 | VA 0x40000000 → PA **512 GiB** | 叶 PTE PPN[35:27]≠0（PA≥2^39），**全程序第一条 data load** | cause 5，mtval=VA | 正常完成 |
| 1 | S + Sv39 | VA 0x40200000 → PA 8 GiB | 同一条 walk、低 PPN（对照） | 正常完成 | 正常完成 |
| 2 | M 直接 | PA **64 GiB**（store） | PA≥2^36（PMA 触发） | cause 7，mtval=PA | 正常完成 |
| 3 | M 直接 | PA **512 GiB**（store） | PA≥2^36（PMA 触发） | cause 7，mtval=PA | 正常完成 |
| 4 | M 直接 | PA 8 GiB（load） | PA<2^36（对照） | 正常完成 | 正常完成 |

页表：`root[1] -> l1`，`root[2]` = 1 GiB identity 0x80000000（S 模式的代码/
数据/页表都在里面），`l1[0]` = PA 512 GiB 叶，`l1[1]` = PA 8 GiB 叶，
`l1[3]` = UART 0x40600000 的 4 KiB identity（S 模式下 `puts` 用）。

每个 slot 在访问前把 `s5` 设成“访问之后的 resume 标签”，trap handler 统一
`mepc = s5` 后 mret（S 模式的 trap 由硬件把 MPP 设回 S，mret 仍回 S）；
S 阶段结束时用 `ecall`（cause 9）回 M 模式继续。每个 slot 记录
`(是否到达, mcause, mtval)` 到 0x80090000 + 32*slot，最后五个 slot 全部
到达才打印 `PASS pr3424`，否则 `BUG pr3424`。

## 复现结果

| 项目 | 改前 (3fbc86fc) | 改后 (0b1b8ed1) |
|------|-----------------|-----------------|
| slot0  Sv39→PA 512 GiB | **reach=0, cause=5, mtval=0x40000000** | reach=1, cause=0 |
| slot1  Sv39→PA 8 GiB | reach=1, cause=0 | reach=1, cause=0 |
| slot2  M store PA 64 GiB | **reach=0, cause=7, mtval=0x1000000000** | reach=1, cause=0 |
| slot3  M store PA 512 GiB | **reach=0, cause=7, mtval=0x8000000000** | reach=1, cause=0 |
| slot4  M load PA 8 GiB | reach=1, cause=0 | reach=1, cause=0 |
| 程序判定 | `BUG pr3424` | `PASS pr3424` |
| 结束状态 | HIT GOOD TRAP @ 0x800003b8 | HIT GOOD TRAP @ 0x800003b8 |
| instrCnt / cycleCnt / IPC | 3,366 / 26,089 / 0.129020 | 3,359 / 25,905 / 0.129666 |
| 重复 3 次 | 3/3 完全相同 | 3/3 完全相同 |

改前两个失败点是同一类问题的两个层面：S 模式翻译到 PA 512 GiB 的 load 报
cause 5（翻译阶段的 af，mtval 是 VA），M 模式到 64/512 GiB 的 store 报
cause 7（PMA 的 access fault，mtval 是 PA）；改后同一程序全部通过，且
结束时的指令数/周期数与改前只差 7 条指令、184 个周期（差异来自 3 次 trap
的入口/恢复开销消失）。

## 波形证据

未抓 VCD。理由：本 PR 的两处改动都是“判据放宽”——

- PMA 部分是一条常量查表（`PMA.scala` 的 `addPMA` 区间）；
- MMU 部分的 `isAf` 与 PMA 的 access fault 在**改前**对同一笔访问都报
  cause 5/7、mtval 都是 VA，波形上也只会看到同一个 `ptw_resp.af` 或 PMA
  的 fault 脉冲，无法把两者拆开；
- 改后的差别是架构可见的“trap 有无”，已由两版日志逐 slot 的
  `reach/cause/mtval` 和 `PASS/BUG` 判定给出，重复 3 次一致。

`l1[0]` 这个叶 PTE 的 PPN 是 2^27×…（PA 512 GiB），可以直接对照
`MMUBundle.scala` 的 `isAf()` 与 `PMA.scala` 的区间常量复算；日志里
slot1 与 slot0 走的是同一条 walk、只差 PPN 高位，分叉点因此被固定在这条
判据上。

## 结论

`reproduced`。缺陷真实存在：改前 PA≥2^36 的 M 模式访问被 PMA 判成
access fault（store cause 7），Sv39 翻译到 PA≥2^39 的叶 PTE 被 `isAf`
判成 af（load cause 5）；修复版同一 bin 五条用例全部正常完成并打印
`PASS pr3424`，两版都 HIT GOOD TRAP、各自重复 3 次完全一致。

## 备注（测试设计上的诚实说明）

- **emu 选择**：修复提交本身没有 emu；用其后第 3 个提交 `0b1b8ed1` 的 emu，
  已用 `git merge-base --is-ancestor` 验证它包含 `4e811ad7`，且中间 3 个提交
  与 PMA/Sv39 无关。`0b1b8ed1` 同时是下一个 PR（#3428）的“缺陷版”emu，
  但相对本 PR 它是修复版。未使用 2024-07 的 July emu。
- **为什么 M 模式高地址只用 store**：本 emu 的 L2 TemporalPrefetch 有一个
  与本 PR 无关的断言——它在“录制”一笔地址 ≥ 2^36 的 data load 时断言失败
  （`TemporalPrefetch.scala:262 assert((record_data_in >> 6.U)(35,30) === 0.U)`）。
  该 emu 的 `constantin.txt` 不存在，`tp_triggerThres` 取默认值 1：
  **第一次 data load 只入队不录制，第二次及以后的 data load 都会被录制**；
  实测“普通 load + 高地址 load → 断言”，“普通 load + 高地址 store → 正常”
  （store 不训练该预取器）。所以程序只保留**一次**高地址 load（slot0，
  且它必须是全程序第一条 data load），PMA 部分改用 store 覆盖；这不影响
  PMA 的判据（load/store 走同一个区间检查）。单独测过 M 模式 load 到 64 GiB：
  改前 cause 5、改后正常完成，与 store 结论一致。
- **slot0 的 cause 5 语义**：改前既可能是 `isAf` 判的 af，也可能是 PMA 判的
  access fault——两者 cause 相同、mtval 都是 VA。程序用 slot1（同 walk、
  低 PPN）证明翻译通路本身可用，用 slot2/3 单独证明 PMA 的限制；`isAf`
  这一半的“改前必 fault / 改后不 fault”由 slot0 与 slot1 的对照固定。
- **PA ≥ 2^48 不在本程序范围**：地址位 48 及以上的输入会被截断（实测
  `0x1000000000000` 在改前/改后都表现为访问 0、成功返回），这是 48 位物理
  地址空间之外的实现定义行为，本 PR 不涉及。
- **为什么用 S 模式而不是 MPRV**：MPRV + MPP=S 只能保证“陷入前的第一次
  M 模式数据访问”被翻译，任何一次 trap 之后硬件把 MPP 写成 M，MPRV 立即
  失效；而且 trap handler 自身的数据访问也会被翻译，需要额外的 identity
  映射。S 模式 + 完整 identity 映射更干净（trap 回 M，mret 回 S 由硬件
  维持 MPP=S）。
- **复跑方法**：见 `复现说明.md`。
