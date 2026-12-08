# #3385 L1TLB, RVH: onlyStage1 的 PTW 响应被误做 stage-2 检查，误报 guest-page fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`cfa0c5064e`（2024-08-16 10:48，“L1TLB, RVH: fix the wrong gpf because
  checking s2 when ptw resp is onlystage1”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3385
- 改动：只有 `src/main/scala/xiangshan/cache/mmu/TLB.scala`，+2/−1
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-29ada0eac6963b608e0f22186280e65076025993`
  （RTL `29ada0ea`，`cfa0c506` 之前的最后一次带 emu 的构建）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-fe407aa43b12efd2e045e8b068dc18085c07fbcd`
  （RTL `fe407aa4`，`cfa0c506` 的后续版本；已用 `git merge-base --is-ancestor` 确认
  它包含修复提交）
- 测试程序：`pr3385_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3385_repro.baseline.log`（改前）、`pr3385_repro.fixed.log`（改后）
- 类别：`mmu` / `rvh`（L1 DTLB `perm_check`，功能缺陷：onlyStage1 访存被误报 gpf）

## 缺陷（来自 diff）

```scala
// TLB.scala, perm_check
 val hasS2xlate = s2xlate =/= noS2xlate
+val onlyS1 = s2xlate === onlyStage1
 val onlyS2 = s2xlate === onlyStage2
 ...
-val s2_valid = hasS2xlate && portTranslateEnable(idx)
+val s2_valid = hasS2xlate && !onlyS1 && portTranslateEnable(idx)
```

改前 `s2_valid` 把 **onlyStage1** 也算作“这次访问需要做 stage-2 检查”，于是

```scala
resp.excp.gpf.ld := (ldGpf || g_ldUpdate) && s2_valid && !af && !hasPf
```

会对一条只经过 stage-1 翻译的访存做 stage-2 的 gpf / A-D 判定。而 onlyStage1 的
`g_perm` 根本不是这次翻译的 G-stage 结果：

- `PageTableWalker.scala:251`
  `io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)`，其中
  `val hptw_resp = Reg(new HptwResp)`（:202）只在 `io.hptw.resp.fire` 时被写
  （:396-402）。
- onlyStage1 请求不会发起 HPTW（`to_hptw_req = (s2xlate === allStage)`），
  所以这个寄存器保持**上一次 stage-2 走表的残留值**。
- L1TLB refill 时无条件搬运它：`MMUBundle.scala:342 this.g_perm.applyS2(item.s2)`，
  把残留的 `pf/r/w/x/a/d` 当成这次访问的 G-stage 权限。

于是上一次 G-stage 走表的结果会“串”到本次 onlyStage1 访存上：残留
`g_perm.pf=1` 或 `g_perm.r=0` 时，`ldGpf` 为 1，`s2_valid` 又被错误置 1，就报出
一条假的 guest-page fault（cause 21）。改后 onlyStage1 的 `s2_valid=0`，不再检查。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：请求的 `s2xlate` 必须是 onlyStage1：`req_out_s2xlate` 的 MuxCase 里 `hgatp.mode === 0 || req_need_gpa -> onlyStage1`，所以 **hgatp=Bare 时的 HS 模式 HLV（hyperinst=1）** 即可，不必进 VS 模式。
- **C2**：PTW 里残留的 `hptw_resp` 必须是非可访问的（`gpf=1` 或 `r=0`）。程序先用一次 **真实的 G-stage 故障**（VS 模式 load 一个 G-stage 未映射的 GPA）把它污染成 `gpf=1 / r=0`。
- **C3**：本次 onlyStage1 访存自身不能有 stage-1 的 fault（否则 `hasPf` 会压掉 gpf）： 用 S 权限、`0xCF` 的普通 4K 叶。

### 原始说明

1. 请求的 `s2xlate` 必须是 onlyStage1：`req_out_s2xlate` 的 MuxCase 里
   `hgatp.mode === 0 || req_need_gpa -> onlyStage1`，所以 **hgatp=Bare 时的 HS 模式
   HLV（hyperinst=1）** 即可，不必进 VS 模式。
2. PTW 里残留的 `hptw_resp` 必须是非可访问的（`gpf=1` 或 `r=0`）。程序先用一次
   **真实的 G-stage 故障**（VS 模式 load 一个 G-stage 未映射的 GPA）把它污染成
   `gpf=1 / r=0`。
3. 本次 onlyStage1 访存自身不能有 stage-1 的 fault（否则 `hasPf` 会压掉 gpf）：
   用 S 权限、`0xCF` 的普通 4K 叶。

## 测试程序

`pr3385_repro.S` 四个阶段（M 模式驱动，trap 全部回 M）：

| case | 模式 / 手段 | VA | 期望 |
|------|-------------|----|------|
| A poison | VS 模式 load，G-stage 未映射 | `0x80020000` | cause 21（真实 G-stage 故障，污染 `hptw_resp`） |
| B trigger | HS 模式 `hlv.d`，hgatp=Bare → onlyStage1 | `0x80050000` | 改前：cause 21（误报）；改后：正常完成 |
| C rearm | VS 模式 load，G-stage 有 `0xCF` 叶 | `0x80040000` | 正常完成（把 `hptw_resp` 刷成可访问） |
| D control | HS 模式 `hlv.d`，hgatp=Bare | `0x80060000` | 两版都正常完成 |

自检：`poison=1 && trigger=0 && rearmfault=0 && ctrlfault=0 && unexp=0` 时打印
`PASS pr3385`，否则 `FAIL pr3385`。**改前 trigger=1，改后 trigger=0**。

页表布局：

- stage-1：`vs_root(0x80010000) -> vs_l1(0x80011000) -> vs_l0(0x80012000)`，
  2MB 内 512 个 identity 4K 叶，全部 `0xCF`（V|R|W|X|A|D，U=0）。
- G-stage：`g_root(0x80018000，Sv39x4 16K 对齐) -> g_l1(0x8001c000) ->
  g_l0(0x8001d000)`，只把 GPA `0x80020000-0x8003ffff`（`g_l0` 索引 0x20-0x3f）
  设为未映射，其余 identity `0xCF`。

必须做成 3 级 G 表：allStage 走表时 **stage-1 的页表页本身也要经 G-stage 读取**，
若用一个 1GB 叶把整段标成不可访问，连页表都读不到，就造不出“只让数据页 fault”。

HLV.D 编码（`-march` 不含 H，用 `.word` 写）：
`HLV_D = b011011000000?????100?????1110011`（rocket-chip Instructions.scala），
`hlv.d t1,(t0) = 0x6c02c373`。

## 复现结果

| 项目 | 改前 (29ada0ea) | 改后 (fe407aa4) |
|------|-----------------|-----------------|
| poison（case A，真实 G-stage 故障） | 1 | 1 |
| **trigger（case B，onlyStage1 误报 gpf）** | **1** | **0** |
| rearmfault（case C） | 0 | 0 |
| ctrlfault（case D，对照组） | 0 | 0 |
| unexp（其它异常） | 0 | 0 |
| 自检 | `FAIL pr3385` | `PASS pr3385` |
| instrCnt / cycleCnt | 669 / 13,773 | 653 / 13,740 |

改前版本在 case B 的 `hlv.d` 上收到 cause 21；把 case B 换成 4 页连续访问
（`0x80050000-0x80058000`）的探针，改前 trigger=4、改后 trigger=0，说明残留值在
多次访问间保持。case D 证明这不是“onlyStage1 一律报错”：把 `hptw_resp` 刷成可
访问后，同样的 onlyStage1 访问两版都正常。

## 波形证据

窗口：case B 的 `hlv.d` 附近（emu 周期 9400-10200），`--dump-wave --wave-path=…`，
两版逐拍对比 DTLB（`TOP.SimTop.l_soc.core_with_l2.core.memBlock.dtlb_ld_tlb_ld`）：

```
t=9401  两版相同：PTW 响应停留在上一次 allStage 走表的结果上
        readResult_p_s2xlate    = b11   (allStage)
        readResult_p_g_perm_pf  = 1     ← case A 的 G-stage 故障残留
        readResult_p_g_perm_r   = 0     ← g_ldPermFail 因此为 1

t=9484  两版相同：触发访存进入 DTLB
        req_out_s2xlate_0       = b01   (onlyStage1)

t=9681  改前 (29ada0ea)：
        hasGpf_0                = 1     ← 只有 stage-1 翻译的访问被报 gpf
t=9681  改后 (fe407aa4)：
        hasGpf_0 保持 0；同一请求在 t=9699 正常返回（req_out_s2xlate_0 回 b00）
```

`hasGpf` 正是 `TLB.scala` 里 `hasGpf(i) := hitVec(i) && (resp(i).bits.excp(0).gpf.ld
|| gpf.st || gpf.instr)` 的汇聚信号；对 onlyStage1 请求它只在改前版本置起，与
diff 里 `s2_valid` 多算 onlyStage1 完全对应。

VCD 已按要求删除。

## 结论

**reproduced**。改前 emu 对一条纯 stage-1 翻译的 HS 模式 `hlv.d`（hgatp=Bare，
s2xlate=onlyStage1）误报 load guest-page fault（cause 21），改后正常完成；波形里
容易看到该请求以 `req_out_s2xlate=b01` 进入 DTLB，并沿用上一次 allStage 走表残留的
`g_perm`（`pf=1/r=0`）而置起 `hasGpf`。对照组（先把残留值刷成可访问再做同样的
onlyStage1 访问）两版都不报错，证明误报来自残留的 stage-2 权限。

## 备注（测试设计上的诚实说明）

- **必须先把 `hptw_resp` 污染成非可访问值**：emu 复位后该寄存器的残留内容取决于
  此前是否发生过 allStage 走表。最初用 64 页只读扫描（hgatp=Bare、HS `hlv.d`）
  在改前版本上 0 次 gpf，波形里那次 onlyStage1 响应的残留值恰好是
  `r=1/w=1/a=1`，不报错；本程序先用一次真实的 G-stage 故障强制把它变成
  `gpf=1/r=0`，触发才稳定。
- **不能用 X-only 的 G 叶（`0xC9`）做污染**：G 叶 `r=0` 时 stage-1 页表页也读不到，
  会导致走表在更早的层级就 fault；必须用 3 级 G 表只把数据页设为未映射。
- **`hlvx.hu` 在本 emu 上不可用**：任何页（U=0/U=1、G 叶 `0xC9`/`0xCF`）都在 `hlvx`
  指令本身报 cause 13，因此本程序只用 `hlv.d`。
- 触发页地址不是任意取都有效：另一份同结构、触发页从 `0x80040000` 起的探针在改前
  版本上 trigger=0（改后同样 0）。本程序使用已验证稳定的 `0x80050000`，并用
  case C/D 把“残留值决定是否误报”这一因果固定下来。
- 本缺陷是**时序/历史相关**的：它依赖 PTW 里 `hptw_resp` 的残留状态，不需要
  VS 模式，也不需要 G-stage 真的没有映射。
