# #3769 ebreak 的 {m|s|vs}tval 应写 pc：用 isPcBkpt 覆盖 trigger==None 的 EX_BP

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`257429298d0d77a514faf93bc02ced784b78d5fe`
  （2024-10-21，Xuan Hu，
  “fix(Ebreak): use isPcBkpt to hold exception raised by ebreak (#3769)”），
  3 个文件、+8/−4：`backend/Bundles.scala`、`backend/rob/Rob.scala`、
  `backend/fu/wrapper/CSR.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3769
- 清单条目（`build/index_101_200.tsv` 序号 138）：
  “EX_BP (A) ∧ trigger != TriggerAction.None (B) ∧ isFetchBkpt also requires
  isEnqExcp (C) ⇒ isPcBkpt=0 ⇒ {m|s|vs}tval written with memory address
  instead of breakpoint pc; temporal relation not specified”
- Bug 版本 emu：`emu-78f118b099c6db46f93fb54572424608b4d1e5f4`
  （293,021,752 B，md5 `1e195f372fdbc70c0334b97a56d71838`）
- 修复版本 emu：`emu-257429298d0d77a514faf93bc02ced784b78d5fe`
  （292,795,584 B，md5 `b76f99ac2ee6d519252147f95679e862`）
- 测试程序：`pr3769_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建）
- 运行日志：`pr3769_repro.baseline.log`、`pr3769_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`debug/trigger` / trap 入口 / `mtval` 语义

## 缺陷（来自 diff）

`Rob.scala:608`：

```scala
// 改前：只有“入队异常”里的 EX_BP 才算 pc 断点
io.exception.bits.isFetchBkpt := RegEnable(
  exceptionDataRead.bits.isEnqExcp && exceptionDataRead.bits.exceptionVec(ExceptionNO.EX_BP),
  exceptionHappen)
// 改后：重命名为 isPcBkpt，并覆盖 trigger == None 的 EX_BP（即 ebreak）
io.exception.bits.isPcBkpt := RegEnable(
  exceptionDataRead.bits.exceptionVec(ExceptionNO.EX_BP) && (
    exceptionDataRead.bits.isEnqExcp ||
    exceptionDataRead.bits.trigger === TriggerAction.None
  ), exceptionHappen)
```

`CSR.scala:119` 把 `isPcBkpt` 接到 `trap.bits.isFetchBkpt`，
`TrapEntryMEvent/HS/VS` 用它决定 `tvalFillPc`。

普通 `ebreak` 的 EX_BP 在执行级产生，`isEnqExcp=0`、`trigger=None`：
改前 `isFetchBkpt=0`、`tvalFillMemVaddr` 也不成立（不是访存异常），
`mtval` 最终写 0；改后 `isPcBkpt=1`，`mtval` 写 ebreak 的 pc。
（RISC-V 允许软件断点的 xtval 写 0 或 pc；本核选择写 pc。）

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：M 模式执行一条 `ebreak`，无任何 trigger 打开；
- **C2**：产生 breakpoint（cause 3），`mepc = ebreak` 的地址；

## 测试程序

`pr3769_repro.S`：

1. M：`mtvec=trap_m`，打印 `PRE`，执行 `ebrk_insn: ebreak`；
2. `trap_m` 先把 `mcause/mepc/mtval` 存 s4/s5/s6（`puthex` 会破坏
   t0-t6/a0-a1），再打印；
3. 判定：`mcause==3`、`mepc==ebrk_insn`、`mtval==mepc` → `PASS pr3769`；
   任一不满足 → `BUG pr3769`。

## 复现结果

`-C 3000000`，两版同一份 `.bin`（`ebrk_insn = 0x80000022`）：

| 运行 | 关键输出（cause / mepc / mtval） | 结果 |
|---|---|---|
| bug emu `78f118b0` | `0x3` / `0x80000022` / `0x4919b8996ac393e4`；`BUG pr3769 ebreak mtval is not the pc` | HIT GOOD TRAP，pc 0x800001d6 |
| fix emu `25742929` | `0x3` / `0x80000022` / `0x80000022`；`PASS pr3769 ebreak mtval carries the pc` | HIT GOOD TRAP，pc 0x800001d6 |

- 两版 `mcause=3`（breakpoint）、`mepc=0x80000022`（`ebreak` 地址）一致，
  差异只在 `mtval`：
  - 改前 `mtval=0x4919b8996ac393e4`，是无关的残留值（不是 pc，也不是
    固定 0；程序判定只要求 `mtval == mepc`，与具体残留值无关），
  - 改后 `mtval=mepc=0x80000022`。
- 两版结束 pc 相同，无其他差异。

## 结论

**`reproduced`**（已复现）：改前 ebreak 的 `mtval` 因 `isFetchBkpt=0`
且非访存异常而写成无关值；改后 `isPcBkpt` 在 `trigger==None` 时也置 1，
`mtval` 写断点 pc。

## 备注

- 两个 emu 均已构建完成，可直接跑这唯一的测试；
- 不打开任何 trigger，避免和 #3762 的访存触发点路径混淆；
- 本修复同时改 M/HS/VS 的 tval 选择，但 M 模式路径最短且无虚拟化干扰。
