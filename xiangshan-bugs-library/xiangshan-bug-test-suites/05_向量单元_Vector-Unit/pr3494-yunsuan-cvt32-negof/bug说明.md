# #3494 YunSuan CVT32：fp32→int16 的负溢出条件少看一位，四舍五入后仍是 −32768 的输入被误报 NV（结果数据不变）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`0e43419882c10c4dadc8ba45c790ad5b1c198dad`
  （2024-09-05 10:18，“submodule(YunSuan): bump yunsuan to fix neg of
  condition for f32toi16 (#3494)”）。**主仓只改一行子模块指针**：
  `yunsuan 5692f83b8f6b860f50c4c674e9892d4a80865202` →
  `f568aa01568e48dced707721af761288ca51b5de`
- YunSuan 侧修复提交：`f568aa01`
  “vfcvt: fix neg of condition for fp32toint16 in CVT32”，
  只改 `src/main/scala/yunsuan/vector/VectorConvert/CVT32.scala` 一行
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3494
- 清单条目（`index.tsv` 第 46 行 / 序号 46）：
  “出现 Bug 时的 RTL 版本号 `cf0e039fbcbae56a69ab874729dd733479dd8988`”
- Bug 版本 emu：`emu-cf0e039fbc…`（RTL `cf0e039fbc`，**就是修复提交的
  直接父提交**；`git log -1 --format='%P' 0e43419882` 得到
  `cf0e039fbc`），其 yunsuan 指针 = `5692f83b`（修复前的子模块版本）
- 修复版本 emu：`emu-052738a7cd…`（RTL `052738a7cd`，#3555，
  2024-09-12 19:52），yunsuan 指针 = `f568aa01`，**与修复提交的子模块
  指针完全相同**。它是修复之后第一个可用的 emu，原因见下。
- 测试程序：`pr3494_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3494_repro.baseline.log`（改前）、`pr3494_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`YunSuan` / 向量浮点转换 / `fp32toint16` / 浮点异常标志
  （**架构可见但只在 fflags 上**：`csrr fflags` 能读出误报的 NV；
  转换结果数据两版完全相同）

## 修复提交与所用 emu

修复提交本身只有子模块指针变化，YunSuan 侧的唯一改动是：

```diff
// src/main/scala/yunsuan/vector/VectorConvert/CVT32.scala
 val rpath_neg_of_reg0 = is_fp2int_reg0 && in_reg0.head(1).asBool && Mux1H(
   Seq(fp32toint16_reg0, fp16toint8_reg0),
-  Seq(in_reg0.tail(1).head(8) === 142.U && (rounder.io.in.tail(8).orR || rounder.io.r_up),
+  Seq(in_reg0.tail(1).head(8) === 142.U && (rounder.io.in.tail(9).orR || rounder.io.r_up),
       in_reg0.tail(1).head(8) === 22.U  && (rounder.io.in.tail(17).orR || rounder.io.r_up)))
```

**为什么不用紧随修复的 `7ffda93e`**：`7ffda93e` 是修复提交之后第 3 个
提交，确实带 `f568aa01`，但它同时包含 #3493（`a65b4ab182`，
“feat(VceExceptionGen): support Zvfhmin extension”）引入的非法指令判断
写错：

```scala
// a65b4ab182（错）：
fpEewIllegal = isFp && (((!doubleFpInst || !ZvfhminInst) && (SEW === 1.U)) || SEW === 0.U)
```

`VFNCVT_X_F_W` 属于 `doubleFpInst`、不属于 `ZvfhminInst`，于是
`!doubleFpInst || !ZvfhminInst` 恒为真，**SEW=16 的 `vfncvt.x.f.w` 被判
非法**——实测 `7ffda93e` 在第一条 `vfncvt.x.f.w` 上直接
`FAIL_MTRAP mcause=0x2, mepc=0x800000a6, mtval=0x4a2890d7`。#3535
（`3e3345d758`，2024-09-12）把 `||` 改回 `&&` 后恢复；`052738a7cd`
是其后第一个 emu，因此作为本 PR 的改后版本。

`052738a7cd` 与修复的距离（54 个提交）不带来混淆：

- 从 `cf0e039fbc` 到 `052738a7cd`，**yunsuan 子模块只 bump 过一次**，
  就是本 PR 的 `0e43419882`，所以改后 emu 的 YunSuan 与修复提交
  逐字节相同；
- 同一区间内只有两个提交动过向量浮点相关源码：
  `a65b4ab182`（#3493）和 `3e3345d758`（#3535），两者只影响
  “SEW=16 的浮点指令是否非法”，不影响转换本身的数值/fflags 逻辑。

## 缺陷

`CVT32` 的 fp32→int16 走 exp<150 的右移路径；exp==142 对应
|x| ∈ [32768, 65536)，是 int16 负端的溢出边界区间。右移后
`rounder.io.in` 的低 16 位就是截断后的整数幅值：

- 24 位 rounder 输入中 **bit15 就是 32768 位**；
- 改前 `tail(8)` 保留 bit15:0，只要幅值非 0 就算负溢出；于是
  |x| = 32768（0x8000）也被判溢出；
- 改后 `tail(9)` 丢掉 bit15、只保留 bit14:0，只有在幅值 > 32768
  或舍入进位 `r_up` 时才判溢出。

负溢出在 CVT32 里的后果链条（`f568aa01` 与 `5692f83b` 这部分相同）：

```scala
val of_reg0 = ... Mux1H(..., Seq(rpath_neg_of_reg0 || rpath_pos_of_reg0, cout_reg0)) ...
val iv_reg0 = is_fp2int_reg0 && (of_reg0 || ...)
val ix_reg0 = Mux1H(Seq(is_fp2int_reg0, ...), Seq(!iv_reg0 && !sel_lpath_reg0 && rpath_ix_reg0, ...))
fflags0 (is_fp2int) = Cat(iv_reg0, false, false, false, ix_reg0)   // {NV,DZ,OF,UF,NX}
result0 = Mux(iv_reg0, max_min_int_reg0, int_reg0)
```

因此对 −32768.0 / −32768.25 这类“RNE 后仍是 −32768”的输入：

- 结果：`iv_reg0` 打开时饱和到 `int16_min = 0x8000`，**恰好等于正确
  舍入结果**，所以结果数据两版相同；
- fflags：改前误置 NV（并把 NX 门控掉），改后是精确（−32768.0）或
  仅 NX（−32768.25）。

fflags 经 `VCVT.scala` 的 `fflagsEn` 掩码、ROB 提交、`NewCSR`
Unprivileged 的粘滞或写入 fcsr，所以 `csrr fflags` 可见（bit4=NV、
bit3=DZ、bit2=OF、bit1=UF、bit0=NX）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：`mstatus.FS = mstatus.VS = Dirty`（否则向量指令非法、fflags 不可访问）；
- **C2**：`vsetivli e16, m1` + `vfncvt.x.f.w`（SEW=16 的浮点→有符号整数窄化转换， 源为 2*SEW=32 位的 fp32；本 DUT VLEN=128，VL=8）；
- **C3**：源值在 (−32769, −32768] 且 RNE 后仍为 −32768，例如 −32768.0、−32768.25；

### 原始说明

- `mstatus.FS = mstatus.VS = Dirty`（否则向量指令非法、fflags 不可访问）；
- `vsetivli e16, m1` + `vfncvt.x.f.w`（SEW=16 的浮点→有符号整数窄化转换，
  源为 2*SEW=32 位的 fp32；本 DUT VLEN=128，VL=8）；
- 源值在 (−32769, −32768] 且 RNE 后仍为 −32768，例如 −32768.0、−32768.25；
- 只能从 `csrr fflags` 观察——结果数据两版一致。

## 测试程序

`pr3494_repro.S` 用宏 `CASE` 对每个测试值重复同一序列：
`vsetivli e32,m2` + `vle32.v v2`（8 个相同 fp32）→ `vsetivli e16,m1` →
`csrw fflags, zero` → `vfncvt.x.f.w v1, v2` → `csrr fflags` →
`vse16.v` + `lhu` 读回 lane 0 结果。程序先打印 `MSTATUS`、初始
`FFLAGS_IN`、`VTYPE`（期望 0xc8 = e16/m1）和 `VL`，再逐 case 打印
`CASE n / FF / RES`。

| case | 输入 | 编码 | 期望 fflags（改后） | 期望结果 |
|---|---|---|---|---|
| 1 | −32768.0 | `0xC7000000` | `0x00`（精确，不溢出） | `0x8000` |
| 2 | −32768.25 | `0xC7000040` | `0x01`（仅 NX） | `0x8000` |
| 3 | −32767.0 | `0xC6FFFE00` | `0x00`（对照：exp=141，不进该条件） | `0x8001` |
| 4 | −32769.0 | `0xC7000100` | `0x10`（真正的负溢出） | `0x8000` |
| 5 | +32768.0 | `0x47000000` | `0x10`（正端溢出） | `0x7FFF` |
| 6 | −32768.75 | `0xC70000C0` | `0x10`（RNE 进位到 −32769，真溢出） | `0x8000` |

判定：六个 case 的 fflags 与结果全部符合期望 → `PASS pr3494`，
否则 `BUG pr3494`（`BADCNT` 记录不匹配个数）。

## 复现结果

同一份 bin（`pr3494_repro.bin`）、同样参数 `--no-diff -C 300000`；
两侧的引导读数一致：`MSTATUS 0x8000000a00006600`、`FFLAGS_IN 0x0`、
`VTYPE 0xc8`、`VL 0x8`。

| case | 输入 | 改前 emu（`cf0e039fbc`） | 改后 emu（`052738a7cd`） |
|---|---|---|---|
| 1 | −32768.0 | **FF `0x10`** / RES `0x8000` | FF `0x00` / RES `0x8000` |
| 2 | −32768.25 | **FF `0x11`** / RES `0x8000` | FF `0x01` / RES `0x8000` |
| 3 | −32767.0 | FF `0x00` / RES `0x8001` | FF `0x00` / RES `0x8001` |
| 4 | −32769.0 | FF `0x10` / RES `0x8000` | FF `0x10` / RES `0x8000` |
| 5 | +32768.0 | FF `0x10` / RES `0x7FFF` | FF `0x10` / RES `0x7FFF` |
| 6 | −32768.75 | FF `0x10` / RES `0x8000` | FF `0x10` / RES `0x8000` |
| 汇总 | — | `BADCNT 2`，**`BUG pr3494`** | `BADCNT 0`，`PASS pr3494` |

两版都正常结束：`HIT GOOD TRAP at pc = 0x800004e6`
（`halt` 的退出指令）。改前 `instrCnt 3,467 / cycleCnt 26,839`，
改后 `3,466 / 26,820`。

要点：

- **结果数据六项全同**——缺陷只在 fflags；
- 改前 case 1 多出 NV（0x10 vs 0x00），case 2 读到 0x11（vs 正确 0x01）；
- 改前 case 6 的 −32768.75 是真溢出，两侧都是 0x10；
- 改前 case 2 的 0x11 中 NV 是误报、NX 本身该有；而同样是“不精确但
  被误判溢出”的 case 6 改前只有 0x10（NX 缺失）。改后两者都与架构
  期望一致。

## 波形证据

本 PR 的缺陷唯一架构可见表现就是 fflags，程序用 `csrr fflags` 直接
读出，改前/改后读数（0x10→0x00、0x11→0x01）即为证据，未额外保留
VCD；结果数据两版完全相同，也排除了“数值转换本身不同”的可能。

## 结论

**`reproduced`**：

- 改前 emu `cf0e039fbc` 就是修复提交的直接父提交，yunsuan 指针为
  `5692f83b`；同一份 bin 上 case 1/2 的 fflags 被误报（0x10 / 0x11），
  `BADCNT 2`，打印 `BUG pr3494`；
- 改后 emu `052738a7cd` 的 yunsuan 指针恰为修复版本 `f568aa01`
  （两版之间 yunsuan 只 bump 过这一次，就是本 PR），同一份 bin 的
  六个 case 全部符合期望，`PASS pr3494`；
- 六项结果数据两版完全一致，差异只在 fflags，与
  `rpath_neg_of_reg0` 那一行 `tail(8)→tail(9)` 的语义一一对应。

## 备注

- **fflags 位序**：`fcsr[4:0]` = {NV, DZ, OF, UF, NX}；本 RTL 的
  Unprivileged CSRs 对 `robCommit.fflags` 做粘滞或，程序每个 case 前
  `csrw fflags, zero` 清位，case 后 `csrr` 读出并 `& 0x1f`。
- **`7ffda93e` 不可用**：见上文 #3493/#3535 的非法指令回归；该 emu 上
  连第一条 `vfncvt.x.f.w` 都进不了执行级。
- **e8 / fp16→int8 路径没改**：同一条 `rpath_neg_of_reg0` 里
  `exp === 22`（fp16→int8）分支两版相同；而且本版 decode 对
  `SEW=0`（e8）的浮点指令恒判非法，无法用该路径做对照。
- **结果完全相同的含义**：只比较结果数据（不做 fflags 检查）的程序
  看不到这个缺陷；本程序必须读 `fflags` 才能区分两版。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-cf0e039fbcbae56a69ab874729dd733479dd8988` | `ABORT` | `   fcsr different at pc = 0x00800000a6, right= 0x0000000000000000, wrong = 0x0000000000000010` |
| 对照版 `emu-052738a7cd4f154bf5fb0305a633a9849b9e3158` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800004e6` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3494_repro.baseline.difftest.log`，对照版见
`log/pr3494_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
