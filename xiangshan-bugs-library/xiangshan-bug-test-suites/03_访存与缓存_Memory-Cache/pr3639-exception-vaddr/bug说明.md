# #3639 LSU：翻译后检测到的异常，`*tval` 未按模式扩展（非规范虚拟地址）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`46e9ee74b05bff567ec23c58a1dde7151176258f`
  （2024-09-27 10:41:06 +0800，Haoyuan Feng，
  “fix(exception): fix exception vaddr generate logic (#3639)”），
  18 个文件、+164/−40：`L2Top.scala`、`backend/MemBlock.scala`、
  `mem/MemCommon.scala`、`mem/lsqueue/*`、`mem/pipeline/{LoadUnit,StoreUnit}.scala`、
  `mem/vector/*` 等
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3639
- 清单条目（`build/manifest.tsv` 第 94 行 / 序号 93）：
  “出现 Bug 时的 RTL 版本号 `bbaa6b7caaea546354d49f5179a8159f8e4bacdc`”
- Bug 版本 emu：`emu-bbaa6b7caaea546354d49f5179a8159f8e4bacdc`
  （291,912,240 B，md5 `fe433167c8619391a311791c5cdc5c30`）
- 反向对照 emu：`emu-46e9ee74b05bff567ec23c58a1dde7151176258f`
  （291,656,984 B，md5 `653c4a7029c42d50724e68c0fcd1f9b6`）
- 测试程序：`pr3639_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3639_repro.baseline.log`、`pr3639_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mmu` / LSU 异常虚拟地址（架构态 `stval`）

## 缺陷（来自 diff）

`MemBlock.scala` 里，LSU 把异常指令的虚拟地址送给 OOO 用于 `*tval`：

```scala
- io.mem_to_ooo.lsqio.vaddr := RegNext(Mux(
-   atomicsException, atomicsExceptionAddress,
-   Mux(misalignBufExceptionOverwrite, misalignBufExceptionVaddr,
-       Mux(vSegmentException, vSegmentExceptionVaddr, lsq.io.exceptionAddr.vaddr))))
+ val exceptionVaddr = Mux(...)          // 同上选择，不加 RegNext
+ val exceptionVaNeedExt = !atomicsException &&
+   (misalignBufExceptionOverwrite ||
+     (!vSegmentException && lsq.io.exceptionAddr.vaNeedExt))
+ io.mem_to_ooo.lsqio.vaddr := RegNext(GenExceptionVa(mode, isVirt,
+   exceptionVaNeedExt, satp, vsatp, hgatp, exceptionVaddr))
```

`GenExceptionVa` 按当前分页模式扩展截断后的地址：

```scala
val bareAddr   = ZeroExt(vaddr(PAddrBits - 1, 0), XLEN)     // 48 位裸地址
val sv39Addr   = SignExt(vaddr.take(39), XLEN)              // Sv39：符号扩展
val sv39x4Addr = ZeroExt(vaddr.take(39 + 2), XLEN)          // Sv39x4：零扩展
val sv48Addr   = SignExt(vaddr.take(48), XLEN)
val sv48x4Addr = ZeroExt(vaddr.take(48 + 2), XLEN)
...
```

改前，翻译之后才检测到的异常（页错误、访问错误等）直接把内部 48/50 位
`vaddr` 写进 `*tval`，高半区地址被**零扩展**成非规范值。修复按
`satp/vsatp/hgatp` 的模式做符号/零扩展（并在 L2Top 里把
`l2_tlb_req.resp.bits.excp` 的 `gpf/pf/af` 逐字段连接，原先是整包 `<>`）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：Sv39 S 模式，错误在翻译完成之后才被检测为页错误
- **C2**：故障 VA 位于高半区（bit[63:39] 全 1，低 50 位截断会丢失符号信息）
- **C3**：用未对齐跨页 `ld` 经过 misalign buffer，使第二个半访问落在无效 PTE 上
- **C4**：比较 `stval`/`mtval` 是零扩展还是符号扩展

翻译前就检测到的 pre-af/pre-pf/pre-gpf 不走 `GenExceptionVa`，不触发本差异。

### 原始说明

| 条件 | 旧值 | 新值 | 可观测输出 |
|---|---|---|---|
| Sv39 S 模式，某个访问在**翻译之后**才报页错误，且故障 VA 位于高半区（bit[63:39] 全 1，低 50 位截断后 bit[39] 丢失符号信息） | `*tval` = 零扩展的 50 位内部 vaddr（0x0003FFC000001000） | `*tval` = `SignExt(va[38:0])`（0xFFFFFFC000001000） | `stval` / `mtval` 值不同 |

关键点是「翻译后报错」：如果错误在翻译前就被检测到（pre-af/pre-pf/pre-gpf），
按 PR 说明应保留原始 vaddr，不走 `GenExceptionVa`。构造上用**未对齐跨页
访存**：misalign buffer 把一条 `ld` 拆成两半，第二个半访问落在无效 PTE 上，
属于翻译后的页错误，且走 `misalignBufExceptionOverwrite` 路径
（`exceptionVaNeedExt = true`）。

## 测试程序

`pr3639_repro.S`：

- Sv39，S 模式（M 模式建表后 `mret` 到 S），`medeleg` 把页错误等委托给 S；
- `VA_A = 0xFFFFFFC000000000`，`VA_B = VA_A + 0x1000`；
  页表：`root[256] -> L1 -> L0`，`L0[0]` 映射 `VA_A -> PA 0x80018000`，
  `L0[1] = 0`（`VA_B` 无效）；
- 先做一次对齐的 `ld`（不 trap，阴性对照），再在 `VA_A + 0xffe` 处做
  8 字节未对齐 `ld`：跨 16B 边界并跨页，第二半落在 `VA_B`；
- S 模式 trap handler 记录 `scause/stval`、`sepc += 4` 跳过故障指令；
- 判定：`traps == 1`、`scause == 13`（load page fault）、
  `stval == VA_B`（规范地址）→ `PASS pr3639`，否则 `BUG`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `bbaa6b7c` | `scause 0x…d`，`stval 0x0003ffc000001000`，`traps 0x1`，`BUG pr3639 stval is not the canonical faulting va` | HIT GOOD TRAP，pc 0x80000332，instrCnt 1,088 / cycleCnt 15,222（Host 16,546 ms） |
| fix emu `46e9ee74` | `scause 0x…d`，`stval 0xffffffc000001000`，`traps 0x1`，`PASS pr3639` | HIT GOOD TRAP，pc 0x80000332，instrCnt 902 / cycleCnt 13,756（Host 12,034 ms） |

同一个 `pr3639_repro.bin`：两版 `scause`、trap 次数、结束 pc 完全相同，
只有 `stval` 从截断零扩展值变成规范的符号扩展值——与 diff 的目标行为一致。
`instrCnt` 相差 186 是因为两版打印的结论串长度不同
（`BUG pr3639 stval is not the canonical faulting va` 比 `PASS pr3639` 长
37 个字符，`puts` 每字符数次指令），不是执行路径差异。

## 波形证据

本项没有取波形：可观测输出（`stval`）本身就是 diff 改动点的直接结果，
两版日志已经给出同一条指令、同一种异常的两种 `*tval`。改动的信号路径是
`MemBlock.io.mem_to_ooo.lsqio.vaddr`（最终进 `TrapEntry` 的 `*tval`），
触发拍即该未对齐 `ld` 的页错误写回拍。

## 结论

**`reproduced`**（已复现）。

- bug 版本：`stval = 0x0003ffc000001000`（截断后零扩展），程序打印 BUG；
- 修复版本：`stval = 0xffffffc000001000`（Sv39 符号扩展），同一个 bin 打印 PASS；
- 机制与 diff 一致：翻译后异常走 `GenExceptionVa('Sv39')`，
  由 misalign buffer 的跨页半访问提供「翻译后页错误 + vaNeedExt」条件。

## 备注

- 该修复提交的父提交即 bug 版本 `bbaa6b7c`，两版 emu 的 RTL 差别只有
  `46e9ee74` 这一个提交（`git log bbaa6b7c..46e9ee74` 只有一行）。
- 该 emu 以 `EMU_TRACE=1` 构建，日志末尾约 4.8 MB `[PERF ]` 段属正常输出。
- 未对齐 `ld` 的拆分与故障半访问由 misalign buffer 保证确定性；
  基线重复运行得到相同的 `stval`、cycleCnt。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-bbaa6b7caaea546354d49f5179a8159f8e4bacdc` | `ABORT` | `  stval different at pc = 0x0080000206, right= 0xffffffc000001000, wrong = 0x0003ffc000001000` |
| 对照版 `emu-46e9ee74b05bff567ec23c58a1dde7151176258f` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000332` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3639_repro.baseline.difftest.log`，对照版见
`log/pr3639_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
