# #6168 复现经验

- 缺陷类型：向量 fault-only-first 加载的非首元素 debug load watchpoint 在 `VMergeBuffer` 写回合并时被丢弃，`vl` 被缩减，Debug Mode trap 事件丢失。
- 关键证据：`run/runs/fof_debug_trigger.bin-selfcheck/emu.log:11` 同时记录 trigger CSR 读回值与 `vl_before=4`、`vl_after=1`；`run/wave/fof_debug_trigger.bin-selfcheck_window.vcd` 与 `run/wave/text/fof_debug_trigger.bin-selfcheck_events.txt` 确认 `vle8ff.v` 在 `0x80000068` 退休提交且 UART 输出与日志一致。
- 最小构造：用 `vsetvli e8,m1` + 16 字节对齐 `fof_buf` 的 `vle8ff.v`，配合 JTAG 驱动在 Debug Mode 配置 `mcontrol6`（`dmode=1`、`action=1`、`load=1`、`m=1`、`match=0`），`tdata2=fof_buf+1`，即可稳定触发。
- 注意点：该 issue 的调试触发器依赖 Debug Mode（`dmode=1`），必须通过 JTAG 进入 Debug Mode 配置并回读，再 `dret`/`resume` 到 M-mode 执行向量指令；程序内自检以 `good_trap` 作为发现 bug 的终止信号。
- 规范依据：Unprivileged ISA v20260120 §31.7.7 明确要求 FOF 非首元素 debug data-watchpoint 不缩减 `vl` 而应触发 debug trap；Debug Spec 1.0 §5.2、§5.5.2、§5.7.12 支撑 action/mcontrol6/组合访存语义。
