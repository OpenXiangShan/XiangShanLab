# #7137 复现经验

## 触发条件拆解

- issue 的核心是 mcontrol6 地址匹配的宽度截断，不是触发使能或权限路径。复现程序用 M 态、`mcontrol6` `M=1`、`LOAD=1`、`action=0`、`mstatus.MIE=1` 触发同一 `TriggerCmp`/`BaseTriggerIO` 50 位路径；若刻意照搬 issue 的 S 态 `s=1` 配置，首失败点会落在 S 态陷阱授权/deleg 配置而非宽度截断本身，调试成本更高。
- 设计四个 probe 做成判别矩阵：T0（EQ, `tdata2=EA`）为正常触发对照；T1（GE, `tdata2=2^50`）与 T2（LT, 同 `tdata2`）用互补的 GE/LT 把截断表现为“偷触发 + 漏触发”成对出现；T3（EQ, `tdata2=0x00f0000080001000`）验证低 50 位别名。T0 同时排除“功能未启用/配置无效”的替代解释。

## 自检与运行

- trap handler 只操作 CSR：读取 `mcause`/`mepc`，`mepc += 4` 后 `mret`，并在入口用 `tselect=0`/`tdata1=0` 禁用 trigger，避免 handler 自身再次命中或误改内存状态。
- 每项按“触发且 mcause=3 且 mepc 等于对应 probe 标签”记 1，未触发记 0，异常情况记 2；UART（0x40600004）输出 `RESULT: T0=... BUG_REPRODUCED`，自检正则匹配该行并以 `HIT GOOD TRAP` 结束。
- EMU 运行时使用 `--no-diff` 配合 UART 自检；每次运行强制 `--dump-wave-full` 到 `run/wave_full/`，完整波形约 2.44 GB，关键窗口在 `run/wave/`。

## 规范核验

- issue 文本写 “Section 5.7.13 mcontrol6”，实际 RISC-V Debug Specification v1.0 中 mcontrol6 为 §5.7.12（Match Control Type 6），`match` 的 XLEN 比较规则在同一节；`tdata2` 在 §5.7.3。引用规范前必须先核对正式版章节号与页码，不能直接沿用 issue 文本的章节号。
- Debug Specification 不在 ISA 卷缓存中；`/xs-riscv-manual` 覆盖 ISA 卷，本次直接取官方 v1.0 PDF 并记录 SHA256、印刷页与 PDF 页。

## 波形与证据

- 关键窗口只含 ROB commit 调试 PC、endpoint CSR/hcsr 快照与 UART（40 信号），未导出 TriggerCmp/trigger 内部信号；因此波形结论以目标 PC 的 trap 快照（`mcause=0x3`、`mepc=0x80000254`、`mtval=0x80001000`）与 UART RESULT 行闭环，截断机制由 RTL 源码与 T0-T3 行为差异共同支撑。
- 自动脚本首次因缺 `run/result.json` 与反汇编上下文把 C1/C3 判为 unknown；补齐记录并用 `--disasm` 重跑后 C1/C3 pass，C6 需人工依据 trap/CSR 快照复核为 pass。完成后用 `scripts/purge_full_waves.py` 清理完整波形并保留元数据。
