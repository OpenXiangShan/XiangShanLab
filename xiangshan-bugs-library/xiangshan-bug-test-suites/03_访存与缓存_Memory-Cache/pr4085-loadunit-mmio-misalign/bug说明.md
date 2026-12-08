# #4085 LoadUnit：MMIO 非对齐 load 已有访问异常时仍被改报 loadAddrMisaligned

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`6aee9d0b6230cff5df58e055e53e983caa31f477`
  （2024-12-27 10:37:09 +0800，Anzo，
  “fix(LoadUnit): fix Load misalign related bugs (#4085)”），
  1 个文件、+7/−3：`src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4085
- 清单条目（`build/index_101_200.tsv` 序号 195）：
  “misaligned load (A) ∧ address judged mmio/uncache by PBMT/PMA (B)
  ∧ no pf/af (C) ⇒ s2_check_mmio suppresses misalign handling
  ⇒ loadAddrMisaligned exception not raised ∧ load executed as MMIO
  ∧ prefetch requests wrongly use misalign logic; temporal relation not specified”
- Bug 版本 emu（75ed9f4b，父提交）：`emu-75ed9f4b75e035c224d8b7cc64c031e797e909ae`
  （258,445,968 B，md5 `1dedc44ea050e0e425ed92355dcefad3`；2026-11-30 构建完成）
- 反向验证 emu：`emu-6aee9d0b6230cff5df58e055e53e983caa31f477`
  （258,927,280 B，md5 `f5963e6d79b3e05b2981d183c10aee00`）
- 测试程序：`pr4085_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 类别：`mem` / LoadUnit S2 异常生成 / MMIO 非对齐访问

## 缺陷（来自 diff）

改前 S2 的 MMIO 判定完全不看当前 uop 是否已经带有异常，并且对
`isMisalign` 的清零写在 `s2_out := s2_in` **之前**，是死赋值：

```scala
// LoadUnit.scala（改前 75ed9f4b）
val s2_check_mmio = !s2_prf && !s2_in.tlbMiss &&
                    Mux(Pbmt.isUncache(s2_pbmt), s2_in.mmio, s2_pmp.mmio)
...
when (!s2_in.delayedLoadError && (s2_prf || s2_in.tlbMiss && !s2_tlb_unrelated_exceps)) {
  s2_exception_vec := 0.U.asTypeOf(s2_exception_vec.cloneType)
  s2_out.isMisalign := false.B          // 后面被 s2_out := s2_in 覆盖
}
...
val s2_real_exceptionVec = WireInit(s2_exception_vec)
s2_real_exceptionVec(loadAddrMisaligned) := s2_out.isMisalign && s2_check_mmio
...
s2_out := s2_in                         // 覆盖上面那次 isMisalign 赋值
```

修复做两件事（`6aee9d0b`）：

1. 增加“已有异常”判定，并把 `isMisalign` 的清零改到最终赋值：

```scala
val s2_isMisalign = WireInit(s2_in.isMisalign)
val s2_un_misalign_exception = s2_vecActive &&
  (s2_trigger_debug_mode ||
   ExceptionNO.selectByFuAndUnSelect(s2_exception_vec, LduCfg,
     Seq(loadAddrMisaligned)).asUInt.orR)
val s2_check_mmio = ... && !s2_un_misalign_exception
...
s2_out.isMisalign := s2_isMisalign     // 移到 s2_out := s2_in 之后
```

2. 于是 `s2_real_exceptionVec(loadAddrMisaligned) := isMisalign && check_mmio`
   在“已经存在别的异常（pf/af/debug）”时不再置位，异常优先级不会把
   真正的访问异常/页错误挤掉。

改前的问题正是：向量访问 uncache 地址**本来就**会产生 `loadAccessFault`
（`s2_exception_vec(loadAccessFault) := s2_vecActive && (... s2_actually_uncache ...)`），
但 `s2_check_mmio` 同时为 1，使 `loadAddrMisaligned` 也被置位；按
`ExceptionNO` 的优先级 misalign（cause 4）高于 access fault（cause 5），
最终 trap 报成了 `loadAddrMisaligned`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：向量 load（`s2_vecActive`），并且元素地址非对齐、落在同一个 16B 块内 （`misalignWith16Byte=1`，不进 LoadMisalignBuffer，`s2_mis_align=0`）。 XiangShan 的 unit-stride 向量 uop 在 VSplit 中被折成 16B 对齐的块访问 （`genUSSplitAddr` 清低 4 位，`alignedType=0b100`），LoadUnit 永远看不到 非对齐地址；只有 **strided/indexed** 向量元素访问才把真实地址 （`alignedType=eew`）送进 LoadUnit，所以必须用 `vlse64.v`。
- **C2**：物理地址在 `pma_init` 的 uncache 区间。`0x4060_0000..0x7FFF_FFFF` 属于 TOR `[0x3A00_0000, 0x8000_0000)`（w=r=1, c=0）， → `pmp.mmio=1`、`s2_actually_uncache=1`。
- **C3**：该地址没有 TLB miss、没有 pf：裸机 satp=0 + PMP allow-all。

### 原始说明

1. 向量 load（`s2_vecActive`），并且元素地址非对齐、落在同一个 16B 块内
   （`misalignWith16Byte=1`，不进 LoadMisalignBuffer，`s2_mis_align=0`）。
   XiangShan 的 unit-stride 向量 uop 在 VSplit 中被折成 16B 对齐的块访问
   （`genUSSplitAddr` 清低 4 位，`alignedType=0b100`），LoadUnit 永远看不到
   非对齐地址；只有 **strided/indexed** 向量元素访问才把真实地址
   （`alignedType=eew`）送进 LoadUnit，所以必须用 `vlse64.v`。
2. 物理地址在 `pma_init` 的 uncache 区间。`0x4060_0000..0x7FFF_FFFF`
   属于 TOR `[0x3A00_0000, 0x8000_0000)`（w=r=1, c=0），
   → `pmp.mmio=1`、`s2_actually_uncache=1`。
3. 该地址没有 TLB miss、没有 pf：裸机 satp=0 + PMP allow-all。

此时改前 `s2_check_mmio=1` 且 `s2_out.isMisalign=1`：
`loadAccessFault` 与 `loadAddrMisaligned` 同时置位 → 优先级取 cause 4；
改后 `s2_un_misalign_exception=1`（exceptionVec 里已有 `loadAccessFault`）
→ `check_mmio=0` → 只剩 cause 5。

两版都在 S2 就产生异常（`s2_exception=1`），不会真的发出 MMIO 读，
因此结论与 emu 的 UART 读模型无关。

## 测试程序

裸机 M-mode、`mtvec` 收集 mcause：

1. 对照组：`vlse64.v v1, (0x4060_0000), 8`，`vl=1`，8B 对齐
   → 两版都应报 `loadAccessFault`（cause 5）；用于证明“该地址被判成
   MMIO/uncache，向量访问必须报访问异常”。
2. 触发组：`vlse64.v v1, (0x4060_0004), 8`，`vl=1`，8B 非对齐且在同一
   16B 块内 → 改前 cause 4，改后 cause 5。
3. 在 trap handler 中把两次 mcause 记到内存（trap handler 会覆盖寄存器），
   两个用例都 `mepc += 4` 后 `mret`，最后在程序里判定。

判定输出：

- 改后（6aee9d0b）：`C0 0x5`、`C1 0x5` → `PASS pr4085 ...`
- 改前（75ed9f4b）：`C0 0x5`、`C1 0x4` → `BUG pr4085 ...`
- 对照不是 5 或出现其他 cause → `ERROR pr4085 ...`

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `75ed9f4b`（`pr4085_repro.baseline.log`） | `IN_M`、`C0 0x5`、`C1 0x4`、`BUG pr4085 misaligned MMIO vector load reports loadAddrMisaligned (cause 4)` | HIT GOOD TRAP，instrCnt=831，cycleCnt=14,184 |
| fix emu `6aee9d0b`（`pr4085_repro.fixed.log`） | `IN_M`、`C0 0x5`、`C1 0x5`、`PASS pr4085 misaligned MMIO vector load reports loadAccessFault (cause 5)` | HIT GOOD TRAP，instrCnt=819，cycleCnt=14,096 |

- `C0` 是对照：对齐的 MMIO 标量/向量访问两版都报 `cause=5`（access fault），
  排除“MMIO 页本身不可访问”的干扰；
- 差异只在 `C1`（非对齐 MMIO 向量 load 的 cause）：改前 4（AddrMisaligned），
  改后 5（AccessFault），与提交说明一致。

## 结论

**`reproduced`**（已复现）。

- 改前 `75ed9f4b`：非对齐 MMIO 向量 load 走 misalign 拆分路径，优先报了
  `loadAddrMisaligned`（cause 4）；
- 改后 `6aee9d0b`：MMIO 访问在拆分前被识别为不可缓存，报
  `loadAccessFault`（cause 5）；
- 两版对照项 `C0` 相同，差异可归因于该 PR。
