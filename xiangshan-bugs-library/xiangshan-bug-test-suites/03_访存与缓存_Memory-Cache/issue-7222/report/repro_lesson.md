# #7222 复现经验

- 程序与判定：issue 提供的两个 `.S` 自检程序可直接使用；它们以 `.word 0x0000006b` 退出，emu 统一打印 `HIT GOOD TRAP`，因此不能以该字样判通过，必须依据终端 PC 区分 `bug_mtval_is_pc`（0x800000c0/0x800000d4，a0=1）与 `pass_trap`（0x800000d0/0x800000e4，a0=0）分支。
- 精确复现要素：使用 commit `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`、`DefaultConfig`、1 核的 trace-enabled EMU，并加 `--no-diff --ram-size=256MB -I 100000 -C 30000`；两次运行分别 49 指令/8,551 周期与 54 指令/8,554 周期，终端 PC 与 issue 报告一致。
- 波形与元数据：每次运行都采集完整波形并由 wave_analyze.py 生成关键窗口；清理完整波形后保留路径/字节数/SHA256/清理原因元数据，并在 `run/result.json:wave` 与报告间保持一致。
- 源码与规范：根因在 `mem/lsqueue/LoadMisalignBuffer.scala` 与 `StoreMisalignBuffer.scala` 未保存 `resp.uop.trigger`（向量写回硬编码 `TriggerAction.None`），再经 `Rob.scala` 的 `isPcBkpt` 与 `TrapEntryMEvent.scala` 的 `tvalFillPc` 影响 mtval/stval/vstval；规范判定依据 Privileged v20260120 §3.1.16（印刷页 52 / PDF 页 59）。
