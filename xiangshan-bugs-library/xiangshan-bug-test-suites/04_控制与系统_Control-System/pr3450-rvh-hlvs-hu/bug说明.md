# #3450 NewCSR, RVH: U 模式 HLV/HSV 的 hstatus.HU 判断取反——HU=0 时放行、HU=1 时误报非法指令

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`e252fdaed57134f62de288efb07ed03295eeba80`（author 2024-08-30
  18:29:26，commit 2024-08-31 23:00:43，“fix(NewCSR, RVH): fix the check of
  hypervisor load/store instruction when hstatus.hu is valid”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3450
- 改动：1 个文件，+1/−1
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-c1a1e23225dea97ffa481ce024f9636dcb8fd682`
  （RTL `c1a1e232`，2024-08-30 19:12，#3449；它是修复提交的**直接父提交**，
  `git log -1 --format=%P e252fdaed5` = `c1a1e23225d…`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-e252fdaed57134f62de288efb07ed03295eeba80`
  （RTL 就是修复提交本身）
- 测试程序：`pr3450_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3450_repro.baseline.log`（改前）、`pr3450_repro.fixed.log`
  （改后；保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`rvh` / `csr` / `illegal-inst`（HLV/HSV 合法性判定，架构可观测）

## 缺陷（来自 diff）

`NewCSR.scala` 里 `illegalInst.hlsv` 是 U 模式（V=0）下 HLV/HLVX/HSV 的
非法指令判据：

```scala
// 改前（c1a1e232）
io.toDecode.illegalInst.hlsv := isModeHU &&  hstatus.regOut.HU
// 改后（e252fdaed5）
io.toDecode.illegalInst.hlsv := isModeHU && !hstatus.regOut.HU
```

相关定义：

- `isModeHU`：U 模式且 V=0（`CSRBundles.scala:128`，
  `WireInit(!self.isVirtual && noPrefix(PrvmIsU()))`）；
- `hstatus.HU`：hstatus bit9（`HypervisorLevel.scala:237`，
  `RW(9)`，“Permit virtual load and store instructions in U-mode when
  set.”；可写掩码 `hstatusWMask = 0x7003c0` 覆盖 bit9）；
- `DecodeUnit.scala:912-913` 把这个信号落到具体指令上：

```scala
io.fromCSR.illegalInst.hlsv && FuType.FuTypeOrR(decodedInst.fuType, FuType.ldu)
  && (LSUOpType.isHlv(...) || LSUOpType.isHlvx(...)) ||
io.fromCSR.illegalInst.hlsv && FuType.FuTypeOrR(decodedInst.fuType, FuType.stu)
  && LSUOpType.isHsv(...)
```

H 扩展规定：U 模式执行 HLV/HSV，只有 `hstatus.HU=1` 才合法；HU=0 必须报
非法指令（cause 2）。改前条件写成 `isModeHU && HU`，行为整个反过来：

| `isModeHU`（U 模式） | `hstatus.HU` | 规范 | 改前 `illegalInst.hlsv` | 改后 |
|---|---|---|---|---|
| 1 | 0 | 非法 | **0（放行）** | 1 |
| 1 | 1 | 合法 | **1（误报）** | 0 |

manifest 里该行的判据写作：`hstatus.HU=0 (A) ∧ HLV/HSV executed (B) ⇒
illegalInst.hlsv condition inverted ⇒ no illegal instruction reported ∧
hstatus.HU=1 wrongly reports it`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5

共 5 个条件必须同时成立。

- **C1**：处理器处于 U 模式且 V=0（`isModeHU`）；`hstatus.HU` 由 M 模式写 （`CSRPermitModule` 的 accessTable 中 `b0_11_10` = M access H 为合法）；
- **C2**：`medeleg = mideleg = 0`：U 模式的非法指令/ecall 全部升级到 M，便于在 M 侧读 `mcause/mtval`；
- **C3**：PMP 全开（`pmpcfg0 = 0x1f`、`pmpaddr0 = -1`），U 模式取指/访存不被拦；
- **C4**：`satp = hgatp = 0`（bare）：HLV/HSV 的地址转换不失败，两版唯一的差别 就是 `illegalInst.hlsv` 这一个门；
- **C5**：HLV/HSV 用 `.word` 编码（工具链 `-march=rv64gcv` 不含 H，汇编器不认 助记符）；该 RTL 的 decode 表无条件识别这组编码，不依赖 `misa.H`。

### 原始说明

- 处理器处于 U 模式且 V=0（`isModeHU`）；`hstatus.HU` 由 M 模式写
  （`CSRPermitModule` 的 accessTable 中 `b0_11_10` = M access H 为合法）；
- `medeleg = mideleg = 0`：U 模式的非法指令/ecall 全部升级到 M，便于在
  M 侧读 `mcause/mtval`；
- PMP 全开（`pmpcfg0 = 0x1f`、`pmpaddr0 = -1`），U 模式取指/访存不被拦；
- `satp = hgatp = 0`（bare）：HLV/HSV 的地址转换不失败，两版唯一的差别
  就是 `illegalInst.hlsv` 这一个门；
- HLV/HSV 用 `.word` 编码（工具链 `-march=rv64gcv` 不含 H，汇编器不认
  助记符）；该 RTL 的 decode 表无条件识别这组编码，不依赖 `misa.H`。

## 测试程序

`pr3450_repro.S`：M 模式装好 mtvec/PMP，`enter_u(entry, HU)` 写
`hstatus.HU = HU<<9`、`mstatus.MPP=U`、`mepc=entry` 后 mret 进 U 模式。
U 模式分四段，每段只做一条 HLV/HSV 然后 `ecall`（U 模式 cause 8）；段间由
M 侧 `trap_m` 重入——handler 把 `{mcause, mepc, mtval}` 记到
`rec[seg]`（32 B/段），`seg+1` 后按 `HU = seg & 1` 进入下一段。`seg==4`
时打印 8 个观测值并做 8 条判定。

| 段 | `hstatus.HU` | U 模式指令（`.word`） | 期望（改后 / 改前） |
|---|---|---|---|
| A | 0 | `0x6c02c373` = `hlv.d t1,(t0)` | 非法指令 cause 2 / 执行成功 → ecall cause 8 |
| B | 1 | `0x6c02c373` = `hlv.d t1,(t0)` | 执行成功 → ecall cause 8 / 非法 cause 2 |
| C | 0 | `0x6e62c073` = `hsv.d t1,(t0)` | 非法指令 cause 2 / 执行成功（写 0x1234）→ ecall |
| D | 1 | `0x6e62c073` = `hsv.d t1,(t0)` | 执行成功（写 0x5678）→ ecall / 非法 cause 2 |

编码按 rocket-chip `Instructions.scala` 的位图手算：

```
hlv.d t1,(t0)：0x36<<25 | rs2=0 | rs1=5<<15 | 4<<12 | rd=6<<7 | 0x73
             = 0x6c02c373
hsv.d t1,(t0)：0x37<<25 | rs2=6<<20 | rs1=5<<15 | 4<<12 | rd=0<<7 | 0x73
             = 0x6e62c073
```

目标字 `target` 初值 `0xdeadbeef`：B 段 HLV 成功时把读到的值存进
`hlv_val`（只有 HLV 真的执行了才会走到那条 `sd`）；D 段 HSV 成功后
`target` 被覆盖为 0x5678（改前的 C 段会把 `target` 写成 0x1234）。

8 条检查：A/B/C/D 的 cause（改后 {2,8,2,8}）、A/C 的 mtval（= 指令字）、
B 的 `hlv_val == 0xdeadbeef`、D 的 `target == 0x5678`；不满足条数 > 0 就
打印 `BUG pr3450 fails=<n>`。

## 复现结果

| 项目 | 改前 (c1a1e232) | 改后 (e252fdaed) |
|------|-----------------|------------------|
| A（HU=0，hlv.d） | `cause=0x8`（HLV 执行）`mtval=0` | `cause=0x2` `mtval=0x6c02c373` |
| B（HU=1，hlv.d） | `cause=0x2`（误报非法） | `cause=0x8`（执行） |
| C（HU=0，hsv.d） | `cause=0x8`（HSV 执行）`mtval=0` | `cause=0x2` `mtval=0x6e62c073` |
| D（HU=1，hsv.d） | `cause=0x2`（误报非法） | `cause=0x8`（执行） |
| B 读回值 | `hlvd=0x0` | `hlvd=0xdeadbeef` |
| D 目标字 | `tgt=0x1234`（C 写的） | `tgt=0x5678`（D 写的） |
| 程序判定 | `BUG pr3450 fails=8` | `PASS pr3450` |
| 结束状态 | HIT GOOD TRAP @ `0x800004b6` | HIT GOOD TRAP @ `0x800004b6` |
| instrCnt | 2,175 | 2,133 |
| cycleCnt / IPC | 19,442 / 0.111871 | 19,185 / 0.111181 |
| PERF 计数器条数 | 30,157 | 30,157 |

改前四段的 cause 恰好是规范期望的镜像：HU=0 的两段被放行（A/C 走到
ecall cause 8），HU=1 的两段被误报非法（B/D cause 2），8 条检查全不满足；
改后完全符合规范，8 条全过。B/D 的“执行成功”不由 cause 单独推断：
`hlvd=0xdeadbeef` 与 `tgt=0x5678` 证明 HLV 的 load 与 HSV 的 store 真的
发生了。

## 波形证据


（VCD 分析完已删除。）

**1) CSR 侧的三输入条件与 decode 侧收到的非法标志**（路径
`intExuBlock/exus_7/csr/csrMod/`）：

| 段 | 改前窗口 | HU | isModeHU | `illegalInst.hlsv` 改前 | 改后窗口 | 改后 |
|---|---|---|---|---|---|---|
| A | 9278–9329 | 0 | 1 | **0** | 9278–9304 | **1** |
| B | 9429–9455 | 1 | 1 | **1** | 9404–9456 | **0** |
| C | 9547–9588 | 0 | 1 | **0** | 9547–9576 | **1** |
| D | 9680–9706 | 1 | 1 | **1** | 9668–9709 | **0** |

信号：`hstatus/regOut_HU`、`isModeHU`、`io_toDecode_illegalInst_hlsv`。
`ctrlBlock/decode/decoders_0/io_fromCSR_illegalInst_hlsv` 与 CSR 侧同名
信号在四个窗口的翻转时刻完全一致（0/1 序列与上表逐位相同），说明这个错误
条件确实被广播到了译码器并参与非法指令判定。

**2) M 模式 trap**（`csrMod/io_fromRob_trap_*`、`mcause/trapToM_*`、
`mtval/trapToM_*`）：

| 周期 | 版本 | 段 | trap 指令 | mcause | mtval | trap pc |
|------|------|----|-----------|--------|-------|---------|
| 9329 | 改前 | A | `0x73`（ecall） | 0x8 | 0 | `0x8000008c` |
| 9455 | 改前 | B | `0x6c02c373`（hlv.d） | 0x2 | `0x6c02c373` | `0x800000c8` |
| 9588 | 改前 | C | `0x73`（ecall） | 0x8 | 0 | `0x80000112` |
| 9706 | 改前 | D | `0x6e62c073`（hsv.d） | 0x2 | `0x6e62c073` | `0x8000014e` |
| 9304 | 改后 | A | `0x6c02c373`（hlv.d） | 0x2 | `0x6c02c373` | `0x80000088` |
| 9456 | 改后 | B | `0x73`（ecall） | 0x8 | 0 | `0x800000d8` |
| 9576 | 改后 | C | `0x6e62c073`（hsv.d） | 0x2 | `0x6e62c073` | `0x8000010e` |
| 9709 | 改后 | D | `0x73`（ecall） | 0x8 | 0 | `0x80000152` |

`trapVec` 与之一一对应：非法指令 bit2 = 0x4，U 模式 ecall bit8 = 0x100。
`mepc` 寄存器里存的是 `pc >> 1`（例如改后 A 的
`mepc/trapToM_mepc_bits_epc = 0x40000044 = 0x80000088 >> 1`）；上表 pc
取自 `io_fromRob_trap_bits_pc`。trap 指令字也与程序里的 `.word` 完全吻合。

## 结论

`reproduced`。同一个 bin：

- 改前 `c1a1e232`：`isModeHU=1, HU=0` 时 `illegalInst.hlsv=0`（A/C 的
  HLV/HSV 被放行），`isModeHU=1, HU=1` 时 `illegalInst.hlsv=1`（B/D 的
  HLV/HSV 被误报非法指令），程序打印 `BUG pr3450 fails=8`；
- 改后 `e252fdaed5`：条件取反后 A/C 各触发一次非法指令（cause 2，
  `mtval` = 指令字），B/D 正常执行（HLV 读回 `0xdeadbeef`、HSV 写入
  `0x5678`），程序打印 `PASS pr3450`。

两版都正常走到 `HIT GOOD TRAP @ 0x800004b6`。

## 备注（测试设计上的诚实说明）

- **emu 选择**：bug 版是修复提交的直接父提交 `c1a1e232`（#3449）；改后
  直接用修复提交本身 `e252fdaed5`，两者只差这一行 diff，没有夹带其它
  RTL 变化。
- **只覆盖 V=0 的 U 模式**：本 PR 只改了 `illegalInst.hlsv`（U 模式、
  V=0）；VS/VU 走的是另一个信号 `virtualInst.hlsv`
  （`NewCSR.scala:1488`），本 PR 没动，程序也不涉及虚拟模式。
- **hstatus 由 M 模式写**：`CSRPermitModule` 的 accessTable 里
  `b0_11_10`（M 访问 H 级 CSR）为合法，`hstatusWMask = 0x7003c0` 覆盖
  bit9；程序在每次进入 U 模式前重写 hstatus，波形里
  `hstatus/regOut_HU` 的 0→1→0→1 序列与四段一一对应。
- **HLV/HSV 的访存本身不会失败**：satp/hgatp 都是 0（bare）、PMP 全开，
  两版的 HLV/HSV 数据通路完全相同；唯一的差别就是 CSRM 给出的
  `illegalInst.hlsv`，因此 trap 差异只能来自这一行代码。
- **指令编码**：`-march=rv64gcv` 不含 H，只能用 `.word`；编码按
  rocket-chip 位图手算，并由波形里的 `io_fromRob_trap_bits_instr` /
  `mtval`（非法指令路径）回读为 `0x6c02c373` / `0x6e62c073` 交叉验证。
- **不测“HU 在 S 模式”**：`isModeHU` 在 S 模式为 0，HU 对 S 模式无效，
  两版都不会报非法；本 PR 的判据只针对 U 模式。
- **B/D 的成功不是“没 trap 就算过”**：程序额外检查 HLV 的读回值和 HSV
  的写入值；改前 B 段 HLV 被误报非法，`hlv_val` 保持 0；D 段 HSV 被误报
  非法，`target` 停在 C 段写的 0x1234。
- **日志不是逐字节一致**：两个 emu 构建的 `[PERF ]` 打印顺序/数值不同，
  文本不能 `cmp`；本文数值按“名字 + 数值”逐条比对（各 30,157 条）。
- **波形已删除**：`/tmp/w3450_base.vcd`、`/tmp/w3450_fix.vcd`（各约
  191 MB）分析完已按约定删除；上表数据可用上面的命令重新抓取。VCD 变量
  ID 每个二进制各自分配，跨二进制比较要按完整 scope 路径重新建索引。
- **rdcycle 绝对值不可信**：本 emu 的 `rdcycle` 高位数是垃圾（`WB/WE`
  打印值只差小段偏移可用），波形窗口定位以 trap 事件为准。
- **复跑方法**：见 `复现说明.md`。
