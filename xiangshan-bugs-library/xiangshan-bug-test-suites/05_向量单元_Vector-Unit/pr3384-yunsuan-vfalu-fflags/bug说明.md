# #3384 bump yunsuan: fix fflags update（向量浮点加法器对 fp_b 的 sNaN 误置 NV）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`44af22172d`（2024-08-16，“bump yunsuan: fix fflags update”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3384
- 主仓 diff：只有子模块指针 `yunsuan c3cd26b0 -> de7d6f2e`，真正的改动在 YunSuan 仓
  `src/main/scala/yunsuan/vector/VectorFloatAdder.scala`，三处同样的括号修正
  （`FloatAdderF32WidenF16MixedPipeline` ~698、`FloatAdderF64WidenPipeline` ~1981、
  `FloatAdderF16Pipeline` ~2652）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-e600b1dd158d79ee2a5570f2c5291ed013762cc1`
  （`yunsuan c3cd26b0`，即修复提交 bump 之前的版本，`44af2217^` 的直接状态）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-29ada0eac6963b608e0f22186280e65076025993`
  （RTL `29ada0ea` = `44af2217` + 后续 #3380 “Config: Add FpgaDefaultConfig”，
  `yunsuan de7d6f2e`；`44af22172d` 本身没有对应 emu）
- 测试程序：`pr3384_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3384_repro.baseline.log`（改前）、`pr3384_repro.fixed.log`（改后）
- 类别：`vector` / `fp`（YunSuan `vector/VectorFloatAdder.scala`，功能缺陷：
  非算术浮点向量指令误置 `fflags.NV`）

## 缺陷（来自 diff）

三处改正完全相同，以 F32WidenF16Mixed 流水线为例：

```scala
// 改前（bug）
fflags_NV_stage0 := ((is_fmax_re | is_fmin_re) & (io.maskForReduction(0) & fp_a_is_SNAN)
                                            | (io.maskForReduction(1) & fp_b_is_SNAN))
// 改后（fix）
fflags_NV_stage0 := ((is_fmax_re | is_fmin_re) & ((io.maskForReduction(0) & fp_a_is_SNAN)
                                            | (io.maskForReduction(1) & fp_b_is_SNAN)))
```

Scala 里 `&` 的优先级高于 `|`，所以改前实际解析为

```scala
((is_fmax_re | is_fmin_re) & (mask0 & fp_a_snan)) | (mask1 & fp_b_snan)
```

**fp_b（即 vs1）的 sNaN 项没有经过 `is_fmax_re | is_fmin_re` 门控。**

这个表达式是 `fflags_NV_stage0`，而 `fflags_NV_stage0` 只进入

```scala
// VectorFloatAdder.scala:697-704
val fflags_stage0 = Cat(fflags_NV_stage0, 0.U(4.W))
...
// VectorFloatAdder.scala:304-316
io.fflags := Mux(RegEnable(is_add | is_sub | is_fsum_ure_notmasked | is_fsum_ore_notmasked, fire),
                 float_adder_fflags, RegEnable(fflags_stage0, fire))
```

即：**只要指令不是 add/sub/未屏蔽的归约**，最终 fflags 就取 `fflags_stage0`。
这类指令包括比较、min/max、`vfsgnj`、`vfmerge`、`vmv`、`vfclass` 以及被屏蔽的归约。
于是只要 fp_b 出现 sNaN、且该 lane 的 `maskForReduction(1)=1`，一条根本不做非法
运算的指令（例如 `vfsgnj` 按规范永不置异常标志）也会把 NV 置起来。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：指令必须走 `fflags_stage0` 而不是 `float_adder_fflags`：取 `vfsgnj.vv`（规范化指令）。
- **C2**：sNaN 必须出现在 **vs1（fp_b）** 一侧；vs2（fp_a）一侧的项有门控，不会误置。 数据通路：`VFALU.scala` 中 `mod.io.fp_a := vs2Split…`、`mod.io.fp_b := vs1Split…`。
- **C3**：该 lane 的 `maskForReduction(1)` 必须为 1。来源（`VFALU.scala:66-73,158-166,237`）：
- **C4**：`srcMask` 是 128bit 向量掩码（`vm=1` 时全 1）；
- **C5**：每个 64bit 子加法器拿到 8bit 切片：**低 4 位是 vs2（fp_a）各 lane， 高 4 位是 vs1（fp_b）各 lane**；
- **C6**：子加法器内部的 2bit 为 `[fp_b_active, fp_a_active]`（VectorFloatAdder.scala:201/223-227）。

### 原始说明

1. 指令必须走 `fflags_stage0` 而不是 `float_adder_fflags`：取 `vfsgnj.vv`（规范化指令）。
2. sNaN 必须出现在 **vs1（fp_b）** 一侧；vs2（fp_a）一侧的项有门控，不会误置。
   数据通路：`VFALU.scala` 中 `mod.io.fp_a := vs2Split…`、`mod.io.fp_b := vs1Split…`。
3. 该 lane 的 `maskForReduction(1)` 必须为 1。来源（`VFALU.scala:66-73,158-166,237`）：

   ```
   srcMaskRShiftForReduction = ((srcMask & vlMask) >> shift)(8*numVecModule-1,0)
   ```

   - `srcMask` 是 128bit 向量掩码（`vm=1` 时全 1）；
   - 每个 64bit 子加法器拿到 8bit 切片：**低 4 位是 vs2（fp_a）各 lane，
     高 4 位是 vs1（fp_b）各 lane**；
   - 子加法器内部的 2bit 为 `[fp_b_active, fp_a_active]`（VectorFloatAdder.scala:201/223-227）。

   VLEN=128、e32 时：m1/vl=4 的 `vlMask` 只有低 4 位，8bit 切片高 4 位恒 0，
   `maskForReduction(1)` 永远置不上，**结构上触发不了**；e32/m2、vl=8 时切片为
   `0xFF`，fp_b 侧全 1。e64 同理需要 m4/vl=8。

## 测试程序

`pr3384_repro.S` 覆盖以下用例（自检按规范期望写死）：

| case | 形状 | 期望 |
|------|------|------|
| 1 | e32/m2 vl=8 `vfsgnj.vv`，vs1[0]=sNaN | NV=0 |
| 2 | 同上，sNaN 在 vs1[4]（第二个 uop） | NV=0 |
| 3 | 同上，sNaN 在 vs2（fp_a 侧对照） | NV=0 |
| 4 | 同上，vs1[0]=qNaN（对照，qNaN 不该触发） | NV=0 |
| 5 | e32/m2 vl=8 `vfadd.vv`，vs1[0]=sNaN（正对照） | NV=0x10 |
| 6 | e64/m4 vl=8 `vfsgnj.vv`，vs1[0]=sNaN（F64 流水线） | NV=0 |
| data | case 1 的 vd 逐 lane 检查，应全为 1.0 | 错误 lane 数=0 |

程序最后自检：case1/2/3/4/6=0、case5=0x10、错 lane=0 打印 `PASS pr3384`，否则
`FAIL pr3384`。`CASE1B`/`CASE1E` 是波形窗口标记（纯字符串，不含 rdcycle——
本 emu 的 rdcycle 返回值不可用）。

RVVM 规范：`LMUL>1` 时向量寄存器组必须对齐（m2 用 v2/v4/v6、m4 用 v4/v8/v12），
不对齐在本 RTL 上直接非法指令。

## 复现结果

| 项目 | 改前 (e600b1dd) | 改后 (29ada0ea) |
|------|-----------------|-----------------|
| case 1（vs1[0] sNaN, F32） | **0x10** | **0x00** |
| case 2（vs1[4] sNaN） | **0x10** | **0x00** |
| case 3（vs2 sNaN，对照） | 0x00 | 0x00 |
| case 4（vs1 qNaN，对照） | 0x00 | 0x00 |
| case 5（vfadd sNaN，正对照） | 0x10 | 0x10 |
| case 6（e64/m4，F64 流水线） | **0x10** | **0x00** |
| 结果数据错误 lane 数 | 0 | 0 |
| 自检 | `FAIL pr3384` | `PASS pr3384` |
| instrCnt / cycleCnt | 1,609 / 16,420 | 1,616 / 16,422 |

两版**结果数据完全一致**（`badlanes=0`），差异只在 fflags——与缺陷性质一致：
误置的只是异常标志，数据通路不受影响。

## 波形证据

窗口：case 1 的 `vfsgnj.vv` 在 emu 周期 9107 进入 VFALU（`Vfalu.io_in_valid=1`，
9108 写回），用 `--dump-wave -b 9000 -e 9400` 抓取，两版信号逐拍对比：

```
t=9107  两版相同：
        exus_1.Vfalu.vfalus_0.U_F32_Mixed_0.fp_b_is_SNAN          = 1
        exus_1.Vfalu.vfalus_0.U_F32_Mixed_0.io_maskForReduction   = b11   (fp_b 活跃)
        （is_fmax_re / is_fmin_re 保持 0 —— vfsgnj 不是 min/max）

t=9108  改前 (e600b1dd)：
        exus_1.Vfalu.vfalus_0.U_F32_Mixed_0.io_fflags             = b10000  ← NV
        exus_1.Vfalu.io_out_bits_res_fflags                       = b10000  ← 0x10

t=9108  改后 (29ada0ea)：
        exus_1.Vfalu.vfalus_0.U_F32_Mixed_0.io_fflags             = b00000
        exus_1.Vfalu.io_out_bits_res_fflags                       保持 b00000 ← 0x00
```

即：**同样的 `fp_b_is_SNAN=1`、`maskForReduction=b11`、`is_fmax_re=is_fmin_re=0`，
改前加法器输出 NV，改后输出 0**——正是 diff 里那对括号被 `|` 拆出来的效果。
`fflags_NV_stage0` 是模块内中间 val，Verilator 没有引出，因此以上一层的
子加法器 `io_fflags`（每模块 5bit）作为可见观测点；它经过
`RegEnable(fflags_stage0, fire)` 直接就是 stage0 路径的寄存器化结果。

VCD 已按要求删除。

## 结论

**reproduced**。改前 emu 在 case 1/2/6 上把 `vfsgnj.vv` 的 fflags 置成 0x10，
改后为 0；正对照（vfadd）两版都是 0x10，两个对照 case 两版都是 0，结果数据两版一致。
波形在加法器内部定位到误置发生的那一拍，触发条件（vs1 sNaN + maskForReduction(1)）
与 diff 推导完全吻合。

## 备注（测试设计上的诚实说明）

- **F16 流水线没有直接验证**：三处修正里的 `FloatAdderF16Pipeline`（~2652）在本 RTL
  版本上无法用 e16 + LMUL>1 的向量浮点指令触达——e16/m2、e16/m4 的 `vfsgnj.vv`
  在本 emu 上会卡死（达到周期上限、pc 停在 0xe），属该版本的独立限制；程序只覆盖
  F32WidenF16Mixed（case 1/2）与 F64Widen（case 6）两条流水线。
- case 4 是“结构性不可触发”的对照：e32/m1、vl=4 时 8bit 掩码切片高 4 位恒 0，
  即使有 vs1 sNaN 也没有 `maskForReduction(1)`，两版都应为 0（实测一致）。
- 改后 emu 不是修复提交本身（`44af22172d` 无对应 emu），而是 `29ada0ea`
  （= `44af2217` + #3380 配置提交）。#3380 只加了一个 Config 类，不涉及
  VectorFloatAdder，因此用它做反向验证是安全的；这点在结论里一并说明。
- 波形窗口的定位没有用 rdcycle：本 emu 的 `rdcycle` 返回值不可用，最初用
  `wave_begin/wave_end` 打出的 cycle 是垃圾值，最终改为纯字符串标记 +
  `-C` 二分定位（`CASE1B` 在 9031–9062 拍之间出现），再用 `Vfalu.io_in_valid`
  在 VCD 里精确到 9107 拍。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-e600b1dd158d79ee2a5570f2c5291ed013762cc1` | `ABORT` | `   fcsr different at pc = 0x008000005a, right= 0x0000000000000000, wrong = 0x0000000000000010` |
| 对照版 `emu-29ada0eac6963b608e0f22186280e65076025993` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000386` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3384_repro.baseline.difftest.log`，对照版见
`log/pr3384_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
