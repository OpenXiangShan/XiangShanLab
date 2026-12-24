# #5772 带程序复现 · reproduced

核心bug:VecExceptionGen 的寄存器组对齐检查 regNumIllegal 仅对 FuType.isVArithMem 生效，而 vmv4r.v 被译码为不属于 vecArithOrMem 的 FuType.vmove，导致保留的错位寄存器编码未触发非法指令异常而被当作正常搬移提交并污染 v12–v15。

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `fb0b7e3ea72c1882af20956686346f33374d81cd` · Config `MinimalConfig`/`MinimalConfig` · EMU `matched` · `artifacts/emulator/emu-fb0b7e3ea72c1882af20956686346f33374d81cd-MinimalConfig`
参考模型：nemu `d046c0e9d6560f9c2f068e3973c9a7f904d6881c`（`artifacts/references/ready-nemu.so`）

候选程序 1 个 · 实际运行 1 次
- `vmv4r_illInstr` 反汇编：`case/programs/disasm/vmv4r_illInstr.disasm`

## 运行结果

- `vmv4r_illInstr`（raw，`source/vmv4r_illInstr_mismatch.zip:vmv4r_illInstr.img`）× nemu → `diff_mismatch`（退出码 1）
  - a2 different at pc=0x0080001064：right=0x87eb36fffea73e95，wrong=0x0000000000000002
  - mode different at pc=0x0080001064：right=0x0000000000000003，wrong=0x0000000000000001
  - mstatus different at pc=0x0080001064：right=0x8000040a001c6ea0，wrong=0x8000000a001c66a8
  - mtval different at pc=0x0080001064：right=0x000000009f61b657，wrong=0x00000000a6a12b77
  - v12_low different at pc=0x0080001064：right=0x8964019d2bd1739b，wrong=0xcfb2c6bd25abb156
  - v12_high different at pc=0x0080001064：right=0xa4e8f60740c944d8，wrong=0x7a6fefe30792e1da
  - v13_low different at pc=0x0080001064：right=0x45b6583a816f7493，wrong=0xf86e2090449e99c1
  - v13_high different at pc=0x0080001064：right=0x0c2a5659a00bb137，wrong=0x6377277f0c551142
  - v14_low different at pc=0x0080001064：right=0x8cfe6c24a1f62611，wrong=0xcca0b0563ab9386f
  - v14_high different at pc=0x0080001064：right=0x2035d6cc35bf796f，wrong=0x194a85b869ac6cd8
  - v15_low different at pc=0x0080001064：right=0x401e96a4bb4814d3，wrong=0xddc418b4b87caf18
  - v15_high different at pc=0x0080001064：right=0x2803a0f8890439c9，wrong=0xd1aec8a056e89de2

实际 difftest 在 `0x80001064` 报出上述 12 项不同后 `Core 0: ABORT at pc = 0x8000022c`，`instrCnt=208`，`cycleCnt=1988`。
运行命令：`artifacts/emulator/emu-fb0b7e3ea72c1882af20956686346f33374d81cd-MinimalConfig -i case/programs/bin/vmv4r_illInstr.bin --diff artifacts/references/ready-nemu.so -I 100000 -C 200000 --dump-wave-full --wave-path=run/wave_full/vmv4r_illInstr-nemu.vcd`
日志：`run/runs/vmv4r_illInstr-nemu/emu.log`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：目标指令、PC、编码与 vd/vs2 均与 issue 完全一致；NEMU 对保留的错位编码按非法指令处理，而 DUT 将其提交为搬移并导致 difftest 分叉；RTL 源码确认对齐检查被 `FuType.vmove` 排除在 `isVArithMem` 之外而失效。）
- Issue 期望：执行 `vmv4r.v v12, v22`（PC `0x80001064`，编码 `0x9f61b657`）时，因 vs2=v22 不满足 NREG=4 的寄存器组对齐要求（22 mod 4 != 0），应触发非法指令异常（mcause=2，mepc=0x80001064，mtval=0x9f61b657），且不更新 v12–v15。
- 实际观察：匹配 commit `fb0b7e3ea72c1882af20956686346f33374d81cd` 的 MinimalConfig EMU 在 PC `0x80001064` 提交 inst `9f61b657`（wen=1，dst=12），difftest 在该 PC 报出 a2/mode/mstatus/mtval 及 v12–v15 共 12 项不同（mtval right=`0x9f61b657`，wrong=`0xa6a12b77`），随后 ABORT at pc=`0x8000022c`，instrCnt=208，cycleCnt=1988。
- 理由：目标指令、PC、编码与 vd/vs2 均与 issue 完全一致；NEMU 对保留的错位编码按非法指令处理（mtval 记录该指令编码），而 DUT 将其提交为 v22–v25 到 v12–v15 的搬移，导致模式/CSR/向量寄存器分叉。RTL 源码确认 VecExceptionGen 的对齐检查逻辑被 `FuType.vmove` 排除在 `isVArithMem` 之外，导致检查失效。
- 替代解释：无。除原报告者工作树 dirty=1 与本次静态构建 dirty=0、EMU_THREADS 线程数不同外，同一 RTL commit、同一 MinimalConfig、同一原始 BIN 重现出相同的失败 PC、差异寄存器集合与 mtval 期望值。微架构实现本可在保留编码上做未定义行为，但 NEMU/difftest 平台约定与 XiangShan 自身 decode 检查意图均要求触发非法指令；issue 亦标记为 confirmed。
  - 证据：`L5: Core  0's Commit SHA is: fb0b7e3ea7, dirty: 0`
  - 证据：`L60: [30] commit pc 0000000080001064 inst 9f61b657 wen 1 dst 12 data 0000000080001064 idx 02e`
  - 证据：`L87: mcause: 0x0000000000000002      mepc: 0x0000000080001064     mtval: 0x000000009f61b657`
  - 证据：`L185:      a2 different at pc = 0x0080001064, right = 0x87eb36fffea73e95, wrong = 0x0000000000000002`
  - 证据：`L188:   mtval different at pc = 0x0080001064, right = 0x000000009f61b657, wrong = 0x00000000a6a12b77`
  - 证据：`L197: Core 0: ABORT at pc = 0x8000022c`
  - 证据：`L198: Core-0 instrCnt = 208, cycleCnt = 1,988, IPC = 0.104628`

## RTL 分析与程序来源

- 根因源码（commit `fb0b7e3ea72c1882af20956686346f33374d81cd`）：
  - `src/main/scala/xiangshan/backend/decode/VecDecoder.scala:359-362`：`VMV4R_V -> OPIVI(FuType.vmove, VmoveType.vmv4r, ..., UopSplitType.VEC_MVNR, src1 = SrcType.no)`。
  - `src/main/scala/xiangshan/backend/fu/FuType.scala:47,117-121,201`：`vmove` 属于 `vecMove`，而 `vecArithOrMem = vecArith ++ vecMem`，`isVArithMem = FuTypeOrR(fuType, vecArithOrMem)` 不包含 `vmove`。
  - `src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:53,158-164,240-262,299`：`vmwWholeInst` 包含 `VMV4R_V`，`vs2Emul/vdEmul` 已用 `NFtoLmul(inst.IMM5_OPIVI(2,0))` 得到 NREG=4 的 EMUL=4，但 `regNumIllegal = isVArithMem && (vs1NotAlign || vs2NotAlign || vdNotAlign)` 对 `vmv4r.v` 恒为 false，导致 `io.illegalInst` 中的对齐检查被屏蔽。
- 程序来源：原始附件 `case/attachments/program-01.S` 与 zip 内 `vmv4r_illInstr.S` 一致；`case/programs/bin/vmv4r_illInstr.bin` 为原始 raw 镜像，`case/programs/elf/vmv4r_illInstr.elf` 为从 `.s` 重建的 ELF（`elf_kind=reconstructed`），对应汇编源码 `case/programs/src/vmv4r_illInstr.s`。
- 编译/链接命令：`TOOLCHAIN_BIN=<riscv64-unknown-elf toolchain bin dir> bash case/programs/src/build.sh <isolated-output-dir>`；重建 BIN 与原始 BIN 逐字节一致（`cmp -s` 通过，SHA256 均为 `2acb8356635666307bbf68f9000c8c95557ede39c1d4a3138a60b066ec81a58d`）。

## 结论

`reproduced`：匹配 commit、MinimalConfig 与 1 核的 trace-enabled EMU 使用原始 BIN 复现了 issue 描述的 difftest 分叉；语义复核确认是运行时 RTL 缺陷，`is_rtl_bug=true`，波形一致性判定为 `consistent`（见 `report/wave_analysis_report.md`），无缺失项，满足交付门禁。

产物目录 `.` · [result.json](../run/result.json)
