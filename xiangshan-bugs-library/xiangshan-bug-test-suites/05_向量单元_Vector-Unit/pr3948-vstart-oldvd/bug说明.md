# #3948 vstart ≠ 0 时不得消除旧 vd 依赖

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`72090f4c350c870160342d3a899f4b466e2c0840`
  （2024-11-28 11:05:45 +0800，Ziyue Zhang，
  “fix(decode): not eliminate old vd when vstart is not zero (#3948)”），
  3 个文件、+10/−8：
  `backend/decode/DecodeUnit.scala`、`backend/issue/Dispatch2Iq.scala`、
  `backend/issue/EntryBundles.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3948
- 清单条目（`build/index_101_200.tsv` 序号 168）：
  “vector instruction (A) ∧ (vstart=/=0 ∨ vleff/vloxe/vluxe needing old vd)
  (B) ∧ isDependOldVd not set (C) ∧ old vd dependency eliminated (D)
  ⇒ old vd elements 0..vstart not merged ⇒ result register differs from REF;
  temporal relation not specified”
- Bug 版本 emu：`emu-f6f8d1f71a8e862c5b6802ca64581daeffde4c4b`
  （289,162,200 B，md5 `6bdb4a524b061f9ef1d7ac3b0786beba`）
- 反向对照 emu：`emu-72090f4c350c870160342d3a899f4b466e2c0840`
  （289,110,440 B，md5 `68a1871bf197e7967ca05618a897dabf`）
- 测试程序：`pr3948_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3948_repro.baseline.log`、`pr3948_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / Decode–Dispatch / 向量旧 vd 依赖（vstart）

## 缺陷（来自 diff）

`Dispatch2Iq` 与 `EntryBundles` 在“tail 会被整段覆盖”时会把 vd 的
源类型改成 `no`（`ignoreOldVd`），从而消除对旧 vd 的依赖：

```scala
// Dispatch2Iq.scala（改前）
ignoreOldVd := SrcState.isReady(vlSrcStateVec.get(i)) && !isFof &&
               vlIsNonZero && !isDependOldVd && (ignoreTail || ignoreWhole)
// EntryBundles.scala（改前）
ignoreOldVd := !VlduType.isFof(entryReg.payload.fuOpType) && srcIsVec &&
               vlIsNonZero && !isDependOldVd && (ignoreTail || ignoreWhole)
```

改前 `DecodeUnit` 的 `isDependOldVd` 只覆盖一小批指令类别：

```scala
// DecodeUnit.scala（改前）
decodedInst.vpu.isDependOldVd := isVppu || isVecOPF || isVStore ||
  (isDstMask && !isOpMask) || isNarrow || isVlx || isVma
```

但 `vstart ≠ 0` 时，元素 0..vstart-1 必须保留旧 vd；
`vleff/vloxe/vluxe` 同样需要旧 vd。修复后：

```scala
// DecodeUnit.scala（改后）
val isVload = FuType.isVLoad(decodedInst.fuType)
val isVlx = isVload && (...vloxe || vluxe)
val isVle = isVload && (...vle || vleff || vlse)
val isFof = isVload && (decodedInst.fuOpType === VlduType.vleff)
val vstartIsNotZero = io.enq.vstart =/= 0.U
decodedInst.vpu.isDependOldVd := isVppu || isVecOPF || isVStore ||
  ... || isVlx || isVma || isFof || vstartIsNotZero
```

`Dispatch2Iq` / `EntryBundles` 中的 `!isFof` 条件随之删除
（`isFof` 已经并入 `isDependOldVd`），同时用 `FuType.isVLoad` 把
`fuOpType` 的比较限定在向量 load 上（不同单元的 `fuOpType` 可能同值）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：旧 vd 有一个**在飞**的生产者（写 v1 的向量 load 尚未写回）；
- **C2**：`csrw vstart, k`（k≠0）冲刷流水线，使随后的向量 load 以 `vstart = k` 重新解码；
- **C3**：该 consumer 是 unit-stride 向量 load（向量算术在 vstart≠0 时会被 VecExceptionGen 以 `vstartIllegal` 拒绝，不能作为可观测载体）， 其 tail 被 `vta` 完整覆盖，于是 `ignoreOldVd` 成立；

### 原始说明

1. 旧 vd 有一个**在飞**的生产者（写 v1 的向量 load 尚未写回）；
2. `csrw vstart, k`（k≠0）冲刷流水线，使随后的向量 load 以
   `vstart = k` 重新解码；
3. 该 consumer 是 unit-stride 向量 load（向量算术在 vstart≠0 时会被
   VecExceptionGen 以 `vstartIllegal` 拒绝，不能作为可观测载体），
   其 tail 被 `vta` 完整覆盖，于是 `ignoreOldVd` 成立；
4. 改前：consumer 不再等待 producer，元素 0..k-1 合并到的是
   写回前的旧值（本程序为 0）；改后：依赖保留，等到 producer 的
   新值再合并。

## 测试程序

`pr3948_repro.S`：

1. M：`mtvec=m_trap`；`mstatus.VS = Dirty`；预读 `fastbuf`
   使其命中缓存；
2. `vsetvli e32, m1, ta, ma`（vl=4）；`vmv.v.x v1, 0x5a5a5a5a`
   写入已提交的旧值；
3. `vle32.v v1, (slowbuf)`：生产者在首次访问的冷行上
   （`slowbuf` 与前面内容隔开 4 KiB），得到 `0x77777777`；
4. `csrw vstart, 2`：0→2 触发冲刷，生产者在飞；
5. `vle32.v v1, (fastbuf)`：consumer 以 `vstart = 2` 解码。
   元素 0、1 必须与生产者的 v1（`0x77777777`）合并，
   元素 2、3 来自 `fastbuf`（`0x22222222`）；
6. `ecall` 串行化后 `vse32.v` 存出 v1 的 4 个元素，读 `vstart`；
7. 判定：`v1 = {0x77777777, 0x77777777, 0x22222222, 0x22222222}`、
   `vstart = 0` → `PASS pr3948`，否则 `BUG pr3948`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `f6f8d1f7` | `V1_ELEMS`：`0x0`、`0x0`、`0x22222222`、`0x22222222`；`VSTART_AFTER 0x0`；`BUG pr3948 old vd eliminated although vstart!=0` | HIT GOOD TRAP，pc 0x80000284，instrCnt 1,131 / cycleCnt 15,038 / IPC 0.075209 |
| fix emu `72090f4c` | `V1_ELEMS`：`0x77777777`、`0x77777777`、`0x22222222`、`0x22222222`；`VSTART_AFTER 0x0`；`PASS pr3948 vstart!=0 kept old vd for elements 0..vstart-1` | HIT GOOD TRAP，pc 0x80000284，instrCnt 1,192 / cycleCnt 15,462 / IPC 0.077092 |

- bug 版元素 0、1 是 `0`：旧 vd 依赖被消除，consumer 没有等待
  在飞的生产者，合并到的是写回前的 v1（首触冷行的 load 尚未回写）；
- fix 版元素 0、1 是生产者的新值 `0x77777777`，元素 2、3 正常来自
  `fastbuf`；
- 两版 `vstart` 在提交时都被复位为 0（与 `ecall` 串行化后的架构状态
  一致），差异只在元素 0..vstart-1 是否与旧 vd 正确合并。

## 对照说明

- 程序里没有额外对照：本缺陷的必要条件是“vstart≠0 的 consumer
  与在飞 producer 同写 vd”，`slowbuf`/`fastbuf` 已把 producer 与
  consumer 分开在两个地址上；
- 向量算术在 vstart≠0 时会被拒绝（`vstartIllegal`），因此用
  向量 load 作为 consumer，与修复提交的说明一致。

## 波形证据

本项没有取波形：`isDependOldVd` 缺少 `vstartIsNotZero`、`ignoreOldVd`
在 tail 覆盖时消除 vd 源，都是 diff 的直接事实；两版在元素 0、1 上的
差异（`0x0` vs `0x77777777`）就是 `ignoreOldVd` 的直接可观测结果。

## 结论

**`reproduced`**（已复现）。

- bug 版本：vstart≠0 的向量 load 在 tail 覆盖时消除了旧 vd 依赖，
  元素 0..vstart-1 合并到写回前的旧值（0），与架构要求不符；
- 修复版本：`isDependOldVd` 在 `vstartIsNotZero`（以及 `isFof`）时
  恒为真，consumer 等待在飞的生产者，元素 0、1 得到 `0x77777777`；
- 机制与 diff 逐字对应：`DecodeUnit` 增加 `vstartIsNotZero || isFof`，
  `Dispatch2Iq`/`EntryBundles` 去掉 `!isFof` 条件。

## 备注

- `f6f8d1f7` 是 `72090f4c` 的父提交，与 `index_101_200.tsv` 的
  bug/fix 对应一致；
- 本目录的 emu 是 2024-11 批次（含 `EMU_TRACE` 的 `[PERF ]` 输出）；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-f6f8d1f71a8e862c5b6802ca64581daeffde4c4b` | `ABORT` | ` v1_low different at pc = 0x0080000064, right= 0x7777777777777777, wrong = 0x0000000000000000` |
| 对照版 `emu-72090f4c350c870160342d3a899f4b466e2c0840` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000284` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3948_repro.baseline.difftest.log`，对照版见
`log/pr3948_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
