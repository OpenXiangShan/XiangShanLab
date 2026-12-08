# #3703 CSR：分发给 PMP/PMA 的影子写必须经过 CSR 合法写门控

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`676ddb733994a3753a7a33a90de20f47b55ac140`
  （2024-10-09 14:20:59 +0800，Xuan Hu，
  “fix(CSR): fix shadow write to PMA and customize CSRs (#3703)”），
  2 个文件、+5/−1：
  `backend/fu/NewCSR/NewCSR.scala`、`backend/fu/wrapper/CSR.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3703
- 清单条目（`build/index_101_200.tsv` 序号 120）：
  “出现 Bug 时的 RTL 版本号 `0861ab05260a78eb5a68785beed5ebf2989ab6fe`”
- Bug 版本 emu：`emu-0861ab05260a78eb5a68785beed5ebf2989ab6fe`
  （292,536,328 B，md5 `a3e7d7e0055f7e713f4bb2e513ee51a7`）
- 反向对照 emu：`emu-676ddb733994a3753a7a33a90de20f47b55ac140`
  （292,524,856 B，md5 `5981324a5185ec50526114d77a197715`）
- 测试程序：`pr3703_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3703_repro.baseline.log`、`pr3703_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / CSR / distributed CSR（PMP-PMA 影子寄存器）

## 缺陷（来自 diff）

改前（`0861ab05`）`CSR.scala` 把 CSR 指令的裸写使能直接分发给前后端
（包括 `memBlock` 里 PMP/PMA 模块持有的那份 PMP 影子）：

```scala
// CSR.scala
custom.distribute_csr.w.valid := csrWen
```

`csrWen = valid && (CSRRW || CSRRS/CSRC 且 rs1 != 0)`，**不包含**
`permitMod.io.out.hasLegalWen`。而架构副本在 NewCSR 里是过 legality 的：

```scala
pmpEntryMod.io.in.wen := wenLegal
```

PMP 模块对分发写不做任何检查：

```scala
MaskedRegMap.generate(mapping, w.bits.addr, rdata, w.valid, w.bits.data)
```

于是 S 态执行 M-only 的 `csrw pmpcfg0, zero`（架构上必须报
illegal-instruction、且不改任何 CSR）时：架构副本不变，影子 PMP 却被清零，
此后内存流水线的取指/访存按“无任何 PMP 条目”执行。

修复（`676ddb73`）把合法写使能从 NewCSR 引出，并用它代替裸 `csrWen`：

```scala
// NewCSR.scala
val distributedWenLegal = Output(Bool())
...
io.distributedWenLegal := wenLegal
// CSR.scala
custom.distribute_csr.w.valid := csrMod.io.distributedWenLegal
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：先建立一条“全放行”的 PMP 条目（entry 0 = TOR [0, 2^46), R/W/X）， 让 S 态代码能正常取指/访存；
- **C2**：在 **S 态**对 PMP CSR 做一次非法写（`csrw pmpcfg0, zero`）， 架构副本应保持不变；

### 原始说明

1. 先建立一条“全放行”的 PMP 条目（entry 0 = TOR [0, 2^46), R/W/X），
   让 S 态代码能正常取指/访存；
2. 在 **S 态**对 PMP CSR 做一次非法写（`csrw pmpcfg0, zero`），
   架构副本应保持不变；
3. 改前影子 PMP 的 entry 0 变成 A=OFF，等于**没有任何 PMP 权限**：
   紧接着的第一次取指即 instruction access fault（mcause 1），
   或者后续访存报 load/store access fault；
4. 改后分发写被 legality 拦住，影子 PMP 不变，程序按原样继续。

## 测试程序

`pr3703_repro.S`：

1. M：`mtvec=m_trap`；PMP entry 0 = TOR [0, 2^46) R/W/X；`medeleg=0`；
   `mstatus.MPP=S`；打印 `pmpcfg0`；`mret` 进 S；
2. S：`lw s1, sdata`（合法性冒烟，应为 `0x12345678`）；执行
   ```asm
   csrw pmpcfg0, zero        # S 态非法：PMP CSR 是 M-only
   ```
   然后 `lw s2, sdata`、打印 `ld2`，`ecall` 回 M；
3. M handler：
   - `mcause=2`（illegal instruction）：`mepc += 4`，`mret`（静默恢复）；
   - `mcause=9`（ecall）：读架构副本 `pmpcfg0`，打印 `ld1/ld2/pmpcfg0`，
     判定 `ld1==ld2==0x12345678 && pmpcfg0==0x0f`；
   - 其他 cause（典型是 1/5/7 的 access fault）：打印 `M_TRAP
     mcause/mepc` 和 `BUG`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `0861ab05` | `pmpcfg0 0x0f`；`IN_S`；`ld1 0x12345678`；随后 `M_TRAP mcause 0x1`，`mepc 0x800000a8`；`BUG pr3703 illegal CSR write leaked into the distributed PMP copy` | HIT GOOD TRAP，pc 0x80000302，instrCnt 1,219 / cycleCnt 15,807 / IPC 0.077118 |
| fix emu `676ddb73` | `pmpcfg0 0x0f`；`IN_S`；`ld1 0x12345678`；`ld2 0x12345678`；`REPORT`：`ld1/ld2 0x12345678`，`pmpcfg0 0x0f`；`PASS pr3703 illegal CSR write did not update the distributed PMP copy` | HIT GOOD TRAP，pc 0x80000302，instrCnt 1,625 / cycleCnt 18,096 / IPC 0.089799 |

- `0x800000a4` 是 `csrw pmpcfg0, zero`（`3a001073`），`mepc 0x800000a8`
  是紧随其后的 `s_after` 第一条指令 `auipc t0, 0`：bug 版第二条 `lw`
  还没执行，**取下一条指令**就被影子 PMP 拒绝（mcause 1）；
- fix 版同一条非法写之后照常执行 `lw s2` 并返回 M，架构副本仍是 `0x0f`；
- 两版 `ld1` 与初始 `pmpcfg0` 输出相同，差异只出现在非法写之后。

## 波形证据

本项没有取波形：`mcause=1` 就是 diff 改动点的直接结果。信号路径是

`NewCSR.wenLegal`（改前根本没用上）→ `CSR.scala` 的
`custom.distribute_csr.w.valid`（改前是裸 `csrWen`）→ `memBlock` 内
PMP/PMA 模块的 `MaskedRegMap.generate(..., w.valid, w.bits.data)` →
影子 PMP entry 0 的 cfg 被清零（A=OFF）→ 下一次取指的 PMP 检查失败 →
TrapEntry `mcause=1`。

## 结论

**`reproduced`**（已复现）。

- bug 版本：S 态的非法 `csrw pmpcfg0` 虽不改架构副本，却把分布式 PMP
  影子清零，紧接着的取指立即报 instruction access fault（`mcause 1`，
  `mepc 0x800000a8`）；
- 修复版本：分发写由 `wenLegal` 门控，非法写完全不影响影子 PMP，
  程序继续执行到 `ecall`，两次 load 都成功、`pmpcfg0` 仍为 `0x0f`；
- 机制与 diff 逐字对应：`distribute_csr.w.valid` 从 `csrWen` 改为
  `csrMod.io.distributedWenLegal`（即 `wenLegal`）。

## 备注

- `0861ab05` 是 `676ddb73` 的父提交（它本身是 #3704 的修复），
  与 `index_101_200.tsv` 的 bug/fix 对应一致。
- 架构侧的 illegal-instruction（cause 2）由 `m_illegal` 静默推进 `mepc`；
  日志里最终看到的 `M_TRAP mcause 1` 是之后取指被影子 PMP 拒绝，
  两件事互不冲突。
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出。
