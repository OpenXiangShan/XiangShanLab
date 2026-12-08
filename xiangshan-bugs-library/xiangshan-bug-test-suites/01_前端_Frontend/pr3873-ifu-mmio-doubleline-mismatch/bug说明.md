# #3873 IFU: 跨两条 cache line 的取指，两条线的 mmio（PMA/PBMT）属性不一致时仍按第一条线处理

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`211986abe9d7b13883472dc6ef5e93171a92e689`
  （2024-11-15 15:33:12 +0800，xu_zh，
  “fix(IFU): check consistency of mmio states (#3873)”）
  1 个文件、+37/−16：`src/main/scala/xiangshan/frontend/IFU.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3873
- 清单条目（`build/index_101_200.tsv` 序号 160，`build/desc_101_200.tsv` 第 61 行）：
  “double-line fetch (A) ∧ mmio states of two cachelines differ ∨ mmio state
  differs from ICache check (B) ∧ IFU fetches per first line mmio state (C)
  ⇒ mmio-space instruction cached by ICache ∨ non-mmio space does uncache
  fetch ∧ mmio fsm recheck only PMP ⇒ false access fault; temporal relation
  not specified”
- Bug 版本 emu：`emu-088f3ea40565cf65bcc2c892fd0c225ac246e318`
  （291,035,152 B，md5 `9ddc7ef36add7337b8f5d672150411a5`；修复提交的直接父提交）
- 修复版本 emu：`emu-211986abe9d7b13883472dc6ef5e93171a92e689`
  （290,642,664 B，md5 `804eff6586462bb88bd6fee29fdc0b82`）
- 测试程序：`pr3873_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3873_repro.baseline.log`、`pr3873_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`frontend` / `ifu`（跨线取指的 mmio/PBMT 一致性）

## 缺陷（来自 diff）

一个 FTQ 取指包若起点落在 64 B cache line 的上半部分
（`FtqICacheInfo.crossCacheline = startAddr(5)`），ICache 会同时取两条线：

```
// ICacheMainPipe.scala:490-499（改前/改后结构相同）
toIFU(0).valid          := s2_fire
toIFU(0).bits.pmp_mmio  := s2_pmp_mmio(0)
toIFU(0).bits.itlb_pbmt := s2_itlb_pbmt(0)
toIFU(1).valid          := s2_fire && s2_doubleline
toIFU(1).bits.pmp_mmio  := s2_pmp_mmio(1) && s2_doubleline
toIFU(1).bits.itlb_pbmt := Mux(s2_doubleline, s2_itlb_pbmt(1), Pbmt.pma)
```

两条线各自做 iTLB 翻译，因而各有自己的 `pmp_mmio` / `itlb_pbmt`；而
`s2_miss(i)` 对 mmio 端口不发 MSHR 请求（`ICacheMainPipe.scala:443-446`
`... && s2_mmio.take(i + 1).map(!_).reduce(_ && _)`），真正去非缓存空间取指
的是 IFU 自己的 mmio FSM。

改前（`088f3ea4`，`IFU.scala:396-403`）只看 port 0：

```scala
// FIXME: what if port 0 is not mmio, but port 1 is?
// cancel mmio fetch if exception occurs
val f2_mmio = !ExceptionType.hasException(f2_exception(0)) && (
  fromICache(0).bits.pmp_mmio ||
    // currently, we do not distinguish between Pbmt.nc and Pbmt.io
    Pbmt.isUncache(fromICache(0).bits.itlb_pbmt)
)
val f3_mmio = RegEnable(f2_mmio, f2_fire)   // :521
```

改后（`211986ab`，`IFU.scala:396-408`）对两条线做一致性检查，不一致直接
报 access fault：

```scala
val f2_mmio_mismatch_exception = VecInit(Seq.fill(2)(Mux(
  // not double-line, skip check
  !fromICache(1).valid ||
    // is double-line, ask for consistent pmp_mmio and itlb_pbmt value
    fromICache(0).bits.pmp_mmio === fromICache(1).bits.pmp_mmio &&
    fromICache(0).bits.itlb_pbmt === fromICache(1).bits.itlb_pbmt,
  ExceptionType.none,
  ExceptionType.af
)))
val f2_exception = ExceptionType.merge(f2_exception_in, f2_mmio_mismatch_exception)
val f2_pmp_mmio  = fromICache(0).bits.pmp_mmio
val f2_itlb_pbmt = fromICache(0).bits.itlb_pbmt
```

同时 mmio FSM 的复检从“只看 PMP”改为同时看 PBMT：
`f3_req_is_mmio = f3_valid && (f3_pmp_mmio || Pbmt.isUncache(f3_itlb_pbmt))
&& !hasException(f3_exception)`（`IFU.scala:632-633`），并在 `m_tlbResp`
/`m_sendPMP` 状态增加 `pbmt_mismatch_exception`/`mmio_mismatch_exception`
（`:724-728`、`:743-747`）。

即：**两条线一条可缓存、一条不可缓存**时，改前按 port 0（可缓存）走普通路径，
把“本应走非缓存路径”的指令当作缓存命中送进 ibuffer 执行；改后直接对整包报
instruction access fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：取指包起点 `startAddr(5) = 1`（跨 64 B cache line），ICache 走 double-line；
- **C2**：两条线的 `pmp_mmio`/`itlb_pbmt` 不一致：本测试用 Svpbmt，让第一条线 `PBMT=PMA(0)`（普通内存、可缓存），第二条线 `PBMT=IO(2)`（不可缓存）；

### 原始说明

1. 取指包起点 `startAddr(5) = 1`（跨 64 B cache line），ICache 走 double-line；
2. 两条线的 `pmp_mmio`/`itlb_pbmt` 不一致：本测试用 Svpbmt，让第一条线
   `PBMT=PMA(0)`（普通内存、可缓存），第二条线 `PBMT=IO(2)`（不可缓存）；
3. 指令的执行效果可区分：改后 mcause=1（instruction access fault），改前
   正常执行（本测试放一条 `ecall`，mcause=9）。

## 测试程序

`pr3873_repro.S`，M 模式构造 Sv39 页表（`satp` + `menvcfg.PBMTE=1`），
再 mret 到 S 模式：

| 虚拟地址 | 物理地址 | PTE PBMT | 说明 |
|----------|----------|----------|------|
| `0x80000000` 4 KiB 页 | `0x80000000` | 0（PMA） | 代码页（含跳转目标页内偏移 0xFF8） |
| `0x80001000` 4 KiB 页 | `0x80001000` | 2（IO） | 跨线取指的第二条线所在的页（`puts`/`.rodata` 也在这里） |

页表在运行时写入 `0x80010000..0x80012FFF`（root `[2]` → L1 → L0；L0 的
`[0]`/`[1]` 为两个 identity 4 KiB 叶）。`menvcfg.PBMTE`（bit62）置 1 后
S 模式的 `mPBMTE` 才生效（`NewCSR.scala:1396`
`io.tlb.mPBMTE := RegNext(menvcfg.regOut.PBMTE.asBool)`），否则 PBMT≠0 的
PTE 会被当成 page fault（`MMUBundle.scala:724-728` 的 `isPf`）。

S 模式入口（`0x800001b8`）跳到 `0x80000FF8`：

```
800001b8: 000802b7  lui   t0,0x80
800001bc: 2285      addiw t0,t0,1
800001be: 02b2      slli  t0,t0,0xc
800001c0: 12e1      addi  t0,t0,-8     # t0 = 0x80000FF8
800001c2: 8282      jr    t0
```

`0x80000FF8` 是页 `0x80000000` 的页内偏移 0xFF8（bit5=1 → double-line）；
ICache 的 port 0 翻译 `0x80000FF8`（page0，PBMT=0），port 1 翻译
`0x80001038`（page1，PBMT=IO）。`0x80000FF8` 处只有一条 `ecall`：

```
80000ff8: 00000073  ecall
80000ffc: 0000      unimp
```

ICache 返回的 64 B 数据窗口是 `[下一条线低 32B | 当前线上 32B]`（bank 按
`s2_req_offset` 旋转，`ICacheMainPipe.scala:396-406`），IFU 用
`f2_cut_ptr = startAddr[5:1] + i` 配合 `Cat(data0, data0)` 寻址
（`IFU.scala:455-470`）。因此 ecall 的 4 个字节（窗口元素 28..31）来自
**当前线**（port 0 取到的数据），改前无论第二条线有没有真正取回，都会执行
这条 ecall。

M 模式 trap handler 检查 `mepc == 0x80000FF8`，然后：

- `mcause == 1` → `PASS pr3873 …`（改后：一致性检查报 AF）
- `mcause == 9` → `BUG pr3873 …`（改前：S 模式 ecall 被执行）
- 其它 → `FAIL pr3873 …`

构建与运行见 `复现说明.md`。
`pr3873_repro.bin` 4,787 B。已核对：`target` 恰好位于 `0x80000FF8`、
`.text.init` 恰为 `0x1000` B、`0x80000ff8` 处反汇编为 `ecall`、
`_start=0x80000000`、`s_entry=0x800001b8`、`trap_m=0x80000200`。

> 页表注意：S 模式取指的两个 4 KiB 叶是 `0xcf`（`V|R|W|X|A|D`，U=0）。
> 最初误写成 `0xdf`（带 U=1），S 模式取指 U=1 页必然 instruction page
> fault（`mcause=12`，`mepc=0x800001b8`），到不了目标取指包。
>
> 构建注意：源码里有 `.option norelax`。链接器的 relaxation 会压缩
> `target` 之前的代码（实测把它从 `0xFF8` 提前到 `0xF90`），使 `target`
> 落不到页内偏移 `0xFF8`；加上 `.option norelax` 后位置精确为
> `0x80000FF8`（可用 `riscv64-linux-gnu-nm` 核实）。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `088f3ea4` | `BEGIN pr3873`、`pte_page0=0x00000000200000cf`、`pte_page1=0x40000000200004cf`、`TRAP mcause=0x0000000000000009`、`mepc=0x0000000080000ff8`、`mtval=0x0000000000000000`、`BUG pr3873 double-line fetch with mismatched PBMT states was fetched through the cacheable path and executed (mcause=9)` | HIT GOOD TRAP，pc 0x80001142 |
| fix emu `211986ab` | 同上页表输出、`TRAP mcause=0x0000000000000001`、`mepc=0x0000000080000ff8`、`mtval=0x0000000080000ff8`、`PASS pr3873 double-line fetch across a PBMT boundary raises instruction access fault (mcause=1)` | HIT GOOD TRAP，pc 0x80001142 |

- 两版 `mepc` 都是 `0x80000FF8`（跨线取指包的起点），说明故障发生在同一个
  取指包上；差异只在 `mcause`：
  - 改前 `9`（S 模式 `ecall`）：IFU 按 port 0 的 PBMT=0 把整包当缓存取指，
    没有看见第二条线的 IO 属性，`ecall` 被真正执行；
  - 改后 `1`（instruction access fault）：两条线 mmio/PBMT 不一致被检出，
    整包报 AF，`ecall` 不执行；
- `mtval` 也随之不同（`ecall` 的 `tval=0`，AF 的 `tval=0x80000FF8`）。

## 结论

**`reproduced`**（已复现）。

- 改前 `088f3ea4`：跨线取指时 IFU 只用 port 0 的
  `pmp_mmio`/`itlb_pbmt` 决定整包走向，两条线属性不一致时把 IO 空间的
  第二条线当缓存路径取回，起点处的 `ecall` 被执行（`mcause=9`）；
- 改后 `211986ab`：对两条线的 `pmp_mmio`/`itlb_pbmt` 做一致性检查，
  不一致时整包报 `ExceptionType.af`（`mcause=1`），与提交说明一致；
- 其余可观测字段（页表回读值、`mepc`、结束 pc）两版完全相同。

## 备注（测试设计上的诚实说明）

- **为什么用 `ecall` 而不是让第二条线的指令执行**：第二条线在改前没有被
  ICache 取回（`s2_miss(1)` 对 mmio 端口为假），数据窗口里那 32 B 是 SRAM
  里的无关内容，不可预测；而 ecall 位于当前线，改前必然被执行，判定与被取回
  的数据无关。改动后整包报 AF，连第一条线也不会执行。
- **PBMTE 的层级**：S 模式普通 `satp` 翻译的 `pbmte` 来自 `mPBMTE`
  （`L2TLB.scala:687` `Mux(onlyStage1 || allStage, hPBMTE, mPBMTE)`，普通
  S 模式为 `noS2xlate`），`mPBMTE` 由 `menvcfg.PBMTE` 驱动，因此程序只需置
  `menvcfg` bit62，不需要 H 扩展。
- **`pt` 不是静态段**：本测试的页表在 M 模式运行时写入 `0x80010000` 起的三
  页，`.bin` 只有 4,787 B，没有 `pr3871` 那样的 98,304 B `.pt` 镜像；只要
  这些页在 RAM 中可写即可。
- **为什么两版都要求 mepc=0x80000FF8**：改前 ecall 的 `mepc` 是 ecall 自身
  地址；改后的 AF 是在 f2 阶段对取指包起点报的，`mepc` 是同一地址
  `0x80000ff8`。程序先检查 `mepc` 再按 `mcause` 分流，能排除“跑飞到别处”
  的假 BUG。
- **两次运行都是同一份 `.bin`**：只在两版 emu 上换二进制，没有改程序，
  两版页表回读、`mepc`、结束 pc 完全一致，差异只在 `mcause`/`mtval`。
