# #3657 PTW：真实 HPTW gaf 被 gvpn_gpf（超范围 GPA 的合成 gpf）覆盖

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`979d98ae580487223a14de9a71baec3d032f94e8`
  （2024-09-27 10:50:09 +0800，Xiaokun-Pei，
  “fix(PTW, RVH): fix the priority of gpf, gaf and gvpn_gpf in PTW (#3657)”；
  提交说明：“If hptw resp gpf or gaf, the gvpn_gpf should not be valid.”），
  1 个文件、+1/−1：`cache/mmu/PageTableWalker.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3657
- 清单条目（`build/manifest.tsv` 第 100 行 / 序号 99）：
  “出现 Bug 时的 RTL 版本号 `7543e8e36a73014e3a81c68f6e0408315c7d1930`”
- Bug 版本 emu：`emu-7543e8e36a73014e3a81c68f6e0408315c7d1930`
  （291,780,656 B，md5 `ffa9852df01d6da40d436f974f3eeea5`）
- 反向对照 emu：`emu-979d98ae580487223a14de9a71baec3d032f94e8`
  （292,008,000 B，md5 `ff141618261594ddefad0cad7bf150fc`）
- 测试程序：`pr3657_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3657_repro.baseline.log`、`pr3657_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mmu` / PTW（页表 walker） / RVH 两阶段翻译（VS Sv39 over G Sv39x4）

## 缺陷（来自 diff）

`PageTableWalker.scala` 里三个量决定了两阶段翻译的故障优先级：

```scala
val gvpn_gpf = Mux(s2xlate && io.csr.hgatp.mode === Sv39x4,
                   gpaddr(gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U,
                   Mux(s2xlate && io.csr.hgatp.mode === Sv48x4, ... false.B))   // 改前
val gvpn_gpf = !(hptw_pageFault || hptw_accessFault) && Mux(...)               // 改后
val guestFault = hptw_pageFault || hptw_accessFault || gvpn_gpf
val fake_h_resp = 0.U.asTypeOf(new HptwResp)
fake_h_resp.gpf := true.B
...
io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)
```

`gvpn_gpf` 是「guest 物理地址超出 Sv39x4/Sv48x4 范围」的**合成** gpf：
它按 `io.resp.bits.h_resp` 的选择直接顶掉 HPTW 自己返回的响应。问题是
`gpaddr` 由 PTW **最近一次读回的 PTE** 拼出来（`pte` 只在 PTW 的访存响应
时刷新，是持久寄存器）：

```scala
val gpaddr = MuxCase(mem_addr, Seq(
  stage1Hit        -> Cat(stage1.genPPN(), 0.U(offLen.W)),
  onlyS2xlate      -> Cat(vpn, 0.U(offLen.W)),
  !need_last_s2xlate -> Cat(MuxLookup(level, pte.getPPN())(Seq(
      3.U -> Cat(pte.getPPN()(ptePPNLen-1, vpnnLen*3), vpn(vpnnLen*3-1, 0)),
      2.U -> Cat(pte.getPPN()(ptePPNLen-1, vpnnLen*2), vpn(vpnnLen*2-1, 0)),
      1.U -> Cat(pte.getPPN()(ptePPNLen-1, vpnnLen  ), vpn(vpnnLen  -1, 0))))),
  0.U(offLen.W))
))
```

HPTW 返回 gpf/gaf 的那一拍，PTW 锁存 `hptw_pageFault`/`hptw_accessFault`
并清掉 `need_last_s2xlate`；**下一拍** `gpaddr` 就变成用陈旧 `pte` 拼出的
「最后一级 GPA」。若这个 splice 超范围，改前 `gvpn_gpf = 1`，响应变成
`fake_h_resp`（gpf=1）——真实 gaf 被丢掉，架构上本该是 load access fault
（cause 5）的指令变成 guest page fault（cause 0x15）。修复即在
`hptw_pageFault/hptw_accessFault` 已锁存时屏蔽 `gvpn_gpf`。

`pte_valid` 也是关键：出错时若 PTW 还没读过任何 VS 表项，响应里的
`resp.pte` 取 `fake_pte`（`perm.v := false`，注释“tell L1TLB this is fake
pte”），L1TLB 直接报异常；否则会把陈旧的**非叶** PTE 当成 level-1 叶项
回填（见「备注」中的探针结论）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：**先留下一个大 PPN 的 `pte`**：让 VS 页表里某个 1GB 叶项的 PPN = 2^40， 走这个 VA 时按 level 2 拼出的 splice 是 2^52，`gvpn_gpf` 立刻成立——这一步 两版都是 0x15（合成 gpf 本来就该报），它的作用是让 `resp_pte = 该 1GB 叶项`（大 PPN）残留下来；
- **C2**：**触发 walk 必须在第一节 HPTW 请求上就出错**（`pte_valid = 0`）：此时 `resp.pte` 走 `fake_pte` 路径，L1TLB 才把它当异常而不是翻译；

### 原始说明

| 条件 | 旧值 | 新值 | 可观测输出 |
|---|---|---|---|
| 两阶段翻译（allStage，`hgatp.mode = Sv39x4`），PTW 停在 level 2，HPTW 对当前 VS 表读返回真实 gaf；且 `pte`（上一次 PTW 读回的 PTE）的 PPN[43:18] ≠ 0，使 level 2 的 splice ≥ 2^41 | 下一拍 `gvpn_gpf = 1`，`h_resp` 换成 `fake_h_resp` → `scause = 0x15` | `gvpn_gpf` 被已锁存的 gaf 屏蔽，`h_resp` 保留真实 gaf → `scause = 5` | `scause`、`htval`、程序输出 |

要凑齐三件事：

1. **先留下一个大 PPN 的 `pte`**：让 VS 页表里某个 1GB 叶项的 PPN = 2^40，
   走这个 VA 时按 level 2 拼出的 splice 是 2^52，`gvpn_gpf` 立刻成立——这一步
   两版都是 0x15（合成 gpf 本来就该报），它的作用是让 `resp_pte = 该 1GB
   叶项`（大 PPN）残留下来；
2. **触发 walk 必须在第一节 HPTW 请求上就出错**（`pte_valid = 0`）：此时
   `resp.pte` 走 `fake_pte` 路径，L1TLB 才把它当异常而不是翻译；
3. **两步之间不能再有 PTW 访存响应**（否则 `resp_pte` 被覆盖）：因此 G 表
   改写后只能用**按 GPA 范围**的 `hfence.gvma rs1`，让 VS 代码页的翻译留在
   ITLB 里；整机刷（`hfence.gvma x0,x0`）会触发代码页重新 walk，最后一次
   读回的是代码 2MB 叶项（小 PPN），把大 PTE 冲掉（探针 T10 实测）。

## 测试程序

`pr3657_repro.S`（M → HS → VS；VS Sv39，G Sv39x4）：

1. HS 建表：VS 根页 PA 0x80200000，`root[1]` → 代码 L1（VA 0x48000000 →
   GPA 0x80400000 的 2MB 叶），`root[2]` = **1GB 叶项、PPN = 2^40**
   （VA 0x80000000），`root[3]` → 占位 L1'；G 表把 GPA 0x80200000、
   0x80201000、0x80400000 映射到同名 PA；
2. VS stub 两条 `ld`（中间用 `fence` 保序）：
   - **P1** `ld` VA 0x80000000：读 VS `root[2]` 得到 1GB 叶项，splice = 2^52
     → 合成大 `gvpn_gpf` → `scause 0x15`（两版相同），`resp_pte` 残留大 PTE；
   - HS handler（第 1 次 trap）：把 G 表的 GPA 0x80200000 项改写成
     PPN = 2^40 的 4KB 叶（`isAf` → access fault），然后
     `hfence.gvma t0`（`t0` = 0x80200000，**只刷这个 GPA**），
     `sepc += 4` 跳过 P1；
   - **T1** `ld` VA 0xC0400000（vpn[2] = 3）：walk 从 level 2 开始，第一节
     HPTW 请求就是 VS 根页（GPA 0x80200018）的 G 翻译，刚改写成的 isAf
     叶项返回真实 gaf；下一拍 `gvpn_gpf` 用 P1 残留的 1GB 叶项拼出 2^52。
3. 第 2 次 trap 即判定点：`C1` = P1 的 cause，`C2` = T1 的 cause；
   `C2 == 0x15` → `BUG pr3657 …`，`C2 == 5` → `PASS pr3657 …`；
   第 3 次及以后的 trap、stub 末尾的 `ebreak` 都只作兜底（打印
   `SETUP …` / `M_TRAP …`）。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `7543e8e3` | P1：`scause 0x15`，`stval 0x80000000`，`htval 0x0`；T1：**`scause 0x15`**，`stval 0xc0400000`，`htval 0x20080006`；`C1 0x15`，`C2 0x15`，`BUG pr3657 T1 cause 0x15: fake gvpn_gpf overrode the real HPTW gaf` | HIT GOOD TRAP，pc 0x80000516，instrCnt 3,533 / cycleCnt 27,432 / IPC 0.128791（Host 21,858 ms） |
| fix emu `979d98ae` | P1 同上；T1：**`scause 0x5`**，`stval 0xc0400000`，`htval 0x0`；`C1 0x15`，`C2 0x5`，`PASS pr3657 T1 cause 5: real HPTW gaf survived` | HIT GOOD TRAP，pc 0x80000516，instrCnt 3,435 / cycleCnt 26,629 / IPC 0.128995（Host 19,202 ms） |

- 同一个 `pr3657_repro.bin`，前置 P1 的 cause 两版完全相同（都是合成 gpf
  0x15，说明“大 splice”条件已成立），唯一的差异在 T1：bug 版 0x15、修复版 5；
- bug 版的 `htval = 0x20080006`（= 真实出错 GPA 0x80200018 >> 2）与它报的
  `scause 0x15` 自相矛盾——`htval` 取自 HPTW 的真实响应，`scause` 却被
  `fake_h_resp` 顶掉；修复版 `scause 5`、`htval 0` 一致；
- `instrCnt` 相差 98 只来自结算串长度：`BUG …` 67 字符、`PASS …` 47 字符，
  `puts` 每字符 5 条指令（lbu/beqz/sb/addi/j）⇒ 20×5 = 100，与 98 相符；
  两版的两条 `ld`、两次 trap、`sepc`（0x4800000c / 0x48000020）完全一致。

## 波形证据

本项没有取波形：可观测输出（`scause` / `htval`）就是 diff 改动点的直接结果。
信号路径是 PTW 的响应拍 `io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)`
→ L1TLB/LSU 的异常包 → `TrapEntry.scause`；T1 的 `scause` 从 0x15 变成 5、
`htval` 从 0x20080006 变成 0，正好对应 `gvpn_gpf` 被屏蔽前后
`h_resp` 的来源（`fake_h_resp` vs `hptw_resp`）。

## 结论

**`reproduced`**（已复现）。

- bug 版本：T1 的 VS 根页 G 翻译返回真实 gaf，却被下一拍的合成 `gvpn_gpf`
  覆盖，`scause = 0x15`（guest page fault），`htval` 仍是真实 gaf 的 GPA；
- 修复版本：同一个 bin，`gvpn_gpf` 被 `hptw_pageFault/hptw_accessFault`
  屏蔽，`scause = 5`（load access fault）；
- 机制与 diff 逐字对应：`gvpn_gpf` 由 `gpaddr` 的 level-2 splice
  （`pte.PPN[43:18]`，取自 P1 残留的 1GB 叶项 = 2^40）决定，
  `need_last_s2xlate` 在 HPTW 出错拍被清掉，下一拍 splice 即为 2^52。

## 备注

- `7543e8e3..979d98ae` 之间只有这一个提交（`git log` 只有
  `979d98ae5`），其父提交即 bug 版本。
- 构造过程中在 `/tmp` 做了 4 组探针（不归档），结论直接决定了本程序的形状：
  - **T5**：allStage 在 root 层读到非法 VS 叶项时会进 deadlock（PTW 反复
    发响应但 LSU 不收敛），不能用；
  - **T10**：用整机 `hfence.gvma x0,x0` 改写 G 表后，代码页被强制重新 walk，
    最后一次读回代码 2MB 叶项（小 PPN），`resp_pte` 被冲掉，差异消失；
  - **T11**：若 G 故障发生在 walk 的**第二节** HPTW 请求（已经读过 VS PTE，
    `pte_valid = 1`，`resp_pte` 是**非叶**指针），本 emu 会 livelock：
    503 次 PTW 请求 / 502 次响应、load 反复 replay、永不 trap；
  - **T12**：改用「按 GPA 的 scoped `hfence.gvma` + 首节 HPTW 故障」后
    （即本程序），两版差异稳定出现，重复运行结果一致。
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出。
