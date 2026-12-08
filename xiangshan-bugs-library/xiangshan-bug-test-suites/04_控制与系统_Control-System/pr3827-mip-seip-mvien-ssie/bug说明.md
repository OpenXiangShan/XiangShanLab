# #3827 mip.SEIP 的别名条件必须是 mvien.SEIE = 0（而非 SSIE）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`55a6515dcb411e56774bb94441b8910fd0c17f2f`
  （2024-11-08 19:10:33 +0800，sinceforYy，
  “fix(mip): mip.seip is alias of mvip.seip when mvien.seie = 0”），
  1 个文件、+1/−1：`backend/fu/NewCSR/MachineLevel.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3827
- 清单条目（`build/index_101_200.tsv` 序号 152）：
  “mip write wen=1 (A) ∧ field path lacks otherwise hold (STIP ∨ LCOFIP)
  ∨ mvien.SEIE=0 (B) ∧ mip.SEIP write (C) ⇒ mip.STIP/LCOFIP not explicitly
  held ⇒ mip.SEIP alias condition uses mvien.SSIE not mvien.SEIE
  ⇒ SEIP write behavior wrong; temporal relation not specified”
- Bug 版本 emu：`emu-d372710a4aec50ceadf9fa4bd258b21aed9ce2d1`
  （290,826,224 B，md5 `00506b29a335d34db9747879050be84e`）
- 反向对照 emu：`emu-55a6515dcb411e56774bb94441b8910fd0c17f2f`
  （291,363,648 B，md5 `3e125a5afa8eed5d74293b740fee084c`）
- 测试程序：`pr3827_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3827_repro.baseline.log`、`pr3827_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / CSR / mip–mvip 别名（SEIP / mvien）

## 缺陷（来自 diff）

`mip`（0x344）的 `SEIP` 在 `mvien.SEIE = 0` 时是 `mvip`（0x309）`SEIP`
的别名：对 `mip.SEIP` 的写要通过 `toMvip.SEIP` 落到 `mvip.SEIP`。
改前（`d372710a`）的写使能条件错用了 `mvien.SSIE`（bit 1）：

```scala
// MachineLevel.scala（改前）
toMvip.SEIP.valid := wen && !this.mvien.SSIE
toMvip.SEIP.bits  := wdata.SEIP
```

于是：

- `mvien = {SSIE=1, SEIE=0}`（别名应当生效）时，`!SSIE = 0`，
  写 `mip.SEIP=1` 被丢弃，`mvip.SEIP` 和别名读回都保持 0；
- `mvien = {SSIE=0, SEIE=1}`（别名应当失效、`mip.SEIP` 只读 0）时，
  `!SSIE = 1`，写错误地传播进 `mvip.SEIP`。

修复把条件改为 `SEIE`（bit 9）：

```scala
// MachineLevel.scala（改后）
toMvip.SEIP.valid := wen && !this.mvien.SEIE
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5

共 5 个条件必须同时成立。

- **C1**：写 `mvien`（0x308），分别构造 `SSIE=1,SEIE=0` 与 `SSIE=0,SEIE=1` 两种组合；
- **C2**：写 `mip.SEIP`（`csrs 0x344, 0x200`）；
- **C3**：分别读回 `mip` 与 `mvip` 的 bit 9：
- **C4**：Phase A（`SSIE=1, SEIE=0`）：两者都应为 1（别名生效）；
- **C5**：Phase B（`SSIE=0, SEIE=1`）：两者都应为 0（别名失效且只读 0）。

### 原始说明

1. 写 `mvien`（0x308），分别构造 `SSIE=1,SEIE=0` 与 `SSIE=0,SEIE=1`
   两种组合；
2. 写 `mip.SEIP`（`csrs 0x344, 0x200`）；
3. 分别读回 `mip` 与 `mvip` 的 bit 9：
   - Phase A（`SSIE=1, SEIE=0`）：两者都应为 1（别名生效）；
   - Phase B（`SSIE=0, SEIE=1`）：两者都应为 0（别名失效且只读 0）。

## 测试程序

`pr3827_repro.S`：

1. M 态：`mtvec=m_trap`，`mie=0`（避免 pending SEIP 触发中断）；
   读初始 `mip/mvip`；
2. Phase A：`csrw 0x308, 0x2`（SSIE=1、SEIE=0）→ `ecall` 串行化 →
   `csrs 0x344, 0x200`（置 mip.SEIP）→ `ecall` → 读回 `mip.SEIP`、
   `mvip.SEIP`；
3. 清理：`mvien=0`，`csrw 0x344, 0` 经别名清掉 `mvip.SEIP`；
4. Phase B：`csrw 0x308, 0x200`（SSIE=0、SEIE=1）→ `ecall` →
   `csrs 0x344, 0x200`（应被丢弃）→ `ecall` → 读回两组 bit 9；
5. 报告并判定：
   - A：`mip.SEIP == 1 && mvip.SEIP == 1`
   - B：`mip.SEIP == 0 && mvip.SEIP == 0`
   - 都满足打印 `PASS pr3827`，否则打印各阶段取值与 `BUG pr3827`。

`ecall`（M 态，cause 11）作为串行化点，防止 `mvien`/`mip` 两次 CSR 写
在乱序执行中重排；`m_trap` 对 ecall 直接推进 `mepc` 并 `mret`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `d372710a` | `INIT_MIP_MVIP 0`；`PHASE_A mip.seip mvip.seip 0x0 / 0x0`；`PHASE_B ... 0x200 / 0x200`；`BUG pr3827 mip.seip/mvip.seip alias gated on mvien.SSIE` | HIT GOOD TRAP，pc 0x8000027a，instrCnt 1,571 / cycleCnt 17,975 / IPC 0.087399 |
| fix emu `55a6515d` | `INIT_MIP_MVIP 0`；`PHASE_A ... 0x200 / 0x200`；`PHASE_B ... 0x0 / 0x0`；`PASS pr3827 mip.seip aliases mvip.seip when mvien.seie=0` | HIT GOOD TRAP，pc 0x8000027a，instrCnt 1,579 / cycleCnt 18,013 / IPC 0.087659 |

- bug 版两个阶段的取值恰好互换：别名应生效的 Phase A 被丢弃（0/0），
  别名应失效的 Phase B 却写进去了（0x200/0x200）；
- fix 版两个阶段都与规范一致；
- 两版都走到同一个 `HIT GOOD TRAP`（pc 0x8000027a），差异只来自
  `mvien.SSIE` / `mvien.SEIE` 这一处条件。

## 波形证据

本项没有取波形：写使能从 `!mvien.SSIE` 改为 `!mvien.SEIE` 是 diff 中
唯一改动，测试两阶段在改前/改后恰好互换，直接对应这处条件。

## 结论

**`reproduced`**（已复现）。

- bug 版本：`mip.SEIP` 的别名写使能被 `mvien.SSIE` 错误门控，
  Phase A 丢失写入、Phase B 错误写入；
- 修复版本：按 `mvien.SEIE` 门控，两阶段的 `mip.SEIP`/`mvip.SEIP`
  读回都与规范一致；
- 机制与 diff 逐字对应：`toMvip.SEIP.valid` 从 `wen && !mvien.SSIE`
  改为 `wen && !mvien.SEIE`。

## 备注

- PR #3827 包含两个修复提交：`d372710a`（“add otherwise when wen mip”，
  本项选作 bug 版本）与 `55a6515d`（“seip alias … seie”，本项选作
  修复版本，其父提交正是 `d372710a`）。因此本目录复现的是 PR 的第二个
  修复点，而不是 “otherwise hold” 那部分；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-d372710a4aec50ceadf9fa4bd258b21aed9ce2d1` | `ABORT` | `    mip different at pc = 0x0080000030, right= 0x0000000000000200, wrong = 0x0000000000000000` |
| 对照版 `emu-55a6515dcb411e56774bb94441b8910fd0c17f2f` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000027a` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3827_repro.baseline.difftest.log`，对照版见
`log/pr3827_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
