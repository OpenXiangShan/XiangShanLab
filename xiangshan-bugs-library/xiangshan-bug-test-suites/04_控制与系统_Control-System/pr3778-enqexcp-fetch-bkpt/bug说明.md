# #3778 isEnqExcp 只能在写回异常合并时清零，否则取指断点在提交时丢失 pc 语义

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`ec6936cb17e9367481ebd875105aaa7e95a0c440`
  （2024-10-24，Xuan Hu，
  “fix(VecExcp): isEnqExcp should be set 0 when writeback has older
  exception (#3778)”），1 个文件、+1/−1：
  `backend/rob/ExceptionGen.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3778
- 清单条目（`build/index_101_200.tsv` 序号 141）：
  “writeback exception (A) ∧ older exception same cycle (B) ⇒
  current.isEnqExcp not cleared ⇒ stale exception enqueue flag ⇒
  exception duplicated or misreported; A=B (same cycle)”
- Bug 版本 emu：`emu-71c0165fa5c2925e0bf31c3cf0e308e3292f71e9`
  （292,835,152 B，md5 `6d787fc54b6750d3186c598fb1d74534`）
- 修复版本 emu：`emu-ec6936cb17e9367481ebd875105aaa7e95a0c440`
  （292,732,608 B，md5 `c4c00b329cabe1d56c8099392a761f7d`；2026-11-30 构建完成）
- 测试程序：`pr3778_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建）
- 类别：`debug/trigger` / ROB 异常生成 / `isEnqExcp` 生命周期

## 缺陷（来自 diff）

`ExceptionGen.scala:145-151`：

```scala
// 改前：只要 currentValid，就每拍无条件清零
when (currentValid) {
  when (s1_out_valid && !s1_flush) {
    ... // 合并写回异常
  }
  current.isEnqExcp := false.B        // ← 无条件、每拍
}.elsewhen (s1_out_valid && !s1_flush) {
  currentValid := true.B
  current := s1_out_bits
}
// 改后：只在实际合并写回异常的那个分支里清零
when (currentValid) {
  when (s1_out_valid && !s1_flush) {
    ...
    current.isEnqExcp := false.B
  }
}...
```

`isEnqExcp` 由 `Rob.scala:1152`
`exceptionGen.io.enq(i).bits.isEnqExcp := io.enq.req(i).bits.hasException`
在入队时置 1，表示“该异常在入队时就已知（取指/解码阶段）”。
改前它在 current 建立后的下一拍就被清掉，真正提交时已经是 0；
而 #3769 之后的 `Rob.isPcBkpt = EX_BP && (isEnqExcp || trigger === None)`：
指令地址触发点（`trigger != None`）的 EX_BP 来自入队异常，改前
`isEnqExcp` 已死，`isPcBkpt=0`，`TrapEntry*` 把断点当访存断点，
`mtval` 写访存地址（取指断点处为 0）而不是断点 pc。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：M 模式安装指令地址匹配触发点（`mcontrol6`、`EXECUTE=1`、`M=1`、`ACTION=BreakpointExp`）
- **C2**：`tdata2` 设为目标指令地址，并置 `mstatus.MIE=1`
- **C3**：取指命中该地址，入队 EX_BP（cause 3）且 `trigger != None`
- **C4**：比较提交时 `isEnqExcp` 是否仍有效、`mtval` 是否为该 PC

### 原始说明

1. M 模式装一个指令地址匹配触发点（`mcontrol6` TYPE=6、`EXECUTE=1`、
   `M=1`、`ACTION=0` BreakpointExp），`tdata2` = 目标指令地址，并置
   `mstatus.MIE=1`（M 模式 `triggerCanRaiseBpExp` 需要）；
2. 取指命中 `tag_insn` → 入队异常 EX_BP（cause 3），`trigger != None`；
3. 改前提交时 `isEnqExcp=0` → `isPcBkpt=0` → `mtval=0`；
   改后 `isEnqExcp=1` → `isPcBkpt=1` → `mtval=tag_insn` 的 pc。

## 测试程序

`pr3778_repro.S`：

1. M：`mtvec=trap_m`，`tselect=0`，`tdata2=tag_insn`、
   `tdata1=0x6000000000000044`（type6 + M + EXECUTE）、`mstatus.MIE=1`；
2. 打印 `PRE`，`tag_insn: addi s0,s0,1`（不应完成）；
3. `trap_m` 保存 `mcause/mepc/mtval` 到 s4/s5/s6 后打印；
   判定 `mcause==3`、`mepc==tag_insn`、`mtval==mepc`：
   全部满足 → `PASS pr3778`，否则 → `BUG pr3778`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `71c0165f` | `PRE pr3778 instruction trigger armed on tag_insn`、`TRAP cause/mepc/mtval: 0x0000000000000003 / 0x0000000080000050 / 0x4919b8996ac393e4`、`BUG pr3778 fetch breakpoint tval lost the pc (isEnqExcp cleared too early)` | HIT GOOD TRAP，pc 0x80000204，instrCnt=1,221，cycleCnt=16,344 |
| fix emu `ec6936cb` | `PRE pr3778 instruction trigger armed on tag_insn`、`TRAP cause/mepc/mtval: 0x0000000000000003 / 0x0000000080000050 / 0x0000000080000050`、`PASS pr3778 fetch breakpoint tval carries the pc (isEnqExcp alive at commit)` | HIT GOOD TRAP，pc 0x80000204，instrCnt=1,227，cycleCnt=16,423 |

`0x80000050` 是 `tag_insn`。`mcause=3`、`mepc` 正确，但 `mtval` 既不是
断点 pc 也不是 0，而是一个脏的 mem vaddr 值——取指断点被当成访存断点，
`tvalFillMemVaddr` 取了无效的访存地址。判定只要求 `mtval==mepc`，
实测不满足，故为 `BUG`。

> 构造注意：与 #3762 相同，本 emu 未实现 `tcontrol`（0x7a5），早期
> 版本写它会先触发 illegal（cause 2、mtval 为指令编码）。改用
> `mcontrol6` + `mstatus.MIE` 后触发点正常 fire。

## 结论

**`reproduced`**（已复现）。

- 改前 `71c0165f`：`mcause=3`、`mepc=0x80000050`（`tag_insn`），但 `mtval`
  是脏的 mem vaddr `0x4919b8996ac393e4`，`mtval != mepc`；
- 改后 `ec6936cb`：同一程序 `mcause=3`、`mepc=0x80000050` 不变，`mtval`
  变为 `0x80000050`，与 `mepc` 相等，符合取指断点 tval=pc 的语义；
- bug 版日志中的 vaddr 每次运行可能不同（未初始化/脏值），判定条件是
  `mtval==mepc`，与该随机性无关。

## 备注

- bug emu `71c0165f` 是 #3772 的修复版本，已包含 #3769 的
  `isPcBkpt` 逻辑，因此本测试直接观测的是 #3778 这一行；
- 该修复与清单描述方向一致：`isEnqExcp` 必须在“写回有更老异常”合并时
  才清零，而不是每拍清零；
- 修复 emu `ec6936cb` 已构建完成并实测 PASS。
