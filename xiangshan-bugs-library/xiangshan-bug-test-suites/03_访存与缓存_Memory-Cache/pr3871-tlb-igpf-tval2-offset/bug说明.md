# #3871 TLB: iTLB 的 `fullva` 恒为 0，指令 guest-page fault 的 GPA 丢掉页内偏移（mtval2/htval 错）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`e3e0af7def8dee48c58d3c60b7d77fccdf848315`
  （2024-11-14 15:02:29 +0800，Xu, Zefan，
  “fix(TLB): incorrect tval2 info when IGPF occurs (#3871)”）
  1 个文件、+2/−1：`src/main/scala/xiangshan/cache/mmu/TLB.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3871
- 清单条目（`build/index_101_200.tsv` 序号 159，`build/desc_101_200.tsv` 第 60 行）：
  “iTLB instruction guest page fault (A) ∧ crossPageVaddr uses req_out.fullva
  (=0 in iTLB) (B) ⇒ htval/mtval2 written with wrong GPA; temporal relation
  not specified”
- Bug 版本 emu：`emu-469db5707440242fa9ec1f06fb137d0f6cd926f3`
  （290,751,024 B，md5 `488506c61659eb1f7e1cd56fc32db2b0`；修复提交的直接父提交）
- 修复版本 emu：`emu-e3e0af7def8dee48c58d3c60b7d77fccdf848315`
  （290,878,208 B，md5 `162a6e1649735840fb4a6ca7a4427f1c`）
- 测试程序：`pr3871_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3871_repro.baseline.log`、`pr3871_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mmu` / `tlb`（iTLB IGPF 的 `gpaddr`/`mtval2`）

## 缺陷（来自 diff）

两阶段翻译在生成 GPF 的 GPA 时用 `crossPageVaddr` 的低 12 位做页内偏移。
这段逻辑是为**数据** TLB 的跨页非对齐访问写的（`fullva` = 原始未对齐地址）：

```scala
// 改前 469db570，TLB.scala:271-282
// We use `fullva` here when `isLeaf`, in order to cope with the situation of
// an unaligned load/store cross page
val crossPageVaddr = Mux(req_out(i).fullva(12) =/= vaddr(12), vaddr, req_out(i).fullva)
val gpaddr_offset  = Mux(isLeaf(d), get_off(crossPageVaddr),
                         Cat(getVpnn(get_pn(crossPageVaddr), vpn_idx), 0.U(...)))
val gpaddr         = Cat(gvpn(d), gpaddr_offset)
...
resp(i).bits.gpaddr(d) := Mux(r_s2xlate(d) === onlyStage2, crossPageVaddr, gpaddr)
```

但前端从不给 iTLB 的 `fullva` 赋值：

```
// IFU.scala:776-777（改前/改后都一样）
io.iTLBInter.req.bits.fullva      := 0.U
io.iTLBInter.req.bits.checkfullva := false.B
```

于是 iTLB 的 `fullva` 恒为 0。当取指地址的 `VA[12] = 0` 时，
`fullva(12) = vaddr(12) = 0`，Mux 选中 `fullva = 0`，`get_off(0) = 0`，
**页内偏移被清零**：

- 改前：`gpaddr = gvpn || 0`
- 改后（`e3e0af7d`）：
  ```scala
  val crossPageVaddr = Mux(isitlb || req_out(i).fullva(12) =/= vaddr(12),
                           vaddr, req_out(i).fullva)
  ```
  iTLB 一律用 `vaddr`，偏移正确；改后的注释也写明
  “the fullva of iTLB is not used and always zero. crossPageVaddr should
  never use fullva in iTLB.”

`mtval2` 的填充路径（改前/改后相同）：`TrapEntryMEvent.scala:124`
`out.mtval2.bits.ALL := Mux(isDTExcp, precause, tval2 >> 2)`，即
`mtval2 = gpaddr >> 2`；HT 侧 `htval` 同理。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：两阶段翻译（`vsatp` + `hgatp`），且取指地址 `VA[12] = 0`、页内偏移非 0；
- **C2**：stage-1 命中（或命中大页），stage-2 对得到的 GPA 产生 guest-page fault；
- **C3**：故障以 `EX_IGPF`（cause 20）交付到 M 模式（测试里 `medeleg = 0`）。

### 原始说明

1. 两阶段翻译（`vsatp` + `hgatp`），且取指地址 `VA[12] = 0`、页内偏移非 0；
2. stage-1 命中（或命中大页），stage-2 对得到的 GPA 产生 guest-page fault；
3. 故障以 `EX_IGPF`（cause 20）交付到 M 模式（测试里 `medeleg = 0`）。

测试选 `VA = 0x40000008`：`VA[12] = 0`、页内偏移 `0x008`。stage-1 把它映射到
GPA `0x50000008`；stage-2 根表对应项无效 → IGPF。两版 RTL 的 GPA 理论值：

| 版本 | GPA | `mtval2 = GPA >> 2` |
|------|-----|----------------------|
| 改前 469db570 | `0x50000000`（偏移丢失） | `0x14000000` |
| 改后 e3e0af7d | `0x50000008` | `0x14000002` |

两版的 `mcause = 20`、`mepc = mtval = 0x40000008` 相同，只有 `mtval2` 不同。

## 测试程序

`pr3871_repro.S`，M→VS 两阶段翻译（使用 `_harness/mmu.inc` 的
`mmu_setup`/`mmu_enter_vs`），单个 trap 交付到 M 模式（`medeleg = 0`）。
页表（静态放在 `.pt`，基址 `0x80010000`）：

| 页表 | 物理地址 | 内容 |
|------|----------|------|
| `vs_root`（vsatp Sv39 根） | `0x80010000` | `[1]` → `vs_l1_trig`；`[2]` → `vs_l1_code` |
| `vs_l1_trig` | `0x80011000` | `[0]` = 2 MiB 叶，PPN `0x50000`，VA `0x40000000` → GPA `0x50000000`，`V|R|X|A` |
| `vs_l1_code` | `0x80012000` | `[0]` → `vs_l0_code` |
| `vs_l0_code` | `0x80013000` | 512 个 4 KiB identity 叶，`0x80000000..0x801FFFFF` |
| `g_root`（hgatp Sv39x4 根，16 KiB） | `0x80014000` | `[0]`、`[1]` 无效；`[2]` = 1 GiB identity 叶 `0x80000000`，`V|R|W|X|U|A|D`（G-stage 叶必须带 U=1） |

`mmu_setup(hgatp_ppn=0x80014, vsatp_ppn=0x80010)` 另设 PMP 全开、
`medeleg = mideleg = 0`、`hgatp = Sv39x4`、`vsatp = Sv39`；`mmu_enter_vs`
走 M→HS→VS（`hstatus.SPV = 1`）。

VS 段代码（`0x80000080`）：

```
80000080: 400002b7  lui  t0,0x40000
80000084: 22a1      addiw t0,t0,8     # t0 = 0x40000008
80000086: 8282      jr   t0
```

跳转后的第一次取指 VA `0x40000008` 走 `vs_l1_trig` 的 2 MiB 叶 →
GPA `0x50000008` → `g_root[1]` 无效 → IGPF。M 模式 trap handler
（`0x800000c0`）依次检查 `mcause == 20`、`mepc == mtval == 0x40000008`，
再读 `mtval2`（CSR `0x34b`）：

- `mtval2 == 0x14000002` → `PASS pr3871 …`
- `mtval2 == 0x14000000` → `BUG pr3871 …`
- 其它 → `UNEXPECTED` + 四个寄存器值

构建与运行见 `复现说明.md`。`pr3871_repro.bin`
98,304 B（`0x80000000..0x80018000`，含全部 `.pt`）。已用 `nm`/`objdump`
核对：`_start=0x80000000`、`vs_entry1=0x80000080`、`trap_m=0x800000c0`、
`vs_root=0x80010000`、`vs_l1_trig=0x80011000`、`g_root=0x80014000`，
`vs_root[1]=0x20004401`、`vs_root[2]=0x20004801`、`vs_l1_trig[0]=0x1400004b`、
`g_root[2]=0x200000df`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `469db570` | `BEGIN pr3871`、`mcause=0x0000000000000014`、`mepc=0x0000000040000008`、`mtval=0x0000000040000008`、`mtval2=0x0000000014000000`、`BUG pr3871 iTLB gpaddr used fullva=0, IGPF mtval2 lost the 0x8 page offset (0x14000000)` | HIT GOOD TRAP，pc 0x800002f4 |
| fix emu `e3e0af7d` | `BEGIN pr3871`、`mcause=0x0000000000000014`、`mepc=0x0000000040000008`、`mtval=0x0000000040000008`、`mtval2=0x0000000014000002`、`PASS pr3871 iTLB gpaddr keeps the page offset for IGPF (mtval2=0x14000002)` | HIT GOOD TRAP，pc 0x800002f4 |

- 两版的 `mcause = 20`（`EX_IGPF`）、`mepc = mtval = 0x40000008` 逐位相同，
  唯一差异是 `mtval2`：`0x14000000` vs `0x14000002`（正好差页内偏移
  `0x008 >> 2 = 2`），直接落在被修改的 `crossPageVaddr`/`gpaddr` 通路上；
- 两版都停在 `HIT GOOD TRAP`（pc 0x800002f4），说明测试本身正常结束，
  差异不是程序构造或 trap 交付问题。

## 结论

**`reproduced`**（已复现）。

- 改前 `469db570`：iTLB 的 `fullva` 恒为 0，`VA[12]=0` 时
  `crossPageVaddr` 选中 0，IGPF 的 GPA 页内偏移被清零，
  `mtval2 = 0x14000000`；
- 改后 `e3e0af7d`：iTLB 强制使用 `vaddr`，`gpaddr = 0x50000008`，
  `mtval2 = 0x14000002`，与架构预期一致；
- 其余所有可观测字段两版一致，确认缺陷与修复一一对应。

## 备注（测试设计上的诚实说明）

- **为什么选 `VA[12]=0`**：`fullva(12) =/= vaddr(12)` 时改前也会选 `vaddr`；
  只有二者相等且 `fullva=0` 时 bug 才显现。`0x40000008` 的 `VA[12]=0`，
  满足条件；`0x40001008` 这类 `VA[12]=1` 的地址两版结果相同，不能用来复现。
- **`_harness` 未改动**：页表用 `mmu.inc` 的 `PTEW/PTZERO` 宏手工构造，
  `mmu_setup` 只负责 PMP/CSR/hgatp/vsatp 的通用设置。
- **mount 大页选择**：stage-1 用 2 MiB 叶（`vs_l1_trig`），stage-2 根表
  `[1]` 显式无效，确保故障发生在 stage-2（IGPF），而不是 stage-1 的普通
  page fault（cause 12/13/15）。
- **G-stage 叶的 U 位**：本测试最初的 `g_root[2]` 1 GiB 叶没有 U=1，两版
  emu 都在 VS 入口取指 0x80000080 处先报 `mcause=20`、
  `mtval2=0x20004000`（= VS 根页 GPA 0x80010000>>2）——即 stage-2 在
  页表 walk 的隐式访问上就 fault 了，到不了目标 `VA 0x40000008`。给该叶
  补上 `PTE_U` 后两版都走到目标位置，才得到上表的对比值。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-469db5707440242fa9ec1f06fb137d0f6cd926f3` | `ABORT` | ` mtval2 different at pc = 0x0080000086, right= 0x0000000014000002, wrong = 0x0000000014000000` |
| 对照版 `emu-e3e0af7def8dee48c58d3c60b7d77fccdf848315` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002f4` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3871_repro.baseline.difftest.log`，对照版见
`log/pr3871_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
