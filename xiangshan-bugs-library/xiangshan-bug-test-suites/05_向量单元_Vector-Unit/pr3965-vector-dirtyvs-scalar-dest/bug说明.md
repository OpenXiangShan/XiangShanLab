# #3965 向量→标量指令（vmv.x.s 等）不应把 mstatus.VS 置 Dirty

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`547d96acd256eee44780b74685f60ab0981f9301`
  （2024-12-01 16:02:56 +0800，Tang Haojin，
  “fix(vector): do not set vs.dirty for some type of vecInsts (#3965)”）
  1 个文件、+14/−2：`src/main/scala/xiangshan/backend/rename/Rename.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3965
- 清单条目（`build/desc_101_200.tsv` 序号 172）：
  “vfmv.f.s/vcpop.m/vfirst.m/vmv.x.s (not modifying vector state) (A) ∧
  uopSplitType≠SCA_SIM (B) ∧ rename applies generic rule to set dirtyVs (C)
  ⇒ mstatus.VS wrongly set to Dirty”
- Bug 版本 emu：`emu-7071df62b8073cb0ad5b948b6762ec099408c3d2`
  （289,888,432 B，md5 `3a0a37304ddaeaeab15be583dec41a2d`）
- 修复版本 emu：`emu-547d96acd256eee44780b74685f60ab0981f9301`
  （289,545,624 B，md5 `6c1ea36518d97e6e4700f799ca26a291`）
- 测试程序：`pr3965_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3965_repro.baseline.log`、`pr3965_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`rename` / 向量状态（`Rename.scala` 的 `dirtyVs` 生成）

## 缺陷（来自 diff）

`Rename.scala` 改前：

```scala
// vector instructions' uopSplitType cannot be UopSplitType.SCA_SIM
uops(i).dirtyVs := (compressMasksVec(i) &
  Cat(io.in.map(_.bits.uopSplitType =/= UopSplitType.SCA_SIM).reverse)).orR
```

只知道“向量指令的 uopSplitType 不会是 SCA_SIM”，于是对**所有**向量 uop
都置 `dirtyVs`。但 `vfmv.f.s`、`vcpop.m`、`vfirst.m`、`vmv.x.s` 只是读
向量寄存器、写标量寄存器，不修改任何体系结构向量状态，不应弄脏 VS。

改后把这四条指令排除：

```scala
uops(i).dirtyVs := (compressMasksVec(i) & Cat(io.in.map(in =>
  in.bits.uopSplitType =/= UopSplitType.SCA_SIM &&
  !Seq((FuType.vfalu, VfaluType.vfmv_f_s),
       (FuType.vipu,  VipuType.vcpop_m),
       (FuType.vipu,  VipuType.vfirst_m),
       (FuType.vipu,  VipuType.vmv_x_s))
    .map(x => FuTypeOrR(in.bits.fuType, x._1) && in.bits.fuOpType === x._2)
    .reduce(_ || _)).reverse)).orR
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：向量状态有效且已 Dirty（`mstatus.VS=Dirty`），用一条真正修改向量状态 的指令进入该状态（测试用 `vmv.v.x v1, 5`）；
- **C2**：通过**一次** `mstatus` 写把 VS 改为 Initial(1)（分两次写会经过 Off， 触发重量级 flush，干扰观察）；
- **C3**：执行 `vmv.x.s a0, v1`（读 v1、写 a0，不改变向量状态）；
- **C4**：在随后的 trap 里采样 `mstatus.VS`。

### 原始说明

1. 向量状态有效且已 Dirty（`mstatus.VS=Dirty`），用一条真正修改向量状态
   的指令进入该状态（测试用 `vmv.v.x v1, 5`）；
2. 通过**一次** `mstatus` 写把 VS 改为 Initial(1)（分两次写会经过 Off，
   触发重量级 flush，干扰观察）；
3. 执行 `vmv.x.s a0, v1`（读 v1、写 a0，不改变向量状态）；
4. 在随后的 trap 里采样 `mstatus.VS`。

## 测试程序

`pr3965_repro.S`，M 模式；用 `ecall`（`mcause=11`）做串行化点，
trap handler 只对 ecall 加 `mepc+=4` 并 `mret`：

1. `mstatus.VS=Dirty` → `vsetvli e8,m1` → `vmv.v.x v1,5` → `ecall`（phase 0）；
2. 一次 `csrw mstatus` 把 VS 改成 Initial → `ecall`（phase 1）；
3. `vmv.x.s a0, v1` → `ecall`（phase 2，trap 里采样 `mstatus[10:9]`）；
4. 打印 `MSTATUS_VS`：`1` → `PASS pr3965`，`3` → `BUG pr3965`。

## 复现结果

`-C 3000000`，两版同一份 `.bin`：

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `7071df62` | `MSTATUS_VS 0x3`、`BUG pr3965 vmv.x.s set mstatus.VS=Dirty` | HIT GOOD TRAP，pc 0x80000222 |
| fix emu `547d96ac` | `MSTATUS_VS 0x1`、`PASS pr3965 vmv.x.s did not set mstatus.VS=Dirty` | HIT GOOD TRAP，pc 0x80000222 |

- 第 2 步之后 VS 已是 Initial(1)；只有执行 `vmv.x.s` 这一步会把两版分开：
  - 改前 rename 对所有向量 uop 置 `dirtyVs`，`vmv.x.s` 让 VS 又回到 Dirty(3)；
  - 改后四条向量→标量指令被排除，VS 保持 Initial(1)。
- 两版结束 pc 相同，其他输出一致。

## 结论

**`reproduced`**（已复现）：同一份程序，改前 `7071df62` 在 `vmv.x.s`
之后 `mstatus.VS=3`（Dirty，BUG）；改后 `547d96ac` 保持 `VS=1`
（Initial，PASS）。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-7071df62b8073cb0ad5b948b6762ec099408c3d2` | `ABORT` | `mstatus different at pc = 0x0080000050, right= 0x0000000a00000280, wrong = 0x8000000a00000680` |
| 对照版 `emu-547d96acd256eee44780b74685f60ab0981f9301` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000222` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3965_repro.baseline.difftest.log`，对照版见
`log/pr3965_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
