# #3624 PTW/RVH：last s2xlate 的 GPA 高位检查用了会变的 gpaddr（VS 2MB 叶 PPN=2^40 的客户物理地址 2^52 漏报 GPF）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`fa9d630e5b14e1d45b1d0003d2729684bf0c19bd`
  （2024-09-23 16:02，Xiaokun-Pei / pxk27，“fix(PTW, RVH): fix the gpa
  high check fail in last s2xlate due to a change of gpaddr (#3624)”，
  1 个文件 +14/−16）：
  `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`。
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3624
  （2024-09-23 合入）。
- 清单条目（`build/manifest.tsv` 第 85 行 / 序号 85）：
  “出现 Bug 时的 RTL 版本号 `26175c3f83d604e0fd3427b13d025d88e0eca00c`”。
- Bug 版本 emu：`emu-26175c3f83d604e0fd3427b13d025d88e0eca00c`
  （正是 `fa9d630e5` 的父提交，`git rev-parse fa9d630e5^` = `26175c3f8`）。
- 反向对照 emu：`emu-44f2941b36bd01d0dea9e5e076949f6438c0014d`
  （= manifest 第 87 行 / 序号 87 的 Bug 版本；`git log --first-parent
  26175c3f..44f2941b` 共 4 个提交：`fa9d630e5` 本 PR、`a88cdd8dd`
  (#3630 ftb/uftb)、`a1c30bb90`(#3627 BPU fallThroughErr)、`44f2941b3`
  (#3631 HPM 重构)。后三个都不碰 MMU/PTW/TLB）
- 测试程序：`pr3624_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3624_repro.baseline.log`、`pr3624_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：MMU / PTW / RVH 两阶段地址翻译 / GPA 高位检查（guest page fault）

## 缺陷（来自 diff）

PTW 的 `gpaddr` 是“即将交给 G-stage walker 的客户物理地址”。Sv39x4 下
GPA 超过 39 位（`gpaddr[55:41] != 0`）必须报 guest page fault：

```scala
  val gpaddr = MuxCase(mem_addr, Seq(
    stage1Hit    -> Cat(stage1.genPPN(), 0.U(offLen.W)),
    onlyS2xlate  -> Cat(vpn, 0.U(offLen.W)),
    !s_last_hptw_req -> Cat(MuxLookup(level, pte.getPPN())(...)),   // 改前
    // 改后：!need_last_s2xlate -> ...
    0.U(offLen.W)
  ))
  val gvpn_gpf = Mux(s2xlate && io.csr.hgatp.mode === Sv39x4,
                     gpaddr(gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U, ...)
  val guestFault = hptw_pageFault || hptw_accessFault || gvpn_gpf
  io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)
```

`MuxCase` 的第三支只有 `!s_last_hptw_req` 成立时才用“PTE 推出的 GPA”，
否则回落到 `mem_addr`（本次要读的页表项地址）。而 `s_last_hptw_req`
是在最后一个 stage-2 请求**发出时**置位的：

```scala
  when(io.hptw.req.fire && s_last_hptw_req === false.B) {
    ...
    s_last_hptw_req := true.B      // 改前
  }
```

stage-1 走到叶 PTE 后，“检查 GPA 高位”和“发出 `io.resp`”不在同一拍：
检查拍 `gpaddr` 取 PTE 推出的 2^52（`gvpn_gpf=1`），下一拍
`s_last_hptw_req` 已经置 1，第三支失效、`gpaddr` 回落到 `mem_addr`
（此时为 0），`gvpn_gpf`/`guestFault` 又变回 0；但 `normal_resp`

```scala
  val normal_resp = idle === false.B && mem_addr_update && !last_s2xlate &&
                    (guestFault || (w_mem_resp && find_pte) || ...)
```

里的 `mem_addr_update`/`find_pte` 仍然成立，于是响应照发，`h_resp` 用的是
**上一次** G 翻译结果（VS L1 页面的 identity 映射），GPF 被丢掉。

修复（`fa9d630e5`）引入独立寄存器 `need_last_s2xlate`：

- `gpaddr` 第三支与 `normal_resp` 都改用 `!need_last_s2xlate`；
- `need_last_s2xlate` 在叶 PTE 的 mem resp 处理拍清掉（不再和 hptw
  请求的 fire 绑定），因此响应拍里它已经是 0，`gpaddr` 保持 PTE 推出的
  2^52，`gvpn_gpf` 保持 1；
- last-s2xlate 结束时只有在“无 fault”时才清 `s_last_hptw_req` /
  `mem_addr_update`，`io.hptw.resp.fire && w_last_hptw_resp===false`
  分支不再清 `need_last_s2xlate`。

结果：`io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)`
真正取到 `fake_h_resp`（gpf=1），TLB 收到 gpf 条目，load 报
guest-page-fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：**必须 all-stage**：VS Sv39（`vsatp.mode=8`）+ G Sv39x4 （`hgatp.mode=8`），PTW 请求 `s2xlate=allStage`。
- **C2**：**VS 代码与 load 目标分属不同 VPN[2]**：代码 VA 0x48000000 （VPN[2]=1），load VA 0x80000000（VPN[2]=2），load 的 walk 从 level 2 开始；且 load 的 VPN[1]=0（sector tag 位 [16:3]=0），fake gpf 响应 在 TLB refill 时与 level-1 超级页 tag 合并后 tag 仍保留，下一次 replay 才能命中 gpf 条目（否则会 livelock，见备注）。

### 原始说明

1. **必须 all-stage**：VS Sv39（`vsatp.mode=8`）+ G Sv39x4
   （`hgatp.mode=8`），PTW 请求 `s2xlate=allStage`。
2. **VS 叶必须是 2MB 超级页（level 1）且 PPN 高位非零**。本程序叶
   PTE = `2^50 | 0xCF`，`getPPN()` = 2^40，GPA = 2^52，
   `gpaddr[55:41] != 0`。4KB 叶（level 0）不行：PTW 在 level 0 走
   `to_find_pte` 交给 LLPTW，不经过这条单拍的 last-s2xlate 检查
   （实测 4KB 变体在 bug 版也 PASS，见备注）。
3. **G 阶段要能把 walk 读到的 VS 页表页 identity 映射**（GPA
   0x80200000/0x80201000 → 同一 PA），这样 bug 版丢 fault 后“上一次
   h_resp”仍是一条可用翻译，load 能读到一个确定的物理地址 —— 本程序
   里正好是 VS L1 页本身，读到毒 PTE。
4. **VS 代码与 load 目标分属不同 VPN[2]**：代码 VA 0x48000000
   （VPN[2]=1），load VA 0x80000000（VPN[2]=2），load 的 walk 从 level 2
   开始；且 load 的 VPN[1]=0（sector tag 位 [16:3]=0），fake gpf 响应
   在 TLB refill 时与 level-1 超级页 tag 合并后 tag 仍保留，下一次
   replay 才能命中 gpf 条目（否则会 livelock，见备注）。
5. 实测流程（fixed 版，周期见波形表）：13948 请求 vpn=0x80000、
   s2xlate=allStage → 逐级取 PTE（13953/13973）→ 14009 读回 L1 毒 PTE
   → 14010 `gpaddr=2^52`、`gvpn_gpf=1`、`guestFault=1`、发出
   `io.hptw.req` gvpn=2^40 → 14011 `io.resp.fire`，`h_resp.gpf=1`
   → 14013 DTLB refill → 14017 `gpf_ld` 交付 → 14018 `need_gpa=1`
   → 14021 以 `l2Hit=1` 重走（为 trap 报告补 GPA）→ 14045/14046
   再次得到 2^52/gpf → 14049 `resp_gpa_refill` → 14052 再交付 → trap。
6. **bug 版同一窗口**：13948–14009 逐拍相同；14010 也是 2^52 /
   `gvpn_gpf=1`（检查本身算对了），但 14011 响应拍 `gpaddr` 回落到
   `mem_addr`（0），`gvpn_gpf=0`、`guestFault=0`、`last_s2xlate` 已清，
   响应照发，`h_resp` = 上一次 identity 翻译（GPA 0x80201000）。load
   实际读 PA 0x80201000，即毒 PTE 所在地址。

## 测试程序

`pr3624_repro.S`：

1. M 模式：设 `mtvec`、PMP（NAPOT `0x3FFFFFFFFFFF`/`0x0F`），
   `medeleg=0x00A0B00C`（含 ld/st guest page fault），进 HS。
2. HS 模式：建 VS 页表（root @GPA 0x80200000、L1 @GPA 0x80201000，
   `root[1]=root[2]=0x20080401`；`L1[0x40]` 是代码 2MB 叶 →
   GPA 0x80400000；`L1[0]` 是毒叶 `2^50|0xCF`）；把 VS stub 模板拷到
   PA 0x80400000；打印 `POISON_PTE`/`CODE_PTE`/`HGATP`/`VSATP`；
   设 `hgatp`/`vsatp`，`hstatus.SPV=1`、`sstatus.SPP=1`，
   `sepc=0x48000000`，`sret`。
3. VS stub（VS VA 0x48000000）：
   `li t2,0x800; slli t2,t2,20; ld s1,0(t2); ebreak` —— 对
   VA 0x80000000 做 all-stage load，命中毒叶。
4. HS trap handler：`scause=0x15` 打印 `H_TRAP/scause/sepc/stval`，
   `s7=1`，`sepc+=4` 跳过 faulting load 后 `sret`；`scause=3` 转
   verdict。
5. verdict：打印 `S1`（load 读到的值）与 `HSFLAG`（s7）。s7=1 →
   `PASS pr3624`，否则 `BUG pr3624`，最后 `halt`。

G 阶段页表（`.pt` 段，root @0x80010000）：
`root[1]=root[2] -> l1_tbl @0x80014000`；`l1_tbl[1] -> l0_tbl
@0x80015000`；`l1_tbl[2]` 2MB 叶 -> PA 0x80400000（VS 代码页）；
`l0_tbl[0] -> PA 0x80200000`（VS root 页 identity）、
`l0_tbl[1] -> PA 0x80201000`（VS L1 页 identity）。

## 复现结果

| 项目 | bug 版 `26175c3f` | 对照版 `44f2941b`（含 `fa9d630e5`） |
|------|-------------------|-------------------------------------|
| 前端对照 | `POISON_PTE 0x00040000000000cf`、`CODE_PTE 0x00000000201000cf`、`HGATP 0x8000000000080010`、`VSATP 0x8000000000080200` | 同左 |
| load 之前 | `IN_M`、`IN_HS` | 同左 |
| trap | **无 trap**，直接 `M_EBREAK 0x3` @ `0x48000010` | `H_TRAP 0x15`，sepc=`0x4800000c`，stval=`0x80000000`，随后 `M_EBREAK 0x3` @ `0x48000010` |
| load 结果 | **`S1 0x00040000000000cf`**（= 毒 PTE 自身） | `S1 0x0`（faulting load 被跳过） |
| `HSFLAG` | `0` | `1` |
| 判定 | **`BUG pr3624`** | **`PASS pr3624`** |
| 结束 | `HIT GOOD TRAP` @ `0x800004a2` | `HIT GOOD TRAP` @ `0x800004a2` |
| instrCnt / cycleCnt / IPC | 1,829 / 18,234 / 0.100307 | 2,311 / 20,882 / 0.110669 |
| 重复 | 2/2 关键行完全一致 | 2/2 关键行完全一致 |

- 两版都正常跑到 `halt` 并 `HIT GOOD TRAP`，不是断言/ABORT 的对比。
- bug 版 load 读到的 `0x00040000000000cf` 就是 HS 写进 VS `L1[0]` 的毒
  PTE —— 说明 load 的 PA 落在 VS L1 页（0x80201000），即 GPA 高位检查
  漏报后沿用了 VS L1 页的 identity 翻译。
- 修复版 load 在 0x4800000c 处报 `scause=0x15`（guest page fault），
  stval=VA 0x80000000，与 PR 描述一致。

## 波形证据

同一二进制，`--dump-wave -b 13940 -e 14090`（非 full，时间戳即周期），
两版 PTW 逐拍对比：

| 周期 | 事件 | bug 版 `26175c3f` | 修复版 `44f2941b` |
|------|------|-------------------|-------------------|
| 13948 | `io.req_bits.req_info.vpn=0x80000`，`s2xlate=3`（allStage load） | 同左 | 同左 |
| 13953 | `level=2`、`last_s2xlate`/`need_last_s2xlate := 1`，取 VS root PTE | 同左 | 同左 |
| 13973 | `mem_addr_update=1`、`pte_valid=1`、`find_pte=0`，取 VS L1 PTE | 同左 | 同左 |
| 14009 | L1 毒 PTE 的 `mem.resp`：`mem_addr_update=1`、`find_pte=1`、`gpaddr=0` | 同左 | 同左 |
| 14010 | 高位检查拍：`gpaddr=0x10000000000000`（2^52）、`gvpn_gpf=1`、`guestFault=1`、`io.hptw.req_bits_gvpn=0x10000000000`（2^40） | **同左** | **同左** |
| 14011 | 响应拍 | `s_last_hptw_req=1`、`last_s2xlate=0`、**`gpaddr=0`、`gvpn_gpf=0`、`guestFault=0`**、`io.resp.valid=1`，`h_resp` = 上一次 identity 翻译 | `need_last_s2xlate=0`、`s_last_hptw_req=1`、**`gpaddr` 保持 2^52、`gvpn_gpf=1`、`guestFault=1`**、`io.resp.valid=1`，`h_resp.gpf=1` |
| 14013 | DTLB-load `io.ptw_resp_valid=1` + `entries.io_w_valid=1` refill，响应 tag=`0x10000`（vpn 0x80000>>3） | 同结构，但 `s2_gpf=0` | `s2_gpf=1` |
| 14017 | `io_requestor_1_resp_valid=1`、`excp_0_gpf_ld=1` | 无 | **gpf 交付 LSU** |
| 14018 | `need_gpa=1`（trap 报告要 GPA） | 无 | 有 |
| 14021 | 新的 PTW 请求 `vpn=0x80000`、`s2xlate=3`、**`l2Hit=1`** | 无 | 有（GPA refill 重走） |
| 14045/14046 | 首次 `gpaddr=2^52`、`gvpn_gpf=1`、`h_resp.gpf=1`，`io.resp.valid=1` | — | 同左 |
| 14049 | `resp_gpa_refill=1` | — | 有 |
| 14052 | `io_requestor_1_resp_valid=1`（GPA 补齐后再次交付） | — | 有 |

关键点：两版在 14010 都把 GPA 高位检查算对了（2^52），差异只在 14011
的响应拍——bug 版 `gpaddr` 回落导致 `gvpn_gpf/guestFault` 归零，
`h_resp` 退回上一次 G 翻译；修复版 `need_last_s2xlate=0` 让
`gpaddr` 稳定在 2^52，`h_resp` 取 `fake_h_resp`（gpf=1）。

波形窗口为 13940–14090。


分析完已删除 VCD（每个约 105 MB），本目录不保留波形文件。

## 结论

**`reproduced`**。bug 版（`26175c3f`，修复提交的父提交）上同一二进制
打印 `S1 0x00040000000000cf`（毒 PTE 自身）、`HSFLAG 0`、`BUG pr3624`：
VS 2MB 叶 PPN=2^40 使 GPA=2^52 越出 Sv39x4，本应报 guest page fault，
实际 load 却按 VS L1 页的 identity 翻译读到了毒 PTE。修复版
（`44f2941b`，含 `fa9d630e5`）打印 `H_TRAP 0x15`（sepc=0x4800000c、
stval=0x80000000）、`HSFLAG 1`、`PASS pr3624`。两版都 `HIT GOOD TRAP`，
2/2 可重复。波形直接证实机制：两版在 14010 都算出 `gpaddr=2^52`、
`gvpn_gpf=1`，但 bug 版 14011 响应拍 `gpaddr` 回落到 `mem_addr`、
`gvpn_gpf/guestFault` 归零，响应携带旧 `hptw_resp`；修复版用
`need_last_s2xlate` 保持 `gpaddr=2^52`，响应携带 `fake_h_resp`（gpf=1）。

## 备注

- **为什么必须 2MB 叶**：4KB 叶（level 0）的 all-stage 请求在 level 0
  走 `to_find_pte` → LLPTW 通路，不经过本条 last-s2xlate 单拍检查。
  `/tmp` 下的 4KB 变体（VS L0 @GPA 0x80202000，`L0[0]` 为毒叶）在
  bug 版上同样 `H_TRAP`/`PASS`，已丢弃。
- **为什么 load 的 VPN[1]=0**：gpf 响应在 DTLB refill 时与 stage-1 的
  level-1 超级页条目合并，fake s2 条目 tag=0；VPN[1]=sector tag 位
  [16:3]=0 时合并后 tag 仍为 vpn>>3，下一拍 replay 才能命中 gpf 条目。
  最初版本把 VS 代码放在 VA 0x88000000、load 用 VA 0x80200008
  （VPN[1]=1），修复版上 gpf 只可能通过单拍 `p_hit` bypass 交付，
  LSU 不在对应 requestor 上时响应被丢弃、条目永不命中，陷入 livelock；
  改成本程序后消失。
- **为什么 G 阶段要 identity 映射两个 VS 页表页**：bug 版丢 fault 后
  沿用“上一次 h_resp”（G 对 GPA 0x80201000 的 identity 翻译），load
  才会读到一个确定地址 —— 即毒 PTE 所在地址，S1 恰好等于毒 PTE。
- 日志里的 `HIT GOOD TRAP` 出现在 `[PERF ]Core 0: HIT GOOD TRAP at pc = …`
  一行，按行过滤 `[PERF` 时不要把该行一并滤掉。
- 周期号来自 `--dump-wave`（非 full）的时间戳；`--dump-wave-full` 的
  时间戳是 `2*cycle+104`，不要混用。
- 对照 emu 的 3 个额外提交（ftb/uftb、BPU、HPM 重构）都不改
  `PageTableWalker`/`TLB`/`L2TLB`，两版 `POISON_PTE`/`CODE_PTE`/
  `HGATP`/`VSATP` 与 trap 前所有打印完全一致，佐证对照洁净。
- 未使用 2024-07 的 July emu。
