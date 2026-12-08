# #7134 [Bug][NewCSR] vsstatus.SDT latches writes while DTE=0

> 复现步骤见 [复现说明.md](复现说明.md)。

- issue：https://github.com/OpenXiangShan/XiangShan/issues/7134
- 分支：`kunminghu-v3`（issue 另称 `kunminghu-v2` 同样可复现）
- 缺陷版本：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`（issue 的 `kunminghu-v3` verifier）
- 修复版本：`8ede149a41e05c4125bd03522b5dc44a793a2ffb`（PR #7135 head，未合并）
- 缺陷版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`
- 修复版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-8ede149a41e05c4125bd03522b5dc44a793a2ffb`
- 类别：控制与系统（Control & System）
- 结论：**BUG** — 缺陷版三个子测试都读出 `0x01000002`（`SDT=1 && SIE=1`），修复版都读出 `0x00000002`；各重复 3 次逐位一致。

## 程序与判定

| 文件 | 角色 | 缺陷版期望 | 修复版期望 |
|---|---|---|---|
| `issue7134_repro` | 复现程序（R0/R1/R2） | `BUG 7134` | `PASS 7134` |

程序把三个子测试的屏蔽值（`vsstatus & 0x01000002`）打印成 `R0=`、`R1=`、`R2=` 三行十六进制，最后给出汇总判定：

- 任一子测试等于 `0x01000002` → 同时置起 `SDT` 与 `SIE`，打印 `BUG 7134`；
- 三个都等于 `0x00000002` → 只有 `SIE=1`，打印 `PASS 7134`；
- 其它（含意外 trap）→ `FAIL 7134`，并打印 `mcause` 与 `mepc`。

## 规格与缺陷机制

`Ssdbltrp` 规定：当 `!(menvcfg.DTE && henvcfg.DTE)` 时，`vsstatus.SDT` 是 **read-only zero**，写该位必须被忽略，且 `vsstatus` 不允许同时出现 `SDT=1` 与 `SIE=1`。

`3c75c53` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala`
（`VSstatusModule`，第 40–50 行）只做了两层屏蔽：

```scala
val writeSDT = Wire(Bool())
writeSDT := Mux(this.menvcfg.DTE && this.henvcfg.DTE, w.wdataFields.SDT.asBool, 0.U)
when (!(this.menvcfg.DTE && this.henvcfg.DTE)) {
  regOut.SDT := false.B
}
when (writeSDT && w.wen) {
  reg.SIE := false.B
}
```

- `!dteEnable` 时只把**读出**的 `regOut.SDT` 掩成 0，并让 `writeSDT=0`；
- 但 `CSRModule` 的底层存储 `reg.SDT` 仍会按 `w.wen` 写入 `wdataFields.SDT`；
- `writeSDT=0` 又使 `reg.SIE := false.B` 不触发，于是 `SIE` 正常锁存 `1`。

结果是 `DTE=0` 窗口内执行 `csrw vsstatus, (SDT|SIE)` 后，`reg.SDT` 与 `reg.SIE` 同时为 1；一旦把 `menvcfg.DTE`/`henvcfg.DTE` 打开，`csrr vsstatus`（以及 VS 态 `csrr sstatus`）就暴露 `0x01000002`。

PR #7135 的修法（本目录的修复版 emu 即该 head）：

```scala
val dteEnable = this.menvcfg.DTE.asBool && this.henvcfg.DTE.asBool
writeSDT := Mux(dteEnable, w.wdataFields.SDT.asBool, reg.SDT.asBool)
when (!dteEnable) {
  regOut.SDT := false.B
  when (w.wen) { reg.SDT := reg.SDT }
}
```

即 `DTE=0` 时让 `reg.SDT` 保持原值，同时用 `reg.SDT` 作为 `writeSDT` 的兜底，避免 `SIE` 被误清。

## 三个子测试

| 子测试 | 场景 | 修复版 | 缺陷版 |
|---|---|---|---|
| R0 | `menvcfg.DTE=1, henvcfg.DTE=0` → 写 `SDT\|SIE` → `henvcfg.DTE=1` → 读 `vsstatus` | `0x00000002` | `0x01000002` |
| R1 | R0 之后进入 live VS 态（`V=1`）执行 `csrr sstatus` | `0x00000002` | `0x01000002` |
| R2 | `menvcfg.DTE=0, henvcfg.DTE=0` → 写 `SDT\|SIE` → 两 DTE=1 → 读 `vsstatus` | `0x00000002` | `0x01000002` |

与 issue `To Reproduce` 的对应关系：

- CSR 序列、DTE 位、`SDT|SIE` 掩码和三个场景都照原文；
- 原文把结果写到作者自定义 testbench，本程序改为程序内比较 + UART `0x40600004` 打印；
- 原文的 `csrw vsstatus, (SDT|SIE)` 在本程序里写成 `csrc` 再 `csrs` 同两位，以保留 R1 所需的 `vsstatus.FS/VS=3`、`SPIE=1`；在 `DTE=0` 窗口内写入的 SDT/SIE 数据与原文相同；
- R1 的 VS 态入口：先 `mret`（`mstatus.MPP=S`）进 HS，再置 `hstatus.SPV=1` 后 `sret` 进 VS；VS 态 `ecall` 在 M 态看到的 `mcause=10`（environment call from VS-mode），trap handler 同时接受 9/10；
- 另外设置 `mstatus.FS/VS=3`、PMP 全放行、`satp=0`、`medeleg/mideleg/hideleg=0`，保证 VS 态能正常取指和执行。

## 实测

缺陷版 `emu-3c75c53`（3 次重复，逐位一致）：

```
R0=01000002
R2=01000002
R1=01000002
BUG 7134
HIT GOOD TRAP at pc = 0x80000238
```

修复版 `emu-8ede149a41`（3 次重复，逐位一致）：

```
R0=00000002
R2=00000002
R1=00000002
PASS 7134
HIT GOOD TRAP at pc = 0x80000238
```

`HIT GOOD TRAP` 只表示程序正常结束，不是复现结论；结论以 UART 判定串为准。

## difftest / 波形

- 缺陷在架构上可观测（`vsstatus` 读出非法值），不依赖内部信号，因此没有做反向 difftest。
- 本目录不归档波形。如需复核，可在缺陷版 emu 上抓 `VSstatusModule` 的 `reg.SDT`、`reg.SIE`、`writeSDT`、`dteEnable` 窗口（整段程序约 12000 周期）：

```bash
emu=/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f
$emu -i issue7134_repro.bin --no-diff -C 200000 -b 9000 -e 9500 \
     --dump-wave --wave-path=/tmp/7134.vcd
```
