# #5772 RISC-V 规范分析

## 结论摘要

- 规范判定：`ambiguous`
- 置信度：`high`
- 对应运行证据：`run/runs/vmv4r_illInstr-nemu/emu.log`（PC `0x80001064`，编码 `9f61b657`）；RTL `src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:262`、`VecDecoder.scala:361`、`FuType.scala:117-121,201`（commit `fb0b7e3ea72c1882af20956686346f33374d81cd`）

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture, `v20260120 Official Release`（edition_status=`latest_verified`，经 `/xs-riscv-manual` 校验为最新正式版），https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf
- 卷/章节：Volume I §31.16.6 Whole Vector Register Move
- 页码：手册第 369 页 / PDF 第 388 页（小节标题起自手册第 368 页 / PDF 第 387 页）
- 规范原文：
  > The value of NREG must be 1, 2, 4, or 8, and values of simm[4:0] other than 0, 1, 3, and 7 are reserved.
  >
  > The source and destination vector register numbers must be aligned appropriately for the vector register group size, and encodings with other vector register numbers are reserved.
- 规范要求：`vmv<nr>r.v` 的 NREG 只能取 1/2/4/8；源和目的向量寄存器编号必须按 NREG 对应的寄存器组大小对齐，不满足对齐的寄存器编号编码为 reserved。

补充依据：

- Volume I §31.3.4.2 Vector Register Grouping (vlmul[2:0])，手册第 284 页 / PDF 第 303 页：
  > When LMUL=4, the vector register group contains four vector registers, and instructions specifying an LMUL=4 vector register group using vector register numbers that are not multiples of four are reserved.
- Volume I §2.2 Base Instruction Formats，手册第 25 页 / PDF 第 44 页：
  > The behavior upon decoding a reserved instruction is UNSPECIFIED.
  >
  > Some platforms may require that opcodes reserved for standard use raise an illegal-instruction exception. Other platforms may permit reserved opcode space be used for non-conforming extensions.

## 行为对比

- Issue/架构期望：PC `0x80001064` 执行 `0x9f61b657`（`vmv4r.v v12, v22`，vd=12 对齐，vs2=22 不满足 4 对齐）时应触发非法指令异常（NEMU 参考：mcause=2，mepc=0x80001064，mtval=0x9f61b657），不修改 v12–v15。
- 实际 RTL 行为：XiangShan 在 PC `0x80001064` 提交该指令（commit trace `[30] commit pc 0000000080001064 inst 9f61b657 wen 1 dst 12`），执行 v22–v25 → v12–v15 的搬移，未触发异常；difftest 报 `a2`/`mode`/`mstatus`/`mtval`（right=`0x9f61b657`，wrong=`0xa6a12b77`）及 v12–v15 共 12 项不同后 ABORT。
- 偏差与证据：`run/runs/vmv4r_illInstr-nemu/emu.log:60,87,188`；反汇编 `case/programs/disasm/vmv4r_illInstr.disasm` 中 `80001064: 9f61b657 vmv4r.v v12,v22`。RTL 中 `VecDecoder.scala:361` 将 `VMV4R_V` 译码为 `FuType.vmove`；`VecExceptionGen.scala` 中 `vs2Emul/vdEmul` 通过 `NFtoLmul(inst.IMM5_OPIVI(2,0))` 已正确得到 NREG=4 对应 EMUL=4，`RegNumNotAlign(inst.VS2, vs2Emul)` 也会算出 vs2 不对齐，但 `VecExceptionGen.scala:262` 的 `regNumIllegal` 被 `isVArithMem` 门控，而 `FuType.scala:201` 的 `isVArithMem` 只覆盖 `vecArithOrMem = vecArith ++ vecMem`，不含独立的 `vecMove`（`FuType.scala:47,120`），导致该检查对 vmv1r/2r/4r/8r 全部失效。

## 判定与推理

- 为什么不构成直接的强制规范违背：RVV 规范确实把错位寄存器编号的 `vmv4r.v` 定义为 reserved，但 Volume I §2.2 明确规定解码 reserved 指令时的行为 UNSPECIFIED，并允许平台要求或允许不触发非法指令异常；§21 相关说明也指出对 reserved 编码触发非法指令异常始终是合法行为，但文本本身未强求所有实现必须 trap。因此不能仅凭“reserved”条款断言强制性的非法指令异常规范违背，整体判定记为 `ambiguous`。
- 是否属于实现定义、未规定、扩展或 draft 行为：`vmv4r.v` 与寄存器组对齐要求是已批准 RVV 1.0 正式文本（v20260120 第 31 章），非 draft；reserved 编码的解码行为属于 §2.2 的 UNSPECIFIED/平台相关范畴。
- 仍然构成真实 RTL bug 的依据：(1) NEMU 参考模型（commit d046c0e9）对该编码触发非法指令异常并记录 mtval，difftest 平台约定据此判定 RTL 错误；(2) XiangShan 自身 `VecExceptionGen` 明确设计并计算了 `regNumIllegal` 与 `NFtoLmul(IMM5_OPIVI)` 对齐检查，却因 `FuType.vmove` 未纳入 `isVArithMem` 而整体失效，属于译码门控缺陷；(3) issue 标记 `type: bug/confirmed`，维护者评论确认 kunminghu-v3 仍在开发重构、当前存在 bug。
- 替代解释或反例：不能以“实现可在 reserved 编码上执行任意行为”把该现象解释为完全符合设计预期，因为 XiangShan 的检查逻辑已写好但被错误地门控掉，且与参考模型/平台 trap 期望不一致；不过若平台明确选择不 trap reserved 编码，则仅从 ISA 文本无法强制判错，这也是本报告将规范判定保留为 ambiguous 的原因。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.16.6（printed 369 / PDF 388）、§31.3.4.2（printed 284 / PDF 303）、§2.2（printed 25 / PDF 44）。
- 未核对 / 待确认：未逐一验证其他向量指令（vmv1r/2r/8r、vsm4r.vs 等）的 reserved 对齐路径；未找到 XiangShan 平台规范文件明确声明 reserved 指令 must-trap，平台期望依据为 NEMU 参考模型与 RTL 自身译码检查。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=388
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=303
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=44
- `case/programs/disasm/vmv4r_illInstr.disasm`
- `src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala`
- `src/main/scala/xiangshan/backend/decode/VecDecoder.scala`
- `src/main/scala/xiangshan/backend/fu/FuType.scala`
