# #3208 VLSplit：masked unit-stride 拆分判据用 PopCount 误判，第二个 16B 块里的元素丢失

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9e76f40051243a91e1b42f603dd150672270efd9`（2024-07-26 10:24 作者时间，
  2024-07-31 19:55 合入，“Vsplit: fix bug of unit-stride split judgement”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3208
  （PR 内共有 7 个提交：`98b3f67f3`→`3406b3af0`→`149a23268`→`a6419dd68`→
  `c8d442a6d`→`21f0aff05`→`9e76f4005`）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9dd6371e6cfd1ffc29c023f2519a04826466800d`
  （RTL `9dd6371e`）。`manifest.tsv` 第 1 行写的是“无（PR 未合入）/无版本可编译”，
  因此按工作流用 `git merge-base --is-ancestor` 选了一个**早于该 PR 全部 7 个提交**的
  已编译版本：已验证 7 个提交均不是 `9dd6371e` 的祖先。
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-a75acccc5056b49c5823708ce77a2b09b865a5d0`
  （RTL `a75acccc`，是 `9e76f4005` 的后代，已用 `--is-ancestor` 确认）
- 测试程序：`pr3208_repro.S`（唯一保留的最终程序）
- 运行日志：`pr3208_repro.baseline.log`（FAIL）、`pr3208_repro.fixed.log`（PASS）
- 类别：`vlsu`（`mem/vector/VSplit.scala` 的 `VSplitBuffer`，功能缺陷）

## 缺陷（来自 diff）

`class VSplitBuffer` 里判断一条 unit-stride 向量访存“要不要拆成两个 16B flow”
（128-bit VLEN 下，非对齐访问可能跨两个 16B 内存块）的判据：

```scala
// 改前（9e76f4005^，VSplit.scala:345）
val usSplitMask = genUSSplitMask(issueUsMask, splitIdx)
val usNoSplit   = (issueUsAligned128 ||
                   !getOverflowBit(getCheckAddrLowBits(issueUsLowBitsAddr, maxMemByteNum) +&
                                   PopCount(usSplitMask), maxMemByteNum)) &&
                  !issuePreIsSplit &&
                  (splitIdx === 0.U)
```

```scala
// 改后（9e76f4005）
val usSplitMask       = genUSSplitMask(issueUsMask, splitIdx)
val usMaskInSingleUop = (genUSSplitMask(issueUsMask, 1.U) === 0.U) // 第二个 flow 的掩码为空
val usNoSplit         = (issueUsAligned128 || usMaskInSingleUop) &&
                        !issuePreIsSplit &&
                        (splitIdx === 0.U)
```

其中 `usMask = Cat(0.U(16.W), byteMask) << addrLow`（32 bit），
`genUSSplitMask(usMask, 0/1)` 分别取它的低/高 16 bit。

旧判据 `addrLow + PopCount(usSplitMask(0)) < 16` 的语义是“**第一个块里的字节数**
加上偏移不超过 16”。对**连续稠密掩码**它恰好等价于“第二个块没有要访问的字节”
（稠密时块 0 的字节数 = 16 - addrLow）；但对 **masked unit-stride 的稀疏掩码**
它只看“有几个字节”而不看“字节在哪个位置”：

- 块 0 里只有 1 个字节（PopCount=1），加上 addrLow 仍然 < 16 → 误判“不用拆”；
- 而掩码的 bit16（块 1 的第 0 个数据字节）可能同时是 1 → 第二个块里确实有元素。

误判“不用拆”后，`issueCount = Mux(usNoSplit, 2.U, ...) = 2`、`splitFinish` 立即为真，
只发出 `splitIdx=0` 一个 flow（第二份 flow 由 `x.usSecondInv := usNoSplit` 标记为无效），
落在第二个 16B 块里的元素**永远不会被访存**：load 不写回（保持原寄存器值），
store 不写入内存。

同一 PR 的 `c8d442a6d`（“Vsplit: optimize generate of ready for vector issue”）只是把
`usMask` 提前到 s1 级算好、经 entry 传下来（`genUSSplitMask` 的入参从
`(byteMask, splitIdx, addrLow)` 换成 `(usMask, splitIdx)`），数值完全等价；
真正改变行为的是 `9e76f4005`。这一点也可由版本关系佐证：在
`9dd6371e..a75acccc`（42 个提交）区间内，`VSplit.scala` 只被
`c8d442a6d` 与 `9e76f4005` 改过，`VecCommon.scala` 只被 `c8d442a6d` 改过，
`VMergeBuffer.scala` 未被改动。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：**对齐**（`A%16==0`）：`usMask = 0x0101`，高半为 0，新旧判据都说“不拆”， 且两个元素都在块 0 内 → 两个版本都正确；
- **C2**：**稠密掩码**（全 1）：块 0 字节数 = `16-addrLow`，`addrLow + (16-addrLow) = 16` 不满足 `<16` → 新旧都判“要拆” → 两个版本都正确。

### 原始说明

指令形态：`vle8.v` / `vse8.v`，`vsetvli vl=16, e8, m1, tu, mu`（VLEN=128）。

| 量 | 值 | 说明 |
|---|---|---|
| 地址 | `A % 16 = 8` | `addrLow = getCheckAddrLowBits(usLowBitsAddr,16) = 8` |
| `v0` 掩码位 | `{0, 8}` | 元素 0、8 |
| `byteMask` | `0x0101` | e8 下 1 bit/字节 |
| `usMask = byteMask << 8` | `0x010100` | 低半 `0x0100`，高半 `0x0001` |
| 旧判据 | `8 + PopCount(0x0100) = 8+1 = 9 < 16` | → `usNoSplit = 1`（误判不拆） |
| 新判据 | `usMask(31,16) = 0x0001 != 0` | → `usNoSplit = 0`（正确拆两个 flow） |
| 旧行为 | 只发 flow0（`vaddr=block0`，`mask=0x0100`） | 元素 8 在 `A+8 = block0+16`，**丢失** |
| 新行为 | flow0 + flow1（`vaddr=block0+16`，`mask=0x0001`） | 元素 8 被访存 |

`mask` 寄存器的编码：第 i 个元素对应 v0 的**第 i 位**（不是第 i 个字节）。
元素 `{0,8}` 即 `mask_sparse` 的前两个字节 `0x01,0x01`。

为什么对照组不触发：

- **对齐**（`A%16==0`）：`usMask = 0x0101`，高半为 0，新旧判据都说“不拆”，
  且两个元素都在块 0 内 → 两个版本都正确；
- **稠密掩码**（全 1）：块 0 字节数 = `16-addrLow`，`addrLow + (16-addrLow) = 16`
  不满足 `<16` → 新旧都判“要拆” → 两个版本都正确。

## 测试程序

`pr3208_repro.S` 三个 case 共用一个 `vsetvli`，数据布局：

```text
src_base (24B, 16B 对齐):
  [0..7]   = 00 01 02 03 04 05 06 07
  [8..15]  = 10 11 12 13 14 15 16 17     <- A+8 起的元素 0..7
  [16..23] = 18 19 1a 1b 1c 1d 1e 1f     <- 元素 8..15
mask_sparse = 01 01 00 ...               <- mask 位 {0,8}
pat = 30..3f
```

| case | 指令序列 | 期望 | 作用 |
|---|---|---|---|
| case0 | `vle8.v v1,(A),v0.t`，A%16=0 | `v1[0]=0x00`、`v1[8]=0x10`（其余 0xAA） | 对照：对齐+稀疏，两版都应 PASS |
| case1 | `vle8.v v1,(A+8),v0.t` | `v1[0]=0x10`、`v1[8]=0x18`（其余 0xAA） | **触发（load）** |
| case2 | `vse8.v v2,(dst+8),v0.t`，`v2=pat` | `dst[8]=0x30`、`dst[16]=0x38`，其余为 0 | **触发（store）** |

自检：把 `v1` 存回 16B 对齐的 `out0/out1`、`dst` 逐字节与参考值比对，
通过打印 `PASS pr3208`，否则打印 `FAIL pr3208 caseN ...` 并 halt。

另有两个对照用过的指令形态（未放进最终程序，结论见上面“为什么对照组不触发”）：
非对齐+稠密掩码的 `vle8.v/vse8.v`，两个版本都正确。


## 复现结果

命令：


| emu | 含 9e76f4005 | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `9dd6371e` | 否 | 12,175 | 69,691 | `FAIL pr3208 case1 unaligned sparse masked load (element 8 not loaded)` | BUG |
| `a75acccc` | 是 | 9,795 | 56,167 | `PASS pr3208` | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x80000338`），不是超时。逐字节输出：

| case | `9dd6371e`（bug） | `a75acccc`（fixed） |
|---|---|---|
| case0（对照） | `v1[0]=0x00 v1[8]=0x10` | 相同 |
| case1（load） | `v1[0]=0x10`，**`v1[8]=0xaa`（未读）** | `v1[0]=0x10`，**`v1[8]=0x18`** |
| case2（store） | `dst[8]=0x30`，**`dst[16]=0x00`（未写）** | `dst[8]=0x30`，**`dst[16]=0x38`** |

（baseline 日志里 case1 先失败，程序在 case1 处 halt；case2 的打印行在自检之前，
所以日志中保留了 `dst[16]=0x00` 的完整 24 字节。）

## 波形证据

为了把 VCD 窗口压到 ~2k 周期，波形用 `/tmp` 下的单 case 探针（与最终程序 case1
完全相同的指令序列，只保留一条 `vle8.v v1,(A+8),v0.t`，前后加 `wave_begin/wave_end`
标记），探针不归档；分析完 VCD 后删除。


实例：`TOP.SimTop.l_soc/core_with_l2/core/memBlock/vlSplit_0/splitBuffer`
（`vlSplit` = 向量 load 的 split，`vsSplit` 为 store；`#N` 即仿真周期）。

| emu | t | `uopq_byteMask` | `regOffset` | `usNoSplit` | `splitIdx` | `io_out_bits_mask` | `io_out_valid` | `splitFinish` | 说明 |
|---|---|---|---|---|---|---|---|---|---|
| `9dd6371e` | 8327 | `0xffff` | 0 | 1 | 0 | `0xffff` | 1 | 1 | 对照 `vle8.v v0`（对齐稠密）：不拆正确 |
| `9dd6371e` | **8887** | **`0x0101`** | **8** | **1** | 0 | **`0x0100`** | 1 | 1 | 触发 load：误判不拆，只发 flow0 |
| `9dd6371e` | 8888 | — | — | — | — | — | 0 | 1 | 入口释放 |
| `a75acccc` | 8351 | — | 0 | 1 | 0 | `0xffff` | 1 | 1 | 同一对照，两版一致 |
| `a75acccc` | **8810** | — | **8** | **0** | 0 | **`0x0100`** | 1 | 0 | 触发 load：判要拆，发 flow0 |
| `a75acccc` | **8811** | — | **8** | **0** | **1** | **`0x0001`** | 1 | 1 | 发 flow1，掩码 `0x0001`（元素 8） |
| `a75acccc` | 8812 | — | — | — | — | — | 0 | 0 | 入口释放 |

结论对应关系：

- **改动点取错误值**：`9dd6371e` 在 t=8887 对 `byteMask=0x0101, addrLow=8` 的时钟沿
  给出 `usNoSplit=1`（正确值应为 0），`splitFinish` 同拍为 1，`splitIdx` 一直是 0；
- **因果**：同一入口在 `a75acccc` 上 `usNoSplit=0`，`splitIdx` 从 0 走到 1，
  第二拍 `io_out_bits_mask=0x0001`，即第二个 16B 块的 1 个字节被发出，
  正好对应 `v1[8]=0x18`；
- **排除恒错**：同一实例上的对齐稠密对照（t=8327 / 8351）两版都是 `usNoSplit=1`、
  `mask=0xffff`、单 flow，说明 `usNoSplit` 不是恒 0/恒 1；
  `byteMask`/`usSplitMask` 在 `a75acccc` 的 VCD 里被优化掉，故用 `io_out_bits_mask`
  作为观测代理。

## 结论

**`reproduced`**：

- 正向：`9dd6371e`（不含该 PR 任一提交）上同一个 bin 打印
  `FAIL pr3208 case1 ...`，且正常 `HIT GOOD TRAP`；
- 反向：`a75acccc`（含 `9e76f4005`）上同一个 bin 打印 `PASS pr3208`；
- 机制：波形显示改前 `usNoSplit=1` 只发一个 flow，改后 `usNoSplit=0` 发两个 flow，
  第二个 flow 的掩码 `0x0001` 正是被漏掉的元素 8；
- 版本归属：`a75acccc` 比修复提交晚 15 个提交，但这 15 个提交都不碰
  `src/main/scala/xiangshan/mem/vector/`；整个 `9dd6371e..a75acccc` 区间内
  VSplit 的功能性变化只有 `9e76f4005` 这一处（`c8d442a6d` 为等价的取值重构）。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-9dd6371e6cfd1ffc29c023f2519a04826466800d` | `ABORT` | `v1_high different at pc = 0x008000005a, right= 0xaaaaaaaaaaaaaa18, wrong = 0xaaaaaaaaaaaaaaaa` |
| 对照版 `emu-a75acccc5056b49c5823708ce77a2b09b865a5d0` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000338` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3208_repro.baseline.difftest.log`，对照版见
`log/pr3208_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
