# #6747 复现经验（repro_lesson）

- 缺陷模式：action=0 execute trigger 的抑制/放行条件（`triggerCanRaiseBpExp`，依赖 `mstatus.MIE`/`sstatus.SIE`）在取指/预译码阶段用组合信号生成。如果 CSR 写只改变 MIE/SIE 而不触发 `flushPipe` 或前端重取指，已预取的下一条目标指令会带着写入前的旧 trigger tag 进入流水线。
- 最小复现应按成对方向设计：同一触发配置下 `csrs mstatus/sstatus` 置位（0→1）应允许 breakpoint（A-n0/SA-n0），`csrc` 清位（1→0）应抑制 breakpoint（B-n0/SB-n0）；`csr` 与 `bp_target` 必须紧邻，目标挂在已预取路径上。S 态场景还需 `medeleg=0x8` 与 mret 设置。
- 验证核心判据是目标指令是否发生 breakpoint（`mcause`/`scause` 为 3 还是 0、`mepc`/`sepc` 为目标还是 0），而不是 handler 内寄存器步进差异。`C0`/`HS0`/`LDA`/`STA` 仅剩 `t2`（right=1, wrong=0）偏移时不应误判为主 bug，应核对 commit trace 中目标 PC 的 `exception pc ... cause 3`。
- 静态构建 EMU 与动态参考库（Spike `.so`）混用时可能因 libstdc++ 静态/动态 TLS 冲突 SIGSEGV；保留源构建日志，在隔离干净 checkout 重建动态精确提交 EMU，并记录嵌入式 commit marker `dirty=0`。
- 波形分析前注意 issue 文本中的 `name=value` 会被 `wave_analyze.py` 提取为 C6 期望并注入所有 run；避免在 `actual_behavior`/`assertion_text` 中使用与目标 run 不匹配的 CSR 等号数值，或改写为文字表述。full wave 清理后保留 `bytes`/`sha256`/`complete`/`purged` 元数据即可通过严格校验。
- 参考证据：`run/runs/A-n0-spike/emu.log`、`run/runs/B-n0-spike/emu.log`、`run/runs/SA-n0-spike/emu.log`、`run/runs/SB-n0-spike/emu.log`、`report/run_report.md`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`。
