# #5772 复现经验

- 复现对象：`vmv4r.v v12, v22`（PC `0x80001064`，编码 `0x9f61b657`）在 kmhv3 commit `fb0b7e3ea72c1882af20956686346f33374d81cd`、MinimalConfig、1 核的 trace-enabled EMU 上触发 `diff_mismatch`：difftest 报出 `a2/mode/mstatus/mtval` 与 `v12–v15` 共 12 项不同后 `ABORT at pc = 0x8000022c`（`run/runs/vmv4r_illInstr-nemu/emu.log`）。
- 根因定位要点：`VecDecoder.scala:359-362` 把 `VMV4R_V` 译码成 `FuType.vmove`；`VecExceptionGen.scala:53,240-262,299` 已用 `NFtoLmul(inst.IMM5_OPIVI(2,0))` 计算 NREG=4 的 EMUL 并算出 `vs2NotAlign`，但 `regNumIllegal` 被 `isVArithMem` 门控，而 `FuType.scala:201` 的 `isVArithMem` 只覆盖 `vecArith ++ vecMem`，不含 `vecMove`，所以 vmv1r/2r/4r/8r 的 reserved 对齐检查整体失效。
- 规范判定要点：Volume I `v20260120` §31.16.6（printed p.369 / PDF p.388）与 §31.3.4.2（printed p.284 / PDF p.303）规定错位寄存器编码为 reserved，但 §2.2（printed p.25 / PDF p.44）规定 reserved 指令解码行为 UNSPECIFIED、平台可决定；因此规范判定为 `ambiguous`，真实 RTL 缺陷结论依赖 NEMU 参考 trap、RTL 自身检查失效与 issue confirmed 状态。
- 波形一致性要点：自动 C6 只检查 `mcause/mepc/mtval` 发生变化的 trap 快照，漏掉 `mret` 只改变 `mstatus/privilegeMode` 的快照。完整波形直接查询显示 cycle 2013 `mstatus=0x8000000a001c66a8`、`privilegeMode=0x1`、`mtval=0xa6a12b77` 与 difftest DUT 实际值一致，cycle 2037 ROB lane0 提交目标 PC/指令且 `ldest=12`、`realDestSize=4`，据此人工复核修正 C6 为 pass、一致性为 `consistent`。
- 程序来源要点：附件仅有 raw BIN 与 `.s`；从 `.s` 重建 ELF 必须标为 `reconstructed`，并验证重建 BIN 与原始 BIN 逐字节一致（`cmp -s` 通过，`case/programs/bin/vmv4r_illInstr.bin`）。
