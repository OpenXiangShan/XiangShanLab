# #3803 AtomicsUnit：地址对齐的 AMO 触发断点后仍然执行了访存

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`b0a600509b591311a6272a89ae266b38f6821614`
  （2024-10-30 09:56:49 +0800，Guanghui Cheng，
  “fix(AtomicsUnit): Assert `atom_override_xtval` when trigger fire. (#3803)”）
  1 个文件、+5/−3：`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3803
- 清单条目（`build/index_101_200.tsv` 序号 146，`build/desc_101_200.tsv` 第 47 行）：
  “AMO instruction (A) ∧ trigger fires (dmode ∨ breakpoint) (B) ∧
  ¬address_misaligned (C) ⇒ enters TLB-wait branch without overriding
  atom_override_xtval ⇒ assertion failure or wrong xtval; temporal relation
  not specified”
- Bug 版本 emu：`emu-1aa5dabf406efe9cc6f166be1882188fe3ed1e24`
  （291,695,624 B，md5 `ed9cd34b9a4a226a295d5c4890bd456b`；修复提交的直接父提交）
- 修复版本 emu：`emu-b0a600509b591311a6272a89ae266b38f6821614`
  （291,272,376 B，md5 `2fb5fe2baf702f10a73f7949263cff3c`）
- 测试程序：`pr3803_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3803_repro.baseline.log`、`pr3803_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mem` / `atomics`（AMO + 断点触发）

## 缺陷（来自 diff）

AtomicsUnit 的 FSM 里，在 `s_pm` 状态根据 `io.dtlb.resp` 的结果决定是
`state := s_cache_req`（真正向 dcache 发请求）还是 `s_finish`。改前
（`1aa5dabf`，`AtomicsUnit.scala:231-241`）只有地址不对齐才会直接
`s_finish`：

```scala
exceptionVec(breakPoint) := TriggerAction.isExp(triggerAction)
trigger                  := triggerAction

when (!io.dtlb.resp.bits.miss) {
  io.out.bits.uop.debugInfo.tlbRespTime := GTimer()
  when (!addrAligned) {
    // NOTE: when addrAligned, do not need to wait tlb actually
    // check for miss aligned exceptions, tlb exception are checked next cycle for timing
    // if there are exceptions, no need to execute it
    state := s_finish
    out_valid := true.B
    atom_override_xtval := true.B
  } .otherwise {
    state := s_pm
  }
}
```

而 `s_pm` 里只把页错误/访问错误当作“终止条件”，不看
`exceptionVec(breakPoint)`：

```scala
val exception_va = exceptionVec(storePageFault) || exceptionVec(loadPageFault) ||
  exceptionVec(storeGuestPageFault) || exceptionVec(loadGuestPageFault) ||
  exceptionVec(storeAccessFault) || exceptionVec(loadAccessFault)
val exception_pa = pmp.st || pmp.ld || pmp.mmio
when (exception_va || exception_pa) {
  state := s_finish
  out_valid := true.B
  atom_override_xtval := true.B
}.otherwise {
  state := Mux(sbuffer_empty, s_cache_req, s_wait_flush_sbuffer_resp);
}
```

于是**地址对齐**的 AMO 即使触发了断点（`exceptionVec(breakPoint)=1`），
也会走进 `s_pm → s_cache_req`，把 AMO 真正发到 dcache，内存被改写；
并且这条路径上 `atom_override_xtval` 没有被置位，目标寄存器的 Xtval
回写也不是“触发值”。

改后（`b0a60050`）新增两个信号并把它们并入 `s_finish` 条件：

```scala
val triggerDebugMode  = TriggerAction.isDmode(triggerAction)
val triggerBreakpoint = TriggerAction.isExp(triggerAction)
...
when (!addrAligned || triggerDebugMode || triggerBreakpoint) {
  // NOTE: when addrAligned or trigger fire, do not need to wait tlb actually
  state := s_finish
  out_valid := true.B
  atom_override_xtval := true.B
}
```

即：触发 fire（dmode 或断点）时 AMO 立即结束，不再发 dcache 请求，同时
断言 `atom_override_xtval`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：一条**地址对齐**的 `amoadd.d`（本测试地址 `0x8010_0000`，8 B 对齐）；
- **C2**：`mstatus.MIE = 1`（M 模式下 `triggerCanRaiseBpExp` 需要它， `NewCSR.scala:1012`）；
- **C3**：AMO 执行前内存初值 `0x100`，AMO 加 `0x55`。

以下条目是对照/排除项，不参与 Trigger：

- 该地址上挂一个 `mcontrol6` store 触发（`tdata1 = 0x6000_0000_0000_0042`： TYPE=6、M=1、STORE=1、ACTION=BreakpointExp、MATCH=EQ；`tdata2 = 0x8010_0000`）；

### 原始说明

1. 一条**地址对齐**的 `amoadd.d`（本测试地址 `0x8010_0000`，8 B 对齐）；
2. 该地址上挂一个 `mcontrol6` store 触发（`tdata1 = 0x6000_0000_0000_0042`：
   TYPE=6、M=1、STORE=1、ACTION=BreakpointExp、MATCH=EQ；`tdata2 = 0x8010_0000`）；
3. `mstatus.MIE = 1`（M 模式下 `triggerCanRaiseBpExp` 需要它，
   `NewCSR.scala:1012`）；
4. AMO 执行前内存初值 `0x100`，AMO 加 `0x55`。

两版 RTL 都会在 AMO 上取到断点异常（`mcause=3`，`mepc` 指向 AMO 本身，
程序对此做了检查，排除跑飞）。区别在**内存副作用**：

- 改前：AMO 已被 dcache 执行，`0x8010_0000 == 0x155` → `BUG`；
- 改后：AMO 被抑制，`0x8010_0000 == 0x100` → `PASS`。

## 测试程序

`pr3803_repro.S`，M 模式：

| 步骤 | 内容 |
|------|------|
| 1 | 写 `mtvec`、`pmpaddr0=0x3FFF_FFFF_FFFF`、`pmpcfg0=0x0F` |
| 2 | `0x8010_0000` 写初值 `0x100` |
| 3 | `tselect=0`；先写 `tdata2=0x8010_0000`，再写 `tdata1`（TYPE=6、M、STORE、BPExp、EQ） |
| 4 | 24 条 `nop`（`memTriggerUpdate` 是 `RegNext(RegNext(...))` 广播，留够延迟；先写 tdata2 保证广播时两个值都已更新） |
| 5 | `mstatus.MIE=1` |
| 6 | `0x8000_0100` 处执行 `amoadd.d a1, s1, (t2)`（`mr_amo`） |

M trap handler（`0x8000_0114`）检查 `mcause==3` 且 `mepc==mr_amo`，
然后读 `0x8010_0000`：

- `== 0x100` → `PASS pr3803 trigger on aligned AMO: memory op suppressed, memory unchanged`
- `== 0x155` → `BUG pr3803 trigger on aligned AMO: AMO still executed before the breakpoint trap`
- 其它 → `ERROR pr3803 unexpected mcause/mepc/memory value`

只置 STORE=1（不置 LOAD），所以 handler 里的判定 `ld` 不会再次触发。

构建与运行见 `复现说明.md`。
`pr3803_repro.bin` 1,090 B。符号：`_start=0x8000_0000`、`mr_amo=0x8000_0100`、
`m_trap=0x8000_0114`、`halt=0x8000_0300`、`AMO_ADDR=0x8010_0000`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `1aa5dabf` | `IN_M`、`TDATA1 0x6000000000000042`、`MEMVAL 0x0000000000000155`、`BUG pr3803 trigger on aligned AMO: AMO still executed before the breakpoint trap` | HIT GOOD TRAP，pc 0x80000302，instrCnt=890，cycleCnt=13,901 |
| fix emu `b0a60050` | `IN_M`、`TDATA1 0x6000000000000042`、`MEMVAL 0x0000000000000100`、`PASS pr3803 trigger on aligned AMO: memory op suppressed, memory unchanged` | HIT GOOD TRAP，pc 0x80000302，instrCnt=858，cycleCnt=13,601 |

- bug 版 `TDATA1` 回读等于写入值，确认触发确实生效（不是“触发没挂上”的
  假 BUG）；`MEMVAL=0x155` 说明断点 trap 已取（handler 的 `mcause/mepc`
  检查通过），但 AMO 仍被 dcache 执行，内存从 `0x100` 变为 `0x155`，
  与 diff 描述的“对齐 AMO 绕过 `s_finish`”一致；
- 程序在 handler 里先比对 `mcause==3 && mepc==mr_amo`，任一条不符走
  `FAIL_MTRAP`，因此不会把别的异常误判成 BUG。

## 结论

`reproduced`：同一程序在两版 RTL 上架构可区分——bug 版（`1aa5dabf`）
`MEMVAL 0x155` 并打印 `BUG`，说明断点 trap 已取但 AMO 仍被 dcache 执行；
fix 版（`b0a60050`）`MEMVAL 0x100` 并打印 `PASS`，AMO 被抑制、内存未被
改写；两版都 `HIT GOOD TRAP`（pc 0x80000302），且 handler 内的
`mcause==3 && mepc==mr_amo` 检查在两版均通过，排除误判。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-1aa5dabf406efe9cc6f166be1882188fe3ed1e24` | `ABORT` | `  mtval different at pc = 0x00800000fc, right= 0x0000000080100000, wrong = 0x458eda4a17db053b` |
| 对照版 `emu-b0a600509b591311a6272a89ae266b38f6821614` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000302` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3803_repro.baseline.difftest.log`，对照版见
`log/pr3803_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
