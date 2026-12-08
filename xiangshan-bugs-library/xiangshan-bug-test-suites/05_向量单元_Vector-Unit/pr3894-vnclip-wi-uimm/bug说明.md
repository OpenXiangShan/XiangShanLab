# #3894 vnclip.wi 的立即数必须零扩展（uimm）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`6266af838c81401cf3b9c35cdb32ea3173b3c524`
  （2024-11-21 10:52:50 +0800，Ziyue Zhang，
  “fix(vnclip): use uimm instead of imm for vnclip_wi instructions (#3894)”），
  1 个文件、+1/−1：
  `src/main/scala/xiangshan/backend/decode/VecDecoder.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3894
  （正文：一张图示 + “Although the vs2 used by the vnclip instruction is
  signed, the immediate number is unsigned.”）
- 清单条目（`build/index_101_200.tsv` 序号 165）：
  “vnclip.wi (A) ∧ decoder selects signed imm instead of uimm (B)
  ⇒ negative imm sign-extended to wrong shift amount ⇒ vnclip.wi result
  differs from reference; temporal relation not specified”
- Bug 版本 emu：`emu-dd980d61d112e35067e0af32f17938e2700612c5`
  （291,264,296 B，md5 `c6396dc08246c63c72ea118b0c9587e9`）
- 反向对照 emu：`emu-6266af838c81401cf3b9c35cdb32ea3173b3c524`
  （291,274,040 B，md5 `3a1628ba11fd6a18e4e8fbb5c9bfb200`）
- 测试程序：`pr3894_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3894_repro.baseline.log`、`pr3894_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / VecDecoder / 向量定点窄化移位立即数

## 缺陷（来自 diff）

`VecDecoder` 中 `VNCLIP_WI` 没有显式给出 `selImm`，使用 `OPIVI` 的默认值
`SelImm.IMM_OPIVIS`（**符号扩展**）：

```scala
// VecDecoder.scala（改前）
VNCLIPU_WI -> OPIVI(..., selImm = SelImm.IMM_OPIVIU, uopSplitType = UopSplitType.VEC_WXV),
VNCLIP_WI  -> OPIVI(...,                         uopSplitType = UopSplitType.VEC_WXV),
// VecDecoder.scala（改后）
VNCLIP_WI  -> OPIVI(..., selImm = SelImm.IMM_OPIVIU, uopSplitType = UopSplitType.VEC_WXV),
```

`Imm_OPIVIS.toImm32` 是 `SignExt(inst[19:15], 32)`，`Imm_OPIVIU` 是
`ZeroExt`。`vnclip.wi` 的立即数是 5 位**无符号**移位量（vs2 才有符号），
所以立即数 bit4=1（16..31）时，符号扩展会在 32 位/64 位扩展值的高位
填入 1。

### 为什么高位会进入移位量

`yunsuan` 的 `VIntMisc64b.shiftOneElement` 按 SEW 掩码移位量：

```scala
case 8  => dynamicShift(shiftAmount(2, 0), data)   // 3 bit
case 16 => dynamicShift(shiftAmount(3, 0), data)   // 4 bit
case 32 => dynamicShift(shiftAmount(4, 0), data)   // 5 bit
case 64 => dynamicShift(shiftAmount(5, 0), data)   // 6 bit（注释：uimm 应零扩展）
```

SEW=8/16/32 时掩码宽度 ≤5，符号扩展不改变掩码后的移位量；
但 **SEW=64 时取 6 位**。`vnclip.wi` 在 SEW=32 时源操作数是 64 位
（EEW=2*SEW），正好走 `shift(64)` 这条路径：uimm=16 被符号扩展成
`0xFFFFFFFFFFFFFFF0`，低 6 位是 `0b110000 = 48`，而正确值是 16。

（先做了全量探针确认：SEW=16、`vnclip.wi` 的全部 shamt 0..31 在两个
emu 上输出逐字节一致——5 位掩码完全掩盖了符号扩展；改用 SEW=32
后 shamt 16/17 立刻出现差异。）

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：`vtype` 的 SEW = 32，即 `vnclip.wi` 从 64 位源窄化到 32 位；
- **C2**：立即数 bit4 = 1（16..31，本程序用 16、17）；

### 原始说明

1. `vtype` 的 SEW = 32，即 `vnclip.wi` 从 64 位源窄化到 32 位；
2. 立即数 bit4 = 1（16..31，本程序用 16、17）；
3. 改前：立即数符号扩展后取低 6 位，移位量变成 48/49，
   结果与规格（零扩展后 16/17）不同；
   改后：`IMM_OPIVIU` 零扩展，移位量即立即数本身。

## 测试程序

`pr3894_repro.S`（M 模式，`mstatus.VS = Dirty`，VLEN=128，
源操作数 v4/v5 为 4×64 位，vxrm=0 即 rnu）：

源数据：`{0x0000000000010000, 0x0000000000020000,
0x0000000000040000, 0x0000000000080000}`

| 指令 | 规格期望（uimm） | bug 版期望（符号扩展） |
|---|---|---|
| `vnclip.wi v2,v4,8`（对照，bit4=0） | `{0x100,0x200,0x400,0x800}` | 同左（掩码不变） |
| `vnclip.wi v2,v4,16` | `{1,2,4,8}` | 移位量 48 → `{0,0,0,0}` |
| `vnclip.wi v2,v4,17` | `{1,1,2,4}` | 移位量 49 → `{0,0,0,0}` |
| `vnclipu.wi v2,v4,16`（对照，原本就是 uimm） | `{1,2,4,8}` | 同左 |

每组结果与期望数组逐元素比较，累计 `MISMATCH`；为 0 则
`PASS pr3894`，否则 `BUG pr3894`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `dd980d61` | `SH8 {0x100,0x200,0x400,0x800}`、`SH16 {0,0,0,0}`、`SH17 {0,0,0,0}`、`CLIPU {1,2,4,8}`、`MISMATCH 8`；`BUG pr3894 vnclip.wi uimm sign-extended to 6-bit shift at SEW=32` | HIT GOOD TRAP，pc 0x800002fa，instrCnt 3,014 / cycleCnt 24,082 / IPC 0.125156 |
| fix emu `6266af83` | `SH8 {0x100,0x200,0x400,0x800}`、`SH16 {1,2,4,8}`、`SH17 {1,1,2,4}`、`CLIPU {1,2,4,8}`、`MISMATCH 0`；`PASS pr3894 vnclip.wi uimm zero-extended at SEW=32 (shamt 16/17)` | HIT GOOD TRAP，pc 0x800002fa，instrCnt 2,996 / cycleCnt 24,061 / IPC 0.124517 |

- 两个对照（shamt=8 的 `vnclip.wi`、shamt=16 的 `vnclipu.wi`）在两版中
  都完全正确，说明差异只来自立即数的符号/零扩展，而非移位器或掩码逻辑；
- bug 版 8 个不匹配 = shamt 16 的 4 个元素 + shamt 17 的 4 个元素，
  都是“被额外右移 32 位”后的 0；
- fix 版三个 `vnclip.wi` 向量与 `vnclipu.wi` 完全一致（16 与 17
  在 rnu 下分别得到 `{1,2,4,8}`、`{1,1,2,4}`）。

## 对照说明

- `vnclipu.wi` 在 bug 版本里已经是 `selImm = IMM_OPIVIU`，作为
  “同一数据通路、只差 selImm”的对照；
- shamt=8（bit4=0）作为“符号扩展无影响”的对照，两版一致；
- 最初的旧测试用 SEW=16（源 32 位），两版输出完全相同——这是因为
  SEW=32 的移位量只取 5 位，符号扩展被掩掉。该结论由探针程序
  （全部 shamt 0..31、vxrm=0/1）确认后，才改为 SEW=32 的判别用例。

## 波形证据

本项没有取波形：`selImm` 从 decode 到 `ImmExtractor`（OPIVIS=SignExt、
OPIVIU=ZeroExt）再到 `VIntMisc64b` 的 6 位移位量，是一条纯组合的
数据通路；两版 `SH16/SH17` 的逐元素结果差异就是该通路的直接可观测
结果。

## 结论

**`reproduced`**（已复现）。

- bug 版本：SEW=32 的 `vnclip.wi` 在立即数 bit4=1 时，符号扩展使
  6 位移位量变成 48/49，结果与参考模型不同；
- 修复版本：`VNCLIP_WI` 改用 `SelImm.IMM_OPIVIU`，零扩展后移位量
  等于立即数，`SH16/SH17` 与规格一致；
- 机制与 diff 逐字对应：`VecDecoder.scala` 中 `VNCLIP_WI` 的
  `selImm = SelImm.IMM_OPIVIU`。

## 备注

- `dd980d61` 是 `6266af83` 的父提交，与 `index_101_200.tsv` 的
  bug/fix 对应一致；
- 两个 RTL 版本固定的 `yunsuan` 子模块同为
  `16e572806ccd267705ee6811156cf1e766cf9d31`，即移位器实现完全相同，
  差异只来自 decode 的 `selImm`；
- 本目录的 emu 是 2024-11 批次（含 `EMU_TRACE` 的 `[PERF ]` 输出）；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-dd980d61d112e35067e0af32f17938e2700612c5` | `ABORT` | `     t2 different at pc = 0x0080000084, right= 0x0000000000000001, wrong = 0x0000000000000000` |
| 对照版 `emu-6266af838c81401cf3b9c35cdb32ea3173b3c524` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002fa` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3894_repro.baseline.difftest.log`，对照版见
`log/pr3894_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
