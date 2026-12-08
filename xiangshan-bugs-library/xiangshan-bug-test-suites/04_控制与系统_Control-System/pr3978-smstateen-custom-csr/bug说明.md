# #3978 Smstateen：custom 位检查的地址解码写反（`=/=` 应为 `===`），mstateen0.C=0 时 S 模式所有 CSR 访问都被判非法

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`ad15bdb2988042cbc43f0618dff48e56b7812476`
  （2024-12-09 18:38:48 +0800，NewPaulWalker，
  “fix(Smstateen): fix access check when Smstateen extension enable. (#3978)”），
  2 个文件、+7/−7：`backend/fu/NewCSR/CSRPermitModule.scala`、
  `scripts/xiangshan.py`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3978
- 清单条目（`build/index_101_200.tsv` 序号 174，`build/desc_101_200.tsv` 第 75 行）：
  “Smstateen enabled (A) ∧ (VS-mode access to S-mode custom CSR ∨
  U-mode custom CSR with csrIsUCustom condition reversed ∨ virtual-mode
  access to AIA stopi CSR with hstateen0.AIA=0) (B) ⇒ VS custom CSR access
  wrongly illegal ∧ U-mode custom CSR misjudged ∧ stopi CSR access check
  missing; temporal relation not specified”
- Bug 版本 emu：`emu-fad7803d97ed4a987a743036cec42d1c07b48e2e`
  （292,634,200 B，md5 `8ada3ae6e05d0011d582c157d226daee`）
- 反向对照 emu：`emu-ad15bdb2988042cbc43f0618dff48e56b7812476`
  （292,137,912 B，md5 `2574d6e81bced315be355b8e9e9a910c`；2026-11-30 构建完成）
- 测试程序：`pr3978_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建成功）
- 类别：`csr` / Smstateen（custom state enable）

## 缺陷（来自 diff）

改前 `CSRPermitModule.scala:215-220`：

```scala
// [0x800, 0x8ff], [0xcc0, 0xcff]
private val csrIsUCustom   = (addr(11, 8) =/= "b1000".U) || (addr(11, 6) =/= "b100011".U)
private val allCustom      = csrIsHVSCustom || csrIsSCustom || csrIsUCustom
private val accessCustom_EX_II = allCustom && (
  !privState.isModeM && !mstateen0.C.asBool ||
    privState.isModeHU && !sstateen0.C.asBool
)
```

注释写的是 U-custom 范围 `[0x800,0x8ff]`、`[0xcc0,0xcff]`，但解码用了
“不等”而不是“相等”——`csrIsUCustom` 在**绝大多数** CSR 地址上为真
（只有 `addr[11:8]==0x8 && addr[7:6]==11` 即 `[0x8c0,0x8ff]` 为假）。
于是 `allCustom` 几乎恒真，`accessCustom_EX_II` 的第一项
（`!isModeM && !mstateen0.C`）在 S/VS/U 模式下只要 `mstateen0.C=0` 就
成立——**任何** CSR 访问（包括 `sstatus` 这种标准 CSR）都被当成
custom CSR 而抛非法指令。

修复（`ad15bdb2`）：

```scala
private val csrIsUCustom = (addr(11, 8) === "b1000".U) || (addr(11, 6) === "b110011".U)
```

改后 `csrIsUCustom` 只在两个注释中的 U-custom 区间为真；`sstatus` 等
标准 CSR 不再被计入 `allCustom`。

同一提交还修了两处相邻问题（本测试不覆盖，仅记录）：

1. `rwCustom_EX_II = csrAccess && isModeVS && csrIsCustom`（改前
   `:144`）被删除——它让 VS 模式下**所有** custom CSR 访问无条件非法；
2. AIA `stopi` 的虚拟化检查：改前
   `csrIsAIA = ssAiaHaddr … || ssAiaVSaddr`（不含 `stopi`），
   `accessAIA_EX_VI = csrIsAIA && mstateen0.AIA && isVirtual`；改后
   `csrIsAIA` 加入 `addr === CSRs.stopi`，
   `accessAIA_EX_VI = ssAiaSaddr && isVirtual && !hstateen0.AIA`。

`mstateen0.C` 的复位值是 **1**（`StateEnBundle.scala:12`
`val C = RW(0).withReset(1.U)`），所以缺省状态下测试的第一阶段
（C=1）必须一切正常，才能把第二阶段（C=0）的差异归因到解码翻转。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：第二阶段（测试）：M 模式用 `csrrc zero, 0x30c, 1` 清掉 `mstateen0.C`，再次 `mret` 到同一 S 模式 stub：
- **C2**：全部逻辑都在 CSR 读写与异常路径上，无时序依赖。

以下条目是对照/排除项，不参与 Trigger：

- 第一阶段（对照）：`mstateen0.C=1`，S 模式执行 `csrr t0, sstatus` + `ecall`。`sstatus`（0x100）在改前改后都满足 `accessCustom_EX_II=0` （C=1 使第一项为假；`isModeHU=0`），因此两版都应先读到 sstatus， 再由 `ecall` 陷入 M（`mcause=9`，`medeleg=0`）；

### 原始说明

1. 第一阶段（对照）：`mstateen0.C=1`，S 模式执行 `csrr t0, sstatus` +
   `ecall`。`sstatus`（0x100）在改前改后都满足 `accessCustom_EX_II=0`
   （C=1 使第一项为假；`isModeHU=0`），因此两版都应先读到 sstatus，
   再由 `ecall` 陷入 M（`mcause=9`，`medeleg=0`）；
2. 第二阶段（测试）：M 模式用 `csrrc zero, 0x30c, 1` 清掉
   `mstateen0.C`，再次 `mret` 到同一 S 模式 stub：
   - 改前：`allCustom=1`（`csrIsUCustom` 对 0x100 为真）且
     `!isModeM && !C` 成立 → 访问 `sstatus` 本身抛非法指令
     （`mcause=2`），`ecall` 根本没有执行；
   - 改后：`csrIsUCustom=0`（0x100 既不在 `[0x800,0x8ff]` 也不在
     `[0xcc0,0xcff]`），`allCustom=0` → `csrr sstatus` 正常执行，
     随后的 `ecall` 给 `mcause=9`；
3. 全部逻辑都在 CSR 读写与异常路径上，无时序依赖。

## 测试程序

`pr3978_repro.S`：

1. M：`mtvec=m_trap`、`medeleg=0`；PMP entry0 = TOR [0, 2^46) R/W/X
   （S 模式取指需要）；读 `mstateen0`（0x30c）并打印（应为 `1`）；
2. Phase 0（对照，C=1）：`mstatus.MPP=S`，`mret` 到 `s_entry`
   （`csrr t0, sstatus` + `ecall`），期望 `mcause=9`；
   handler 收到 `mcause=9` → 记 `CTRL_PHASE ecall`，回 M 到
   `m_after_ctrl`；
3. M：`csrrc zero, 0x30c, 1` 清 C，读回打印（应为 `0`）；
4. Phase 1（测试，C=0）：再次 `mret` 到 `s_entry`：
   - `mcause=2`（S 模式访问 sstatus 非法）→ `BUG pr3978`；
   - `mcause=9`（sstatus 读到、ecall 执行）→ `PASS pr3978`；
   - 其它/对照阶段即异常 → `ERROR pr3978`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `fad7803d` | `MSTATEEN0_C1 0xdc00000000000001`、`CTRL_PHASE ecall`、`CTRL_OK`、`MSTATEEN0_C0 0xdc00000000000000`、`BUG pr3978 every S-mode CSR access is illegal while mstateen0.C=0` | HIT GOOD TRAP，pc 0x800002f2，instrCnt=979，cycleCnt=14,830 |
| fix emu `ad15bdb2` | `MSTATEEN0_C1 0xdc00000000000001`、`CTRL_PHASE ecall`、`CTRL_OK`、`MSTATEEN0_C0 0xdc00000000000000`、`PASS pr3978 S-mode sstatus access stays legal with mstateen0.C=0` | HIT GOOD TRAP，pc 0x800002f2，instrCnt=977，cycleCnt=14,770 |

对照阶段（`mstateen0.C=1`）的 `ecall` 正常走完并打印 `CTRL_OK`，
说明 S 模式进入、CSR 写和 trap 路径都正常；清掉 `C` 后，程序在
测试阶段读标准 CSR `sstatus` 即被判非法，落入 `BUG` 分支。

## 结论

**`reproduced`**（已复现）。

- 改前 `fad7803d`：清掉 `mstateen0.C` 后，S 模式读标准 CSR `sstatus`
  被判非法，进入 `BUG` 分支；
- 改后 `ad15bdb2`：同一程序在 `mstateen0.C=0` 下 `sstatus` 访问保持合法，
  打印 `PASS pr3978`；对照阶段（`C=1`）两版都 `CTRL_OK`；
- 两版其余可观测字段相同，仅被测 CSR 访问的合法性不同。

## 备注（测试设计上的诚实说明）

- **为什么用 `sstatus` 而不是 U-custom 地址**：bug 的本质是“标准 CSR 被
  误判为 custom”，用标准 CSR 能直接暴露；若用真正的 U-custom 地址
  （如 0x800），改前改后都会因 `sstateen0.C`/`mstateen0.C` 的合法拦截
  而非法，区分度反而下降；
- **清单条目里还有 VS-custom 与 stopi/hstateen0.AIA 两个子问题**：它们
  需要 H 扩展与虚拟化环境，构造与判定都更重；本测试只针对解码翻转
  （U-custom 误判 → S 模式全部 CSR 非法）这一条，README 中如实标注；
- **`mstateen0.C` 复位为 1**：测试先跑对照阶段并检查复位值，避免把
  “复位值不是 1”导致的差异误记成 bug。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-fad7803d97ed4a987a743036cec42d1c07b48e2e` | `ABORT` | `     t0 different at pc = 0x00800000d0, right= 0x0000000200000000, wrong = 0x00000000800000d4` |
| 对照版 `emu-ad15bdb2988042cbc43f0618dff48e56b7812476` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002f2` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3978_repro.baseline.difftest.log`，对照版见
`log/pr3978_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
