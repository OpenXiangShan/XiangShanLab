# #3469 NewCSR / perfEvents：软件写 mhpmevent* 被后面的无条件“溢出位更新”赋值覆盖，写入永久丢失

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`87300f3d642c8462ef0d14c629d36c9b441145ae`
  （2024-09-03 09:39，“fix(csr): fix wen perfEvents to wen mhpmevents
  csr (#3469)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3469
- 清单条目（`bugs_from_pr.xlsx` 第 43 行 / 序号 42）：
  “software write to mhpmevent* (A) ∧ counter-overflow update same cycle
  (B) ⇒ perfEvents write overwritten by later unconditional assign ⇒
  mhpmevent write lost; A=B (same cycle)”
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-753d2ed8eaacc6da6126bdb726209b5c0ca2c0e1`
  （RTL `753d2ed8`，即 `87300f3d` 的父提交，#3451 LDU/HYU 解耦重构）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-87300f3d642c8462ef0d14c629d36c9b441145ae`
  （RTL `87300f3d`，只比 bug 侧多这一个提交）
- 测试程序：`pr3469_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3469_repro.baseline.log`（改前）、`pr3469_repro.fixed.log`
  （改后）；ANSI 颜色转义与 `[PERF ]` 行已去除，其余原样
- 类别：`csr` / `NewCSR` / `perfEvents` / `mhpmevent`
  （**架构可见**：`csrr mhpmeventN` 读不回刚写入的值）

## 缺陷

`87300f3d` 只改两个文件、净删 5 行。核心在 `NewCSR.scala` 的 perf 段：
mhpmevent 的写路径和每次溢出的 OF 位维护原本是**两处赋值**，而后者是
无条件的，在 Chisel 的“后写覆盖先写”语义下把前者整个吃掉：

```scala
// 改前（753d2ed8）
for (i <- 0 until perfCntNum) {
  when (mhpmevents(i).w.wen) {
    perfEvents(i) := wdata                 // ① 软件写
  }
}
...
for (i <- 0 until perfCntNum) {
  ...
  perfEvents(i) := (perfEvents(i).head(1).asBool || ofFromPerfCntVec(i)) ##
                   perfEvents(i).tail(1)   // ② 无条件：OF 位保留 + 计数器溢出置位
}

// 改后（87300f3d）：删除 ①，把“写”合进 ② 的 Mux，写优先于溢出更新
perfEvents(i) := Mux(mhpmevents(i).w.wen, wdata,
                     (perfEvents(i).head(1).asBool || ofFromPerfCntVec(i)) ##
                     perfEvents(i).tail(1))
```

② 的右值完全由 `perfEvents(i)` 的旧值算出，因此 ① 写入的 `wdata` 每拍都
被丢弃——不是“只在溢出同拍才丢”。mhpmevent 的读出本来就是旁路：
`MachineLevel.scala` 里每个 mhpmevent CSRModule 都写死
`regOut := perfEvents(num - 3)`，所以 `csrr` 只能看到这个永远不变的
`perfEvents`，软件写永远读不回。

同一提交还把 `new CSRModule("MhpmeventN", new MhpmeventBundle)` 改成
`new CSRModule("MhpmeventN")`（默认 `OneFieldBundle`）。`MhpmeventBundle`
只声明 bit 63..58（OF/MINH/SINH/UINH/VSINH/VUINH）六个字段，
`CSRBundle.asUInt` 按 64 位补零——于是改前读 mhpmevent 只剩这 6 位，
改后才是完整 64 位。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：M 模式下对 `mhpmevent3`（`0x323`）/`mhpmevent4`（`0x324`）执行 `csrw`， 随后 `csrr` 同一寄存器；
- **C2**：写入值同时把 MINH/UINH/VSINH 置 1，M 模式下该计数被抑制， 不会有计数器溢出、LCOFI 等副作用。

### 原始说明

- M 模式下对 `mhpmevent3`（`0x323`）/`mhpmevent4`（`0x324`）执行 `csrw`，
  随后 `csrr` 同一寄存器；
- 写入值只使用 bit 63..58（六个合法位），低 58 位为 0：这样“改前读回
  被掩到 bit 63..58”这一副作用不会参与判定，判据只落在“写是否生效”上；
- 写入值同时把 MINH/UINH/VSINH 置 1，M 模式下该计数被抑制，
  不会有计数器溢出、LCOFI 等副作用。

## 测试程序

| 段 | 内容 | 目的 |
|---|---|---|
| 初始读 | `csrr s1, mhpmevent3` | `perfEvents(0)` 复位为 0，读回应为 0（两版一致） |
| 写 1 | `csrw mhpmevent3, 0x5a00000000000000` | 软件写第 1 个事件选择器 |
| 回读 1 | `csrr s2, mhpmevent3` | 立即回读 |
| 写 2 | `csrw mhpmevent4, 0x5000000000000000` | 软件写第 2 个事件选择器 |
| 回读 2 | `csrr s3, mhpmevent4` | 立即回读 |
| 稳定性 | 8×`nop` 后 `csrr s4, mhpmevent3` | 确认写入不是“下一拍被冲掉” |
| 诊断 | `csrr s5, mhpmevent11` | 初始非零的 `perfEvents(8)=0x4010040100` 的回读（不参与判定） |
| 判定 | `s1==0 && s2==V3 && s3==V4 && s4==V3` → PASS | 否则 `BUG` |

`trap_m` 只用于兜底：任何意外异常都会打印 cause/mepc 并判 `BUG`。

## 复现结果

| 项目 | 改前 (`753d2ed8`) | 改后 (`87300f3d`) |
|------|-------------------|-------------------|
| `s1` 初始读 mhpmevent3 | `0x0000_0000_0000_0000` | `0x0000_0000_0000_0000` |
| `s2` 写后回读 mhpmevent3 | **`0x0000_0000_0000_0000`** | **`0x5a00_0000_0000_0000`** |
| `s3` 写后回读 mhpmevent4 | **`0x0000_0000_0000_0000`** | **`0x5000_0000_0000_0000`** |
| `s4` 8×nop 后再读 mhpmevent3 | **`0x0000_0000_0000_0000`** | **`0x5a00_0000_0000_0000`** |
| `s5` 诊断读 mhpmevent11 | `0x0000_0000_0000_0000`（被掩掉） | `0x0000_0040_1004_0100`（完整 64 位） |
| 程序判定 | `BUG pr3469 mhpmevent write lost` | `PASS pr3469` |
| 结束状态 | `HIT GOOD TRAP` @ `0x8000_021c` | `HIT GOOD TRAP` @ `0x8000_021c` |
| instrCnt / cycleCnt | 1,085 / 14,434 | 993 / 13,669 |

改前侧两次写入都读回 0；改后侧立即回读与隔几条指令后的回读都等于
写入值。`s5` 的差别来自同提交里的 bundle 改动，只作诊断、不入判据
（见“备注”）。

## 波形证据

窗口 `-b 8150 -e 8420`，模块
`SimTop.l_soc.core_with_l2.core.backend.intExuBlock.exus_7.csr.csrMod`
（CSR 执行单元里的 NewCSR；CSR 指令之间约 8–10 拍一条）。
时间均为 emu 周期。

**改后 (`87300f3d`)**

| 拍 | 事件 |
|---|---|
| 8266 | `wen=1`, `io_in_bits_addr=0x305`, `wdata=0x8000_00b8`（`csrw mtvec`） |
| 8275 | `io_in_valid=1`, addr 仍为 `0x323`（`csrr mhpmevent3`，初始读） |
| 8285 | `wen=1`, addr `0x323`, `wdata=0x5a00_0000_0000_0000`（`csrw mhpmevent3`） |
| 8286 | **`perfEvents_0 = 0x5a00_0000_0000_0000`**，`mhpmevents_0.rdata` 同步更新 |
| 8294 | `io_out_valid=1`，`io_out_bits_rData = 0x5a00_0000_0000_0000`（回读结果） |
| 8304 | `wen=1`, addr `0x324`, `wdata=0x5000_0000_0000_0000`（`csrw mhpmevent4`） |
| 8305 | **`mhpmevents_1.rdata = 0x5000_0000_0000_0000`** |
| 8313 | `io_out_bits_rData = 0x5000_0000_0000_0000`（回读结果） |
| 8326 | addr `0x323`，`io_out_bits_rData = 0x5a00_0000_0000_0000`（稳定性复读） |
| 8335 | addr `0x32b`，`io_out_bits_rData = 0x4010_0401_00`（初始值完整回读） |

**改前 (`753d2ed8`)**：指令流与上面逐拍一致

| 拍 | 事件 |
|---|---|
| 8266 / 8275 | 同改后（mtvec 写、初始读） |
| 8285 | `wen=1`, addr `0x323`, `wdata=0x5a00_0000_0000_0000`（写入确实进了 CSR 单元） |
| 8286 | `perfEvents_0` **仍为 0**（整个窗口无一次变化） |
| 8294 | `io_out_valid=1`，`io_out_bits_rData` **仍为 0** |
| 8304 | `wen=1`, addr `0x324`, `wdata=0x5000_0000_0000_0000` |
| 8305 起 | `perfEvents_1` / `mhpmevents_1.rdata` **恒 0** |
| 8326 / 8335 | 两次复读结果都是 0 |
| 全程 | `mhpmevents_8.rdata` **恒 0**（初始 `0x4010040100` 被掩成 0） |

要点：改前侧 `wen` 与 `io_in_bits_wdata` 证明写请求完整到达 CSR 单元，
但 `perfEvents_*` 寄存器一拍都没动——正是被后一条无条件赋值覆盖。

## 结论

**`reproduced`**：

- 同一份 bin，改前 `csrw mhpmevent3/mhpmevent4` 之后两次回读都是 0，
  程序打印 `BUG pr3469`；
- 改后同样两条写入立即生效、隔 8 条指令仍保持，程序打印 `PASS pr3469`；
- 波形把差别定位在 `csrMod.perfEvents_0/1` 这个寄存器本身：
  改前在 `wen=1 && wdata=0x5a…` 的下一拍纹丝不动，改后下一拍即为写入值，
  与补丁的 `Mux(wen, wdata, …)` 一一对应。

## 备注

- **清单描述与实际机制的差别**：清单写“counter-overflow update same
  cycle”（A 与 B 同拍），但改前代码里那条 `perfEvents(i) := …` 是
  **每拍无条件**执行的，写入在任何时刻都会被覆盖，与是否同拍溢出无关。
  本程序（计数被 MINH/UINH/VSINH 抑制，不会有溢出）就是在这个“无溢出”
  条件下复现出写入丢失的；清单把它想象成只在溢出同拍才发生的竞争，
  实际是更严重的“恒丢”。改后的 `Mux` 让写在同拍也优先于溢出更新，
  这正是清单里那个竞争条件的正确行为。
- **bundle 改动的可观测副作用**：改前 mhpmevent 的读出类型是
  `MhpmeventBundle`（只有 bit 63..58 六个字段），`CSRBundle.asUInt` 其余
  位补 0，所以 `csrr mhpmevent11` 在改前读到 0，而 `perfEvents(8)` 的复位
  值其实是 `0x4010040100`；改后用默认 `OneFieldBundle`（ALL=bit 63..0），
  完整 64 位可读。本程序的判定值只用 bit 63..58，因此这个副作用不影响
  “写是否生效”的结论，`s5` 仅把它作为诊断打印出来。
- **两版只差一个提交**：改后侧 emu 就是 `87300f3d` 本身，父提交
  `753d2ed8` 是 #3451（LDU/HYU 解耦重构），不在 CSR 路径上；两版
  `instrCnt` 的差异来自 UART 打印字符串长度不同（BUG 行比 PASS 行长
  21 个字符，每个字符对应 `puts` 循环里约 5 条指令），不是执行路径不同。
- **仿真前 ~8,150 拍是复位/启动阶段**（`instrCnt` 停在 3），CSR 指令
  在第 8266–8335 拍执行；在这些 build 里做波形定位时不要拿小周期上限
  （`-C 2000` 之类）去截（会把复位阶段截断，见日志里的
  `EXCEEDING CYCLE/INSTR LIMIT at pc = 0xfffe…`）。
- **`rdcycle` 在本 build 中返回固定伪值** `0x22f2_1364_318b_xxxx`，
  不要拿它做时间判据。
- **波形窗口**：8150–8420。VCD 分析后已删除。
