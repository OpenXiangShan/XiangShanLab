# #3721 RVCDecoder 在 RV64 上把全部 Zcb 算术指令误判为非法

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`a38d1eab87777ed93b417106a7dfd58a062cee18`
  （2024-10-25 16:29:38 +0800，HuSipeng，
  “fix(zcb): fix ill insn check for zcb arith insn (#3721)”）
  XiangShan 仓库只更新 `rocket-chip` 子模块指针（`2c117a41`→`cf5f7662`）；
  实际 RTL 改动在 rocket-chip 的 `src/main/scala/rocket/RVC.scala`，
  1 个文件、+1/−2。
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3721
- 清单条目（`build/desc_101_200.tsv` 序号 128）：
  “execute Zcb arithmetic c.zext.b/c.zext.h/c.zext.w/c.sext.b/c.sext.h/
  c.not/c.mul (A) ∧ illegal-instruction condition wrong (B) ⇒ legal Zcb
  instruction flagged illegal”
- Bug 版本 emu：`emu-adf97c9442a4c2f60b635842b9b24b1dce2e425c`
  （291,489,592 B，md5 `53c5c8f6bd744f77fbe3db53bfe4b736`）
- 修复版本 emu：`emu-a38d1eab87777ed93b417106a7dfd58a062cee18`
  （291,488,872 B，md5 `3a804068cb2bba5c6ef4140308994930`）
- 测试程序：`pr3721_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3721_repro.baseline.log`、`pr3721_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`frontend` / RVC 展开（`PreDecode.RVCExpander` 使用的
  rocket-chip `RVCDecoder`）

## 缺陷（来自 diff）

rocket-chip `RVC.scala` 中 quadrant-1 的非法指令判定：

```scala
def arith_res = x(12, 10).andR && (if (xLen == 32) true.B else x(6) === 1.U)
Seq(false.B, rd0, false.B, lui_res, arith_res, false.B, false.B, false.B)
```

所有 Zcb 算术指令的编码都有 `x[12:10] = 111`、`x[6:5] = 11`：

- 在 RV32 上 `arith_res=true` → 判非法（这是 RV32 上本该非法的情形？）；
- 在 RV64 上则要求 `x(6)===1`，而 Zcb 算术的 `x[6]=1`、`x[5]=1`，
  于是 `x(6)===1` 恒成立——**所有** Zcb 算术指令都被 `q1_ill` 标成非法。

修复直接删掉这一项：

```scala
Seq(false.B, rd0, false.B, lui_res, false.B, false.B, false.B, false.B)
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：执行任意一条 Zcb 算术指令（`c.zext.b/c.sext.b/c.zext.h/c.sext.h/c.zext.w/c.not/c.mul`）
- **C2**：该指令经过前端 RVC 展开阶段
- **C3**：观察展开后是否报非法指令，以及合法路径的计算结果

### 原始说明

1. 执行任意 Zcb 算术指令（`c.zext.b/c.sext.b/c.zext.h/c.sext.h/
   c.zext.w/c.not/c.mul`）；
2. 改前：前端展开阶段报非法指令（`mcause=2`，`mtval` 为 16 位压缩编码）；
3. 改后：正常展开执行，结果正确。

## 测试程序

`pr3721_repro.S`，M 模式，直接用 `.2byte` 嵌入各条 Zcb 编码并自检结果：

| 指令 | 编码 | 输入 → 期望 |
|---|---|---|
| `c.zext.b a0` | `0x9d61` | 0x1ff → 0xff |
| `c.sext.h a1` | `0x9ded` | 0x8000 → 0xffff_ffff_ffff_8000 |
| `c.zext.w a2` | `0x9e71` | 0xFFFF_FFFF_DEAD_BEEF → 0xDEAD_BEEF |
| `c.not a3` | `0x9ef5` | 0x0F0F0F0F → 0xffff_ffff_f0f0_f0f0 |
| `c.mul a4,a5` | `0x9f5d` | 7×6 → 42 |
| `c.sext.b s0` | `0x9c65` | 0x80 → 0xffff_ffff_ffff_ff80 |
| `c.zext.h s1` | `0x9ce9` | 0x8001 → 0x8001 |

任何 trap 进入 `m_trap`，打印 `BUG pr3721 Zcb arith instruction
rejected/miscomputed` 以及 `mcause/mepc/mtval`；全部结果正确则
`PASS pr3721 all Zcb arith instructions legal and correct`。

## 复现结果

`-C 3000000`，两版同一份 `.bin`：

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `adf97c94` | `IN_ZCB_ARITH`、`BUG pr3721 Zcb arith instruction rejected/miscomputed`、`mcause=2`、`mepc=0x80000026`、`mtval=0x9d61` | HIT GOOD TRAP，pc 0x80000268 |
| fix emu `a38d1eab` | `IN_ZCB_ARITH`、`PASS pr3721 all Zcb arith instructions legal and correct` | HIT GOOD TRAP，pc 0x80000268 |

- 改前第一条 `c.zext.b`（`0x9d61`）就报 `mcause=2`，`mtval` 正是指令
  编码本身——前端把它当非法指令；
- 改后七条 Zcb 算术全部执行并通过数值自检；
- 两版结束 pc 相同。

## 结论

**`reproduced`**（已复现）：改前 `adf97c94` 上 Zcb 算术指令被
`RVCDecoder.q1_ill` 全部误判为非法（`mcause=2`、`mtval=0x9d61`）；
改后 `a38d1eab` 上同一份程序全部指令合法执行、结果正确。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-adf97c9442a4c2f60b635842b9b24b1dce2e425c` | `ABORT` | `     a0 different at pc = 0x0080000022, right= 0x00000000000000ff, wrong = 0x00000000000001ff` |
| 对照版 `emu-a38d1eab87777ed93b417106a7dfd58a062cee18` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000268` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3721_repro.baseline.difftest.log`，对照版见
`log/pr3721_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
