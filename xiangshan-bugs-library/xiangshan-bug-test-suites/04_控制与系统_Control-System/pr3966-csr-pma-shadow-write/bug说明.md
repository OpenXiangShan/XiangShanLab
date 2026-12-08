# #3966 CSR：写 csrRwMap 之外的自定义 PMA CSR 时，影子写仍然落到 distributed PMA 上

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`2b1f9796aa98597e5eeac32e5bb1418496987ca4`
  （2024-12-01 16:04:23 +0800，Xuan Hu，
  “fix(CSR): fix shadow writing for custom PMA CSRs not in `csrRwMap` (#3966)”），
  1 个文件、+3/−1：`backend/fu/NewCSR/NewCSR.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3966
- 清单条目（`build/index_101_200.tsv` 序号 173，`build/desc_101_200.tsv` 第 74 行）：
  “CSR write to CSR not in csrRwMap (should be unwritable) (A) ∧
  noCSRIllegal check not latched (B) ⇒ distributedWenLegal shadow write
  to custom PMA CSR ⇒ unwritable CSR is modified; temporal relation not specified”
- Bug 版本 emu：`emu-547d96acd256eee44780b74685f60ab0981f9301`
  （289,545,624 B，md5 `6c1ea36518d97e6e4700f799ca26a291`）
- 反向对照 emu：`emu-2b1f9796aa98597e5eeac32e5bb1418496987ca4`
  （289,435,160 B，md5 `8cfe905b3d631c7052a277d945336745`）
- 测试程序：`pr3966_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3966_repro.baseline.log`、`pr3966_repro.fixed.log`
  （同一份 `.bin`，保留 `[PERF ]` 输出）
- 类别：`csr` / 影子 CSR 写（distributed PMA）

## 缺陷（来自 diff）

`NewCSR` 里有两套“这条 CSR 写合不合法”的判断：

1. **架构侧**：地址不在 `csrRwMap` 里 → 指令当非法指令处理（不写任何
   架构 CSR，抛 `EX_II`）。改前（`NewCSR.scala:926`、`:992`）：

   ```scala
   private val noCSRIllegal =
     (ren || wen) && Cat(csrRwMap.keys.toSeq.sorted.map(csrAddr => !(addr === csrAddr.U))).andR
   ...
   normalCSRValid -> (permitMod.io.out.EX_II || noCSRIllegal),   // 决定是否抛异常
   ```

2. **影子侧**：给前端/存储流水（PMP/PMA 影子寄存器）的写使能
   （`NewCSR.scala:291`、`:298`、`:1328`）：

   ```scala
   private val wenLegal    = permitMod.io.out.hasLegalWen          // wen && !(EX_II || EX_VI)
   private val wenLegalReg = GatedValidRegNext(wenLegal)
   ...
   io.distributedWenLegal := wenLegalReg                           // 没有带上 noCSRIllegal
   ```

`permitMod.io.out.hasLegalWen := wen && !(EX_II || EX_VI)`
（`CSRPermitModule.scala:274`）只排除权限类非法，**不排除
“地址不在 csrRwMap”**——于是这类写的影子使能仍然为 1。

影子写从 wrapper 灌出去（`wrapper/CSR.scala:351-353`）：

```scala
custom.distribute_csr.w.valid    := csrMod.io.distributedWenLegal
custom.distribute_csr.w.bits.addr := waddrReg
custom.distribute_csr.w.bits.data := wdataReg
```

PMP/PMA 影子直接把这条写当 CSR 写处理（`PMP.scala:358`、`:362`）：

```scala
val pmaMapping = pmp_gen_mapping(pma_init, NumPMA, PmacfgBase, PmaaddrBase, pma)
val mapping = pmpMapping ++ pmaMapping
MaskedRegMap.generate(mapping, w.bits.addr, rdata, w.valid, w.bits.data)
```

`PmacfgBase = 0x7C0`、`PmaaddrBase = 0x7C8`（`util/CSRConst.scala:185-186`）。
0x7C0/0x7C8 只存在于这个影子映射里，不在 `csrRwMap` 中——即本应
“写必非法、不产生任何效果”的 CSR，却在抛异常的同时把 PMA 改了。

修复（`2b1f9796`）：把 `noCSRIllegal` 打一拍锁存，并进影子写使能：

```scala
private val noCSRIllegalReg = RegEnable(noCSRIllegal, ren || wen)
...
io.distributedWenLegal := wenLegalReg && !noCSRIllegalReg
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：`pma_init`（`PMA.scala:127-176`）按 append 顺序构造后 `addr_list.reverse`，于是 **pma Vec(0) 是最后一个 `addPMA(0)` 填充项 （A=OFF，不匹配）**，而 `pma_match_res` 用 `ParallelPriorityMux(match_vec, cfg_vec)`（`PMA.scala:260`）——**Vec(0) 优先级最高**。默认配置里 DRAM 窗口 `[0x8000_0000, 0x800_0000_0000)` 由方案 `addPMA(PMPPmemHighBounds(0), c=true, x=w=r=true, a=1)` 这条 TOR 覆盖（`SoC.scala:47` 的 `PmemRanges`），落在低优先级槽位；
- **C2**：`pmp_gen_mapping` 把 pma cfg 打包成 `PmacfgBase + 2*(i/8)` 的 64 位 CSR（每 8 位一个 entry，`PMP.scala` 的 `pmpCfgIndex`），addr 直接是 `PmaaddrBase + i`。所以 **0x7C0 的 byte0 = pma Vec(0) 的 cfg，0x7C8 = pma Vec(0) 的 addr**；
- **C3**：写 `0x7C0 = 0x18`：低 8 位即 cfg，`a=11b=NAPOT`、`x=w=r=0`、`c=0`； 写 `0x7C8 = 0x200401FF`：NAPOT base `0x80100000`、4 KiB （`(0x80100000 + 0x7FF) >> 2`，`get_napot`，`PMA.scala:187-199`； PlatformGrain=4 KiB，`PMParameters.scala`）。于是 Vec(0) 变成 “0x80100000 起的 4 KiB、不可取指、不可读写、非 cacheable”，且优先级 高于 DRAM 那条；
- **C4**：`pma_check`（`PMA.scala:212-217`）： `resp.instr := TlbCmd.isExec(cmd) && !cfg.x`； 注释明确写着 pma 始终检查、不可忽略（`PMA.scala:231` “pma should always be checked, could not be ignored”）， `PMPChecker` 里 `resp = resp_pmp | resp_pma`（`PMP.scala:534-538`）。 因此在 `0x80100000` 取指会得到 instruction access fault；

### 原始说明

要让影响“看得见”，需要让被影子改写的 PMA 改到程序正在用的地址上：

1. `pma_init`（`PMA.scala:127-176`）按 append 顺序构造后
   `addr_list.reverse`，于是 **pma Vec(0) 是最后一个 `addPMA(0)` 填充项
   （A=OFF，不匹配）**，而 `pma_match_res` 用
   `ParallelPriorityMux(match_vec, cfg_vec)`（`PMA.scala:260`）——**Vec(0)
   优先级最高**。默认配置里 DRAM 窗口 `[0x8000_0000, 0x800_0000_0000)`
   由方案 `addPMA(PMPPmemHighBounds(0), c=true, x=w=r=true, a=1)` 这条 TOR
   覆盖（`SoC.scala:47` 的 `PmemRanges`），落在低优先级槽位；
2. `pmp_gen_mapping` 把 pma cfg 打包成 `PmacfgBase + 2*(i/8)` 的 64 位
   CSR（每 8 位一个 entry，`PMP.scala` 的 `pmpCfgIndex`），addr 直接是
   `PmaaddrBase + i`。所以 **0x7C0 的 byte0 = pma Vec(0) 的 cfg，0x7C8
   = pma Vec(0) 的 addr**；
3. 写 `0x7C0 = 0x18`：低 8 位即 cfg，`a=11b=NAPOT`、`x=w=r=0`、`c=0`；
   写 `0x7C8 = 0x200401FF`：NAPOT base `0x80100000`、4 KiB
   （`(0x80100000 + 0x7FF) >> 2`，`get_napot`，`PMA.scala:187-199`；
   PlatformGrain=4 KiB，`PMParameters.scala`）。于是 Vec(0) 变成
   “0x80100000 起的 4 KiB、不可取指、不可读写、非 cacheable”，且优先级
   高于 DRAM 那条；
4. `pma_check`（`PMA.scala:212-217`）：
   `resp.instr := TlbCmd.isExec(cmd) && !cfg.x`；
   注释明确写着 pma 始终检查、不可忽略（`PMA.scala:231`
   “pma should always be checked, could not be ignored”），
   `PMPChecker` 里 `resp = resp_pmp | resp_pma`（`PMP.scala:534-538`）。
   因此在 `0x80100000` 取指会得到 instruction access fault；
5. 由于影子写发生在**指令已经因非法 CSR 而陷入异常之后**（`wenLegalReg`
   是下一拍），trap handler 跳过该指令并不能阻止影子写——这正是 bug：
   改前 PMA 被改，改后 `noCSRIllegalReg` 把影子写拦掉，PMA 保持默认。

## 测试程序

`pr3966_repro.S`：

1. M：`mtvec=m_trap`、`medeleg=0`；PMP entry0 = TOR [0, 2^46) R/W/X，
   保证 S 模式取指不被 PMP 拦；
2. M：往单独映射的 `0x80100000` 页写一条 `ecall`（`0x73`），`fence.i`，
   `lw` 回读确认（打印 `STUB 0000000000000073`）；
3. M：两条**非法** CSR 写，各触发一次 `mcause=2` 的非法指令异常，
   handler 把 `mepc+=4` 跳过：
   - `csrrw zero, 0x7c0, 0x18`：pma Vec(0) cfg = NAPOT、x=w=r=0、c=0；
   - `csrrw zero, 0x7c8, 0x200401FF`：pma Vec(0) addr = NAPOT 4 KiB @
     `0x80100000`；
4. M：`fence`；`mstatus.MPP=S`；`mret` 到 S 模式 `0x80100000`；
5. M handler 判定：
   - 收到 `mcause=9`（S 模式 ecall）→ 说明 `0x80100000` 的取指/执行未被
     改坏的 PMA 拦截 → `PASS pr3966`；
   - 其它异常（例如 `mcause=1` instruction access fault）→ 影子 PMA 生效
     → `BUG pr3966`，并打印 `mcause/mepc/mtval`；
   - 步骤 2 的回读不符 → `ERROR pr3966`（构建/环境问题）。

## 复现结果

`-C 3000000`，两版同一份 `.bin`：

| 版本 | 关键输出 | 结果 |
|---|---|---|
| 改前 `547d96ac` | `STUB 0x73`；`TRAP mcause/mepc/mtval 0x1`、`0x80100000`、`0x80100000`；`BUG pr3966 illegal PMA CSR write modified the distributed PMA shadow` | HIT GOOD TRAP，pc 0x8000026e |
| 改后 `2b1f9796` | `STUB 0x73`；无 trap，直接 `PASS pr3966 illegal PMA CSR write did not reach the distributed PMA shadow` | HIT GOOD TRAP，pc 0x8000026e |

- 两版都先确认了 `0x80100000` 处的内容是 `0x73`（ecall），排除了构建/
  装载问题；
- 改前：两条非法 PMA CSR 写各自抛 `mcause=2`（handler 跳过），但影子写
  仍然生效，PMA 把 `0x80100000` 改成不可取指；`mret` 进 S 模式后第一拍
  取指就报 `mcause=1`（instruction access fault），`mepc=mtval=0x80100000`；
- 改后：影子写被 `noCSRIllegalReg` 拦掉，PMA 保持默认，S 模式在
  `0x80100000` 执行 `ecall`，`mcause=9`，判定 PASS。

## 结论

**`reproduced`**（已复现）。改前两条非法 PMA CSR 写虽然都触发了
非法指令异常（`mcause=2`），但影子 `distributedWenLegal` 没被
`noCSRIllegal` 拦住，PMA 被改成“`0x80100000` 不可取指”，随后 S 模式在
该页取指报 `mcause=1`；改后影子写被拦，PMA 保持默认，`ecall` 正常执行、
`mcause=9`。

> 测试注：baseline 第一次运行时 handler 用 `t0` 保存 `mcause` 后又
> `call puts`，`puts` 破坏了 `t0`，打印出乱值；已改为用 `s2` 保存后重跑，
> 上面的表格是修正后的干净结果。

## 备注（测试设计上的诚实说明）

- **为什么用 0x7C0 的 byte0（pma Vec(0) 的填充项）**：`uart/CLINT` 等设备
  窗口和 DRAM 窗口在默认配置里有各自的 TOR 条目，改它们会引入额外变量；
  Vec(0) 是 A=OFF 的填充槽，改它不会破坏其它默认窗口，而优先级又最高，
  影响直接可见；
- **为什么先写 0x7C0 再写 0x7C8**：`write_cfg_vec` 在 cfg 的 NAPOT 位被
  置上时会用**当时的** addr 重算 mask（此时 addr=0）；随后 0x7C8 的写
  会用新 addr 重算 mask（`PMPEntry.write_addr`），顺序反过来则 mask 会
  停在旧值；
- **为什么在 S 模式触发**：PMA 对 M 模式同样检查，但把被测地址放在 S
  模式取指路径上，可以让 `mret` 之前的 M 模式代码（包括两条非法 CSR
  写本身）完全不受被改坏的区域影响，现象更干净；
- **非法 CSR 写本身一定会抛异常**：两份 RTL 在这一点上一致（`mcause=2`），
  测试用 handler 逐条跳过它们；两版差异只在于**影子是否被写入**，也就是
  随后在 `0x80100000` 上看到 `mcause=1` 还是 `mcause=9`。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-547d96acd256eee44780b74685f60ab0981f9301` | `ABORT` | `  mtval different at pc = 0x00800000b0, right= 0x0000000000000000, wrong = 0x0000000080100000` |
| 对照版 `emu-2b1f9796aa98597e5eeac32e5bb1418496987ca4` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000026e` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3966_repro.baseline.difftest.log`，对照版见
`log/pr3966_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
