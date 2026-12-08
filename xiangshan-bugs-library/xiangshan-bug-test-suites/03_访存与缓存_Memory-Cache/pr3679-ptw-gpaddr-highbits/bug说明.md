# #3679 两阶段翻译 GPA 高位检查要用完整叶 PPN，htval 不能丢 PPN[43:38]

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`faf7d50b629099ba8935ddfd0a9060748e644768`
  （2024-10-26 22:00:30 +0800，Xiaokun-Pei，
  “fix(PTW, RVH): modify the logic of checking high bits of gpaddr (#3679)”），
  3 个文件、+11/−6：
  `src/main/scala/xiangshan/backend/GPAMem.scala`、
  `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`、
  `src/main/scala/xiangshan/cache/mmu/TLB.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3679
- 清单条目（`build/index_101_200.tsv` 序号 109）：
  “gpaddr formed with GPAddrBits (A) ∧ gvpn wire width wrong instead of
  ptePPNLen (B) ∧ high-bit check (C) ⇒ high-bit check ineffective ⇒
  high bits of gpaddr not detected; temporal relation not specified”
- Bug 版本 emu：`emu-cf7d6b7a1a781c73aeb87de112de2e7fe5ea3b7c`
  （291,268,936 B，md5 `09611265149965fa23eee03e0779bd3b`）
- 反向对照 emu：`emu-faf7d50b629099ba8935ddfd0a9060748e644768`
  （291,310,464 B，md5 `8bb82cb4c3110818ee2510d5312b771e`）
- 测试程序：`pr3679_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3679_repro.baseline.log`、`pr3679_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`memBlock/MMU` / RVH 两阶段翻译 / G-stage GPA 高位检查与 htval 上报

## 缺陷（来自 diff）

`PageTableWalker` 在两阶段翻译时要检查访问 GPA 是否超出 G-stage
地址宽度（Sv39x4 为 41 位、Sv48x4 为 50 位），超限时置
`gvpn_gpf` 并上报 guest-page fault。改前该检查直接对组合逻辑
`gpaddr` 取高位：

```scala
// 改前（PageTableWalker.scala）
val gpaddr = MuxCase(mem_addr, Seq(
  stage1Hit -> Cat(stage1.genPPN(), 0.U(offLen.W)),
  onlyS2xlate -> Cat(vpn, 0.U(offLen.W)),
  !need_last_s2xlate -> Cat(MuxLookup(level, pte.getPPN())(...)),
  0.U(offLen.W)))
val gvpn_gpf = ... gpaddr(gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U ...
```

`gpaddr` 由当前周期的 `stage1`/`pte`/`level`/`vpn` 临时拼出，
在响应周期这些信号可能已经不对应本次 walk 的叶 PTE（作者在提交
说明里写的是“use a reg to store gvpn to check the high bits”）。
同时 TLB 侧上报 htval 用的 `gvpn` 线宽是 `vpnLen`（38 位），
即便 PTW 拿到了 44 位 PPN 的高位，传到 CSR 时也会被截断：

```scala
// 改前（TLB.scala）
val gvpn = WireInit(VecInit(Seq.fill(nRespDups)(0.U(vpnLen.W))))
```

修复：

```scala
// PTW：用寄存器保存 44 位 full_gvpn，在 walk 时写入叶 PTE 的 PPN
val full_gvpn = Reg(UInt(ptePPNLen.W))
full_gvpn := pte.getPPN()                     // 取到叶 PTE 时
val gvpn_gpf = ... full_gvpn(ptePPNLen - 1, GPAddrBitsSv39x4 - offLen) =/= 0.U ...
// TLB：gvpn 线宽改为 ptePPNLen
val gvpn = WireInit(VecInit(Seq.fill(nRespDups)(0.U(ptePPNLen.W))))
// GPAMem：gpaddr 从 GPAddrBits 改为 XLEN
val gpaddr = UInt(XLEN.W)
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：开启两阶段翻译，`hgatp` 用 Sv48x4（50 位 GPA）；
- **C2**：VS stage 的 2MB 叶 PTE 的 PPN 高位使访问 GPA = 2^52 （PPN[40]=1，超出 Sv48x4 的 50 位上限）；
- **C3**：该访问应产生 guest-page fault，`htval = GPA >> 2 = 2^50`；

### 原始说明

1. 开启两阶段翻译，`hgatp` 用 Sv48x4（50 位 GPA）；
2. VS stage 的 2MB 叶 PTE 的 PPN 高位使访问 GPA = 2^52
   （PPN[40]=1，超出 Sv48x4 的 50 位上限）；
3. 该访问应产生 guest-page fault，`htval = GPA >> 2 = 2^50`；
4. 改前：高位检查漏判，G-stage 用被截断的 GPA 去查页表，
   在隐式访问 VS 页表页时出错，`htval` 变成隐式访问 GPA >> 2，
   而不是请求的 GPA；改后：在 walk 时记录 full_gvpn，检查命中，
   `htval = 2^50`。

## 测试程序

`pr3679_repro.S`（M → HS → VS，VS 用 Sv39，G-stage 两阶段切换）：

1. M 模式 `medeleg` 委托 loyal/inst/ld/st page fault 与 guest page
   fault，进入 HS；
2. HS 建 VS 页表（root[0..2] 均指向 VS L1 @GPA 0x80201000）：
   - `L1[0x40]` 2MB 叶 → GPA 0x8040_0000（VS 代码，VA 0x4800_0000）；
   - `L1[0]` 是“毒化”叶（每次访问都触发 GPF），初始
     PPN = 2^29 → GPA 2^41；
3. 阶段 1（对照）：`hgatp` = Sv39x4 rootA（GPA 0x8030_0000/0x8040_0000
   的 G 页通过 gA_l1[1]/gA_l1[2] 映射），VS 代码从 VA 0 处 load；
   GPA 2^41 超出 Sv39x4 的 41 位上限 → GPF，`htval` 应为
   `2^41>>2 = 0x800_0000_0000`；
4. HS 陷阱里把 `L1[0]` 改写为 PPN = 2^40（GPA 2^52），并把
   `hgatp` 切换到 Sv48x4 rootB（1GB 叶覆盖 GPA 0x8000_0000 起），
   再次 `sret` 进 VS；
5. 阶段 2（目标）：GPA 2^52 超出 Sv48x4 的 50 位上限 → GPF，
   正确 `htval = 2^52>>2 = 0x400_0000_0000_0000`；
6. M 模式比对四次记录：两次 `scause=0x15`、`htval` 两个期望值，
   全对才 PASS。

说明：目标 VA 取 0（`vpn[26:0]=0`），避免 GPF 假响应里
`genPPN` 把查询 vpn 的低位拼进 htval 造成额外偏移。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `cf7d6b7a` | `GPF1 scause 0x15`、`HTVAL1 0x0000008000000000`（对照正确）；`GPF2 scause 0x15`、`HTVAL2 0x0000000020080400`（= GPA 0x8020_1000>>2，上报的是隐式访问 VS L1 页表页的地址，请求 GPA 2^52 的高位丢失）；`BUG pr3679 Sv48x4 GPF loses GPA[55:50] when reporting htval (38-bit gvpn wire)` | HIT GOOD TRAP，pc 0x80000596，instrCnt 3,568 / cycleCnt 28,902 / IPC 0.123452 |
| fix emu `faf7d50b` | `GPF1 scause 0x15`、`HTVAL1 0x0000008000000000`（对照不变）；`GPF2 scause 0x15`、`HTVAL2 0x0004000000000000`（= 2^50，正确）；`PASS pr3679 Sv48x4 GPF reports htval = GPA>>2 with PPN[43:38] (GPA 2^52), Sv39x4 control ok` | HIT GOOD TRAP，pc 0x80000596，instrCnt 3,633 / cycleCnt 29,455 / IPC 0.123341 |

- 阶段 1 是两版共同的控制项：GPA 2^41 仍在 38 位 gvpn 线能表达的
  范围内，两版 `HTVAL1` 都是正确的 `0x8000000000`；
- 差异只在阶段 2：bug 版 `HTVAL2 = 0x20080400`（= `0x80201000>>2`，
  G-stage 隐式访问 VS 页表页的地址），fix 版 `HTVAL2 = 0x4000000000000`
  （= 2^50，即请求 GPA 2^52 的正确 htval）；
- 两版都是 `scause=0x15`（load guest-page fault），说明缺陷不是
  “没有异常”而是“异常里的 htval 丢高位”。

## 对照说明

- 阶段 1 与阶段 2 共用同一套 VS 页表与 VS 代码，只切换 `hgatp`
  模式和毒化叶 PPN，排除“页表建错/模式没生效”的混淆；
- 阶段 1 在两版都给出正确 htval，证明程序构造本身正确，
  阶段 2 的差异确实来自 38 位 gvpn 线宽/高位检查逻辑；
- `stval` 两版都是 0（目标 VA），`sepc` 都是 VS 代码中的 load，
  确认是同一条指令触发的 GPF。

## 波形证据

本项没有取波形：diff 中 `gvpn` 线宽 `vpnLen → ptePPNLen`、
`full_gvpn` 寄存器与 `GPAMemEntry.gpaddr` 宽度改动都是显式代码；
实测两版 htval 的差异（0x20080400 vs 0x4000000000000）已经
直接落在被修改的数据通路上。

## 结论

**`reproduced`**（已复现）。

- bug 版本：Sv48x4 下 GPA 2^52 的 GPF 没有把请求的 GPA 报进
  `htval`，而是报了一个隐式访问地址（`0x20080400`），高 6 位
  PPN[43:38] 丢失；
- 修复版本：`full_gvpn` 在 walk 时记录叶 PTE 的 44 位 PPN，
  高位检查命中，`htval = 2^50`，与架构预期一致；
- 控制项（Sv39x4，GPA 2^41）两版一致，排除程序构造错误。

## 备注

- `cf7d6b7a` 与 `faf7d50b` 的父子关系与 `index_101_200.tsv` 的
  bug/fix 对应一致；
- 早期版本的程序把目标 VA 设为 0x8000_0000，此时 GPF 假响应的
  `genPPN` 会把查询 vpn 的低 27 位拼进 htval（两版都多出
  `vpn[19]` 对应的 2^29），属于该 mock 响应的固有行为，与
  本 PR 无关；改为 VA 0 后两版都得到干净的对比值；
- 两版日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出；
- 运行用 `script -q -e -c` 包裹以保证日志行缓冲；`-C` 是最大周期数。
