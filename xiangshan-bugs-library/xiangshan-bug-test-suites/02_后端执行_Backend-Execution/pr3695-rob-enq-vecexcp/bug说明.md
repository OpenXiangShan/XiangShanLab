# #3695 VecExcpMod 合并旧/新向量寄存器期间 ROB 必须停止入队

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`b9a37d2fe0be9b22dea69d20cc0e9e98af5b632e`
  （2024-10-04 10:49:02 +0800，Xuan Hu，
  “fix(vector,exception,ctrlblock): block rob enq when VecExcpMod is busy”），
  2 个文件、+7/−4：
  `backend/CtrlBlock.scala`、`backend/rob/Rob.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3695
- 清单条目（`build/index_101_200.tsv` 序号 113）：
  “vector fault-only-first or non-FOF load raises an exception (A)
  ⇒ exception reporting is incorrect; temporal relation not specified”
- Bug 版本 emu：`emu-640977d3c524e813e64d3cb3995dd02b77e00d71`
  （292,524,024 B，md5 `c3bd703adb9532081256b2871e7d1256`）
- 反向对照 emu：`emu-b9a37d2fe0be9b22dea69d20cc0e9e98af5b632e`
  （292,625,416 B，md5 `18acbc283dc50de6fd5c0c6e65665344`）
- 测试程序：`pr3695_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3695_repro.baseline.log`、`pr3695_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / ROB 入队 / 向量加载异常提交（VecExcpMod）

## 缺陷（来自 diff）

改前 `CtrlBlock.scala` 只把 `vecExcpModBusy` 挂在 decode→rename 的
握手 ready 上：

```scala
private val vecExcpModBusy = io.fromVecExcpMod.busy
PipelineConnect(decode.io.out(i), decodePipeRename(i),
                rename.io.in(i).ready && !vecExcpModBusy, ...)
```

已经越过 rename、停在 dispatch 的 uop 不受这个门控影响，仍能继续入队。
而 ROB 侧的入队许可完全不知道 vecExcpModBusy：

```scala
// Rob.scala（改前）
io.enq.canAccept := allowEnqueue && !hasBlockBackward && rab.io.canEnq && vtypeBuffer.io.canEnq
enqPtrGenModule.io.allowEnqueue := allowEnqueue && rab.io.canEnq
```

同时 `robEntries.vls := enqUop.vlsInstr`、`needFlush := hasException || flushPipe`
等入队元数据也在变化。于是向量加载异常进入 `VecExcpMod` 做 old/new vd
合并（要等 RAB/RAT 特殊 walk 回来）的时候，ROB 入队指针还能前进，
合并窗口与提交/异常信息之间出现竞争。

修复把门控从管线搬到 ROB 的入队口：

```scala
// CtrlBlock.scala（改后）
rob.io.fromVecExcpMod.busy := io.fromVecExcpMod.busy
// Rob.scala（改后）
io.enq.canAccept := ... && !io.fromVecExcpMod.busy
enqPtrGenModule.io.allowEnqueue := allowEnqueue && rab.io.canEnq && !io.fromVecExcpMod.busy
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：一条会**部分完成**、随后触发异常提交的 unit-stride 向量 load： LMUL=8 共 32 个元素，元素 0 落在可访问页、元素 1 起落在 PMP 拒绝页， 于是 `vstart = 1` 的 load access fault；
- **C2**：这条 load 的提交需要 `VecExcpMod` 合并 old/new vd 数据， 合并窗口跨若干拍；

### 原始说明

1. 一条会**部分完成**、随后触发异常提交的 unit-stride 向量 load：
   LMUL=8 共 32 个元素，元素 0 落在可访问页、元素 1 起落在 PMP 拒绝页，
   于是 `vstart = 1` 的 load access fault；
2. 这条 load 的提交需要 `VecExcpMod` 合并 old/new vd 数据，
   合并窗口跨若干拍；
3. 合并进行期间，后面已经有 uop 越过 rename，改前可以继续被 ROB 入队，
   入队指针运动使合并结果明显丢失（异常没有按 vle 提交）。

## 测试程序

`pr3695_repro.S`：

1. M：`mtvec=m_trap`；PMP entry0 TOR [0, 0x80200000) R/W/X，
   entry1 TOR [0x80200000, 0x80201000) 无权限，
   entry2 TOR [0x80201000, 2^48) R/W/X；`mstatus.FS/VS=Initial`；
   `0x801FFFFC = 0x55555555`；`medeleg=0`；`MPP=S`；`mret` 进 S；
2. S：`vsetvli e32, m8, tu, mu`，`vmv.v.x` 把 v8..v15（32 个 e32 元素）
   置为 `0xAAAAAAAA`；执行
   ```asm
   vle_insn:
     vle32.v v8, (a0)     # a0 = 0x801FFFFC
   ```
   元素 0 读到 `0x55555555`，元素 1..31 落在拒绝页，
   在提交时触发 load access fault（`mcause 5`，`vstart 1`）；
   （非锁定 PMP 拒绝只约束 S/U，因此该 load 必须在 S 态执行；
   M 态访问会绕过。）后面紧跟 `ecall`：若异常丢失，就落到 `mcause 9`；
3. M handler：
   - `mcause=9`：打印 `NO_EXCEPTION` 与 `vstart`（非 0 证明 load 已部分
     完成），判 `BUG pr3695`；
   - 其他 cause：打印 `mcause/mepc/mtval/vstart`，`vse32.v` 把 v8..v15
     整组存到内存并检查 32 个元素：元素 0 应为新数据 `0x55555555`，
     元素 1..31 应为指令前的旧数据 `0xAAAAAAAA`（VecExcpMod 合并）；
     再要求 `mcause=5`、`mepc=vle_insn`、`mtval=0x80200000`；
     全部满足打印 `PASS pr3695`，否则 `BUG pr3695`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `640977d3` | `NO_EXCEPTION`；`vstart 0x1`（load 确实部分完成）；`BUG pr3695 the vle32.v access fault was not taken (vstart above): execution fell through to the following ecall` | HIT GOOD TRAP，pc 0x80000396，instrCnt 896 / cycleCnt 14,551 / IPC 0.061577 |
| fix emu `b9a37d2f` | `M_TRAP`；`mcause 0x5`，`mepc 0x800000cc`（= `vle_insn`），`mtval 0x80200000`，`vstart 0x1`；32 个元素 `[0]=0x55555555`、`[1..31]=0xaaaaaaaa`，`mismatches 0`；`PASS pr3695 handler observed the fully merged vd after the vector load fault` | HIT GOOD TRAP，pc 0x80000396，instrCnt 6,591 / cycleCnt 40,102 / IPC 0.164356 |

- bug 版：`vle32.v` 自己的 access fault 没有按该指令提交，执行直接落到
  紧随其后的 S 态 `ecall`，M handler 只看到 `mcause 9`；`vstart` 停在 1
  正说明向量单元已经部分执行到元素 1；
- fix 版：异常按 `vle_insn` 提交（`mepc 0x800000cc`，`mtval 0x80200000`，
  `vstart 1`），handler 读到的 v8..v15 是新旧数据正确合并后的结果；
- 两版都走到同一个 `HIT GOOD TRAP`（pc 0x80000396），差别只在异常是否
  被正确提交，说明测试程序本身没有副作用导致的假差异。

## 对照实验（排除 PMP 设置问题）

两个对照程序在 `/tmp/pr3695_ctl/`（探针目录，不随交付）：两版 emu 结果
一致，说明差异不是 PMP 拒绝没生效造成的：

| 对照 | 内容 | bug emu `640977d3` | fix emu `b9a37d2f` |
|---|---|---|---|
| `ctl_scalar` | S 态**标量** load 直接读 0x80200000 | `mcause 5`，`mepc 0x80000080`，`mtval 0x80200000` | 相同 |
| `ctl_vecelem0` | 向量 load 从拒绝页**第一个元素**开始（`vstart=0`，单元素窗口） | `mcause 5`，`mepc 0x800000b0`，`mtval 0x80200000`，`vstart 0` | 相同 |

即：PMP 拒绝在改前、改后都真实生效；缺陷只在“已经部分完成、
`vstart ≠ 0`、需要 VecExcpMod 合并”的窗口里出现。

## 波形证据

本项没有取波形：改前 `VecExcpMod.busy` 没有连到 ROB 是 diff 的直接事实，
两版在“异常是否按 vle 提交”上的差异（`mcause 9` vs `mcause 5`）就是
改动点的可观测结果。

## 结论

**`reproduced`**（已复现）。

- bug 版本：向量加载的部分访问异常被丢失，`vle32.v` 的 trap 没有提交，
  程序落到 `ecall`（`mcause 9`），尽管 `vstart` 已推进到 1；
- 修复版本：`VecExcpMod` 忙时 ROB 停止入队，异常按 `vle_insn` 正确提交
  （`mcause 5`、`mepc/mtval` 正确、`vstart 1`），handler 读到完整合并的 vd；
- 机制与 diff 逐字对应：`io.enq.canAccept` 与
  `enqPtrGenModule.io.allowEnqueue` 都追加了 `!io.fromVecExcpMod.busy`
  门控，`CtrlBlock` 去掉了 decode→rename 上的 busy 门控。

## 备注

- `b9a37d2f` 的父提交正是本项的 bug 版本 `640977d3`，与
  `index_101_200.tsv` 的 bug/fix 对应一致；
- PR #3695 实际包含多条 fof/vfof 修复提交，本目录复现的是其中
  “block rob enq when VecExcpMod is busy” 这一条的改前/改后差异
  （上游 PR 分支上的同名提交为 `9f7107af43`）；
- fix 版 instrCnt（6,591）明显多于 bug 版（896），是因为异常提交后
  handler 还会执行 `vse32.v` 与逐元素检查，属正常差异；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。
