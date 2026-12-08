# #3428 PTW/RVH: 未对齐的超级页叶 PTE 不报 page fault / guest-page fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`57ff69b1260bf9c3829842dee11fc9de2f44d5c5`（2024-08-27 10:28:54，
  “PTW, RVH: fix the bug about unaligned check in isPf and isAf (#3428)”；
  提交说明写的是 isPf/isAf，实际 diff 改的是 isPf/isGpf）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3428
- 改动：1 个文件，+2/−2，`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
  - `PteBundle.isPf(level)`：`.otherwise{ unaligned(level) }` → `{ pf := unaligned(level) }`
  - `PteBundle.isGpf(level)`：`.otherwise{ unaligned(level) }` → `{ gpf := unaligned(level) }`
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-0b1b8ed1f4f2c0a8aae55b56e03455c2a80b9d16`
  （RTL `0b1b8ed1`，manifest 序号 28；它是修复提交的**直接父提交**，
  `git log -1 --format=%P 57ff69b1` = `0b1b8ed1`）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-16b5cf134f0d124427d40aa6a0e176ec1d31d305`
  （RTL `16b5cf13`，2024-08-27 22:51，“sbuffer: fix difftest uninitialized bug
  (#3429)”；它是修复提交的**直接子提交**：`git log -1 --format=%P 16b5cf13`
  = `57ff69b1`，两者之间只有这一个与 MMU 无关的 sbuffer/difftest 提交）
- 测试程序：`pr3428_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3428_repro.baseline.log`（改前）、`pr3428_repro.fixed.log`（改后；
  日志保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`mmu` / `ptw`（Sv39 stage-1 页错误 + Sv39x4 G-stage 客户页错误）

## 缺陷（来自 diff）

```scala
// MMUBundle.scala（0b1b8ed1）PteBundle
def unaligned(level: UInt) = {
  isLeaf() &&
    !(level === 0.U ||
      level === 1.U && ppn(vpnnLen-1,   0) === 0.U ||
      level === 2.U && ppn(vpnnLen*2-1, 0) === 0.U ||
      level === 3.U && ppn(vpnnLen*3-1, 0) === 0.U)
}

def isPf(level: UInt) = {
  val pf = WireInit(false.B)
  when (isNext()) {
    pf := (perm.u || perm.a || perm.d )
  }.elsewhen (!perm.v || (!perm.r && perm.w)) {
    pf := true.B
  }.otherwise{
    unaligned(level)          // ← 这个表达式的值被丢弃，pf 仍为 false
  }
  pf
}

def isGpf(level: UInt) = { ... 同理，.otherwise{ unaligned(level) } 丢弃返回值 }
```

`unaligned(level)` 的语义是：如果这是一张叶 PTE，且本层不应使用的 PPN 低位非 0
（level-1 要求 `PPN[8:0]=0`、level-2 要求 `PPN[17:0]=0`、level-3 要求
`PPN[26:0]=0`），则返回 true。RISC-V 规定这种“未对齐的超级页”必须报页错误
（stage-1 为 page fault，stage-2 为 guest-page fault），而不是忽略这些位继续访问。

改前的 `.otherwise{ unaligned(level) }` 只是把 Bool 表达式求值后丢掉，`pf`/`gpf`
保持 `WireInit(false.B)`。于是走到这个分支的 PTE（即 `isLeaf()` 为真、权限检查
全部通过的**合法叶**）即使 PPN 低位非 0，也被当成正常叶返回。PTW 里
`find_pte = isLeaf() || ppn_af || pageFault`（`PageTableWalker.scala:144`、
`HPTW` 在 `:880`）随即把这个 PTE 当作最终映射；`PtwEntry.genPPN`
（`MMUBundle.scala:768`）在拼物理页号时又以 VPN 覆盖了 PPN 的低位：

```scala
1.U -> Cat(ppn(ppn.getWidth-1, vpnnLen), vpn(vpnnLen-1, 0))   // level-1 超级页
```

也就是把 `PPN[8:0]` 直接丢掉、用 VA 的对应位顶上，访问落在**对齐后的 PA** 上，
不产生任何异常。改后两处都写成 `pf := unaligned(level)` / `gpf := ...`，判据
才真正生效。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：VS 模式，启用 stage-1 + G-stage 两阶段翻译
- **C2**：触发 A：stage-1 level-1 叶 PTE 的 PPN 未对齐（`PPN[8:0]=1`），flags 合法
- **C3**：触发 B：G-stage level-1 叶 PTE 的 PPN 未对齐（`PPN[8:0]=1`），flags 合法
- **C4**：对应 VA 命中上述未对齐超级页，并比较改前/改后的 `mcause`（13 或 21）

对齐超级页 `0x80600000`、`0x80C00000` 是对照组，不参与触发。

### 原始说明

需要两阶段翻译（H 扩展），因此程序走 `_harness/mmu.inc` 的 M→HS→VS 流程，
在 VS 模式执行访问：

- **触发 A（stage-1 `isPf`）**：Sv39 stage-1 的 level-1 叶 PTE，`V=R=W=X=A=D=1`
  （flags `0xCF`），PPN 写成 `0x80401`（`PPN[8:0] = 1`，未对齐），VA `0x80400000`。
  改前：翻译成功，load 从对齐后的 PA `0x80400000` 读回数据；
  改后：`isPf(level=1)` 为真，load page fault（cause 13 = `0x0d`），`mtval = VA`。
- **触发 B（stage-2 `isGpf`）**：G-stage（Sv39x4）的 level-1 叶 PTE，flags `0xDF`
  （`U=1` 是 G-stage 叶的要求），PPN 写成 `0x80801`（`PPN[8:0] = 1`，未对齐），
  GPA `0x80800000`（stage-1 把 VA `0x80800000` 正常映射到同一个 GPA）。
  改前：翻译成功，load 从 PA `0x80800000` 读回数据；
  改后：`isGpf(level=1)` 为真，load guest-page fault（cause 21 = `0x15`），
  `mtval = VA 0x80800000`，`mtval2 = GPA>>2 = 0x20200000`。
- **对照 A/B**：`0x80600000`（stage-1 叶 PPN=0x80600）与 `0x80C00000`
  （stage-1 叶 PPN=0x80C00，G-stage 叶也是 0x80C00）在两级上都是对齐的超级页叶，
  两版都必须正常完成。

`isPf` 的 `.otherwise` 分支只有在 `isLeaf()`（`(r||x||w) && v`）、权限检查都通过时
才会到达，所以 PTE flags 取 `0xCF`/`0xDF`（`V=R=W=X=A=D=1`）既满足分支条件，
又避免 A/D 置位路径和 `isNext()`（非叶）分支的干扰：两版的唯一分叉就是
`unaligned(level)` 这一项。

## 测试程序

`pr3428_repro.S`（M 模式启动；PMP 打开；`mmu_setup` 清 medeleg/mideleg、satp=Bare、
`hgatp = Sv39x4 | PPN(0x80014)`、`vsatp = Sv39 | PPN(0x80010)`；随后
`mmu_enter_vs` 走 M→HS→VS）。四个 slot 都在 VS 代码页（PA=GPA=VA=0x80013000）
里执行 `ld; sd(结果); ecall`，trap 全部回 M，M 的 handler 记录
`(mcause, mepc, mtval, mtval2)` 后从 `vs_entry_tab` 取下一个 VS 入口：

| slot | 模式/路径 | 地址 | 说明 | 改前期望 | 改后期望 |
|------|-----------|------|------|----------|----------|
| 0 | VS，stage-1 未对齐叶 | VA 0x80400000 | `vs_l1[2]=PPN 0x80401`（未对齐）| 正常完成，读到 MAG_A | cause 0x0d，mtval=0x80400000 |
| 1 | VS，stage-1 对齐叶 | VA 0x80600000 | `vs_l1[3]=PPN 0x80600`（对照）| 正常完成，读到 MAG_AC | 同左 |
| 2 | VS，G-stage 未对齐叶 | VA 0x80800000 → GPA 0x80800000 | `g_l1[4]=PPN 0x80801`（未对齐）| 正常完成，读到 MAG_B | cause 0x15，mtval=0x80800000，mtval2=0x20200000 |
| 3 | VS，G-stage 对齐叶 | VA 0x80C00000 | `g_l1[6]=PPN 0x80C00`（对照）| 正常完成，读到 MAG_BC | 同左 |

M 模式在进 VS 之前先往“改前错误翻译会落到的 PA”（0x80400000 / 0x80600000 /
0x80800000 / 0x80C00000）写入四个不同的 MAGIC 值，所以改前 load 成功时结果页里
会出现哪个 MAGIC，就直接说明落在哪个 PA 上。结果页 `VALBASE = 0x8001F000`，
每个 slot 写自己的 8 字节；load 触发页错误时控制权直接进 M，对应结果保持 0。
`report` 逐 slot 打印四个 CSR 和结果值，并按“slot0 cause=0x0d 且 mtval=VA_A；
slot2 cause=0x15 且 mtval=VA_B；slot1/slot3 cause=0x0a 且结果等于各自 MAGIC”
判 `PASS pr3428`，否则 `BUG pr3428`。

页表布局（`.pt` 段由 `link.ld` 固定在 0x80010000 起，实际地址见 `nm`）：

- stage-1 Sv39：`vs_root` 0x80010000（`[2]` 指向 vs_l1）、`vs_l1` 0x80011000
  （`[0]→vs_l0`，`[2]` 未对齐叶 0x80401，`[3]` 0x80600，`[4]` 0x80800，
  `[6]` 0x80C00）、`vs_l0` 0x80012000（VA 0x80000000–0x801FFFFF 全部 identity
  4K 叶，覆盖 VS 代码页、结果页和 stage-1 页表自身）；
- G-stage Sv39x4：`g_root` 0x80014000（**16 KiB**，2048 项）、
  `g_l1` 0x80018000（`[0]→g_l0`，`[2]` 0x80400，`[3]` 0x80600，
  `[4]` 未对齐叶 0x80801，`[6]` 0x80C00）、`g_l0` 0x80019000
  （只给基础设施页做 identity：GPA 0x80010xxx–0x80013xxx 与 0x8001F000）。
- 两阶段翻译下 stage-1 页表的每一次 PTE 取指都是 **GPA**，必须自己再被 G-stage
  映射，所以 `vs_root/vs_l1/vs_l0/vs code page/结果页` 在 G-stage 里都要有
  identity 叶；只映射这 5 个 4 KiB 页，其他 GPA 保持 0，避免误伤。

## 复现结果

| 项目 | 改前 (0b1b8ed1) | 改后 (16b5cf13) |
|------|-----------------|-----------------|
| slot0  stage-1 未对齐（VA 0x80400000）| cause=0x0a，val=0x1111222233334444（MAG_A） | **cause=0x0d，mepc=0x80013006，mtval=0x80400000，val=0** |
| slot1  stage-1 对照（VA 0x80600000）| cause=0x0a，val=0x5555666677778888（MAG_AC） | cause=0x0a，val=0x5555666677778888 |
| slot2  G-stage 未对齐（VA 0x80800000）| cause=0x0a，val=0xaaaabbbbccccdddd（MAG_B） | **cause=0x15，mepc=0x8001303c，mtval=0x80800000，mtval2=0x20200000，val=0** |
| slot3  G-stage 对照（VA 0x80C00000）| cause=0x0a，val=0x9999888877776666（MAG_BC） | cause=0x0a，val=0x9999888877776666 |
| 程序判定 | `BUG pr3428` | `PASS pr3428` |
| 结束状态 | HIT GOOD TRAP @ 0x8000043e | HIT GOOD TRAP @ 0x8000043e |
| instrCnt / cycleCnt / IPC | 4,367 / 31,353 / 0.139285 | 4,384 / 31,304 / 0.140046 |
| 重复 3 次 | 3/3 完全相同 | 3/3 完全相同 |

改前四个 slot 都打印 `cause=0x0a`（environment call from VS），说明两次
“未对齐”load 都正常完成并把 MAGIC 读进了结果页：slot0 读到的是
PA 0x80400000 上的 MAG_A（即 `genPPN` 把 `PPN[8:0]=1` 丢掉后落在对齐地址），
slot2 读到的是 PA 0x80800000 上的 MAG_B。改后同一个 bin：slot0/slot2 分别变成
`0x0d`（load page fault）和 `0x15`（load guest-page fault），`mtval`/`mtval2`
与规范一致；两个对照 slot 不受影响，指令数比改前多 17 条（两次额外的 trap
入口/恢复），周期数少 49（trap 之后没有再执行后面的 `sd` 和 `ecall`）。

## 波形证据

窗口：两版都是 emu 周期 8600–10400（`--dump-wave -b 8600 -e 10400`）。信号在
`TOP.SimTop.l_soc.core_with_l2.core`：

```
memBlock.ptw.ptw.ptw.pageFault            （stage-1 走者，PageTableWalker.scala:133）
memBlock.ptw.ptw.ptw.io_mem_resp_bits     （读回的 PTE）
memBlock.ptw.ptw.ptw.find_pte
memBlock.ptw.ptw.hptw.pageFault           （G-stage 走者, PageTableWalker.scala:876）
memBlock.ptw.ptw.hptw.gpaddr
memBlock.ptw.ptw.hptw.io_mem_resp_bits
memBlock.ptw.ptw.hptw.io_resp_bits_resp_gpf
memBlock.dtlb_ld_tlb_ld.io_ptw_resp_valid
memBlock.dtlb_ld_tlb_ld.io_ptw_resp_bits_s1_pf
memBlock.dtlb_ld_tlb_ld.io_ptw_resp_bits_s2_gpf
```

（VCD 里大量信号共享同一个 identifier code，按 id 取值即可；上表的信号都已按
层次路径核对过。）

```
事件                                     改前 0b1b8ed1                 改后 16b5cf13
stage-1 读 VA 0x80400000 的 L1 PTE       @9356 PTE=0x201004cf，         @9356 PTE=0x201004cf，
                                          pageFault 保持 0（无变化）     pageFault=1（同拍 find_pte=1）
DTLB LD 收到该次 walk 的 resp            @9378 valid，s1_pf=0           @9359 valid，s1_pf=1
G-stage 读 GPA 0x80800000 的 L1 PTE      @9983 PTE=0x202004df，         @9880 PTE=0x202004df，
                                          hptw.pageFault 保持 0          hptw.pageFault=1，
                                                                         io_resp_bits_resp_gpf=1
DTLB LD 收到该次 walk 的 resp            @9986 valid，s2_gpf=0           @9883 valid，s2_gpf=1
对照 A（0x80600000）                     @9698 0x201800cf pf=0；        @9595 0x201800cf pf=0；
                                          @9717 0x201800df gpf=0；       @9614 0x201800df gpf=0；
                                          @9720 resp 无标志              @9617 resp 无标志
对照 B（0x80C00000）                     @10223 0x203000cf pf=0；       @10143 0x203000cf pf=0；
                                          @10242 0x203000df gpf=0；      @10162 0x203000df gpf=0；
                                          @10245 resp 无标志             @10165 resp 无标志
```

- 两版在 @9356 从同一个 PTE 地址读回同一个值 `0x201004cf`（`PPN=0x80401`，
  level-1 叶，flags 0xCF）：改前 `ptw.pageFault` 没有任何变化（恒 0），改后
  同一拍置 1、`find_pte` 同时置 1（walk 在该叶上终止并报 pf），两拍后（9359）
  DTLB 的 `io_ptw_resp_bits_s1_pf` 才被拉高——这正是从“判据丢弃”到
  “架构可见的 load page fault”的完整链路。
- G-stage 同理：@9880 读回 `0x202004df`（`PPN=0x80801`）时改后
  `hptw.pageFault=1` 且 `io_resp_bits_resp_gpf=1`，9883 链路到 DTLB 的
  `s2_gpf`；改前在 @9983 读回同一个值，`hptw.pageFault` 仍是 0。
- 两个对照上两组信号在两版都恒 0，证明分叉点只在“PPN 低位是否非 0”这条判据。
- 两版的 walk 时序在第一次 trap 之后会整体错开（改后 slot0 先陷入、少执行两条
  指令），所以上表对照的是**PTE 值和信号极性**，不是相同的绝对周期。
- 走者起步时 `pageFault` 会短暂为 1（如 @9028、@9600），那是 `pte` 寄存器还
  停在上一次 walk 的旧值、新 PTE 尚未返回造成的暂态；判读点在
  `io_mem_resp_bits` 更新的那一拍。
- 改后窗口里 @9404 还会看到 HPTW 去翻译 GPA 0x8001F000：那是 slot0 后面那条
  `sd` 的**推测**翻译，随后被 trap flush 掉，结果页仍为 0（日志 val=0），
  不是架构行为。VCD 已按要求删除。

## 结论

`reproduced`。缺陷真实存在：改前 `isPf`/`isGpf` 把 `unaligned(level)` 的返回值
丢掉，未对齐的超级页叶被当成合法映射，`genPPN` 再丢掉 PPN 低位、按对齐地址
完成访问——同一 bin 在改前四个 slot 全部 `cause=0x0a` 并读回 MAGIC
（`BUG pr3428`）；修复版在 stage-1 未对齐叶上报 load page fault（`0x0d`，
mtval=0x80400000）、在 G-stage 未对齐叶上报 load guest-page fault（`0x15`，
mtval=0x80800000，mtval2=0x20200000），两个对齐对照不受影响（`PASS pr3428`）。
两版都 HIT GOOD TRAP，各自重复 3 次完全一致；波形在同一 PTE 值上确认分叉点就是
`ptw.pageFault` / `hptw.pageFault` 及其到 DTLB `s1_pf` / `s2_gpf` 的传播。

## 备注（测试设计上的诚实说明）

- **emu 选择**：bug 版本恰好是修复提交的直接父提交（`0b1b8ed1`），修复版本是
  直接子提交（`16b5cf13`），两者之间只有 #3429（sbuffer difftest 未初始化），
  不碰 MMU，因此这一对是本任务里隔离度最好的一类。未使用 2024-07 的 July emu。
- **为什么要 VS 模式**：`isGpf` 只在 G-stage 走者（HPTW）里被调用，没有
  `hgatp` 就根本到不了这条路径；`isPf` 虽然 S 模式也能测，但把两半放在同一个
  两阶段环境里，页表和 trap 记录可以共用一套，也顺带证明了 stage-1 的 pf 优先
  于后面可能发生的 G-stage 检查（slot0 改后只报 `0x0d`，不报 `0x15`）。
- **为什么 PTE 取 0xCF / 0xDF**：`isPf` 的 `.otherwise` 要求 `(r||x||w) && v`
  且权限检查通过；flags 0xCF = `V|R|W|X|A|D`（stage-1 叶），0xDF 再加 `U`
  （G-stage 叶要求 `U=1`，否则会先被 `.elsewhen(!perm.u)` 判成 gpf，测不到
  `unaligned`）。A/D 都预置为 1，避免把 A/D 更新逻辑卷进来。
- **为什么 g_root 用 0x80014000 而不是 0x80018000**：Sv39x4 的根是 2048 项
  （16 KiB），`g_root` 前的 `.balign 16384` 把根放在 0x80014000，所以程序里
  `hgatp` 的 PPN 写 0x80014、`g_l1` 在 0x80018000、`g_l0` 在 0x80019000；
  这些地址与 `nm pr3428_repro.elf` 的输出一致。G-stage 视角下
  `0x80000000–0xBFFFFFFF` 落在根索引 2。
- **改前 slot 的 mepc 是 `ecall`**（0x80013016/0x80013032/0x8001304e/
  0x8001306a），改后 slot0/slot2 的 mepc 停在各自 `ld`（0x80013006/
  0x8001303c），说明改前 load 确实执行完、后面的 `sd`/`ecall` 也执行了。
- **mtval2 的语义**：guest-page fault 的 `mtval2` 是发生错误的 GPA 右移 2 位
  （`0x80800000 >> 2 = 0x20200000`），这是 RISC-V H 扩展的规定，不是程序自算。
- **本程序不覆盖 `isAf`**：#3428 的提交说明里写了 isAf，但该提交的 diff 只有
  isPf/isGpf 两行；`isAf`（PPN[43:36]≠0）属于 #3424 的范畴，已在相邻目录
  `pr3424-pma-mmu-pa48` 单独覆盖。
- **复跑方法**：见 `复现说明.md`。
