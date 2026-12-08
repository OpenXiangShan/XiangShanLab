# #3859 mstatus.FS=0 时 c.fp 指令应在预译码阶段报非法

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`71b6c42e3aeca685ce6901f71e45118144cfbd1d`
  （2024-11-14 16:48:49 +0800，xu_zh，
  “fix(CSR,RVC): c.fp instrs should be illegal when fs is off (#3859)”），
  6 个文件、+20/−9：
  `rocket-chip`（子模块 `ab7cf0bb → d24ca81a`）、
  `src/main/scala/xiangshan/Bundle.scala`、
  `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`、
  `src/main/scala/xiangshan/frontend/Frontend.scala`、
  `src/main/scala/xiangshan/frontend/IFU.scala`、
  `src/main/scala/xiangshan/frontend/PreDecode.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3859
  （修复 issue #3864）
- 清单条目（`build/index_101_200.tsv` 序号 158）：
  “xstatus.fs=0 (A) ∧ predecode sees c.fp (B)
  ⇒ predecode does not set EX_II ⇒ compressed float instruction wrongly
  executed; temporal relation not specified”
- Bug 版本 emu：`emu-e3e0af7def8dee48c58d3c60b7d77fccdf848315`
  （290,878,208 B，md5 `162a6e1649735840fb4a6ca7a4427f1c`）
- 反向对照 emu：`emu-71b6c42e3aeca685ce6901f71e45118144cfbd1d`
  （291,000,024 B，md5 `bf7dc5d6df8e74ba2f7ed8481f74ab8c`）
- 测试程序：`pr3859_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3859_repro.baseline.log`、`pr3859_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`frontend/CSR` / RVC 预译码 / 浮点状态非法检查

## 缺陷（来自 diff 与 issue #3864）

RVC 压缩指令在前端 `IFU` 里由 `RVCExpander` 展开成 32 位等价的
非压缩指令，之后才进入 `DecodeUnit`。FS=Off 的浮点非法检查原本只
作用于展开后的 32 位指令：

```scala
// IFU.scala（改前）
expander.io.in := f3_instr(i)
// PreDecode.scala（改前）
val decoder = new RVCDecoder(io.in, XLEN, fLen, useAddiForMv = true)
```

于是 `c.fld`/`c.fsd` 在 FS=0 时虽然仍会触发 `mcause=2`，但
`mtval` 记录的是**展开后的 32 位编码**，而 NEMU/Spike 按
“非法指令就是压缩形式本身”报告 `mtval` 等于原始 16 位编码。
issue #3864 即以此为复现：`fld fa0, 288(sp)` 被汇编器压成
`c.fldsp fa0, 288(sp)`（`0x3512`），崩在 `mtval = 展开编码`。

修复方式：

```scala
// Bundle.scala：CustomCSRCtrlIO 增加输出
val fsIsOff = Output(Bool())
// CSR.scala：由 Decode 侧的非法检查生成
custom.fsIsOff := csrMod.io.toDecode.illegalInst.fsIsOff
// Frontend.scala / IFU.scala：送到每个 RVCExpander
expander.io.fsIsOff := io.csr_fsIsOff
// PreDecode.scala：RVCDecoder 新增参数
val decoder = new RVCDecoder(io.in, io.fsIsOff, XLEN, fLen, useAddiForMv = true)
```

`RVCDecoder`（rocket-chip d24ca81a）在解析出 `c.flw/c.fld/c.fsw/
c.fsd/c.fldsp/c.fsdsp` 且 `fsIsOff=1` 时直接置 `EX_II`，
使这条**压缩指令本身**成为非法指令，`mtval` 取 16 位原编码。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：`mstatus.FS = Off`（`mstatus[14:13] = 00`）；
- **C2**：取指流中出现压缩浮点访存指令 `c.fld/c.fsd/c.fldsp/c.fsdsp`；

### 原始说明

1. `mstatus.FS = Off`（`mstatus[14:13] = 00`）；
2. 取指流中出现压缩浮点访存指令 `c.fld/c.fsd/c.fldsp/c.fsdsp`；
3. 改前：展开为 32 位 `fld/fsd/...` 后由 decode 的 FS 检查拦截，
   会陷入但 `mtval` 是 32 位展开编码（与参考模型不一致）；
   改后：预译码直接判非法，`mtval` 是原始压缩编码。

（`c.ld` 等整型压缩指令不受影响，作为对照必须正常执行。）

## 测试程序

`pr3859_repro.S`（M 模式，`mstatus.FS = Off`）：

1. `csrc mstatus, 3<<13` 清 FS；
2. 对照：`c.ld a0, 0(a1)` 读 `buf`（`0x1122334455667788`）必须
   不陷入且数据正确；
3. 依次执行 `c.fld fs0,0(a1)`（`0x2180`）、`c.fsd fs0,8(a1)`
   （`0xa580`）、`c.fldsp fs0,0(sp)`（`0x2402`）、
   `c.fsdsp fs0,0(sp)`（`0xa022`）；
4. 陷阱处理器逐次记录 `mtval`/`mepc`，并按 `mepc` 处指令长度
   （低两位=11 取 32 位、否则取 16 位）从内存取“期望的 mtval”
   （压缩指令为 16 位零扩展），不一致则 `s5++`；
5. 判定：四次陷入、`mcause=2`、`buf+8` 仍为 0（`c.fsd` 未写入）、
   `MTVAL_MISMATCH=0` → `PASS pr3859`，否则 `BUG pr3859`。

编码说明：CL-format 的 `c.ld/c.fld/c.fsd` 只允许基址/目的寄存器在
`x8..x15`，所以基址用 `a1=x11`、目的用 `a0=x10`/`fs0=f8`；
`.disasm.txt` 中四条 c.fp 位于 0x8000007e/0x80000080/0x80000082/
0x80000084，均为 2 字节。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `e3e0af7d` | `TRAPCNT 4`、`mcause 2`、`mem[8] 0`、`MTVAL_MISMATCH 4`；(mtval, mepc, 期望) = (`0x5b407`,`0x8000007e`,`0x2180`)、(`0x85b427`,`0x80000080`,`0xa580`)、(`0x13407`,`0x80000082`,`0x2402`)、(`0x813027`,`0x80000084`,`0xa022`)；`BUG pr3859 c.fp mtval is the expanded encoding instead of the original compressed instruction` | HIT GOOD TRAP，pc 0x8000036a，instrCnt 3,083 / cycleCnt 25,007 / IPC 0.123285 |
| fix emu `71b6c42e` | `TRAPCNT 4`、`mcause 2`、`mem[8] 0`、`MTVAL_MISMATCH 0`；四次 mtval 依次为 `0x2180`、`0xa580`、`0x2402`、`0xa022`，与 mepc 处原压缩编码一致；`PASS pr3859 c.fp illegal at predecode with FS=0, mtval is the original compressed encoding` | HIT GOOD TRAP，pc 0x8000036a，instrCnt 3,054 / cycleCnt 24,886 / IPC 0.122720 |

- 两版都产生了 4 次 `mcause=2` 陷入：改前是展开后的 32 位浮点
  指令在 decode 被拦截，改后是压缩指令在预译码被判非法；
- 差异只在 `mtval`：改前是展开编码（`0x5b407`=c.fld 展开、
  `0x85b427`=c.fsd 展开、`0x13407`=c.fldsp 展开、`0x813027`=
  c.fsdsp 展开），改后是原始 16 位编码；
- 整型 `c.ld` 在两版中都不陷入、返回值正确，`c.fsd` 也没有把
  数据写进 `buf+8`（`mem[8] = 0`），说明区别仅来自 FS 非法检查
  发生在预译码还是 decode。

## 对照说明

- 程序内嵌两组对照：`c.ld`（FS=Off 下合法）和 `buf+8` 是否被
  `c.fsd` 改写；两者在两版中结果一致，排除“两版都整体不陷入”
  或“两边都写入了内存”这类混淆；
- 清单描述写的是“compressed float instruction wrongly executed”，
  但实测两版都会陷入；本缺陷的真实可观测症状（issue #3864）
  是 `mtval` 为展开编码。因此判定以 `mtval == 原始压缩编码`
  为准，并在 README 中记录这一差异。

## 波形证据

本项没有取波形：`fsIsOff → RVCExpander → RVCDecoder.EX_II` 的
连接是 diff 的直接事实；两版 `mtval` 与 `mepc` 处指令编码的
逐条对比已足够证明修复前后行为差异。

## 结论

**`reproduced`**（已复现）。

- bug 版本：FS=Off 的压缩浮点访存指令虽然陷入，但 `mtval` 是
  前端展开后的 32 位编码，与参考模型（报告原始压缩编码）不一致；
- 修复版本：`RVCDecoder` 在预译码阶段按 `fsIsOff` 置 `EX_II`，
  4 条指令的 `mtval` 均等于原始 16 位压缩编码；
- 机制与 diff 逐字对应：`CustomCSRCtrlIO.fsIsOff` → `IFU.io.csr_fsIsOff`
  → `RVCExpander.io.fsIsOff` → `RVCDecoder(io.in, io.fsIsOff, ...)`。

## 备注

- `e3e0af7d` 是 `71b6c42e` 的父提交，与 `index_101_200.tsv` 的
  bug/fix 对应一致；
- 本目录的 emu 是 2024-11 批次（含 `EMU_TRACE` 的 `[PERF ]` 输出）；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-e3e0af7def8dee48c58d3c60b7d77fccdf848315` | `ABORT` | `  mtval different at pc = 0x008000007a, right= 0x0000000000002180, wrong = 0x000000000005b407` |
| 对照版 `emu-71b6c42e3aeca685ce6901f71e45118144cfbd1d` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000036a` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3859_repro.baseline.difftest.log`，对照版见
`log/pr3859_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
