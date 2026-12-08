# #3845 aes64ks1i 的保留 rnum（0xB..0xF）未在译码阶段报非法指令

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9c13e9625dd5ed5520c98b7b287a5c1bfa21f5be`
  （2024-11-07 16:16:38 +0800，lin zhida，
  “fix(aes): fix exception check for aes64ks1i.”）
  2 个文件、+15/−1：
  `src/main/scala/xiangshan/backend/decode/DecodeUnit.scala`、
  `src/main/scala/xiangshan/backend/decode/isa/bitfield/RiscvInst.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3845
- 清单条目（`build/desc_101_200.tsv` 序号 156）：
  “aes64ks1i (A) ∧ rnum in 0xB..0xF (reserved) (B) ⇒ no illegal instruction
  exception ⇒ instruction executes and writes rd”
- Bug 版本 emu：`emu-16534be3dcd1810cf96b4ea5033d4fc72fc0bfac`
  （289,105,352 B，md5 `62e279a9ebff9770b7e69f8866d9e7a1`）
- 修复版本 emu：`emu-9c13e9625dd5ed5520c98b7b287a5c1bfa21f5be`
  （289,175,464 B，md5 `ed45622da309d17aefbd0f813c8a2dcb`）
- 测试程序：`pr3845_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3845_repro.baseline.log`、`pr3845_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出，4.84 MB × 2）
- 类别：`decode` / `AES`（BKU 译码非法指令检查）

## 缺陷（来自 diff）

`RiscvInst.scala` 新增 RVK 位域与判定：

```scala
trait BitFieldsRVK { this: Riscv32BitInst =>
  def RNUM          : UInt = inst(23, 20)
  def isRnumIllegal = { this.RNUM > 0xA.U }
}
```

`DecodeUnit.scala` 把它并进 `exceptionII`：

```scala
private val isAes64ks1iIllegal =
  FuType.FuTypeOrR(decodedInst.fuType, FuType.bku) &&
  (decodedInst.fuOpType === BKUOpType.aes64ks1i) && inst.isRnumIllegal
...
private val exceptionII = ... || isAes64ks1iIllegal
```

改前没有任何 rnum 检查：`aes64ks1i rd, rs1, rnum` 的 `rs2[3:0]` 直接作为
rnum 使用，0xB..0xF 这五个保留值照样译码成 BKU.aes64ks1i 并执行、写 rd，
不报 `EX_II`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：标量加密扩展启用（`mstatus.FS=Initial`，程序同时置 VS=Initial）；
- **C2**：指令编码 `aes64ks1i`：`funct7=0011000, rs2[4]=1, rs2[3:0]=rnum, funct3=001, opcode=OP-IMM`；
- **C3**：rnum ∈ {0xB..0xF} 时，按规范必须 `mcause=2`（illegal instruction）。

### 原始说明

1. 标量加密扩展启用（`mstatus.FS=Initial`，程序同时置 VS=Initial）；
2. 指令编码 `aes64ks1i`：`funct7=0011000, rs2[4]=1, rs2[3:0]=rnum,
   funct3=001, opcode=OP-IMM`；
3. rnum ∈ {0xB..0xF} 时，按规范必须 `mcause=2`（illegal instruction）。

测试用三条指令（rd=a0、rs1=s1）：

| 指令 | 编码 | 期望 |
|---|---|---|
| `aes64ks1i a0, s1, 0xA` | `0x31a49513` | 合法，不陷入 |
| `aes64ks1i a0, s1, 0xB`（保留） | `0x31b49513` | `mcause=2` |
| `aes64ks1i a0, s1, 0xF`（保留） | `0x31f49513` | `mcause=2` |

## 测试程序

`pr3845_repro.S`，M 模式：

1. `mtvec=m_trap`、`mie=0`、`mstatus.FS/VS=Initial`；
2. 执行合法 `aes64ks1i ...,0xA`，把此前 trap 计数存到 `s3`
   （期望 0，证明合法指令没被误杀）；
3. 依次执行两条 `.word` 保留编码；trap handler 读 `mcause`、`mepc+=4`
   后 `mret`，trap 计数 `s2` 加一；
4. 打印 `TRAPS_AFTER_LEGAL`/`TRAPCNT`/`mcause`，判定：
   `s3==0 && s2==2 && s4==2` → `PASS pr3845`，否则 `BUG pr3845`。

## 复现结果

`-C 3000000`，两版同一份 `.bin`：

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `16534be3` | `TRAPS_AFTER_LEGAL 0`、`TRAPCNT 0`、`mcause 0x0`、`BUG pr3845 reserved aes64ks1i rnum not rejected in decode` | HIT GOOD TRAP，pc 0x80000246 |
| fix emu `9c13e962` | `TRAPS_AFTER_LEGAL 0`、`TRAPCNT 2`、`mcause 0x2`、`PASS pr3845 reserved aes64ks1i rnum raises illegal, rnum 0xa legal` | HIT GOOD TRAP，pc 0x80000246 |

- 两版合法 rnum=0xA 都没有陷入（`TRAPS_AFTER_LEGAL 0`），说明差异不是
  “整条指令被误判非法”；
- 改前两条保留编码的 `TRAPCNT=0`——译码没有报 `EX_II`，指令照常执行；
- 改后 `TRAPCNT=2` 且最后 `mcause=2`，两条保留编码都被拒。

## 结论

**`reproduced`**（已复现）：改前 `16534be3` 对保留 rnum 不报非法指令
（trap 计数 0）；改后 `9c13e962` 合法 rnum 照常执行、两条保留 rnum 都报
`mcause=2`（trap 计数 2）。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-16534be3dcd1810cf96b4ea5033d4fc72fc0bfac` | `ABORT` | `     a0 different at pc = 0x0080000048, right= 0x7c266e857c266e85, wrong = 0x857c266f857c266f` |
| 对照版 `emu-9c13e9625dd5ed5520c98b7b287a5c1bfa21f5be` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000246` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3845_repro.baseline.difftest.log`，对照版见
`log/pr3845_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
