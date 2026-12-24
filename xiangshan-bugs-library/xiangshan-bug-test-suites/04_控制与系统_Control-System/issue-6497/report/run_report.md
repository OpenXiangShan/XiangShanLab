# #6497 mip.LCOFIP counter-overflow request is dropped on concurrent CSR write · reproduced

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33)
∧ (difftest 参考模型为 NEMU)
∧ (privilege mode=M)
∧ (mcountinhibit=0)
∧ (mie=0)
∧ (mideleg=0x1444)
∧ (执行 0x80000132 的 csrw mip,zero)
∧ (执行 0x80000136 的 csrw mhpmevent11,a0)
∧ (a0=4（EVENT0=decoder_utilization）)
∧ (执行 0x8000013a 的 csrw mhpmcounter11,a1)
∧ (执行 csrc mip,a2 前 mhpmevent11.OF=0)
∧ (执行 csrc mip,a2 前 mip=0x0（LCOFIP=0）)
∧ (执行 0x8000013e 的 csrc mip,a2)
∧ (a2=2（仅含 SSIP 掩码）)
∧ (csrc mip,a2 在 T0 采样 mip=0x0 并锁存 wdata=0x0)
∧ (mhpmcounter11 在 csrc mip,a2 的 CSR RMW 窗口内发生 64 位无符号回绕)
∧ (回绕拍 mhpmcounter11.counterAdd 的 bit 64=1（toMhpmeventOF=1）)
∧ (回绕拍 mip.lcofiReq=1)
∧ (mip.lcofiReq=1 与 csrc mip,a2 的 CSR 执行同拍)
∧ (mip.lcofiReq 为单拍脉冲且无跨拍保持逻辑)
∧ (下一拍 RMW 进入 T1 写回 mip（mip.w_wen=1）)
∧ (T1 写回值 mip.w_wdata=0x0（bit13=0）)
∧ (RTL 中 mip.LCOFIP 的 wen 分支优先于 lcofiReq)
∧ (mhpmevent11.OF 在溢出后置 1 并保持)
∧ (mhpmevent11.OF=1 时同一计数器不再产生新的溢出请求)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33) ∧ (difftest 参考模型为 NEMU) ∧ (privilege mode=M) ∧ (mcountinhibit=0) ∧ (mie=0) ∧ (mideleg=0x1444) ∧ (执行 0x80000132 的 csrw mip,zero) ∧ (执行 0x80000136 的 csrw mhpmevent11,a0) ∧ (a0=4（EVENT0=decoder_utilization）) ∧ (执行 0x8000013a 的 csrw mhpmcounter11,a1) ∧ (执行 csrc mip,a2 前 mhpmevent11.OF=0) ∧ (执行 csrc mip,a2 前 mip=0x0（LCOFIP=0）) ∧ (执行 0x8000013e 的 csrc mip,a2) ∧ (a2=2（仅含 SSIP 掩码）) ∧ (csrc mip,a2 在 T0 采样 mip=0x0 并锁存 wdata=0x0) ∧ (mhpmcounter11 在 csrc mip,a2 的 CSR RMW 窗口内发生 64 位无符号回绕) ∧ (回绕拍 mhpmcounter11.counterAdd 的 bit 64=1（toMhpmeventOF=1）) ∧ (回绕拍 mip.lcofiReq=1) ∧ (mip.lcofiReq=1 与 csrc mip,a2 的 CSR 执行同拍) ∧ (mip.lcofiReq 为单拍脉冲且无跨拍保持逻辑) ∧ (下一拍 RMW 进入 T1 写回 mip（mip.w_wen=1）) ∧ (T1 写回值 mip.w_wdata=0x0（bit13=0）) ∧ (RTL 中 mip.LCOFIP 的 wen 分支优先于 lcofiReq) ∧ (mhpmevent11.OF 在溢出后置 1 并保持) ∧ (mhpmevent11.OF=1 时同一计数器不再产生新的溢出请求) ⇒ 该溢出请求不被丢弃，mhpmevent11.OF=1 后 mip.LCOFIP 最终置 1（mip=0x2000，scountovf[11]=1），difftest 与 NEMU 参考模型一致

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2e148b41d52307bb90d0e7812462dacd90bc8b33`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式给出，按 verified EMU、构建日志与运行日志推断）
- 参考模型：`nemu`（ready-to-run 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`，NEMU commit `67da68a2590e3402d81729c7f9103fb1041fff80`）；EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`）
- 结论摘要：在匹配 RTL `2e148b41d5` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，PoC 在 `PC 0x8000013e`（`csrc mip,a2`）触发 difftest 差异 `mip different ... right=0x0000000000002000, wrong=0x0000000000000000` 后 `ABORT at pc = 0x800002a8`，`instrCnt=12657`、`cycleCnt=43547`，与原始 `case/original_logs/emu_diff_nemu.log` 逐项一致。根因是 `mhpmcounter11` 溢出产生的单拍 `mip.lcofiReq` 与 `csrc mip,a2` 的 CSR RMW 碰撞，写回优先且 RMW 使用 T0 采样的旧 `wdataReg`，把硬件置位的 `LCOFIP` 清回 0；随后 `mhpmevent11.OF=1` 抑制后续请求，导致请求永久丢失。

## 运行结果

- RTL：`2e148b41d52307bb90d0e7812462dacd90bc8b33`（`submodule(ready-to-run): bump nemu ref in ready-to-run (#5678)`）；`metadata.json:rtl_commit`、`description.md` Environment、原始日志 L3 `Core  0's Commit SHA is: 2e148b41d5, dirty: 0` 与本次运行日志 L5 marker 一致。
- CONFIG / NUM_CORES：issue 明确 `XiangShan config: DefaultConfig`；NUM_CORES 未显式给出，按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU 索引行、`artifacts/emulator/build.log` 的 `--config DefaultConfig` / `--num-cores 1` 与单 `Core 0` 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 参考模型：`artifacts/references/ready-nemu.so`（SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`，563,312 字节）；其 commit `67da68a2590e3402d81729c7f9103fb1041fff80` 来自 RTL `2e148b41d5` 的 `ready-to-run` 子模块 `e79a6313ecb0` 提交说明及 issue Environment，库哈希已校验，但二进制内嵌 commit 无法从独立 NEMU 仓库对象独立验证。
- 程序：`case/programs/bin/lcofip-lost-poc-riscv64-xs.bin`（SHA256 `23e404d75883e8f371438dc9a32995b516ae18b3438702176a683f2d14d1572e`）与 `case/programs/elf/lcofip-lost-poc-riscv64-xs.elf`（SHA256 `cc5328711ee154f00b263d4e1fb5d8fa1341232bd49d57980f3b57ab94a3c8c0`），来自 issue 附件 `source/lcofip-lost-poc-results.zip`。
- 运行命令（包内可移植形式见 `README.md`）：

  ```bash
  artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
    -i case/programs/bin/lcofip-lost-poc-riscv64-xs.bin \
    --diff artifacts/references/ready-nemu.so \
    -I 60000 -C 60000 \
    --dump-wave-full \
    --wave-path=run/wave_full/lcofip-lost-poc-riscv64-xs.bin-nemu.vcd
  ```

- 运行记录：`run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`duration_seconds=735.733`。
  - `run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/emu.log:L191`：`mip different at pc = 0x008000013e, right = 0x0000000000002000, wrong = 0x0000000000000000`
  - `emu.log:L192`：`Core 0: ABORT at pc = 0x800002a8`
  - `emu.log:L193`：`Core-0 instrCnt = 12657, cycleCnt = 43547, IPC = 0.290651`
  - `run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/result.json`：`diffs[0] = {register: mip, pc: 0x008000013e, right: 0x2000, wrong: 0x0}`。
- 与原始日志对比：`case/original_logs/emu_diff_nemu.log:L3` marker `2e148b41d5, dirty: 0`；L13 `using mhpmevent11 = event 4`；L189 `mip different at pc = 0x008000013e, right = 0x0000000000002000, wrong = 0x0000000000000000`；L190 `ABORT at pc = 0x800002a8`；L191 `instrCnt = 12,657, cycleCnt = 43,547, IPC = 0.290651`。本次运行的 marker、difftest 差异、ABORT PC、`instrCnt`/`cycleCnt` 与原始日志逐项一致。
- 程序重建：issue 附件提供 nexus-am app 的 `src/main.c` 与 `Makefile`，但不含完整 nexus-am 树；`case/programs/src/` 保留无损 `lcofip-lost-poc-riscv64-xs.s`、`link.ld`、`build.sh`，重建 BIN 与原 BIN 逐字节一致（`cmp -s` 通过，SHA256 相同），重建 ELF 保持可加载段布局一致，但调试/符号/属性元数据不同（`bin_byte_identical=true`、`elf_byte_identical=false`）。
- 自检附件日志：`case/original_logs/emu_nodiff_selfcheck_trimmed.log:L12-L19` 记录 `csrrc x0,mip,SSIP` 与 `csrrc x0,sip,SSIP` 各 `LOST=48`，control 路径 `LOST=0`，延迟后 `mip.LCOFIP=0 scountovf[11]=1 mhpmevent11.OF=1 -> PERMANENTLY LOST`，并输出 `BUG CONFIRMED: 104 overflow requests lost to same-cycle mip/sip writes`。

## AI 语义复核

- issue 有效性：`valid`。issue 标题、描述、复现序列与原始日志一致，标签为 `type: bug/confirmed`、`module: backend`；`metadata.json` 标明 `has_comments=false`，未抓取或伪造 GitHub 评论。
- 确定性复现：`verdict=reproduced`、`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`；差异仅在 `mip`，`right=0x2000`（`LCOFIP=1`）、`wrong=0x0`，PC、ABORT PC、`instrCnt`、`cycleCnt` 与原始日志完全一致。
- 是否 RTL bug：`is_rtl_bug=true`、`semantic_verdict=valid_issue_confirmed`。同一 BIN 在 NEMU 参考模型下期望 `mip=0x2000`；DUT 的 `mip=0x0` 由 RTL `MachineLevel.scala` 中 `wen` 优先于单拍 `lcofiReq` 且 RMW stale 写回导致；上游修复 PR #6522（`280b54bda8fbe9a0c544ecdec9a576371b6c1150`）直接针对该逻辑，排除了程序或测试自身错误。
- 规范复核：`report/spec_analysis_report.md` 总体判定 `violation`（置信度 `high`）。§14.2 要求 `OF=0` 时溢出必须产生 count-overflow 请求并最终设置 `LCOFIP`；§3.1/§12.1 要求 `mip.LCOFIP`/`sip.LCOFIP` 反映该请求；§14.1 的 sticky `OF` 本身符合规范，§14.2 的 `OF=1` 禁止再次请求也符合规范，这正是请求永久丢失的原因。规范允许 “eventually” 的延迟，但不允许已产生请求永久为 0。
- AI 复核结论：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`，建议交付。

## RTL 分析

- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:294-305`（commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`）：`mip.LCOFIP` 的更新优先级为 `when (fromSip.LCOFIP.valid || fromVSip.LCOFIP.valid || wen) { reg.LCOFIP := Mux1H(...) }.elsewhen(lcofiReq) { reg.LCOFIP := lcofiReq }`。软件写 `wen` 无条件优先于硬件请求，且 `lcofiReq` 没有任何保持逻辑。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:350-364`：`mhpmcounters` 中 `toMhpmeventOF := !countingInhibit & counterAdd.head(1)`，仅在 64 位计数器回绕（65 位加法 bit 64 进位）的单拍有效。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1271-1304`：`lcofiReqVec(i) := ofFromPerfCntVec(i) && !mhpmevent.OF.asBool`，因此 `lcofiReq` 是单拍脉冲；`OF` 一旦置 1，同一计数器不会再产生请求。
- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:71-93,104-112`：RMW 在 `io.in.fire`（T0）用 `regOut` 计算 `wdata` 并锁存到 `wdataReg`，下一拍（T1）以该旧值写回；若溢出请求发生在 T0 并被置位，T1 的 stale 写回会将其清掉；若发生在 T1，`wen` 分支又会覆盖 `lcofiReq`。
- 波形因果链（详见 `report/wave_analysis_report.md`）：cycle 43593 `mhpmcounters_8.counterAdd=0x10000000000000005`、`toMhpmeventOF=1`、`Mhpmevent11.regOut_OF=0`、`mip.lcofiReq=1`，同拍 `csrc mip,a2` 在 CSR 单元执行（`csr.io_in_valid=1`、`csr.wen=1`、`fuOpType=11`、`inRob=117`）；cycle 43594 `Mhpmevent11.regOut_OF=1`、`mip.regOut_LCOFIP=1`、`endpoint.csr.io_bits_mip=0x2000`，同拍 T1 写回 `mip.w_wen=1`、`mip.w_wdata=0x0`；cycle 43595 stale 写回生效，`mip.regOut_LCOFIP=0`、`endpoint.csr.io_bits_mip=0x0`，此后 `OF=1`、`lcofiReq=0`、`LCOFIP=0` 保持到 cycle 43599。
- 上游修复：PR #6522 / commit `280b54bda8fbe9a0c544ecdec9a576371b6c1150`（`fix(CSR): prevent LCOFIP loss during CSR RMW (#6522)`）引入 `val lcofiReqHold = lcofiReq || RegNext(lcofiReq, false.B)`，并将 `when(lcofiReqHold)` 提升到 `fromSip/fromVSip/wen` 之前，跨过 RMW 的 T0/T1 窗口保持请求；修复点与本次波形观察到的失效路径直接对应。
- 结论：这不是配置、构建或程序自身问题，而是 RTL 在 CSR RMW 与硬件 pending 位并发更新时丢失 `LCOFIP` 的真实运行时缺陷，`is_rtl_bug=true`。

## RISC-V 规范依据

- 已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §14.1（手册第 148 页 / PDF 第 155 页）：`OF` 在计数器溢出时置 1 并保持到软件写；本次 `Mhpmevent11.regOut_OF` 在 cycle 43594 置 1 并保持，sticky OF 行为符合规范。
- Volume II §14.2（手册第 149 页 / PDF 第 156 页）：`OF=0` 时溢出必须产生 count-overflow interrupt request，该请求对应 `mip/mie/sip/sie` bit 13，`OF` 置位后最终设置 `LCOFIP`；`OF=1` 时不再产生请求，计数器与 `OF` 需软件重新初始化才能再次产生请求。本次溢出产生了 `lcofiReq=1`，但被 stale RMW 写回清除，`OF=1` 后又无法重发，最终 `mip.LCOFIP=0`，构成违背。
- Volume II §3.1（手册第 45 页 / PDF 52 页）：`mip.LCOFIP` 应反映由 `mhpmeventn.OF` 置位产生的 local-counter-overflow 请求；本次 `mhpmevent11.OF=1` 而 `mip=0x0`（NEMU 期望 `0x2000`）。
- Volume II §12.1（手册第 118 页 / PDF 第 125 页）：`sip.LCOFIP` 与 `mip.LCOFIP` 为同一 pending 状态，同样应反映该请求；共享状态被清 0 导致 supervisor 视角也丢失。

## 波形分析

- 使用 wavekit 0.8.3（`VcdReader`）对 difftest 运行的完整波形 `run/wave_full/lcofip-lost-poc-riscv64-xs.bin-nemu.vcd`（8,950,419,174 bytes，SHA256 `56c9595d454c8cf0135e5b2ca5bb45429190f4036f7628e4f02e49708423d91d`）执行分析，按 `TOP.clock` 上升沿采样，生成 `run/wave/lcofip-lost-poc-riscv64-xs_window.vcd`（cycles `43450..43599`，time `86900..87198`，150 cycles，80 个选定信号）、`run/wave/text/lcofip-lost-poc-riscv64-xs_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4 全部 `pass`，C6 `pass`；C5 `trap_mepc_matches_target` 为 `unknown`（本 issue 为直接 CSR 写与溢出竞争，无 trap 路径），C7 `uart_matches_run_result` 为 `unknown`（difftest 运行无 `RESULT:` 自检行），均不构成矛盾。
- 目标 PC：`0x8000013e`，反汇编 `case/programs/disasm/lcofip-lost-poc-riscv64-xs.disasm:92` 为 `34463073 csrc mip,a2`；波形 cycles `43592..43597` 观察到该 PC 以 `commit_v=1` 提交且 `debug_instr=0x34463073`。
- 关键证据：`W5` cycle 43593 计数器回绕产生单拍 `lcofiReq=1`（`OF=0`）并与 `csrc mip,a2` 重叠；`W6` cycle 43594 OF 置 1、LCOFIP 短暂置 1，但 T1 stale 写回 `mip.w_wen=1, w_wdata=0x0` 在 cycle 43595 将 LCOFIP 清回 0；`W7` 波形 `endpoint.csr.io_bits_mip=0x0` 与日志 `wrong=0x0` 一致，而 NEMU 期望 `0x2000`。
- 关键控制信号在窗口内未检测到 X/Z；VCD 绝对周期轴与日志 `cycleCnt=43547` 存在固定偏移，报告统一使用 VCD 周期号。
- 完整波形仅保留在 workplace 的 `run/wave_full/`，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/`、事件摘录、`run/wave/wave_manifest.json` 与两份分析报告。

## 结论

在 RTL commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`、DefaultConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：`mhpmcounter11` 溢出请求与 `csrc mip,a2` 的 CSR RMW 碰撞导致 `mhpmevent11.OF=1` 而 `mip.LCOFIP=0`，difftest 报告 `mip different at pc = 0x008000013e, right=0x2000, wrong=0x0`，`ABORT at pc = 0x800002a8`，`instrCnt=12657`、`cycleCnt=43547`，与原始日志逐项一致。波形分析 `bug_consistency=consistent`（high）并定位到 `MachineLevel.scala` 的写优先与 RMW stale 写回；规范分析判定 `violation`（high）；上游修复 PR #6522 直接修复该路径。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
