# #3430 rv64v: LMUL=8 的助记归约 vfwredosum/vfwredusum 拆分错了折叠粒度，每 4 个元素丢 1 个

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`8bbc295cbe692839818fa1d6291da24f09c94064`（2024-08-27 22:52:12，
  “rv64v: fix uop split for vfwredsum instructions when lmul==8 (#3430)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3430
- 改动：1 个文件，+6/−4
  - `src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala`：只改
    `UopSplitType.VEC_VFREDOSUM` 拆分里 `vlmul === m8` 的 `vsew === e32` 和
    `vsew === e16` 两个分支
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-16b5cf134f0d124427d40aa6a0e176ec1d31d305`
  （RTL `16b5cf13`，manifest 序号 29；它是修复提交的**直接父提交**，
  `git log -1 --format=%P 8bbc295c` = `16b5cf13`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-48a212ae4d2f84ca7b1671ab61c5167fcf22a3a7`
  （RTL `48a212ae`，manifest 序号 32）。**没有任何 emu 恰好构建在 8bbc295c 上**，
  这是修复之后最早的可用 emu：`git merge-base --is-ancestor 8bbc295c 48a212ae`
  为真，中间隔 17 个提交，其中与向量浮点相关的有 `8a020714`（bump yunsuan）、
  `b189aafa`（zfhmin）、`c1b85dcc`（FPU FP16）——它们是否会造成混淆，由“实测”的
  两组对照和“波形证据”里分叉首次出现在 DecodeUnit 折叠位上共同排除
- 测试程序：`pr3430_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3430_repro.baseline.log`（改前）、`pr3430_repro.fixed.log`（改后；
  日志保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`vector` / `decode`（RVV 归约指令的 uop 拆分）

## 缺陷（来自 diff）

`VEC_VFREDOSUM` 拆分把一条归约指令拆成 vlmax 个 uop，每个 uop 带一个“折叠粒度”
标志，告诉向量浮点单元本 uop 里几个输入元素折成一个结果元素：

- `isFoldTo1_4`：4 个 SEW 位宽元素折成 1 个 SEW 位宽元素（非助记
  `vfredosum/vfredusum`）；
- `isFoldTo1_2`：2 个 SEW 位宽元素折成 1 个 2×SEW 位宽元素（助记
  `vfwredosum/vfwredusum`，SEW=32 时 f32→f64）。

改前 m8/e32 分支不看 `isWiden`，一律发 `isFoldTo1_4`，并且每 4 个元素里只有
第 0 个的 `lsrc(2)` 指向 `src2` 组：

```scala
// 改前（DecodeUnitComp.scala，vlmul===m8 && vsew===e32，vlmax=32）
csBundle(i).lsrc(1) := (if (i % 4 == 0) src2 + (i/4).U else VECTOR_TMP_REG_LMUL.U)
csBundle(i).lsrc(2) := (if (i % 4 == 0) src2 + (i/4).U else if (i == vlmax - 1) dest else VECTOR_TMP_REG_LMUL.U)
csBundle(i).vpu.fpu.isFoldTo1_4 := (if (i % 4 == 0) false.B else true.B)
```

修复后按 `isWiden` 选择粒度，并给 `i%4==1` 补上正确的累加器源：

```scala
// 改后
csBundle(i).lsrc(2) := (if (i % 4 == 0) src2 + (i/4).U
                        else if (i == vlmax - 1) dest
                        else if (i % 4 == 1) Mux(isWiden, src2 + (i/4).U, VECTOR_TMP_REG_LMUL.U)
                        else VECTOR_TMP_REG_LMUL.U)
csBundle(i).vpu.fpu.isFoldTo1_2 := isWiden && (if (i % 4 == 0) false.B else true.B)
csBundle(i).vpu.fpu.isFoldTo1_4 := !isWiden && (if (i % 4 == 0) false.B else true.B)
```

m8/e16 分支同样把 `isFoldTo1_8` 拆成 `isFoldTo1_4`（助记）/`isFoldTo1_8`（非助记），
并给 `i%8==1` 补 `lsrc(2)`。

架构可见的后果：m8/e32 的助记归约按“4 折 1”编码，每个 4 元素小组的第 4 个元素
（元素下标 i%4==3，即 4、8、…、32）没有进入累加，结果比规范值少这些元素。
32 个 1.0 得到 24.0；1.0…32.0 得到 528−144 = 384.0。

注意 m4/m2/m1/mf2 分支改前就已经按 `isWiden` 区分粒度过（diff 之外的本行其它
分支可见 `isFoldTo1_2` 的同构写法），所以只有 LMUL=8 被破坏。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：`vlmul = m8`、`vsew = 32`、`vl = VLMAX = 32`（VLEN=128）；
- **C2**：指令是**助记**归约 `vfwredosum.vs` 或 `vfwredusum.vs`（两者都走 `VfaluType.vfwredosum`，`isWiden = true`）；
- **C3**：m8/e16 分支由同一个 diff 修复，但缺陷版 emu 还没有 Zfh/FP16 支持 （`b189aafa`/`c1b85dcc` 在修复提交之后），e16 指令会报非法指令，本程序不覆盖。

以下条目是对照/排除项，不参与 Trigger：

- m4 的助记归约改前也正确（对照）；

### 原始说明

- `vlmul = m8`、`vsew = 32`、`vl = VLMAX = 32`（VLEN=128）；
- 指令是**助记**归约 `vfwredosum.vs` 或 `vfwredusum.vs`（两者都走
  `VfaluType.vfwredosum`，`isWiden = true`）；
- 非助记 `vfredosum/vfredusum` 在 m8/e32 上改前就是对的（`isFoldTo1_4` 正确）；
- m4 的助记归约改前也正确（对照）；
- m8/e16 分支由同一个 diff 修复，但缺陷版 emu 还没有 Zfh/FP16 支持
  （`b189aafa`/`c1b85dcc` 在修复提交之后），e16 指令会报非法指令，本程序不覆盖。

## 测试程序

`pr3430_repro.S`（M 模式；`mstatus.FS=VS=3`；`mtvec = m_trap_default`；
`arr32` = 32 个 1.0f，`arrseq` = 1.0f…32.0f）：

| case | 指令 | 数据 | 读结果 | 规范值 | 用途 |
|------|------|------|--------|--------|------|
| 0 | `vfwredosum.vs e32,m8` | arr32（32×1.0） | `vsetvli e64,m1; vmv.x.s` | 32.0 = `0x4040000000000000` | **触发** |
| 1 | `vfwredosum.vs e32,m4` | arr32（前 16 个） | 同上 | 16.0 = `0x4030000000000000` | 对照（m4 路径） |
| 2 | `vfredosum.vs e32,m8` | arr32 | `vsetvli e32,m1; vmv.x.s` | 32.0f = `0x0000000042000000` | 对照（非助记） |
| 3 | `vfwredusum.vs e32,m8` | arr32 | `vsetvli e64,m1; vmv.x.s` | 32.0 = `0x4040000000000000` | **触发**（乱序变体） |
| 4 | `vfwredosum.vs e32,m8` | arrseq（1…32） | 同上 | 528.0 = `0x4080800000000000` | **触发**（区分丢项） |
| 5 | `vfwredosum.vs e32,m4` | arrseq（前 16 个） | 同上 | 136.0 = `0x4061000000000000` | 对照（m4 + 非 1 数据） |

每条用例：`vsetvli` → `vle32.v v16` 装源组 → `vmv.v.i v24,0` 清累加器 →
`vfwredosum.vs v8,v16,v24` → 切到读结果的 vtype → `vmv.x.s`。
助记归约的结果元素是 2×SEW=64 位，所以用 `e64,m1 + vmv.x.s` 读；非助记的
case2 用 `e32,m1` 读 32 位（打印成 `0x0000000042000000`）。
六项全部等于规范值打印 `PASS pr3430`，否则 `BUG pr3430`。

## 复现结果

| 项目 | 改前 (16b5cf13) | 改后 (48a212ae) |
|------|-----------------|-----------------|
| case0 fwred m8 ones | **24.0 = 0x4038000000000000** | 32.0 = 0x4040000000000000 |
| case1 fwred m4 ones | 16.0 = 0x4030000000000000 | 16.0 = 0x4030000000000000 |
| case2 fred  m8 ones | 32.0f = 0x0000000042000000 | 32.0f = 0x0000000042000000 |
| case3 fwrdu m8 ones | **24.0 = 0x4038000000000000** | 32.0 = 0x4040000000000000 |
| case4 fwred m8 seq  | **384.0 = 0x4078000000000000** | 528.0 = 0x4080800000000000 |
| case5 fwred m4 seq  | 136.0 = 0x4061000000000000 | 136.0 = 0x4061000000000000 |
| 程序判定 | `BUG pr3430` | `PASS pr3430` |
| 结束状态 | HIT GOOD TRAP @ 0x80000304 | HIT GOOD TRAP @ 0x80000304 |
| instrCnt / cycleCnt / IPC | 1,723 / 18,934 / 0.091000 | 1,744 / 18,972 / 0.091925 |
| 重复 3 次 | 3/3 完全相同 | 3/3 完全相同 |

改前 24.0 = 32 个 1.0 里少了 8 个；384.0 = 528 里少了 4+8+…+32 = 144，正好是
每个 4 元素小组的第 4 个（下标 3,7,…,31）。case1/case2/case5 两版一致，说明
m4 路径、非助记路径和取数/读回通路本身没问题，分叉只来自“m8 + 助记”这一条。

## 波形证据

在同一 bin 上抓了改前/改后两个 VCD（窗口相同）：


VCD 里 `#` 后的时间戳就是 emu 周期号。关注的信号是 decode 级
`TOP.SimTop.l_soc.core_with_l2.core.backend.ctrlBlock.decode.decoderComp.csBundle_<i>_vpu_fpu_isFoldTo1_{2,4}`。
Verilator 会把驱动相同的网络合并成同一个 VCD 变量，所以 header 里只保留了部分
索引名（本窗口是 `_7/_9/_14/_31` 等），同名网络对该束所有同驱动索引都成立；
下表按“同名网络在整个 decode 束上的取值”记录：

| 时刻（cycle） | 对应 uop 束 | 改前 16b5cf13 | 改后 48a212ae |
|---------------|-------------|----------------|----------------|
| 8310–8316 | case0 `vfwredosum e32,m8` | `isFoldTo1_4=1`，`isFoldTo1_2=0` | `isFoldTo1_2=1`，`isFoldTo1_4=0` |
| 8324–8327 | case1 `vfwredosum e32,m4` | `isFoldTo1_2=1` | `isFoldTo1_2=1`（不变） |
| 8392–8547 | case2 `vfredosum e32,m8` | `isFoldTo1_4=1` | `isFoldTo1_4=1`（不变） |
| 8557–8599 | case3 `vfwredusum e32,m8` + case4 `vfwredosum e32,m8` | `isFoldTo1_4=1` | `isFoldTo1_2=1` |
| 8557–8599 | 同上（修复版新增的 `csBundle_31_vpu_fpu_isFoldTo1_2` 网络） | 该网络恒 0 | `isFoldTo1_2=1` |

即：同一时刻、同一束 uop 上，助记 m8 用例的折叠粒度从 4 变成 2，非助记
m8 用例（case2）和 m4 用例（case1）的折叠位两版完全一致。分叉首次出现在
DecodeUnit 的 `isFoldTo1_*` 输出（8310 周期），早于任何数据通路行为，因此
可以排除“修复后 17 个提交里的 yunsuan bump / FP16 支持改变了向量浮点行为”
这一替代解释：改前改后在这些用例上喂给向量单元的控制位本身就不同。
（case3 与 case4 的解码紧挨着，折叠位在两拍之间没有回 0，波形上是一段连续的
8557–8599；用 case0 和 case2 的单独脉冲分别定位“助记 m8”和“非助记 m8”。）

定位窗口的办法：先以 `--stat-cycles=500` 跑一遍，`vfScheduler.dispatch2Iq: in_fire`
在 [8002, 9502] 才出现非零，说明向量部分此前没有派发；再按固定窗口抓 600 个
周期的 VCD（每个约 223 MB），分析完已删除。

## 结论

`reproduced`。缺陷真实存在：改前 LMUL=8、SEW=32 的 `vfwredosum`/`vfwredusum`
每个 4 元素小组丢 1 个元素（32 个 1.0 得 24.0，1…32 得 384.0），
`lsrc(2)` 也没把第 2 个元素接回 `src2` 组；修复版同一 bin 六项全部等于规范值并
打印 `PASS pr3430`。两版都 HIT GOOD TRAP、各自重复 3 次完全一致；波形在
DecodeUnit 的 `isFoldTo1_2/isFoldTo1_4` 上给出了与 diff 一一对应的改前/改后差异。

## 备注（测试设计上的诚实说明）

- **emu 选择**：修复提交本身没有 emu；缺陷版用它的直接父提交 `16b5cf13`
  （manifest 序号 29），修复版用修复后最早的可用 emu `48a212ae`（manifest
  序号 32，距修复 17 个提交）。中间提交里 `8a020714`（bump yunsuan）、
  `b189aafa`/`c1b85dcc`（zfhmin/FP16）确实动了向量浮点相关代码，所以本目录
  不敢只靠“结果不同”下结论——两组对照在两版上完全一致，且波形证明分叉的
  第一现场是 DecodeUnit 的折叠位，而不是 FPU 数据通路。未使用 2024-07 的
  July emu。
- **m8/e16 没测**：缺陷版 emu 缺 Zfh/FP16，`vfwredosum e16` 会进
  `m_trap_default`；修复 diff 的 m8/e16 分支与 e32 同构（`isFoldTo1_4`/`isFoldTo1_8`
  对调、`i%8==1` 补 `lsrc(2)`），但本程序只覆盖 e32。
- **结果读法**：助记归约的目的元素是 2×SEW=64 位。若省略 `vsetvli e64,m1` 而
  沿用 e32,m1 读，只会读到累加结果的低 32 位，不能区分对错；case2 是非助记
  归约，目的元素仍是 f32，打印值形如 `0x0000000042000000`。
- **为什么用 1.0 和 1…32 两组数据**：1.0 让“丢 8 个元素”直接表现为 32→24；
  1…32 让丢项有独特的和（528→384），可以和别的错误模式（例如重复累加、
  顺序错乱）区分开。FP32 能精确表示这些整数，和的结果与累加顺序无关，
  因此 `vfwredusum`（乱序变体）也可以直接比对位模式。
- **波形变量名**：Verilator 合并同值网络后 `csBundle_<i>_vpu_fpu_isFoldTo1_*`
  只保留部分索引名，这不是信号缺失，而是同一网络被多个索引共享（`$var` 的
  标识符相同）。分析脚本按“同名变量名出现即计入”的方式统计，未按索引逐个
  区分。
- **复跑方法**：见 `复现说明.md`。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-16b5cf134f0d124427d40aa6a0e176ec1d31d305` | `ABORT` | ` v8_low different at pc = 0x0080000038, right= 0x4040000000000000, wrong = 0x4038000000000000` |
| 对照版 `emu-48a212ae4d2f84ca7b1671ab61c5167fcf22a3a7` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000304` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3430_repro.baseline.difftest.log`，对照版见
`log/pr3430_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
