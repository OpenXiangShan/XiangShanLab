# PR #4090 PTW full_gvpn 采样时机错误导致 GPF 漏报

> 复现步骤见 [`复现说明.md`](复现说明.md)。

## 修复提交

- 修复提交：`486397003554ca718ac306bfb6dac3dcfee4863c`
  （2024-12-26，Xu, Zefan，`fix(PTW): incorrect GPF due to timing mismatch (#4090)`，
  1 file changed, +28 −7）
- 缺陷提交：`0a84afd5dd089307b667fd1d24e3b3b50a5ad80b`
  （2024-12-26，cz4e，`area(VirtualLoadQueue): remove useless regs (#4061)`，即修复提交的父提交）

## 上游 PR

<https://github.com/OpenXiangShan/XiangShan/pull/4090>

## 清单条目

`desc_101_200.tsv` 序号 **197**：`#4090  0a84afd5  486397003`

## emu 文件

| 版本 | emu | 大小 | md5 |
|------|-----|------|-----|
| 缺陷（bug） | `emu-0a84afd5dd089307b667fd1d24e3b3b50a5ad80b` | 257,595,976 B | `469e54f0ca8ac32151873431b859ac05` |
| 修复（fix） | `emu-486397003554ca718ac306bfb6dac3dcfee4863c` | 257,568,304 B | `15923590144a8c2b5df8e0c5f1eb552c` |

## 类别

`mem/PTW`，两阶段翻译 allStage（VS 访存 + hgatp=Sv39x4）的 guest page fault
判定时序缺陷。架构上可观测：同一程序在修复前后应分别得到
load guest-page fault（scause=21）和“脏数据被读回”，二者都进入架构状态。

## 缺陷（来自 diff）

文件：`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`（`PTW` 类）。

```scala
// 改前（0a84afd5）
val full_gvpn = Reg(UInt(ptePPNLen.W))
...
when(mem.resp.fire && w_mem_resp === false.B) {     // fire 当拍，data 还没到
  ...
  pte_valid := true.B
  full_gvpn := pte.getPPN()                         // 采到的是"上一次"响应的 PTE
}
```

```scala
// 改后（486397003）
val update_full_gvpn_mem_resp = RegInit(false.B)
val full_gvpn_reg  = Reg(UInt(ptePPNLen.W))
val full_gvpn_wire = pte.getPPN()
val full_gvpn = Mux(update_full_gvpn_mem_resp, full_gvpn_wire, full_gvpn_reg)
...
when(mem.resp.fire && w_mem_resp === false.B) {
  ...
  update_full_gvpn_mem_resp := true.B               // 延后一拍再采样
}
when(update_full_gvpn_mem_resp) {
  update_full_gvpn_mem_resp := false.B
  full_gvpn_reg := pte.getPPN()
}
```

提交说明原文：*"mem.resp.fire is set in first cycle, but mem.resp.data comes in
second cycle … full_gvpn … retriev[es] the old value. This leads to an incorrect
GPF."*（同文件 `PtwMergeResp` 注释：data coming next cycle）。

`full_gvpn` 的两处用途：

1. `gvpn_gpf = !(hptw_pageFault||hptw_accessFault) && Mux(s2xlate && hgatp.mode===Sv39x4,
   full_gvpn(43, 29) =/= 0, …)` —— PPN bit29 即 GPA bit41，超出 Sv39x4 的 41 位 GPA
   空间时应报 guest page fault；
2. 最终数据页 G-stage 翻译的请求地址 `gpaddr`（由 HPTW 完成）。

改前在叶 PTE 响应当拍把 `full_gvpn` 更新为“上一级 PTE（表指针）的 PPN”，
该值高位恒为 0，于是越界 GPA 的 GPF 检查失效；而且该值此后在本笔走页中不再刷新。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：**allStage 走页**：`s2xlate=allStage` 且 `hgatp.mode=Sv39x4`。此时 PTW 逐级走 VS 页表，每一级 PTE 访问本身还要经 HPTW 做 G-stage 翻译，走完最后一级叶子后再用 `full_gvpn` 做最终数据页的 G-stage 翻译与 GPA 高位检查。
- **C2**：**叶子 PTE 的 PPN 高位非 0**：本程序用 2MB 叶子，其 PPN=0x2008_0000（bit29=1）， 使正确的 `full_gvpn(43,29) != 0` 成立。
- **C3**：HPTW 自身**没有** GPA 高位检查（`PageTableWalker.scala:894` `pageFault = pte.isGpf(level, mpbmte) || (!pte.isLeaf() && level===0)`）， 且 `io.hptw.req.bits.gvpn := get_pn(gpaddr)` 只取低 29 位，GPA bit41 被截掉， 于是错误路径能把越界 GPA 低 41 位继续翻译并成功返回，而不是再报 fault。

### 原始说明

1. **allStage 走页**：`s2xlate=allStage` 且 `hgatp.mode=Sv39x4`。此时 PTW 逐级走 VS
   页表，每一级 PTE 访问本身还要经 HPTW 做 G-stage 翻译，走完最后一级叶子后再用
   `full_gvpn` 做最终数据页的 G-stage 翻译与 GPA 高位检查。
2. **叶子 PTE 的 PPN 高位非 0**：本程序用 2MB 叶子，其 PPN=0x2008_0000（bit29=1），
   使正确的 `full_gvpn(43,29) != 0` 成立。
3. **上一级 PTE 的 PPN 高位为 0**：本程序 VS 根表 `root[1]` 为表指针，PPN=0x80002，
   改前采到的旧值恰好来自它，bit29=0，GPF 被漏掉。
4. HPTW 自身**没有** GPA 高位检查（`PageTableWalker.scala:894`
   `pageFault = pte.isGpf(level, mpbmte) || (!pte.isLeaf() && level===0)`），
   且 `io.hptw.req.bits.gvpn := get_pn(gpaddr)` 只取低 29 位，GPA bit41 被截掉，
   于是错误路径能把越界 GPA 低 41 位继续翻译并成功返回，而不是再报 fault。

## 测试程序

`pr4090_repro.S`（`_harness/common.inc`，M→HS→VS 两阶段翻译）：

- M 模式：PMP 放开、`medeleg = (1<<10)|(1<<12)|(1<<13)|(1<<15)|(1<<20)|(1<<21)`，
  `mstatus.MPP=S`，`mret` 进 HS；
- HS：`satp=0`，现场构造页表，`hgatp = (8<<60) | g_root PPN`（Sv39x4，`g_root`
  16KB 对齐、`g_l1` 依次放 `.pt`，由链接脚本定在 PA 0x8001_0000/0x8001_4000）：

  | 表项 | 内容 | 含义 |
  |------|------|------|
  | `g_root[2]` | → `g_l1` | G-stage GPA 0x8000_0000..0xBFFF_FFFF |
  | `g_l1[0]` | `0x204800DF` | 2MB 叶子，U=1 A=1，GPA 0x8000_0000..0x801F_FFFF → PA 0x8120_0000 |

- `vsatp = (8<<60) | 0x80001`（VS 根表 GPA 0x8000_1000 → PA 0x8120_1000）：

  | 表项 | 内容 | 含义 |
  |------|------|------|
  | `root[1]` | `0x20000801` | 表指针 → L1（GPA 0x8000_2000，PPN 0x80002） |
  | `l1[0]` | `0x200000CF` | 2MB 叶子，PPN 0x80000：VA 0x4000_0000.. → GPA 0x8000_0000.. |
  | `l1[1]` | `0x80200000CF` | 2MB 叶子，PPN 0x2008_0000：VA 0x4020_0000.. → GPA 0x200_8000_0000..（bit41） |

- `hstatus.SPV=1`、`sstatus.SPP=1/SIE=0`、`sfence.vma`+`hfence.gvma`，`sret` 到
  VS-S 的 `VA_CODE=0x4000_3000`（GPA 0x8000_3000 → PA 0x8120_3000，stub 在 HS 内
  逐字节拷入）；PA 0x8120_0100 预写哨兵 `D_BAD=0x600D_DEEF`；
- VS stub：`li t0, 0x40200100; ld a1, 0(t0); ecall`。
  - 走页：root[1] 指针 → l1[1] 叶子（PPN 0x2008_0000），数据 GPA=0x200_8000_0100；
  - **修复版**：叶子响应后一拍 `full_gvpn = 0x2008_0000`，bit29=1 → `gvpn_gpf=1`
    → 返回 `fake_h_resp(gpf)`，取数触发 load guest-page fault（HS scause=21），
    不访问内存；HS 判定 PASS。
  - **缺陷版**：同拍 `full_gvpn` 仍是上一级表指针 PPN 0x80002（bit29=0）→ 无 GPF；
    最终 G-stage 请求 `gvpn` 被截为低 29 位（GPA 0x8000_0000），命中 `g_l1[0]`
    2MB 叶子 → host PPN 0x81200，LoadUnit 加页内偏移 0x100 读出 PA 0x8120_0100
    的 `D_BAD`，随后 VS `ecall`（HS scause=10）；HS 校验 `a1==D_BAD` 判定 BUG。
- HS `ecall`（medeleg bit9=0）→ M `mcause=9` → 打印 `SCAUSE/RESULT` 并给出
  `PASS pr4090` / `BUG pr4090` / `ERROR pr4090`。

构建与运行见 `复现说明.md`。
（`riscv64-linux-gnu-gcc -nostdlib -nostartfiles -T _harness/link.ld … -march=rv64gcv`，
源码 `.option arch, +h`；`.text` 起于 0x8000_0000，`.pt` 定在 0x8001_0000，
bin 86,016 B 已核对；反汇编确认 `g_root=0x80010000`、`g_l1=0x80014000`、
`l1[1]` 常量 `0x80200000cf` 由 `addiw 0x401; slli 29; addi 0xcf` 生成、
`csrw hgatp/vsatp` 的 mode=8）。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `0a84afd5` | `IN_M`、`IN_HS`、`HGATP 0x8000000000080010`、`VSATP 0x8000000000080001`、`H_TRAP 0x000000000000000a`、`SCAUSE 0x000000000000000a`、`RESULT 0x0000000000000000`、`BUG pr4090 stale full_gvpn misses the guest page fault, the bad load reads low-GPA memory` | HIT GOOD TRAP，pc 0x8000047a，instrCnt=6,234，cycleCnt=23,189 |
| fix emu `48639700` | `H_TRAP 0x0000000000000015`、`SCAUSE 0x0000000000000015`、`RESULT 0x0000000000000001`、`PASS pr4090 allStage GPF check uses the fresh leaf PPN, high GPA bit 41 raises a guest page fault` | HIT GOOD TRAP，pc 0x8000047a，instrCnt=6,264，cycleCnt=23,540 |

bug 版 VS `ecall` 以 `scause=10` 回到 HS（`H_TRAP` 打印的正是 HS 侧 trap
记录），`RESULT=0` 表示 VS 读到的值与 `D_BAD` 不符——即没有按预期报
load guest-page fault（scause=21），而是经截断 GPA 读了内存；与 diff 的
“叶子响应同拍 `full_gvpn` 仍是上一级表指针 PPN”一致。

## 结论

**`reproduced`**（已复现）。

- 改前 `0a84afd5`：`H_TRAP/SCAUSE=0xa`、`RESULT=0`，叶子响应同拍
  `full_gvpn` 仍是上一级表指针 PPN，bit29=0，GPF 漏报，坏 load 经截断
  GPA 读回低地址数据，VS `ecall` 进 HS；
- 改后 `48639700`：`H_TRAP/SCAUSE=0x15`（load guest-page fault）、
  `RESULT=1`，叶子 PPN 的 bit41 生效，G-stage 检查报 GPF，坏 load 未
  读内存；
- 其余可观测字段（`HGATP`/`VSATP` 回读、结束 pc）两版相同。
