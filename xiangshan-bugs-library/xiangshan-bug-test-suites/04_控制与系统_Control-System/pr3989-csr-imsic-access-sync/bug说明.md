# #3989 CSR→IMSIC 访问同步（csrAccess 未随寄存后的 wdata 对齐）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`df65a16a46f648caef4df76bc621ebb5630dbaa8`
  （2024-12-09 09:54:44 +0800，Zhaoyang You，
  “fix(csr, imsic): sync CSR access imsic (#3989)”），
  1 个文件、+1/−1：`backend/fu/NewCSR/NewCSR.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3989
- 清单条目（`build/desc_101_200.tsv` 序号 177）：
  “CSR read/write access (ren ∨ wenLegal) (A) ∧ csrAccess sent to IMSIC
  combinationally (not registered) (B) ⇒ IMSIC sees csrAccess in a different
  cycle than the actual CSR access ⇒ IMSIC CSR access sync and ...”
- Bug 版本 emu：`emu-7d20eb3bd11035e82be160a13c8a11f3cb590f2b`
  （292,429,048 B，md5 `606106a7c240286028b87f050b52fd1d`）
- 反向对照 emu：`emu-df65a16a46f648caef4df76bc621ebb5630dbaa8`
  （292,205,936 B，md5 `be7ae9190711f3f8d3b8077e8022c72f`）
- 测试程序：`pr3989_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3989_repro.baseline.log`、`pr3989_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出）
- 类别：`backend` / NewCSR / IMSIC（AIA）CSR 写通路

## 缺陷（来自 diff）

```scala
// NewCSR.scala（改前）
private val csrAccess = wenLegal || ren
// NewCSR.scala（改后）
private val csrAccess = wenLegalReg || RegNext(ren)
```

`csrAccess` 直接驱动 `toAIA.addr.valid`（即 IMSIC 的 `i_csr_addr_vld`）。
而送给 IMSIC 的写数据/操作码是**寄存一拍**的：

```scala
toAIA.wdata.bits.op   := RegNext(io.in.bits.op)
toAIA.wdata.bits.data := RegNext(io.in.bits.src)
```

aia 子模块 `imsic_csr_reg.sv` 只有在 `i_csr_addr_vld` 与
`i_csr_wdata_vld` **同一拍**有效时才提交写：

```systemverilog
assign csr_wdata_vld = i_csr_wdata_vld & csr_rd;   // csr_rd = i_csr_addr_vld
...
else if (csr_wdata_vld) begin
    ...
    EITHRESHOLD_OFF: eithreshold[intp_file_sel] <= csr_wdata_mux;
```

改前的 `csrAccess` 用的是**组合的** `wenLegal`/`ren`，比寄存后的
wdata 早一拍到达 IMSIC：写指令在其第一个有效周期就拉起 addr_vld，
此时 `RegNext(op/src)` 还是上一条 CSR 指令（或无效值）的东西；
下一拍 addr_vld 已撤销。于是孤立的 mireg 写要么被丢弃，要么用
上一拍的陈旧数据写入。修复把 `csrAccess` 改成
`wenLegalReg || RegNext(ren)`，与寄存后的 wdata 同拍对齐。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：M 态、`miselect = 0x72`（EITHRESHOLD，RW 且可回读）， 经过若干 NOP 让 CSR 流水排空；
- **C2**：之后再 `csrr mireg` 回读同一寄存器。

### 原始说明

1. M 态、`miselect = 0x72`（EITHRESHOLD，RW 且可回读），
   经过若干 NOP 让 CSR 流水排空；
2. 执行**单条** `csrw mireg`（`csrw 0x351, t0`）：写指令在第一个有效
   周期即被 NewCSR 接收（`state == s_idle`、ready 为高），
   T 拍 `csrAccess` 组合有效，而 T-1 拍没有同一条 mireg 写可寄存，
   写数据/操作码与 addr_vld 错位；
3. 之后再 `csrr mireg` 回读同一寄存器。

## 测试程序

`pr3989_repro.S`：

1. 安装 M trap handler（打印 `UNEXPECTED_TRAP`）；
2. PMP 全开（防止 PMP 干扰；M 态本可绕过）；
3. `csrw 0x350, 0x72` 选中 EITHRESHOLD，随后 32 条 NOP；
4. `li t0, 5; csrw 0x351, t0`——把 eithreshold 写成 5；
5. 16 条 NOP 后 `csrr t1, 0x351` 回读，打印；等于 5 打
   `PASS pr3989`，否则打 `BUG pr3989`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `7d20eb3b` | `pr3989 mireg[miselect=0x72] = 0x0000000000000000`；`BUG pr3989 IMSIC eithreshold write was lost/corrupted (read-back != 5)` | exit 0 |
| fix emu `df65a16a` | `pr3989 mireg[miselect=0x72] = 0x0000000000000005`；`PASS pr3989 IMSIC eithreshold write reached the interrupt file` | exit 0 |

- bug 版：mireg 写被完全丢弃（回读 0），与“addr_vld 早于寄存 wdata、
  写时 op 还是上一拍的无效值（op=00 被 IMSIC 判为非法写）”一致；
- fix 版：`csrAccess` 延迟一拍后与 `RegNext(op/src)` 对齐，写正确落地。

## 结论

**`reproduced`**（已复现）。

- 改前：一条孤立的 `csrw mireg` 写 IMSIC 寄存器不生效（回读 0），
  写入通路与 CSR 访问使能错拍；
- 改后：同一程序回读得到写入值 5；
- 两版差异逐位对应 diff 的 `wenLegal || ren` →
  `wenLegalReg || RegNext(ren)`。
