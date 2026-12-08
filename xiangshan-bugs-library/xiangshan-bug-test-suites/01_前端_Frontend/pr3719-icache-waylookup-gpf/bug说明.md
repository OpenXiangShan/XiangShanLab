# #3719 ICache WayLookup 丢弃未读的 gpf payload，第二个 guest-page fault 的 htval 变成 0

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`b7a4433de848ddb530308562256a8667f76eaad6`
  （2024-10-12 11:48:27 +0800，xu_zh，
  “fix(ICache): block waylookup if there is a pending gpf (#3719)”），
  1 个文件、+21/−7：`frontend/icache/WayLookup.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3719
- 清单条目（`build/index_101_200.tsv` 序号 126，`build/desc_101_200.tsv` 第 27 行）：
  “first 32B of 34B fetch block are RVC without exception (A) ∧ last 2B
  crosses page and gpf (B) ∧ IFU sends 16 instrs dropping last 2B so backend
  sees no exception and no flush (C) ∧ next block gpf again (D) ⇒ wayLookup
  drops new gpf/gpaddr ⇒ gpf info lost; temporal relation not specified”
- Bug 版本 emu：`emu-753370f821626522a7ae8843cd4dbca41cc3a44a`
  （292,456,512 B，md5 `0f83a2b71b693a189ff97220fb600722`）
- 修复版本 emu：`emu-b7a4433de848ddb530308562256a8667f76eaad6`
  （292,805,176 B，md5 `f45b758b1355796cad2b9034d6e3ccd5`）
- 测试程序：`pr3719_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3719_repro.baseline.log`、`pr3719_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`frontend` / ICache WayLookup（guest-page fault 的 gpaddr 传递）

## 缺陷（来自 diff）

改前 `WayLookup` 把“挂起的 gpf payload”单独存一份（`gpf_entry` +
`gpfPtr`），只在 `io.flush` 时清掉，并假设 gpf 之后一定在错路上直到
flush：

```scala
when(io.write.fire) {
  entries(writePtr.value) := io.write.bits.entry
  // save gpf iff no gpf is already saved
  when(!gpf_entry.valid && io.write.bits.itlb_exception.map(_ === ExceptionType.gpf).reduce(_||_)) {
    gpf_entry.valid := true.B
    gpf_entry.bits  := io.write.bits.gpf
    gpfPtr := writePtr
  }
}
...
read.bits.gpf := Mux(readPtr === gpfPtr && gpf_entry.valid, gpf_entry.bits, 0)
```

commit message 描述的失效序列：

1. 一个 34B fetch block：前 32B 全是 RVC 指令、无异常；最后 2B 跨页并
   报 gpf（doubleline 请求，第二个端口翻译 `startAddr+64` 时 gpf）；
2. IFU 最多发 16 条指令，最后 2B 被丢弃——后端拿不到带异常的指令，
   不产生 flush；
3. 下一个 fetch block 又落在未映射页、再次 gpf；此时 `gpf_entry.valid`
   仍为 1，新 payload 被**丢掉**；
4. 下一条带 gpf 的指令进入后端时 GPAMem 写的是 0，trap 的
   htval/mtval2 变成 0。

修复 `b7a4433d`：增加 `gpf_hit`/`can_bypass`/`gpf_stall`；读命中 gpf 时
清 `gpf_entry.valid`；有未读 gpf payload 时用 `gpf_stall` 挡住后续写，
不再丢弃新 payload；bypass 的 payload 也不再重复保存。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：VS 模式，取指窗口是页尾 16 条 RVC + 下一页 gpf
- **C2**：第二个故障 block 写入 WayLookup 时队列非空（有尚未被 mainPipe 读走的 entry）
- **C3**：`gpf_entry.valid` 已被第一个 block 置位
- **C4**：读出时 `readPtr !== gpfPtr`，`gpf=0` 且 `gpaddr=0`

单独“页尾 RVC + 下一页 gpf”不足以复现；必须先跑 1776 条 `c.nop` sled 让 WayLookup 有积压。

### 原始说明

仅“页尾 16 条 RVC + 下一页 gpf”**不足以**复现：sret 之后 fetch 流是冷
启动的，WayLookup 每个请求都是空队列 bypass 读，第二个 block 自己带
gpf payload，两版 htval 都正确（这是最早一版程序失败的原因）。

真正的触发要求是：**第二个故障 block 写入 WayLookup 时队列非空**
（有尚未被 mainPipe 读走的 entry）。这样这次写走存储路径而不是
bypass，而 `gpf_entry.valid` 已被第一个 block 置位，新 payload 被丢，
读出时 `readPtr !== gpfPtr` → `gpf = 0`，异常照样报但 gpaddr 为 0。

因此程序在 VS 里先跑 **1776 条 `c.nop` 的 sled**（0x80000200 起，
一直走到 0x80000FDF），让 FTQ/IPrefetch 进入稳定流水、WayLookup 里
有积压 entry，再执行页尾窗口。

## 测试程序

`pr3719_repro.S`：

1. M 模式：`mtvec=m_trap`；PMP 全开；`medeleg = 1<<20`（instruction
   guest-page fault 交给 HS），`hedeleg=0`；
2. 建 Sv39x4 G-stage：`g_l0[0]` 映射 0x80000000（4KB，identity，
   V R W X U A D = 0xDF），`g_l0[1]=0`（0x80001000 不映射）；写
   `hgatp`，`sfence.vma`/`hfence.gvma`/`fence.i`；
3. `mret` 到 HS，`hs_entry`：`satp=0`、`vsatp=0`、`hstatus.SPV=1`、
   `sstatus.SPP=1`、`SIE=0`，`sret` 到 VS 的 `0x80000200`；
4. VS：1776 条 `c.nop` sled → `[0x80000FE0, 0x80001000)` 的 16 条
   `c.nop` 窗口 → 下一条取指落在未映射的 0x80001000，报
   instruction guest-page fault（scause 20）；
5. `hs_trap`：保存 `scause/sepc/stval/htval`（s4–s7，`puts/puthex`
   会破坏 t/a 寄存器），打印后判定：
   `scause==20 && htval==0x20000400` → `PASS pr3719`；`htval==0`
   （或其它值）→ `BUG pr3719`；`scause!=20` → `ERROR pr3719`；
6. 判定和 `halt` 都在 HS 里完成——实测这两版 RTL 在“VS trap → HS
   handler 里 ecall → M handler”的路径上会卡死（M handler 的
   `jalr` 无法推进），所以不经过 M。

## 复现结果

`-C 60000`，两版同一份 `.bin`：

| 版本 | scause | sepc | stval | htval | 判定 |
|---|---|---|---|---|---|
| 改前 `753370f8` | 0x14 | 0x80001000 | 0x80001000 | **0x0** | `BUG pr3719 instruction guest-page fault loses the pending gpaddr (htval = 0)` |
| 改后 `b7a4433d` | 0x14 | 0x80001000 | 0x80001000 | **0x20000400** | `PASS pr3719 instruction guest-page fault carries the correct gpaddr (htval = 0x20000400)` |

两版都 `HIT GOOD TRAP`，结束 pc 同为 0x80001216：

- `scause=20`、`sepc=stval=0x80001000` 两版一致，说明异常本身都报了，
  差异只在 gpaddr：改前 `htval=0`（WayLookup 丢掉第二个 block 的
  payload，GPAMem 写入 0），改后 `htval=0x20000400`（= GPA
  0x80001000 >> 2，payload 经 `gpf_stall` 保住并传递到后端）；
- 改前 instrCnt=2938 / cycleCnt=16212，改后 instrCnt=2997 /
  cycleCnt=16673（fix 多出的写阻塞开销）。

## 结论

**`reproduced`**（已复现）。同一份带 1776 条 nop sled 的程序：
改前 `753370f8` 上第二个 guest-page fault 的 `htval=0`（pending gpaddr
被 WayLookup 丢弃）；改后 `b7a4433d` 上 `htval=0x20000400`，与
GPA 0x80001000>>2 一致。

## 备注（测试设计上的诚实说明）

- **为什么要 sled**：最早一版程序只放了页尾窗口，两版 htval 都正确。
  原因是冷启动 fetch 流的 WayLookup 队列为空，所有写都走 bypass 读，
  第二个 block 的 payload 根本不会落到 `gpf_entry` 路径上。sled 让
  prefetch 流进入稳定态（队列有积压），才命中“队列非空时写新 gpf
  payload”这一条件；
- **为什么在 HS 里出判定**：老程序的“VS trap → HS ecall → M 判定”
  在改前/改后 emu 上都停在同一 pc（M handler 的 `jalr`）且
  instrCnt 不再增长，属于这两版 RTL 上该路径的其它问题（与 #3719
  无关），因此改在 HS handler 内打印并 `halt`；
- **htval=0 的具体来源**：`WayLookup` 读出的 `gpf` 为 0
  （`readPtr !== gpfPtr`），`ICacheMainPipe.s0_req_gpaddr` 因此为 0，
  IFU 写 GPAMem 的 gpaddr 为 0，trap entry 的 `htval = tval2>>2 = 0`；
- **两版 RTL 的 `ecall` 路径差异**不在本条 issue 的修复范围内，测试
  有意绕开它，避免把无关现象写进结论。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-753370f821626522a7ae8843cd4dbca41cc3a44a` | `ABORT` | `  htval different at pc = 0x0080000ffe, right= 0x0000000020000400, wrong = 0x0000000000000000` |
| 对照版 `emu-b7a4433de848ddb530308562256a8667f76eaad6` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x80001216` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3719_repro.baseline.difftest.log`，对照版见
`log/pr3719_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
