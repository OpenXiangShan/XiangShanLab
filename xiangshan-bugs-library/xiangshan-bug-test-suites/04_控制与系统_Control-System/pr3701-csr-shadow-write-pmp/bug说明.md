# #3701 CSR：非法写 PMP/mireg/sireg 时的“影子写入”（wen 未使用 wenLegal）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9c5487c4f1ddd306b449e68e2bd7afd256fd5ee7`
  （2024-10-05 09:38:10 +0800，Xuan Hu，“fix(CSR): fix shadow write for many CSRs (#3701)”），
  1 个文件、+9/−9：`backend/fu/NewCSR/NewCSR.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3701
- 清单条目（`build/index_101_200.tsv` 序号 118）：
  “出现 Bug 时的 RTL 版本号 `a32bbcbba694191e4016bbb93b089b84c0a57233`”
- Bug 版本 emu：`emu-a32bbcbba694191e4016bbb93b089b84c0a57233`
  （292,218,080 B，md5 `db17e9215aa4beb0f6219680b04d11a0`）
- 反向验证 emu：`emu-9c5487c4f1ddd306b449e68e2bd7afd256fd5ee7`
  （292,743,944 B，md5 `84bb3d3186c304c7acc982de00fcd737`）
- 测试程序：`pr3701_repro.S`（另附 `.elf/.bin/.disasm.txt`）
- 运行日志：`pr3701_repro.baseline.log`（改前）、`pr3701_repro.fixed.log`（改后）
- 类别：`csr` / `pmp` / 权限例外

## 缺陷（来自 diff）

改前，PMP 及其它“影子存储”模块的写使能直接接的是 NewCSR 的原始 `wen`，
而不是经过权限过滤的 `wenLegal`：

```scala
pmpEntryMod.io.in.wen := wen                                    // 改前
mod.w.wen := wen && (addr === (0x3A0 + i / 8 * 2).U)            // pmpcfg
mod.w.wen := wen && (addr === (0x3B0 + i).U)                    // pmpaddr
-- 改后 --
pmpEntryMod.io.in.wen := wenLegal
mod.w.wen := wenLegal && ...
```

因此 S 模式下访问 M 级 CSR（`pmpcfg*`/`pmpaddr*`、`mireg*`、`sireg*` 等）虽然
会正确产生 `EX_II`（非法指令异常），但写数据仍被**同时**写进这些 CSR 的底层
寄存器——即“影子写入”。同理 `miregiprios`/`siregiprios` 的 `mod.w.wen`
也由 `wen` 改为 `mireg.w.wen`/`sireg.w.wen`，`addrInPerfCnt` 和 `csrAccess`
改用 `wenLegal`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：处理器处于 S 模式
- **C2**：S 模式执行非法 CSR 写：`csrw pmpcfg2, 0x07`、`csrw pmpaddr8, 0x123456`
- **C3**：两次访问都产生 `EX_II`（`mcause=2`）
- **C4**：M 模式陷阱处理中读回 `pmpcfg2`、`pmpaddr8`

## 测试程序设计

`pr3701_repro.S` 用一次 M→S 下降 + 两次非法 CSR 写来暴露影子写入：

1. **M 模式准备**：`pmpaddr0=-1`、`pmpcfg0=0x1f`（NAPOT RWX 覆盖全地址，
   否则 XiangShan 对无匹配项的 S/U 访问一律拒绝）；清 `pmpcfg2`、`pmpaddr8`；
   `mstatus.MPP=01`、`mstatus.MPIE=1`、`mepc=s_entry`，`mret` 进入 S 模式。
2. **第一次非法写**：S 模式执行 `csrw pmpcfg2, 0x07` → 应产生 `EX_II`
   （cause=2）。陷阱处理在 M 模式把 `mepc` 改成 `s_entry2` 后 `mret`。
3. **第二次非法写**：S 模式执行 `csrw pmpaddr8, 0x123456` → 同样 `EX_II`。
4. **M 模式检查**：第二次陷阱读回 `pmpcfg2`、`pmpaddr8`。改前影子写入使它们
   变成 `0x7` 和 `0x123456`；改后保持 `0`。

判据：两次陷阱均为 cause=2 且两个 CSR 读回全 0 → `PASS`；任一非 0 → `BUG`。

> 选择 entry 8（`pmpcfg2`/`pmpaddr8`）而不是 entry 0：被影子写入的条目
> A=OFF，不会破坏步骤 1 里覆盖全空间的 entry 0，从而不影响 S 模式取指。

## 复现结果

改前（`baseline.log`）：

```
IN_CSR_SHADOW_PMP
PMPCFG2,PMPADDR8 0x0000000000000007
0x0000000000123400
BUG pr3701 illegal S-mode pmp write changed PMP CSRs (shadow write)
Core 0: HIT GOOD TRAP at pc = 0x8000025a
instrCnt = 884, cycleCnt = 14,140, IPC = 0.062518
```

改后（`fixed.log`）：

```
IN_CSR_SHADOW_PMP
PMPCFG2,PMPADDR8 0x0000000000000000
0x0000000000000000
PASS pr3701 illegal S-mode pmp writes did not change PMP CSRs
Core 0: HIT GOOD TRAP at pc = 0x8000025a
instrCnt = 854, cycleCnt = 13,904, IPC = 0.061421
```

两版都正确产生了两次 cause=2 的非法指令异常（否则程序打印 `FAIL`），
区别只在 CSR 的底层寄存器是否被写：改前 `pmpcfg2=0x7`、`pmpaddr8=0x123400`
（NAPOT 地址编码右移两位），改后均为 0。

## 结论

`reproduced`：改前 RTL 在 S 模式非法写 `pmpcfg2`/`pmpaddr8` 时既报 `EX_II`
又悄悄改变了 PMP 的存储寄存器；改后 `wenLegal` 让非法写完全被丢弃。
双向运行的 `BUG`/`PASS` 输出与读回值明确可区分。

## 备注

- `a32bbcbb` 是 `9c5487c4` 的直接父提交，同时是 #3700 的修复提交；
  `9c5487c4` 同时是 #3702 的 bug 版本（见 `build/index_101_200.tsv` 序号 119）。
- 修复还覆盖 `mireg*`、`sireg*` 的 memidx 间接写与 perf 计数器地址识别，
  本程序用 PMP 作为最小可观测代表。
