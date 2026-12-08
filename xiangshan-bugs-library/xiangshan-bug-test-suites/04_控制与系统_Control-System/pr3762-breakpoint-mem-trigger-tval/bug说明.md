# #3762 访存触发点断点的 {m|s|vs}tval 应写触发地址，不再一律写 pc

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`fe52823c75afafcbdd2d1d828e1d613760ce8dc0`（2024-10-18，Xuan Hu，
  “fix(Breakpoint): memory trigger set {m|s|vs}tval with faulting address
  (#3762)”），8 个文件、+27/−11：
  `backend/Bundles.scala`、`backend/rob/Rob.scala`、
  `backend/fu/NewCSR/NewCSR.scala`、`backend/fu/wrapper/CSR.scala`、
  `TrapEntryMEvent.scala`、`TrapEntryHSEvent.scala`、`TrapEntryVSEvent.scala`、
  `CSREvent.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3762
- 清单条目（`build/index_101_200.tsv` 序号 137）：
  “load ∨ store ∨ atomic trigger memory breakpoint (A) ∧ isBpExcp (B) ∧
  ¬fetch breakpoint (C) ∧ enters M ∨ HS ∨ VS trap entry (D) ⇒
  {m|s|vs}tval gets pc instead of faulting address ⇒ tval value wrong;
  temporal relation not specified”
- Bug 版本 emu：`emu-5abd6e416adf885ad8bd9aa9ad10be69e9cd2687`
  （292,331,528 B，md5 `25ce659daaa26b2c371ec90514bd5ce0`）
- 修复版本 emu：`emu-fe52823c75afafcbdd2d1d828e1d613760ce8dc0`
  （292,520,192 B，md5 `bf681a67682e81f3df389b1b78d0353c`；2026-11-30 构建完成）
- 测试程序：`pr3762_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建）
- 类别：`debug/trigger` / trap 入口 / `mtval` 语义

## 缺陷（来自 diff）

`TrapEntryMEvent.scala:62-77`（HS/VS 版同构）：

```scala
// 改前：所有 breakpoint 都按“取指断点”填 pc
private val tvalFillPc       = (isFetchExcp || isFetchGuestExcp) && !fetchCrossPage || isBpExcp
private val tvalFillMemVaddr = isMemExcp
// 改后：区分取指断点与访存断点
private val isFetchBkpt = isBpExcp && in.isFetchBkpt
private val isMemBkpt   = isBpExcp && !in.isFetchBkpt
private val tvalFillPc       = ... || isFetchBkpt
private val tvalFillMemVaddr = isMemExcp || isMemBkpt
```

`Rob.scala:608` 新增 `isFetchBkpt := isEnqExcp && exceptionVec(EX_BP)`，
经 `CSR.scala`、`NewCSR.scala` 送入 `TrapEntry*Event`。访存触发点
（mcontrol LOAD/STORE/AMO 匹配）产生的 EX_BP 不来自取指/入队，
`isEnqExcp=0`，因此改前被当成取指断点，`mtval` 写成 pc；改后
`tvalFillMemVaddr` 生效，`mtval` 写触发地址。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：M 模式安装 `mcontrol6` 触发点（TYPE=6、ACTION=BreakpointExp、MATCH=EQ、`M=1`、`LOAD=1`）
- **C2**：`tdata2` 设为被 load 的地址 `0x80100000`，并置 `mstatus.MIE=1`
- **C3**：执行一条访问该地址的 `lw`，产生 EX_BP（cause 3）
- **C4**：比较 `mtval` 是 PC 还是被访问地址

### 原始说明

1. M 模式（或 HS/VS）用 `tselect/tdata1/tdata2` 装一个 `mcontrol6`
   （TYPE=6、ACTION=0 BreakpointExp、MATCH=0 EQ、`M=1`、`LOAD=1`），
   `tdata2` = 被 load 的地址 `0x8010_0000`，并置 `mstatus.MIE=1`
   （`triggerCanRaiseBpExp` 在 M 模式需要 MIE，`NewCSR.scala:1012`）；
2. 执行一条访问该地址的 `lw`：load 地址匹配 → EX_BP（cause 3）；
3. 改前 `mtval = pc`（`watch_ld` 的地址）；改后 `mtval = 0x8010_0000`。

## 测试程序

`pr3762_repro.S`：

1. M：`mtvec=trap_m`，先向 `0x8010_0000` 写入哨兵，再配置
   `tdata2 = 0x8010_0000`、`tdata1 = 0x6000000000000041`
   （type6 + M + LOAD；先写 tdata2，`memTriggerUpdate` 广播有两拍延迟），
   最后 `mstatus.MIE=1`；
2. `a1 = 0x8010_0000`，`watch_ld: lw a2, 0(a1)` 命中触发点；
3. `trap_m` 保存 `mcause/mepc/mtval` 到 s4/s5/s6 后打印，
   检查 `mcause==3`、`mepc==watch_ld`、`mtval==0x8010_0000`；
   全部满足打印 `PASS pr3762`，否则 `BUG pr3762`。

> 构造注意：本 emu 未实现 `tcontrol`（0x7a5），写它会先触发 illegal
> （cause 2、mtval 为指令编码）。改用 `mcontrol6` + `mstatus.MIE`
> 即可让 M 模式访存触发点 fire；早期 type=2 版本还会因缺 MTE 而不 fire
> （`NOFAULT`）。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `5abd6e41` | `PRE pr3762 memory trigger armed on 0x80100000`、`TRAP cause/mepc/mtval: 0x0000000000000003 / 0x000000008000006e / 0x000000008000006e`、`BUG pr3762 memory-trigger breakpoint tval is wrong` | HIT GOOD TRAP，pc 0x8000022a，instrCnt=1,098，cycleCnt=15,289 |
| fix emu `fe52823c` | `PRE pr3762 memory trigger armed on 0x80100000`、`TRAP cause/mepc/mtval: 0x0000000000000003 / 0x000000008000006e / 0x0000000080100000`、`PASS pr3762 memory-trigger breakpoint tval is the faulting address` | HIT GOOD TRAP，pc 0x8000022a，instrCnt=1,177，cycleCnt=15,911 |

`0x8000006e` 是 `watch_ld`（`lw a2,0(a1)`）的地址：`mcause=3`（断点）、
`mepc` 正确，但 `mtval` 也等于 pc 而不是 `0x80100000`，与“所有
breakpoint 都按取指断点填 pc”的改前逻辑一致。

## 结论

**`reproduced`**（已复现）。

- 改前 `5abd6e41`：`mcause=3`、`mepc=0x8000006e` 正确，但 `mtval` 也填成
  `0x8000006e`（pc），不是触发地址 `0x80100000`；
- 改后 `fe52823c`：同一程序 `mcause=3`、`mepc=0x8000006e` 不变，`mtval`
  变为 `0x80100000`，与 issue 期望的“访存断点 tval 为触发地址”一致；
- 判定只看 `mtval`：bug 版判 BUG，fix 版判 PASS。

## 备注

- 本行 bug/fix 恰好是 #3758 fix（`5abd6e41`）→ #3762 fix（`fe52823c`）
  的相邻提交，RTL 差异即上述 `isFetchBkpt` 引入；
- 该修复同时覆盖 M/HS/VS 三个 trap 入口，本程序只走 M 入口，
  因为 emu 上 M 模式触发点路径最短、判定最直接。
