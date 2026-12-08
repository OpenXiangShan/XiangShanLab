# #4024 掩码逻辑向量指令被标成 simple split，mstatus.VS 不置 Dirty

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9cf1e44e91ce75be8c3ad0382ebd492ed24af96d`
  （2024-12-12 14:23:05 +0800，Ziyue Zhang，
  “fix(uopsplit): set vector instructions never use simple split type (#4024)”），
  2 个文件：`backend/decode/VecDecoder.scala`（11 条指令的
  `UopSplitType` 改动）、`xiangshan/package.scala`（删除
  `VEC_M0M`/`VEC_MMM = "b000000"` 定义）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4024
- 清单条目（`build/desc_101_200.tsv` 序号 182）：
  “vector instruction (VMAND_MM etc mask/M-class) (A) ∧ split type is simple
  (VEC_MMM/VEC_M0M) but instruction needs complex decoder (B) ⇒ skips complex
  decoder ⇒ exception check skipped ∧ VS dirty not set; temporal relation not
  specified”
- Bug 版本 emu：`emu-98d2aaa11d31fd820f9b467430167c1d91eea340`
  （291,635,424 B，md5 `5822a899e0e7681196068cfbe248f4a5`）
- 反向对照 emu：`emu-9cf1e44e91ce75be8c3ad0382ebd492ed24af96d`
  （291,592,576 B，md5 `b96e3e0367d69d4aebd50664565f6573`）
- 测试程序：`pr4024_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr4024_repro.baseline.log`、`pr4024_repro.fixed.log`
- 类别：`backend` / Rename / 向量状态 dirty 位（mstatus.VS）

## 缺陷（来自 diff）

```scala
// VecDecoder.scala（改前）
VMAND_MM  -> OPMVV(..., UopSplitType.VEC_MMM),   // "b000000"
VMANDN_MM -> OPMVV(..., UopSplitType.VEC_MMM),
... VMSOF_M -> OPMVV(..., UopSplitType.VEC_M0M), // 同样 "b000000"
// VecDecoder.scala（改后）
VMAND_MM  -> OPMVV(..., UopSplitType.dummy),     // "b111111"
... 共 11 条掩码逻辑指令
```

`package.scala` 里 `UopSplitType.SCA_SIM` 也是 `"b000000"`，
而 Rename 用它判断“简单指令、不动向量状态”：

```scala
// Rename.scala
uops(i).dirtyVs := (
  compressMasksVec(i) & Cat(io.in.map(in =>
    // vector instructions' uopSplitType cannot be UopSplitType.SCA_SIM
    in.bits.uopSplitType =/= UopSplitType.SCA_SIM &&
    !UopSplitType.isAMOCAS(in.bits.uopSplitType) && ...
  ).reverse)
).orR
```

`dirtyVs` 一路传到 ROB，提交时产生 `dirty_vs`，CSR 据此把
`mstatus.VS` 置 Dirty：

```scala
// Rob.scala
val dirty_vs = io.commits.isCommit && VecInit(dirtyVs).asUInt.orR
io.csr.dirty_vs := GatedValidRegNext(dirty_vs)
// MachineLevel.scala (mstatus)
when (robCommit.vsDirty || writeVCSR) { reg.VS := ContextStatus.Dirty }
```

于是改前 `vmand.mm` 等掩码逻辑指令的 split type 与 SCA_SIM 撞码，
Rename 把它们当简单指令，提交时 `dirtyVs=0`，`mstatus.VS` 永远
停在 Initial——它们明明写了向量寄存器（vd）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：让向量状态处于 `mstatus.VS = Initial`（非 Off，指令合法）；
- **C2**：建立合法 vtype（`vsetivli`，它自己的 VSET split type 会置 Dirty， 所以要在它提交之后再把 VS 复位成 Initial）；
- **C3**：执行一条掩码逻辑指令 `vmand.mm v1, v2, v3`（不写整数/浮点寄存器， 只写向量寄存器 v1）；
- **C4**：在其提交之后读 `mstatus[10:9]`。

### 原始说明

1. 让向量状态处于 `mstatus.VS = Initial`（非 Off，指令合法）；
2. 建立合法 vtype（`vsetivli`，它自己的 VSET split type 会置 Dirty，
   所以要在它提交之后再把 VS 复位成 Initial）；
3. 执行一条掩码逻辑指令 `vmand.mm v1, v2, v3`（不写整数/浮点寄存器，
   只写向量寄存器 v1）；
4. 在其提交之后读 `mstatus[10:9]`。

## 测试程序

`pr4024_repro.S`（两次 ecall 做串行化，避免乱序执行让 CSR 读早于
向量指令提交）：

1. 安装 M trap handler；M 态 `mstatus.VS = Initial`；
2. `vsetivli zero, 4, e8, m1, ta, ma` 建立 vtype，随后 `ecall`：
   trap 1 在 vsetvli 提交之后进入 handler，handler 把 `mstatus.VS`
   复位为 Initial（此时 vsetvli 的 VS-dirty 脉冲早已落地），`mret`；
3. `vmand.mm v1, v2, v3`，随后 `ecall`：trap 2 在 vmand 提交之后
   进入 handler，handler 读 `mstatus` 存入 s2，`mret`；
4. 主流程打印 mstatus 与 `VS = mstatus[10:9]`：等于 3（Dirty）打
   `PASS pr4024`，否则打 `BUG pr4024`。

用两次 ecall 而不是直接 `csrr mstatus`，是因为 CSR 读在发射/执行时
采样、而 VS-dirty 由 ROB 在提交时更新；trap 是架构上的串行点，
保证读之前 vmand 已经提交、dirty 脉冲已经落到 CSR。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `98d2aaa1` | `mstatus = 0x0000040a00001a00`，`VS = 0x1`；`BUG pr4024 vmand.mm committed without setting mstatus.VS Dirty` | exit 0 |
| fix emu `9cf1e44e` | `mstatus = 0x8000040a00001e00`，`VS = 0x3`；`PASS pr4024 vmand.mm set mstatus.VS to Dirty` | exit 0 |

- bug 版：`vmand.mm` 提交后 VS 仍为 Initial（1），SD 位（bit 63）也未置；
- fix 版：VS 变 Dirty（3），SD 位一并置 1（0x8000040a…），
  与 `dirtyVs → dirty_vs → mstatus.VS=Dirty` 的通路一致。

## 结论

**`reproduced`**（已复现）。

- 改前：掩码逻辑指令的 split type 与 `SCA_SIM` 撞码，Rename 清掉
  `dirtyVs`，`vmand.mm` 提交后 `mstatus.VS` 仍是 Initial；
- 改后：同一程序读到 VS=Dirty；
- 差异与 diff 中 `VEC_MMM/VEC_M0M ("b000000")` → `UopSplitType.dummy
  ("b111111")` 的改动逐条对应。

## 备注

- 清单同时提到“skips complex decoder ⇒ exception check skipped”；
  掩码逻辑指令本身没有可触发的访存/段异常路径，故本程序只验证
  VS-dirty 这一可观测后果；
- 测试刻意不使用 `vsetvli` 之后的 `csrw mstatus` 无串行化写法，
  因为乱序 CSR 读可能早于 vsetvli 的提交时 dirty 更新，造成
  “两版都读到 Dirty”的假象；ecall 串行化消除了这一竞争。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-98d2aaa11d31fd820f9b467430167c1d91eea340` | `ABORT` | `mstatus different at pc = 0x0080000048, right= 0x8000000a00000680, wrong = 0x0000000a00000280` |
| 对照版 `emu-9cf1e44e91ce75be8c3ad0382ebd492ed24af96d` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000256` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr4024_repro.baseline.difftest.log`，对照版见
`log/pr4024_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
