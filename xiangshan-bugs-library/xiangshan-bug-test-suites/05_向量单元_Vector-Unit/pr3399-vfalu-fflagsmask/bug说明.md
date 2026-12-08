# Bug 说明

## 1. 基本信息

| 项目 | 内容 |
|---|---|
| PR | [#3399](https://github.com/OpenXiangShan/XiangShan/pull/3399) |
| 修复提交 | `aff5ef05de463d14bed375e76dda971b6b204ea8` |
| 提交标题 | `Vfalu: fix fflagsRedMask use outVecCtrl (#3399)` |
| 修改文件 | `src/main/scala/xiangshan/backend/fu/wrapper/VFALU.scala` |
| 修改规模 | +8 / −8 |
| 影响类型 | 向量浮点归约的 `fflags` 错误 |
| 架构可见后果 | 不应产生的浮点异常被写入 `fcsr.fflags` |

## 2. 现象

向量浮点归约在 `vl=1` 时，只有元素 0 参与运算，tail lane 上的 sNaN 不应影响
归约结果，也不应产生 NV（invalid operation）异常。但在缺陷版本上，归约写回
会把某个被折叠 lane 已经算出的 NV 一起 OR 进架构 `fflags`。

以一个最小程序为例：

```asm
v8  = [1.0, sNaN, sNaN, sNaN]
v11 = [sNaN, sNaN, sNaN, sNaN]
v10 = 0
v0  = 0
vl  = 1

vfredmax.vs v16, v8, v24
vfadd.vv    v12, v11, v10, v0.t
csrr        s6, fflags
```

- `vfredmax.vs` 只有 lane 0 活跃，lane 1..3 是 tail，正确结果不应产生 NV。
- 后一条 `vfadd.vv` 被全屏蔽，自己也不应提交 fflags。
- 缺陷版本读到的 `fflags` 为 `0x10`（NV=1）；修复版本为 `0`。

该错误不改变向量归约的数值结果，只污染架构 `fcsr.fflags`，属于静默的架构
状态错误。

## 3. 根因

### 3.1 `genMaskForRedFFlag` 取错了控制包

`VFALU.scala` 中的 `genMaskForRedFFlag` 负责生成归约写回时每个 lane 的
fflags 掩码。掩码取决于归约的折叠粒度：

- f64 fold to 1/2：`00000001`
- f32 fold to 1/2：`00000011`
- f32 fold to 1/4：`00000001`
- f16 fold to 1/2：`00001111`
- f16 fold to 1/4：`00000011`
- f16 fold to 1/8：`00000001`
- 非折叠情况：默认 `11111111`

缺陷代码读取的是 FU **输入端** 的控制包 `vecCtrl`：

```scala
def genMaskForRedFFlag(sew: UInt): UInt = {
  val default = "b11111111".U
  val f64FoldMask = Mux(vecCtrl.fpu.isFoldTo1_2, "b00000001".U, default)
  val f32Fold = vecCtrl.fpu.isFoldTo1_2 || vecCtrl.fpu.isFoldTo1_4
  val f32FoldMask = Mux1H(Seq(
    vecCtrl.fpu.isFoldTo1_2 -> "b00000011".U,
    vecCtrl.fpu.isFoldTo1_4 -> "b00000001".U))
  val f16Fold = vecCtrl.fpu.isFoldTo1_2 || vecCtrl.fpu.isFoldTo1_4 ||
                vecCtrl.fpu.isFoldTo1_8
  val f16FoldMask = Mux1H(Seq(
    vecCtrl.fpu.isFoldTo1_2 -> "b00001111".U,
    vecCtrl.fpu.isFoldTo1_4 -> "b00000011".U,
    vecCtrl.fpu.isFoldTo1_8 -> "b00000001".U))
  ...
}
```

但调用处传入的是写回段的 sew：

```scala
val fflagsRedMask = genMaskForRedFFlag(outVecCtrl.vsew)
```

于是出现不一致：

- `sew` 来自正在写回的结果 `outVecCtrl`；
- `isFoldTo1_2/4/8` 却来自 FU 输入端的 `vecCtrl`。

VFALU 是流水化功能单元。某个归约结果写回时，FU 输入端可能已经接收了后续
uop。因此 uop *i* 的归约掩码实际由另一个 uop（通常是 uop *i+1*）的折叠位
决定。

### 3.2 非折叠后继指令使掩码退化为全 1

当后继指令是非归约 VFALU 指令（例如 `vfadd.vv`）时，
`isFoldTo1_2/4/8` 全为 0，`genMaskForRedFFlag` 返回默认值 `0b11111111`。

该掩码进入 `allFFlagsEn`。归约模式下：

```scala
firstNeedFFlags || outIsVfRedUnSum
```

会把第 1..7 位的 fflags 使能。于是：

1. 归约的 FA 在计算被折叠 lane 时已经产生了 NV；
2. 由于掩码是全 1，这个 NV 没有被屏蔽；
3. NV 被 OR 进归约写回的 `fflags`；
4. 软件读取 `fflags` 时看到本不应存在的 `0x10`。

正确的掩码应只使能真正参与归约的 lane。例如本用例中 `vl=1`、e32 归约应使用
`00000001`，这样被折叠 lane 的 NV 不会进入结果。

### 3.3 为什么用 `vfredmax/vfredmin` 构造

在缺陷基线 `a8810fc6` 上，`vfredusum` 路径中的 yunsuan 已经带有
`is_fsum_ure_masked` 修正，不再为被折叠 lane 计算 NV，因此没有可泄漏的 NV。

`vfredmax/vfredmin` 的 FA 路径仍会为被折叠的 sNaN lane 计算 NV，所以可以用
它稳定触发该掩码错误。

## 4. 修复

修复把 `genMaskForRedFFlag` 中 8 处 `vecCtrl` 全部替换为 `outVecCtrl`，使
掩码的折叠位与正在写回的结果属于同一个 uop：

```diff
-    val f64FoldMask = Mux(vecCtrl.fpu.isFoldTo1_2, "b00000001".U, default)
-    val f32Fold = vecCtrl.fpu.isFoldTo1_2 || vecCtrl.fpu.isFoldTo1_4
+    val f64FoldMask = Mux(outVecCtrl.fpu.isFoldTo1_2, "b00000001".U, default)
+    val f32Fold = outVecCtrl.fpu.isFoldTo1_2 || outVecCtrl.fpu.isFoldTo1_4
```

```diff
-        vecCtrl.fpu.isFoldTo1_2 -> "b00000011".U,
-        vecCtrl.fpu.isFoldTo1_4 -> "b00000001".U,
+        outVecCtrl.fpu.isFoldTo1_2 -> "b00000011".U,
+        outVecCtrl.fpu.isFoldTo1_4 -> "b00000001".U,
```

```diff
-    val f16Fold = vecCtrl.fpu.isFoldTo1_2 || vecCtrl.fpu.isFoldTo1_4 || vecCtrl.fpu.isFoldTo1_8
+    val f16Fold = outVecCtrl.fpu.isFoldTo1_2 || outVecCtrl.fpu.isFoldTo1_4 || outVecCtrl.fpu.isFoldTo1_8
```

```diff
-        vecCtrl.fpu.isFoldTo1_2 -> "b00001111".U,
-        vecCtrl.fpu.isFoldTo1_4 -> "b00000011".U,
-        vecCtrl.fpu.isFoldTo1_8 -> "b00000001".U,
+        outVecCtrl.fpu.isFoldTo1_2 -> "b00001111".U,
+        outVecCtrl.fpu.isFoldTo1_4 -> "b00000011".U,
+        outVecCtrl.fpu.isFoldTo1_8 -> "b00000001".U,
```

修复后，归约写回使用与自身对应的折叠粒度，非活跃 lane 的 fflags 被正确
屏蔽。

## 5. 触发条件

记四个条件为：

- **C1 — 存在被折叠 lane**：执行向量浮点归约，且 `vl` 小于参与归约的
  lane 数，或该归约本身需要 fold，因而存在不参与最终结果的 lane。
- **C2 — 被折叠 lane 产生异常**：被折叠 lane 的 FA 计算会产生浮点异常，
  例如该 lane 为 sNaN，会算出 NV。
- **C3 — 写回拍掩码退化为全 1**：归约写回拍，FU 输入端的 `vecCtrl` 对应
  非 fold 指令，使 `vecCtrl.fpu.isFoldTo1_2/4/8` 全为 0，
  `fflagsRedMask` 取默认值 `0xFF`。
- **C4 — 活跃结果不应带该异常**：归约本身不应提交这个异常，例如 `vl=1`
  且活跃元素不是 sNaN，正确结果的 `fflags` 应为 0。

触发条件为四项合取：

```text
Trigger = C1 ∧ C2 ∧ C3 ∧ C4
```

即 `C1`、`C2`、`C3`、`C4` 必须同时成立。`C1 ∧ C2` 提供被折叠 lane 的
异常来源，`C3` 使该异常绕过掩码进入写回结果，`C4` 保证该异常在架构上
本来不应出现，因此可作为可观测的 `fflags` 差异。

## 6. 复现结果

复现程序位于 `testcase/pr3399_repro.S`，完整运行步骤见 `复现说明.md`。

### 6.1 普通运行

缺陷版 emu：

```text
BUG case1
BUG case2
DONE pr3399
```

修复版 emu：

```text
PASS case1
PASS case2
DONE pr3399
```

`HIT GOOD TRAP` 只表示程序正常结束，结论以 `BUG`/`PASS` 行为准。

### 6.2 difftest

- 修复版：退出码 `0`，无 `different` / `ABORT` / `invalid mem`。
- 缺陷版：退出码 `1`，在 `pc = 0x008000005c` 报：

```text
fcsr different at pc = 0x008000005c, right= 0x0000000000000000, wrong = 0x0000000000000010
```

`wrong = 0x10` 就是泄漏到架构 `fcsr` 的 NV 位。

### 6.3 波形

基线 `exus_1/Vfalu` 在 `#9658`：

```text
fflagsRedMask            = 11111111
firstNeedFFlags          = 1
io_out_bits_res_fflags   = 10000
outIsResuction           = 1
```

同一拍 `exus_3/Vfalu`：

```text
fflagsRedMask            = 00000001
io_out_bits_res_fflags   = 00000
```

修复版 `exus_1/Vfalu` 的两次归约写回 `#8367`、`#8858`：

```text
fflagsRedMask            = 00000011
firstNeedFFlags          = 1
io_out_bits_res_fflags   = 00000
```

波形与日志一致：缺陷版在归约写回拍使用了错误的 `11111111` 掩码并把 NV 带入
结果；修复版使用正确的折叠掩码，归约写回没有 NV。

## 7. 影响范围

- 受影响指令：使用 `genMaskForRedFFlag` 的向量浮点归约，主要是
  `vfredmax/vfredmin` 等依赖 FA 归约路径的指令。
- 受影响元素宽度：f16、f32、f64 的折叠掩码分支都读取了错误的 `vecCtrl`。
- 可见影响：`fcsr.fflags` 出现本不应存在的异常位；数值结果本身不一定改变。
- 软件可能因此进入错误的异常处理路径，或把合法程序误判为浮点异常。

## 8. 结论

`genMaskForRedFFlag` 在生成归约 fflags 掩码时误用了 FU 输入端的 `vecCtrl`，
导致掩码与正在写回的结果不匹配。后继非 fold 指令会把掩码退化为全 1，使被
折叠 lane 的 NV 泄漏到架构 `fflags`。修复改为读取 `outVecCtrl`，使掩码与
写回结果属于同一 uop；复现程序、difftest 和波形均验证了修复有效。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-a8810fc614fe940b6739ae18ca882a40a8599c4b` | `ABORT` | `fcsr different at pc = 0x008000005c, right= 0x0000000000000000, wrong = 0x0000000000000010` |
| 对照版 `emu-03459344a42cb5769a45896f71fb0a5b82d3e038` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000024a` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3399_repro.baseline.difftest.log`，对照版见
`log/pr3399_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
