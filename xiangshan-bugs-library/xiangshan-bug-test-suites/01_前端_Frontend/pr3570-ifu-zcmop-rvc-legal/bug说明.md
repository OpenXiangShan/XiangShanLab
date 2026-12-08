# #3570 IFU 压缩指令扩展器：`c.mop.n`（Zcmop）被当成非法指令

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`cdb8dc62a0ab179f4c5aaa19a3a121f66631d7f5`
  （2024-09-13 19:24:37，“submodule(rocket-chip): fix Zcmop illegal instruction (#3570)”，
  author xu_zh）。该提交只把 `rocket-chip` 子模块从 `39821a349` 升到 `ad55d84d8`，
  子模块内对应提交为 `c888c7794c49b13bb691284fe5ee600d2400a9ba`
  （2024-09-12 14:58:31，author ngc7331，“fix(RVCDecoder, Zcmop): Zcmop instrs
  should be legal”），改动文件仅 `src/main/scala/rocket/RVC.scala`。
- 上游 PR：
  - https://github.com/OpenXiangShan/XiangShan/pull/3570
  - https://github.com/OpenXiangShan/rocket-chip/pull/10
- 清单条目（`build/manifest.tsv` 第 76 行 / 序号 75）：
  “出现 Bug 时的 RTL 版本号 `4b7045f65a43ad1d4632dee5f631f8592efbb732`”
- Bug 版本 emu：`emu-4b7045f65a43ad1d4632dee5f631f8592efbb732`
  （修复提交的直接父提交，`git rev-parse cdb8dc62^` = `4b7045f6`，
  `git log 4b7045f6..cdb8dc62` 只有本 PR 一个提交）
- 反向对照 emu：`emu-cdb8dc62a0ab179f4c5aaa19a3a121f66631d7f5`
  （即修复提交本身，build 目录里已存在）
- 测试程序：`pr3570_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3570_repro.baseline.log`、`pr3570_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：前端 / IFU / 压缩指令译码（rocket-chip `RVCDecoder`，经 `RVCExpander` 接入香山前端）
- **判定：`reproduced`**

## 缺陷（来自 diff）

香山自己不做 16 位指令的语义译码，IFU 的 `PreDecode` 里实例化 rocket-chip 的
`RVCExpander`（`src/main/scala/xiangshan/frontend/PreDecode.scala:282-302`），
扩展器内部的 `RVCDecoder.q1_ill` 决定 quadrant 1（低两位 `01`）的每条压缩指令
是否非法。`c.lui`（funct3=`011`）对应 `q1_ill` 的第 3 项：

```diff
--- a/src/main/scala/rocket/RVC.scala
+++ b/src/main/scala/rocket/RVC.scala
@@ -214,8 +214,10 @@ class RVCDecoder(x: UInt, xLen: Int, fLen: Int, useAddiForMv: Boolean = false) {
   def q1_ill = {
     def rd0 = if (xLen == 32) false.B else rd === 0.U
     def immz = !(x(12) | x(6, 2).orR)
+    def mop = !x(11) && x(7)
+    def lui_res = immz && !mop
     def arith_res = x(12, 10).andR && (if (xLen == 32) true.B else x(6) === 1.U)
-    Seq(false.B, rd0, false.B, immz, arith_res, false.B, false.B, false.B)
+    Seq(false.B, rd0, false.B, lui_res, arith_res, false.B, false.B, false.B)
   }
```

`rd` 是 `x(11,7)`，`immz` 表示 `c.lui` 的立即数为 0。改前只要 `immz` 就判非法；
改后只有 `immz && !mop` 才非法。`mop = !x(11) && x(7)` 恰好等于“`rd` 为奇数且
`rd[4]=0`”，即 `rd ∈ {x1,x3,x5,x7,x9,x11,x13,x15}`——这就是 RISC-V 非特权规范
20240411 §11.1 “Zcmop” 定义的 8 条 *may-be-operations* 提示指令。

Zcmop 编码（`c.lui xn, 0`，`n` 为奇数，`n ∈ 1..15`；NEMU `encoding.h`
`MATCH_C_MOP_N = 0x6081`、`MASK = 0xf8ff`）：

| 指令 | 编码 | 指令 | 编码 |
|------|------|------|------|
| `c.mop.1` | `0x6081` | `c.mop.9`  | `0x6481` |
| `c.mop.3` | `0x6181` | `c.mop.11` | `0x6581` |
| `c.mop.5` | `0x6281` | `c.mop.13` | `0x6681` |
| `c.mop.7` | `0x6381` | `c.mop.15` | `0x6781` |

规范要求这 8 条指令是**合法**的（作为 hint，架构状态不变）；而 `c.lui` 的
`imm=0` 且 `rd` 为偶数（非 0）时仍然是非法指令。

## 机制

改前路径（Bug）：

1. IFU 取到 16 位半字 `0x6081`，`RVCExpander` 按 `q1_ill(3)=immz=1` 置
   `io.ill`（`PreDecode.scala:300` 附近；`HasCExtension` 时
   `io.ill := decoder.ill`）；
2. `IFU.scala` 中 `f3_expd_instr = Mux(ill, io.in, io.out.bits)`——非法时**不做
   扩展**，把原始半字直接送进 ibuffer；`f3_ill` 接
   `io.toIbuffer.bits.illegalInstr`（`IFU.scala:948`）；
3. 后端 `DecodeUnit.scala:921`：
   `decodedInst.exceptionVec(illegalInstr) := exceptionII || io.enq.ctrlFlow.exceptionVec(EX_II)`，
   其中 `exceptionII` 包含 `selImm === SelImm.INVALID_INSTR`。原始半字零扩展成
   32 位 `0x00006081`，低 7 位 opcode=`0x01` 不是任何合法 32 位 opcode，于是
   `selImm=INVALID_INSTR` → 非法指令异常；
4. 提交时触发 cause=2（illegal instruction），`mepc`=该半字的 PC，
   `mtval`=指令半字 `0x6081`。

改后路径：`q1_ill(3)=0`，`RVCExpander` 正常扩展。`c.lui` 在 `immz` 时走
`zc` 分支（`zc = x(6,2)==0 && x(12,11)==0`）扩展成 `nop`，因此 8 条提示指令
既不陷入、也不改变任何寄存器。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：动态执行 `c.lui xn,0` 且 `rd` 为奇数、`rd<16`（即 `c.mop.n`）
- **C2**：该 16 位压缩指令进入前端的 RVC 展开/预译码路径
- **C3**：检查该指令是否被判为非法（改前错误地报 `cause=2`，改后应合法执行）

程序中另用 `c.lui`、`imm=0`、`rd` 为偶数作为阴性对照，该对照项本身不参与触发。

### 原始说明

- 动态执行任意一条 `c.mop.n`（即 `c.lui xn,0`，`rd` 为奇数且 `rd<16`）。
- 对照：`c.lui` 且 `imm=0`、`rd` 为偶数（本程序用 `0x6401`，rd=x8）在两版
  里都必须仍然非法——用来证明修复只放开了 Zcmop 定义的那 8 条，没有把整类
  `immz` 的 `c.lui` 一起放开。

## 测试程序

`pr3570_repro.S`（`-march=rv64gcv`，`.option rvc`；binutils 2.42 不认识
`zcmop`，Zcmop 指令一律用 `.2byte` 写死编码）：

- 启动：`sp=0x80300000`、`mtvec=m_trap`、PMP 全放开，打印 `START pr3570`。
- **对照组**：`0x80000036: .short 0x6401`（`c.lui x8,0`），`0x80000038` 处
  打印 `CTRL_ILLEGAL_OK`。trap 处理器只在 `s10==0`（还没遇到过 mop）时接受
  这一条：要求 `mcause=2`、`mepc==ctrl_insn`，然后把 `mepc` 改成 `ctrl_after`、
  `s10=1`、`mret`。若它没有陷入，程序会直接往下走并在 `puts` 阶段错位，
  实际表现为校验失败/异常行走 `bad` 路径。
- **触发组**：先给 8 个目标寄存器赋互不相同的值（ra=0x1111、gp=0x3333、
  t0=0x5555、t2=0x7777、s1=0x9999、a1=0xBBBB、a3=0xDDDD、a5=0xFFFF），
  然后 `0x80000072` 起连续 8 条 Zcmop：`0x6081 0x6181 0x6281 0x6381
  0x6481 0x6581 0x6681 0x6781`。
- **校验**：`0x80000082` 起逐条比较 8 个寄存器是否保持原值；全对打印
  `PASS pr3570 (c.mop.n legal, hints leave state unchanged)`，否则
  `FAIL pr3570 (c.mop.n changed architectural state)`。
- **trap 处理器**（`m_trap` @ `0x800000f0`）：`s10!=0`（已经过对照）或
  cause≠2 或 `mepc` 不是对照条目时走 `bad`，打印
  `BUG pr3570 (c.mop.n raised illegal instruction)` 并输出
  `mcause`/`mepc`/`mtval` 三个十六进制值，然后停机。
- 两条路径都以 `HIT GOOD TRAP`（`0x8000028a` 的自定义指令 `0x0000006b`）收尾，
  便于确认“程序正常跑完”，而不是仿真器被 `-C` 截断。

## 复现结果


| 项目 | 改前 (4b7045f6) | 改后 (cdb8dc62) |
|------|-----------------|-----------------|
| 对照 `c.lui x8,0` (0x6401) | `CTRL_ILLEGAL_OK`（照常陷入） | `CTRL_ILLEGAL_OK` |
| 8 条 `c.mop.n` | **`BUG pr3570`**：`mcause=0x2`、`mepc=0x80000072`、`mtval=0x6081`（第一条 `c.mop.1` 就陷入） | 全部执行，8 个寄存器保持原值 → `PASS pr3570` |
| 结束 | HIT GOOD TRAP @ `0x8000028a` | 同左 |
| instrCnt | 882 | 533 |
| cycleCnt | 13,689 | 11,768 |
| IPC | 0.064431 | 0.045292 |

同一版 emu 各复跑，输出、PC、instrCnt、cycleCnt 完全一致（可重复）。
两版指令数/周期数不同是因为改前在第一条 mop 就进入 trap 并打印 BUG+3 个十六进制
数（每个 UART MMIO 字符要花几千周期），改后则执行完 8 条提示指令和 8 组寄存器
校验再打印 PASS；这是控制流不同，不是性能差异。

## 波形证据


（同 bin 另有 baseline 的 9850–10050、9350–9560 两个窗口；每个 VCD 约
116–165 MB，分析完已删除。）关键信号在
`TOP.SimTop.l_soc.core_with_l2.core.backend.ctrlBlock.csrMod`：

| 周期（改前） | 信号 | 值 |
|--------------|------|----|
| 9550 | `io_trapInst_bits` | `0x0000000000006081`（提交的陷阱指令就是 `c.mop.1` 半字） |
| 9563 | `csr_io_csrio_exception_delay.io_in_bits_instr` | `0x0000000061816081`（trap 包里的原始指令字：低 16 位 `0x6081` + 相邻半字 `0x6181`） |
| 9564 | `csr_io_csrio_exception_delay.REG_bits_instr` | `0x61816081` |
| 9565 | `csr_io_csrio_exception_delay.REG_1_bits_instr` | `0x61816081` |
| 9568 | `diffArchEvent_module.dpic.io_exceptionInst` | `0x61816081`（提交给 difftest 的异常指令） |

改后：9500–10090 连续两个窗口内，上述 `io_trapInst_bits=0x6081`、
exception-delay 的非法指令字、以及 ibuffer 的 `illegalInstr` 脉冲**全部为 0**；
同一窗口里指令数据通路上仍能看到 `0x6081` 半字（204 处），说明这 8 条指令
确实流过了流水线，只是没有再被判非法。改前从头到尾 `0x6081` 只以“陷阱指令”
身份出现在 CSR/提交通路上。

说明：前端 `RVCExpander` 的 `ill` 位发生在取指阶段，比这里 dump 的提交/陷阱窗口
（约 9550–9568）早得多——UART 打印每个字符要停顿几千周期，取指与提交相距很远，
且 emu 的 VCD 是拍级增量采样，早期窗口难以稳定对齐到具体那一拍；因此本条目把
**提交侧的 CSR 陷阱 trace** 作为主证据：它直接给出了“哪条原始指令触发了非法指令
异常”，并与 `mtval=0x6081`、`mepc=0x80000072` 一一对应。

## 结论

`reproduced`。

- 正向：`emu-4b7045f6` 上程序打印 `BUG pr3570`，`mcause=0x2`、
  `mepc=0x80000072`（第一条 `c.mop.1` 的 PC）、`mtval=0x6081`，随后正常
  `HIT GOOD TRAP`；
- 反向：同一 bin 在 `emu-cdb8dc62` 上 8 条 `c.mop.n` 全部执行、寄存器不变，
  打印 `PASS pr3570` 并 `HIT GOOD TRAP`；
- 对照：rd 为偶数的 `c.lui x8,0`（`0x6401`）在两版上都仍然触发
  `CTRL_ILLEGAL_OK`，证明修复精确限定在 Zcmop 的 8 条奇数 rd 编码上；
- 波形：改前提交侧 CSR 异常通路明确携带 `0x6081`/`0x61816081`，改后同窗口
  无任何非法指令/陷阱信号。

## 备注

- binutils 2.42 不支持 `zcmop`，`.2byte 0x6081` 等写法是唯一可移植的汇编方式；
  `objdump` 对这四个 32 位字也只会显示 `.word 0x61816081` 等原始编码。
- `c.mop.n` 的判定条件写成 `!x(11) && x(7)` 依赖位域：`x(11)` 是 `rd[4]`、
  `x(7)` 是 `rd[0]`，所以只有 `rd<16` 且 `rd` 为奇数才成立；`rd=x0` 仍被
  `rd0` 挡掉，`rd` 为偶数或 ≥16 的 `c.lui imm=0` 仍然非法（对照条目即验证这点）。
- 修复后这 8 条指令扩展为 `nop`，因此本程序用“8 个寄存器值不变”作为
  “hint 不改变架构状态”的正向判据；如果哪天实现改成扩展成别的指令，只要
  寄存器仍不变、不陷入，本判据依然成立。
- 未使用 2024-07 的 July emu（RTL `a58cad68d`）；两版 emu 均由本 PR 的
  manifest 版本直接提供，二者之间只有本 PR 一个提交。
- 波形/探针文件只在 `/tmp`（`/tmp/pr3570/`），分析后 VCD 已删除，未归档。
