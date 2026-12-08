# #3795 CSR：取指 GPF 的 mtval2（htval）把 GPA 按 50 位符号扩展，丢掉了高位

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`dd980d61d112e35067e0af32f17938e2700612c5`
  （2024-11-20 19:19:27 +0800，Xu, Zefan，
  “fix(CSR): correct the width of PC pgaddr for inst fetch exception (#3795)”）
  10 个文件、+31/−20：`Parameters.scala`、`backend/GPAMem.scala`、
  `backend/fu/NewCSR/CSREvents/{CSREvent,TrapEntryHSEvent,TrapEntryMEvent}.scala`、
  `NewCSR/NewCSR.scala`、`frontend/IFU.scala`、
  `frontend/icache/{ICacheMainPipe,IPrefetch,WayLookup}.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3795
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-b6cec436d1c7a7fd699df8d17f990d05b2a03d96`
  （290,927,192 B，md5 `39bd0f14d35510b6621cc2025b9b4377`；修复提交的直接父提交）
- 已修复 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-dd980d61d112e35067e0af32f17938e2700612c5`
  （291,264,296 B，md5 `c6396dc08246c63c72ea118b0c9587e9`）
- 测试程序：`pr3795_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3795_repro.baseline.log`、`pr3795_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend/csr` + `frontend`（取指 GPF 的 gpaddr 位宽 / htval 生成）

## 缺陷（来自 diff）

取指阶段的 guest page fault 由前端记录“发生故障的取指地址的 GPA”，
经 `trapPcGPA` 送进 HS trap 入口，写 `htval = GPA >> 2`。修复前：

1. 该通路的宽度只有 `GPAddrBits`（50 位）：
   `CSREvent.scala:117` 的 `val trapPcGPA = Input(UInt(GPAddrBits.W))`，
   前端 `IFU.mmio_resend_gpaddr`、`ICacheMainPipeResp.gpaddr`、
   `WayLookupGPFEntry.gpaddr` 也都是 `GPAddrBits`；
2. `TrapEntryHSEvent.scala:51` 把它当成有符号数扩展到 64 位：

```scala
private val trapPCGPA = SignExt(in.trapPcGPA, XLEN)
```

于是只要 GPA 的 bit 49 为 1（合法的 50 位 GPA），符号扩展就会把
`0x0002_xxxx_xxxx_xxxx` 变成 `0xFFFE_xxxx_xxxx_xxxx`，`GPA >> 2`
写进 htval 后高位全错。

修复 `dd980d61` 引入 `PAddrBitsMax = 56`（`Parameters.scala`），
把 `GPAMemEntry.gpaddr`（`XLEN`→56）、`TrapEntryEventInput.trapPcGPA`
（50→56）、`NewCSR.fromRob.pcGPA`、以及前端 IFU/ICacheMainPipe/
IPrefetch/WayLookup 的取指 gpaddr 全部加宽，并去掉 `SignExt`：

```scala
private val trapPCGPA = in.trapPcGPA
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：M→HS→VS：`hgatp = Sv39x4`（根表在 PA `0x8001_0000`， `g_root[2]` 为 1 GB 恒等 G 级叶子，PPN 0x80000，U/A/D 置位）， `vsatp = Sv39`（根表在 GPA/PA `0x8001_4000`）；
- **C2**：VS 根表第 1 项就是 **1 GB 大页叶子**，PPN = 0x20_0000_0000（bit 37）， V/R/W/X/A/D 全置位；
- **C3**：`sepc = 0x4000_2000`（vpn[2]=1，页内偏移 0x2000）。此时 stage-1 得到的 GPA = `(PPN<<12) | VA[29:0]` = 2^49 + 0x2000 = `0x0002_0000_0000_2000`，bit 49 = 1；
- **C4**：Sv39x4 的 GPA 只有 41 位，该地址越界 → 取指 guest page fault （`scause = 20`），htval 应写入 `GPA >> 2`：
- **C5**：fix：`0x0000_8000_0000_0800`
- **C6**：bug：`SignExt(50 位 0x0002_0000_0000_2000) >> 2` = `0xFFFE_0000_0000_2000 >> 2` = `0x3FFF_8000_0000_0800`

### 原始说明

1. M→HS→VS：`hgatp = Sv39x4`（根表在 PA `0x8001_0000`，
   `g_root[2]` 为 1 GB 恒等 G 级叶子，PPN 0x80000，U/A/D 置位），
   `vsatp = Sv39`（根表在 GPA/PA `0x8001_4000`）；
2. VS 根表第 1 项就是 **1 GB 大页叶子**，PPN = 0x20_0000_0000（bit 37），
   V/R/W/X/A/D 全置位；
3. `sepc = 0x4000_2000`（vpn[2]=1，页内偏移 0x2000）。此时 stage-1
   得到的 GPA = `(PPN<<12) | VA[29:0]` = 2^49 + 0x2000 =
   `0x0002_0000_0000_2000`，bit 49 = 1；
4. Sv39x4 的 GPA 只有 41 位，该地址越界 → 取指 guest page fault
   （`scause = 20`），htval 应写入 `GPA >> 2`：
   - fix：`0x0000_8000_0000_0800`
   - bug：`SignExt(50 位 0x0002_0000_0000_2000) >> 2`
     = `0xFFFE_0000_0000_2000 >> 2` = `0x3FFF_8000_0000_0800`

> 为什么用“VS 根表 1 GB 叶子”而不是多层 4 KB 页表：先前的 4 KB 叶子
> 版本（多层 VS 页表）在 bug/fix 两版都返回同一个中间页表 GPA
> `0x2000_5400_0`（对应 VS 1 级表地址被旧 sector-GVPN 通路 <<4 后
> 越界），故障在走到叶子之前就发生了，无法触及 bit 49。单级大页让
> 第一次故障就是最终 GPA 越界，才区分出 SignExt。

## 测试程序

`pr3795_repro.S`：

| 步骤 | 内容 |
|------|------|
| 1 | M 模式：`mtvec=m_trap`、PMP 全开、`medeleg` 委托 IGpf（bit 20）到 HS |
| 2 | 置 `MPP=S`，`mret` 进 HS |
| 3 | HS：`stvec=hs_trap`、`satp=0`、`hgatp=Sv39x4` 指向 `g_root`、`vsatp=Sv39` 指向 `0x80014_000`，fence + `sfence.vma`/`hfence.gvma` |
| 4 | 置 `hstatus.SPV=1`、`sstatus.SPP=1`、`sepc=0x4000_2000`，`sret` 进 VS |
| 5 | VS 取指立即触发 IGpf → HS handler 打印 `SCAUSE/SEPC/STVAL/HTVAL`，`ecall` 回 M |
| 6 | M handler 校验 `scause==20` 后按 htval 出 PASS/BUG/ERROR |

页表布局（`.pt` 段）：

```asm
g_root[2] = 0x200000DF     # 1GB 恒等 G 叶（U=1 是必需的：PteBundle.isGpf
                           #  在 !perm.u 时判 gpf）
vs_root[1] = 0x8000000000CF # 1GB VS 叶, PPN = 0x2000000000 (bit37), V R W X A D
```

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `b6cec436` | `SCAUSE 0x14`、`SEPC 0x40002000`、`STVAL 0x40002000`、`HTVAL 0x3fff800000000800`、`BUG pr3795 fetch-GPF htval sign-extended from GPAddrBits=50, bit49 treated as sign` | HIT GOOD TRAP，pc `0x8000036a`，instrCnt 1,702，cycleCnt 18,925，Host 15,909 ms |
| fix emu `dd980d61` | `SCAUSE 0x14`、`SEPC 0x40002000`、`STVAL 0x40002000`、`HTVAL 0x0000800000000800`、`PASS pr3795 fetch-GPF htval = zero-extended full GPA >> 2 (bit49 not a sign bit)` | HIT GOOD TRAP，pc `0x8000036a`，instrCnt 1,682，cycleCnt 18,797，Host 14,840 ms |

两版 `scause/sepc/stval` 完全一致（同一个 IGpf、同一个故障 VA），
唯一差异就是 htval 的高位：bug 版 `0x3FFF_8000_0000_0800` 正是对
`0x0002_0000_0000_2000` 做 50 位符号扩展再右移 2 位的结果，修复版为
正确的零扩展值 `0x0000_8000_0000_0800`。

## 预期输出

- bug 版：`BUG pr3795 fetch-GPF htval sign-extended from GPAddrBits=50, bit49 treated as sign`
- fix 版：`PASS pr3795 fetch-GPF htval = zero-extended full GPA >> 2 (bit49 not a sign bit)`
- 其它：`ERROR pr3795 setup/translation produced an unexpected htval`

## 结论

`reproduced`：bug 版 htval = `0x3FFF800000000800`，fix 版
htval = `0x0000800000000800`，与 diff 中去掉 `SignExt(in.trapPcGPA, XLEN)`
（以及把取指 gpaddr 通路加宽到 `PAddrBitsMax`）的修复一一对应。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-b6cec436d1c7a7fd699df8d17f990d05b2a03d96` | `ABORT` | `  htval different at pc = 0x008000011c, right= 0x0000800000000800, wrong = 0x3fff800000000800` |
| 对照版 `emu-dd980d61d112e35067e0af32f17938e2700612c5` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000036a` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3795_repro.baseline.difftest.log`，对照版见
`log/pr3795_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
