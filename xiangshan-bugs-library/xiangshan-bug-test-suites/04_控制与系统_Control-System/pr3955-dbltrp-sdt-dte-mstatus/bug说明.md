# #3955 Smdbltrp：menvcfg.DTE 不应改写 mstatus.SDT 本身，也不应让 sstatus 别名写“影子”写入 mstatus.SDT

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`5e3dd635f82f2dd78b18b2b2e57f134bd4018469`
  （2024-11-28 13:26:59 +0800，lewislzh，
  “fix(dbltrp): fix sdt/dte interaction logic”），
  1 个文件、+8/−3：`backend/fu/NewCSR/MachineLevel.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3955
- 清单条目（`build/index_101_200.tsv` 序号 169，`build/desc_101_200.tsv` 第 70 行）：
  “menvcfg.DTE=0 (A) ∧ sstatus alias write of SDT
  (wAliasSstatus.wen ∧ wdataFields.SDT) (B) ⇒ shadow write still updates
  mstatus.SDT ∧ DTE=0 forces mstatus.SDT=0 ⇒ wrong S-mode dbltrp state;
  temporal relation not specified”
- Bug 版本 emu：`emu-7b274d12ad6c4bdde91fe71af16d826ea11b7525`
  （289,110,104 B，md5 `1939acf8ff474f73934f515106fe58f7`）
- 反向对照 emu：`emu-5e3dd635f82f2dd78b18b2b2e57f134bd4018469`
  （288,940,584 B，md5 `da85fcab94b0a2219ca85181a468447b`）
- 测试程序：`pr3955_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建成功）
- 运行日志：`pr3955_repro.baseline.log`、`pr3955_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`csr` / Smdbltrp（`mstatus.SDT` 与 `menvcfg.DTE`、sstatus 别名）

## 缺陷（来自 diff）

改前 `MstatusModule`（`MachineLevel.scala:501-506`）：

```scala
// when DTE is zero, SDT field is read-only zero(write any, read zero, side effect of write 1 is block)
val writeSDT = Wire(Bool())
writeSDT := Mux(this.menvcfg.DTE.asBool,
  (w.wdataFields.SDT && w.wen) || (wAliasSstatus.wdataFields.SDT && wAliasSstatus.wen), 0.U)
when (!this.menvcfg.DTE) {
  regOut.SDT := false.B          // 只改了“读视图”，没有改 reg.SDT
}
```

同一模块里，sstatus 别名写在 `addOtherUpdate` 中是**无条件**灌进
`reg.SDT` 的（`MachineLevel.scala:478-483`）：

```scala
for ((name, field) <- wAliasSstatus.wdataFields.elements) {
  reg.elements(name).asInstanceOf[CSREnumType].addOtherUpdate(
    wAliasSstatus.wen && field.asInstanceOf[CSREnumType].isLegal, field)
}
```

而直接写 mstatus 时，`reg.SDT` 走 CSRModule 框架的通用写通路（`writeSDT`
只负责清 `reg.SIE`）。于是：

1. DTE=0 时 `csrs mstatus, 1<<24` 仍然写入 `reg.SDT`，但 `regOut.SDT`
   被强制为 0——**M 模式读 mstatus.SDT 得到 0，值其实已经存进去了**；
2. DTE=0 时对 sstatus.SDT 的别名写同样落进 `reg.SDT`（影子写）；
   DTE 再置 1 后，`regOut.SDT` 恢复直通，影子值就露出来。

修复（`5e3dd635`）：

```scala
writeSDT := (w.wdataFields.SDT && w.wen) ||
  (this.menvcfg.DTE.asBool && wAliasSstatus.wdataFields.SDT && wAliasSstatus.wen)
when (!this.menvcfg.DTE.asBool && wAliasSstatus.wdataFields.SDT && wAliasSstatus.wen) {
  reg.SDT := reg.SDT            // DTE=0 时阻断别名影子写
}
...
sstatus := mstatus
sstatus.SDT := regOut.SDT && menvcfg.DTE   // S 视图单独按 DTE 屏蔽
```

改后：mstatus.SDT 不再被 DTE 屏蔽（直接写、直接读都保留值），
只有 sstatus 的 SDT 读视图按 DTE 屏蔽，且 DTE=0 的别名写被丢弃。

`menvcfg.DTE` 是 bit 59（`MenVConfig.DTE = RO(59)`，`CSRBundles.scala:50`；
`MachineLevel.scala:635` `this.DTE.setRW().withReset(0.U)`），复位值 0。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：A 路径：`menvcfg.DTE=0`，写 `mstatus.SDT` 后读回
- **C2**：B 路径：`menvcfg.DTE=1` 清 SDT，再置 `DTE=0`，通过 `sstatus` 别名写 SDT
- **C3**：两条路径都只用 M 模式 CSR 读写，不依赖时序
- **C4**：比较 `mstatus.SDT` 的读回值

### 原始说明

1. A：`menvcfg.DTE=0`，直接 `csrs mstatus, 1<<24` 写 SDT，再读 mstatus.SDT
   ——改前读到 0（读视图被强制），改后读到 1；
2. B：先 `menvcfg.DTE=1` 并清掉 SDT，再 `menvcfg.DTE=0`，执行
   `csrs sstatus, 1<<24`（别名写），最后置回 DTE=1 读 mstatus.SDT
   ——改前影子写入露出来读到 1，改后读到 0；
3. 两条都在 M 模式完成，只用到 CSR 读写，不依赖任何时序。

## 测试程序

`pr3955_repro.S`：

1. `mtvec=m_trap`；`csrrc 0x30a, 1<<59` 确保 DTE=0，读回 bit59 打印（应为 0）；
2. A：`csrs mstatus, 1<<24`；读 mstatus bit24（打印 `A_MSTATUS_SDT`），
   读 sstatus bit24（打印 `A_SSTATUS_SDT`，两版都应为 0）；
3. `csrs menvcfg, 1<<59`（DTE=1）；`csrc mstatus, 1<<24`；读回 bit24
   应为 0（两版一致，作为前置断言）；
4. B：`csrrc 0x30a, 1<<59`（DTE=0）；`csrs sstatus, 1<<24`（别名写）；
   `csrs menvcfg, 1<<59`（DTE=1）；读 mstatus bit24（`B_MSTATUS_SDT`）；
5. 判定：`A_MSTATUS_SDT==1 && B_MSTATUS_SDT==0` → `PASS pr3955`，否则
   `BUG pr3955`；中途任何异常打印 `FAIL_MTRAP`。

## 复现结果

`-C 3000000`，两版同一份 `.bin`：

| 版本 | DTE | A_MSTATUS_SDT | A_SSTATUS_SDT | CLR_SDT | B_MSTATUS_SDT | 判定 |
|---|---|---|---|---|---|---|
| 改前 `7b274d12` | 0 | 0 | 0 | 0 | 1 | `BUG pr3955 DTE=0 forces mstatus.SDT to 0 / sstatus alias write shadows mstatus.SDT` |
| 改后 `5e3dd635` | 0 | 1 | 0 | 0 | 0 | `PASS pr3955 mstatus.SDT keeps its value with DTE=0 and the sstatus alias write is blocked` |

两版都 HIT GOOD TRAP（pc 0x800002b2）：

- 步骤 A（DTE=0 下 `csrs mstatus, 1<<24` 后读回）：改前被强制读成 0，
  改后读到 1——DTE 不再改写 `mstatus.SDT` 本身；
- `A_SSTATUS_SDT=0` 两版一致（读 sstatus 别名不暴露 SDT）；
- 步骤 B（DTE=0 下 `csrs sstatus, 1<<24` 别名写，再把 DTE 置回 1 后读
  `mstatus.SDT`）：改前读到 1（别名“影子”写入生效），改后读到 0（被拦）。

## 结论

**`reproduced`**（已复现）。改前 DTE=0 把 mstatus.SDT 的读视图强制成 0
（A 读 0），且 sstatus 别名写仍然影子写入 reg.SDT（B 读 1）；改后 A 读 1、
B 读 0，两条都符合修复后的语义。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-7b274d12ad6c4bdde91fe71af16d826ea11b7525` | `ABORT` | `mstatus different at pc = 0x008000004c, right= 0x0000000a01000000, wrong = 0x0000000a00000000` |
| 对照版 `emu-5e3dd635f82f2dd78b18b2b2e57f134bd4018469` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800002b2` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3955_repro.baseline.difftest.log`，对照版见
`log/pr3955_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
