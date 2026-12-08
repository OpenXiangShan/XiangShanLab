# #3495 rv64v 发射：vwredsum 未被标成“部分写 vd”，vl 写回那一拍丢掉对旧 vd 的依赖，vta=0 时目的向量组的尾部元素被写坏

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`8122913306c0b0d580943db3dd0fde34b929c9c9`
  （2024-09-05 16:54，“fix(rv64v): set vwredsum instructions always
  depend on oldvd (#3495)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3495
- 清单条目（`index.tsv` 第 47 行 / 序号 47）：
  “出现 Bug 时的 RTL 版本号 `7ffda93e4c2501ed31934c6b4933538f94559764`”
- Bug 版本 emu：`emu-7ffda93e4c2501ed31934c6b4933538f94559764`
  （RTL `7ffda93e`，**就是修复提交的直接父提交**：
  `git log -1 --format='%P' 8122913306` → `7ffda93e`）
- 修复版本 emu：`emu-d4078d6edbfb4611ba58c8b0d1d8236c9115dbfc`
  （RTL `d4078d6e`，**比修复提交晚 1 个提交**：只有 #3501
  “fix(L1TLB, RVH): fix the first getGpa req get no resp …”，与本 PR
  完全无关。修复提交本身没有编 emu）
- 测试程序：`pr3495_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3495_repro.baseline.log`（改前）、`pr3495_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`rv64v` / 向量发射（向量发射队列的 `ignoreOldVd` 优化）/
  `vwredsum.vs` / `vta=0` 的尾部元素
  （**架构可见**：`vta=0` 时目的向量组的 tail 元素必须保持原值，
  改前读到的是尚未写回的物理寄存器里的陈旧内容）

## 修复提交与所用 emu

修复只有一行，`src/main/scala/xiangshan/backend/decode/DecodeUnit.scala`：

```diff
-    val isWritePartVd = decodedInst.uopSplitType === UopSplitType.VEC_VRED || decodedInst.uopSplitType === UopSplitType.VEC_0XV
+    val isWritePartVd = decodedInst.uopSplitType === UopSplitType.VEC_VRED || decodedInst.uopSplitType === UopSplitType.VEC_0XV || decodedInst.uopSplitType === UopSplitType.VEC_VWW
```

`vwredsum` 的 split 类型就是 `VEC_VWW`：

```scala
// backend/decode/VecDecoder.scala（7ffda93e）
VWREDSUMU_VS -> OPIVV(FuType.vipu, VipuType.vwredsumu_vs, T, F, F, UopSplitType.VEC_VWW),
VWREDSUM_VS  -> OPIVV(FuType.vipu, VipuType.vwredsum_vs,  T, F, F, UopSplitType.VEC_VWW),
```

改前它既不在 `isWritePartVd` 里，也不在 `isDependOldvd` 里：

```scala
// DecodeUnit.scala（7ffda93e）
val isDependOldvd = isVppu || isVecOPF || isVStore || (isDstMask && !isOpMask)
                    || isNarrow || isVlx || isVma
decodedInst.vpu.isWritePartVd := isWritePartVd || isVlm || isVle && emulIsFrac
```

改后 `VEC_VWW` 进 `isWritePartVd`，`ignoreOldVd` 的两个条件都变 0
（见下），旧 vd 恢复依赖。

## 缺陷

`issue/EntryBundles.scala` 里对“源操作数 2 = 旧 vd”做了省依赖优化：

```scala
// EntryBundles.scala（7ffda93e，8122913306 只改 decode，这里不变）
val ignoreTail  = vlIsVlmax && (vm =/= 0.U || vma) && !isWritePartVd
val ignoreWhole = !vlIsVlmax && (vm =/= 0.U || vma) && vta
val ignoreOldVd = srcIsVec && vlWakeUpByWb && !isDependOldvd &&
                  !vlIsZero && (ignoreTail || ignoreWhole)
...
srcStatusNext.srcType  := Mux(ignoreOldVd, SrcType.no, srcStatus.srcType)
srcStatusNext.srcState := Mux(cancel, false.B,
                              wakeup | srcStatus.srcState | ignoreOldVd)
```

`ignoreOldVd` 命中的那一拍（**`vl` 源正好写回、且该 uop 已在发射队列里
等待**），旧 vd 这个源被直接改成 `SrcType.no` 并标成 ready：

- 数据通路（`datapath/DataPath.scala`）只对 `SrcType.isVp` 的源选向量
  寄存器堆，`SrcType.no` 的源不会被选中；
- 如果 uop 在**下一拍**发射，entry 里登记的 `srcType` 已是 `no`，旧 vd
  按 0 处理；
- 如果 uop **恰好同一拍**发射（`deq.bits.srcType` 还是 entry 寄存器里
  的 `vp`），则照常读向量寄存器堆——但旧 vd 的生产者还没写回，读到的是
  该物理寄存器里的陈旧内容。

对 `vwredsum.vs` 来说旧 vd 是真需要的：它只把结果写进 `vd[0]`，目的
向量组（EEW = 2*SEW；LMUL=1 时占 **2 个寄存器**）里元素 1.. 都是 tail
元素，`vta=0`（`tu`）时必须保持旧值。改前 `isWritePartVd=false`，
`vl == VLMAX` 时 `ignoreTail=1`，于是：

- `vl == VLMAX`（且 vm=1 或 vma=1）→ `ignoreTail=1`：
  **本程序复现的就是这种情况**（tu、vl=4=VLMAX）；
- `vl < VLMAX` 且 `vta=1` → `ignoreWhole=1`（此时 tail 是 agnostic 的，
  架构上允许被写，不算缺陷，只作对照）。

改后 `VEC_VWW` 进 `isWritePartVd`，两式都变 0，旧 vd 恢复依赖。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：`mstatus.FS = mstatus.VS = Dirty`；
- **C2**：`SEW=32`、`LMUL=1` 的 `vwredsum.vs`，`vm=1`、`vma=1`、**`vta=0`（tu）**， **`vl == VLMAX`**（本例 4）；
- **C3**：旧 vd（vd 组的两个寄存器）由**紧邻在 vsetvl 之前**的向量 load 产生：

### 原始说明

- `mstatus.FS = mstatus.VS = Dirty`；
- `SEW=32`、`LMUL=1` 的 `vwredsum.vs`，`vm=1`、`vma=1`、**`vta=0`（tu）**，
  **`vl == VLMAX`**（本例 4）；
- 旧 vd（vd 组的两个寄存器）由**紧邻在 vsetvl 之前**的向量 load 产生：

  ```asm
  vsetivli x0, 4, e64, m2, ta, ma
  vle64.v  v4, (pat)          # 旧 vd 生产者，还在流水线里
  vsetivli x0, 4, e32, m1, tu, ma
  vwredsum.vs v4, v2, v1      # 在向量发射队列里等 vl 写回
  ```

  关键是 `vl` 写回事件发生在 `vwredsum` 已经在向量发射队列里等待的
  时候——此时 `ignoreOldVd` 置位；而旧 vd 的生产者（`vle64.v`）尚未
  写回，于是 `vd[1]` 读到陈旧物理寄存器内容。

**为什么用 load 当旧 vd 生产者**：实测 `vmv.v.x`（早已写回）和
`vdiv.vv`（更慢）都不触发，原因不是生产者延迟，而是**发射时机**：
`vdiv` 和 `vwredsum` 都走向量发射口，`vdiv` 占住向量 dispatch/发射口
会把 `vwredsum` 的入队推迟到 `vl` 已经写回之后（入队时 vl 已 ready，
`vlWakeupByWb` 不再发生）；而 `vle64.v` 走访存发射口，向量发射口空闲，
`vwredsum` 能抢在 `vl` 写回之前进队列。把 vsetvl 的 avl 换成寄存器
（`ld a1; vsetvli x0,a1,…`）同样不触发：vsetvli 被访存推迟后，`vwredsum`
是被 IQ wakeup/bypass 直接叫醒的，不走 WB 唤醒路径。

## 测试程序

`pr3495_repro.S` 先用 `vfmv/vle32` 准备：`vs2 = {1,2,3,4}`（e32 lanes）、
`vs1[0] = 100`（64 位），打印一次 `MSTATUS/VTYPE/VL`
（实测 `VTYPE 0x90` = e32/m1/tu/ma、`VL 4`）。然后：

| 组 | 内容 | 期望（架构） |
|---|---|---|
| `TRIG k`（k=0..7） | 8 个不同的 64 字节对齐数据块，每块 4 个 64 位元素 `{0x1000000+k, 0x2000000+k, 0x3000000+k, 0x4000000+k}`；load → `vsetivli e32,m1,tu,ma` → `vwredsum.vs v4,v2,v1` | `vd0 = 0x6e`（110 = 100+1+2+3+4）；`vd1..vd3` = 数据块的元素 1..3 |
| `CTRL_TA k`（k=0,1） | 同配方但 `vta=1`（ta），尾部 agnostic | 只检查 `vd0 = 0x6e` |
| `CTRL_VL3 k`（k=0,1） | `vl=3 < VLMAX`、tu | `vd0 = 0x6a`（106 = 100+1+2+3）；尾部保持数据块元素 1..3 |
| `CTRL_VMV k`（k=0,1） | `vl=4`、tu，旧 vd 由 `vmv.v.x v4, 0xAAAA` 写（早已写回） | `vd0 = 0x6e`，`vd1..vd3 = 0xAAAA` |

每次读回都通过 `vse64.v` 存 4 个 64 位元素再 `ld`。判定：全部符合
→ `PASS pr3495`，否则 `BUG pr3495`（`BADCNT` 记录不匹配次数）。

关键编码（`pr3495_repro.disasm.txt`，触发序列在 `0x80000090`）：

```
80000090: cd927057   vsetivli zero,4,e64,m2,ta,ma
8000009c: 02047207   vle64.v  v4,(s0)
800000a0: c9027057   vsetivli zero,4,e32,m1,tu,ma
800000a4: c6208257   vwredsum.vs v4,v2,v1
```

## 复现结果

同一份 bin（`pr3495_repro.bin`）、同样参数 `--no-diff -C 300000`；
两侧引导读数一致：`MSTATUS 0x8000000a00006600`、`VTYPE 0x90`、`VL 4`。

| 组 | 改前 emu（`7ffda93e`） | 改后 emu（`d4078d6e`） |
|---|---|---|
| `TRIG 0..7` | `VD0 = 0x6e`；**`VD1` 为陈旧物理寄存器值**：`0x30f7d1cf671a9ce8`、`0xcf59d38b8e8ceff5`、`0xf126edadf47f89cb`、`0x89e2094c3999c81d`、`0xb19d02debfc8dd36`、`0xbb32ccc0c592775b`、`0xb95e899a310007e3`、`0x16d4653f70a22e9f`（都不等于该块元素 1）；`VD2/VD3` 正确 | `VD0 = 0x6e`；`VD1/VD2/VD3` = 数据块元素 1..3，8 组全对 |
| `CTRL_TA 0/1` | `VD0 = 0x6e`；`VD1 = 0xffffffffffffffff`（agnostic 尾），`VD2/VD3` 正确 | 完全相同 |
| `CTRL_VL3 0/1` | `VD0 = 0x6a`；尾部 = 数据块元素 1..3 | 完全相同 |
| `CTRL_VMV 0/1` | `VD0 = 0x6e`；`VD1..VD3 = 0xAAAA` | 完全相同 |
| 汇总 | **`BADCNT 8`，`BUG pr3495`** | `BADCNT 0`，`PASS pr3495` |

两版都正常结束：`HIT GOOD TRAP at pc = 0x80000d0e`。改前
`instrCnt 11,972 / cycleCnt 69,820`，改后 `11,943 / 69,860`。

要点：

- 8 个触发例**全部**在改前出错，改后全部正确；`vd0`（归约结果本身）
  两版完全相同，错的只是 `vta=0` 必须保持的 tail 元素；
- 出错的是 **`vd1`**——即 vd 组里第一个寄存器的第二个 64 位元素；
  `vd2/vd3`（第二个寄存器）在改前也是对的，因为那是同一指令的另一个
  uop 写的，走的是正常依赖；
- 改前 `vd1` 每次运行都得到同一串值（本 emu 的物理寄存器初值确定），
  但都**不是** load 进的数据——它们是旧 vd 生产者还没写回时该物理
  寄存器的内容；
- 三个对照组（ta、vl<VLMAX、已提交的 vmv 生产者）两版完全一致，
  正好印证“只有 `vl==VLMAX` + `vta=0` + 旧 vd 在写回前被丢依赖”
  这一条路径出错。

## 波形证据

本 PR 的证据是**程序侧读数**：同一份 bin 上改前 `TRIG 0..7` 的 `vd1`
读到陈旧物理寄存器值（`0x30f7…` / `0xcf59…` / …），改后读到 load 进去
的数据块元素；`vd0` 与三个对照组两版完全一致。未保留 VCD。

## 结论

**`reproduced`**：

- 改前 emu `7ffda93e` 就是修复提交的直接父提交；同一份 bin 上
  `vl==VLMAX`、`vta=0`、旧 vd 由紧邻的 `vle64.v` 产生时，8 个触发例的
  `vd[1]` 全部被写成陈旧物理寄存器值，`BADCNT 8`，打印 `BUG pr3495`；
- 改后 emu `d4078d6e` 只比修复提交多一个与本通路无关的 #3501
  （L1TLB/RVH），同一份 bin 的 8 个触发例与 6 个对照例全部正确，
  `PASS pr3495`；
- 三个对照组（ta、vl<VLMAX、已提交旧 vd）两版一致，说明差异来自
  `ignoreOldVd` 在 `vl` 写回那一拍丢掉旧 vd 依赖，与修复提交把
  `VEC_VWW` 加入 `isWritePartVd` 的一行改动一一对应。

## 备注

- **架构依据**：`vwredsum.vs` 把结果写进元素 0；目的向量组（EEW =
  2*SEW）里其余元素是 tail 元素。`vta=0` 时 tail 必须保持旧值
  （spike 的 `WIDE_REDUCTION_LOOP` 也是用旧 vd 填 tail），所以改前
  读到陈旧值是明确的架构错误。
- **`vd0` 的初值来自 vs1[0]，不是旧 vd**：`vd[0] = vs1[0] + Σ vs2[i]`，
  spike 读 `vs1` 元素 0 时用 2*SEW 宽度（这里是 64 位），本程序
  `vs1[0]=100`，`vs2` 求和 10 → `vd0=110`；这也解释了两版 `vd0`
  完全相同。
- **为什么 `vd2/vd3` 不受影响**：LMUL=1 的 `VEC_VWW` 拆成多个 uop，
  不同 uop 写 vd 组的不同寄存器，只有那个把 128 位 `old_vd` 当成
  源的 uop 命中了 `ignoreOldVd`。
- **不触发的几种写法**（都实测过，可作排除证据）：
  - 旧 vd 用 `vmv.v.x` 预写（早已写回）：`CTRL_VMV` 两版一致；
  - 旧 vd 用更慢的 `vdiv.vv` 产生：两版一致——`vdiv` 占用向量发射口，
    把 `vwredsum` 的入队推迟到 `vl` 写回之后；
  - `vsetvli x0, a1, …`（avl 来自寄存器 `ld`）：两版一致——vsetvli 被
    访存推迟，`vwredsum` 由 IQ wakeup 直接叫醒，不走 `vlWakeUpByWb`。
- **触发配方很窄**：必须让 `vl` 的写回事件恰好落在 `vwredsum` 已在
  发射队列里等待、且旧 vd 生产者尚未写回的窗口内；本程序用
  “`vle64.v` 紧贴 `vsetivli`” 稳定命中该窗口，8/8 全中。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-7ffda93e4c2501ed31934c6b4933538f94559764` | `ABORT` | `v4_high different at pc = 0x0080000098, right= 0x0000000002000000, wrong = 0x30f7d1cf671a9ce8` |
| 对照版 `emu-d4078d6edbfb4611ba58c8b0d1d8236c9115dbfc` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80000d0e` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3495_repro.baseline.difftest.log`，对照版见
`log/pr3495_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
