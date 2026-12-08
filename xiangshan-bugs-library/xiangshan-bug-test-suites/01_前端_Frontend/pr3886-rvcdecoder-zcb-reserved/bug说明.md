# #3886 RVCDecoder：Zcb 算术保留编码未判非法，illegal 的 mtval 被展开成 0

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`399766d91deff47155ba413cb78039ffb1cd66ee`
  （2024-11-21 13:45:46 +0800，HuSipeng，
  “fix(RVCDecoder): add check for zcb reserved space (#3886)”），
  实际改动在 rocket-chip 子模块：子模块指针
  `d24ca81a6 → 7ef6cd173`，对应
  `7ef6cd173990ceacedc34ae36cbe27155a199974`
  （2024-11-18，“fix(RVCDecoder): add check for zcb reserved space (#21)”），
  1 个文件、+2/−1：`src/main/scala/rocket/RVC.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3886
- 清单条目（`build/index_101_200.tsv` 序号 164）：
  “Zcb arithmetic (x(12,10)=111) (A) ∧ x(6,5)=11 (B) ∧
  x(4,2)=110 ∨ x(4,2)=111 (C) ⇒ reserved encoding decoded as legal
  ⇒ no illegal instruction exception; temporal relation not specified”
- Bug 版本 emu：`emu-6266af838c81401cf3b9c35cdb32ea3173b3c524`
  （291,274,040 B，md5 `3a1628ba11fd6a18e4e8fbb5c9bfb200`；
  已验证是修复提交的直接父提交）
- 修复版本 emu：`emu-399766d91deff47155ba413cb78039ffb1cd66ee`
  （291,353,616 B，md5 `887d2c5e91d61c489fb58cd6080f99aa`）
- 测试程序：`pr3886_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3886_repro.baseline.log`（bug 侧）、`pr3886_repro.fixed.log`（fix 侧），
  两次均为 `EMU_TRACE=1 --no-diff -C 100000`，串行、默认优先级
- 类别：`frontend` / `RVC` / `Zcb` / illegal-instruction

## 缺陷（来自 diff）

Zcb 算术指令（quadrant 1、funct3=100）用 `x[12:10]=111` 表示 Zcb 类，
`x[6:5]=11` 表示算术子类，再由 `x[4:2]` 选操作。`x[4:2]=110/111` 是保留
编码，按 spec 应判非法指令。前端 RVC 展开器里该组编码原来落到
`Seq(...)` 的第 5 项（无匹配），展开为 `unimp = 0.U`：

```scala
def zcb_res = x(12, 10).andR && x(6, 3).andR      // 新增
Seq(false.B, rd0, false.B, lui_res, zcb_res, false.B, false.B, false.B)
```

改前该项为 `false.B`，保留编码被当作普通指令展开成 0，后端看到
`0x00000000` 才报 illegal，于是 `mcause=2` 但 `mtval=0`（丢失原始 16 位
编码）；改后前端直接判非法，`mtval` 保留原指令 `0x9d79`。

（`x(6,3).andR` 同时覆盖 `x[6:5]=11` 且 `x[4:3]=11`，即
`x[4:2]=110/111`。）

## 测试程序

`pr3886_repro.S`：

1. 先执行合法 `c.zext.b`（`.2byte 0x9d61`，`a0=0x1ff → 0xff`）作健全性
   检查，证明 Zcb 算术通路本身可用；
2. 再执行保留编码 `.2byte 0x9d79`（`x[12:10]=111`、`x[6:5]=11`、
   `x[4:2]=110`）。若前端正确判非法，应进入 `m_trap` 且
   `mcause=2`、`mtval=0x9d79`；若被展开成 0 再由后端报错，则 `mtval=0`；
   若完全无 trap，程序走到 `v_no_trap` 记 BUG。
3. 判据：`mcause==2 && mtval==0x9d79` → PASS，否则打印对应的 BUG/FAIL。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `6266af83` | `TRAP 0x0000000000000002`、mepc `0x0000000080000030`、mtval `0x0000000000000000`、`BUG pr3886 reserved Zcb arith trap has wrong mtval (expanded to 0)` | HIT GOOD TRAP @ `0x80000200`，instrCnt 885 / cycleCnt 13,751 |
| fix emu `399766d9` | `TRAP 0x0000000000000002`、mepc `0x0000000080000030`、mtval `0x0000000000009d79`、`PASS pr3886 reserved Zcb arith encoding illegal with original mtval` | HIT GOOD TRAP @ `0x80000200`，instrCnt 891 / cycleCnt 13,790 |

两版的 trap 位置（`mepc=0x80000030`，即 `.2byte 0x9d79` 所在处）和
`mcause=2` 相同，唯一差异就是 `mtval`：0（bug，展开成 0 后由后端报错）
→ `0x9d79`（fix，前端直接判非法）。这正是清单条目描述的缺陷。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：执行 Zcb 算术类保留编码（`x[12:10]=111`、`x[6:5]=11`、`x[4:2]=110/111`）；
- **C2**：该指令走前端 RVC 展开路径（本程序直接从 M 态取指执行即可）。

## 结论

**`reproduced`**：bug emu 上 `mcause=2` 但 `mtval=0`（原始 16 位编码丢失，
说明是展开后的 `0x00000000` 触发 illegal）；fix emu 上同一指令
`mcause=2`、`mtval=0x9d79`，trap 位置不变。两版形成干净的
BUG→PASS 差异，缺陷按清单条目复现。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-6266af838c81401cf3b9c35cdb32ea3173b3c524` | `ABORT` | `  mtval different at pc = 0x00800000cc, right= 0x0000000000009d79, wrong = 0x0000000000000000` |
| 对照版 `emu-399766d91deff47155ba413cb78039ffb1cd66ee` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000200` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3886_repro.baseline.difftest.log`，对照版见
`log/pr3886_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
