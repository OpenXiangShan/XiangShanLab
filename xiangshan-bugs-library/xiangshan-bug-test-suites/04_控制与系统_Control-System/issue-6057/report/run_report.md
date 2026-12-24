# #6057 带程序复现 · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `b381818d9242cd587d9e9ebf8567ad62bfd1d15b` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b`
参考模型：spike `611a62b7cee89447ae722b1fb5e55bf9b9ff4297`（RTL `b381818d` 的 `ready-to-run` 子模块 `ba2253e6f3433747d101d74669d46eda86adf836`；issue 报告的 Spike `40a76fd18e7bea5b8a29b4f12b195f14ec7c4958` 本地不可用，本次未使用）
配置说明：issue 未显式指定 CONFIG/NUM_CORES；采用 EMU 索引中与 RTL 提交精确匹配的唯一 verified EMU（`DefaultConfig`、`NUM_CORES=1`），构建日志确认 `--config DefaultConfig`、`--num-cores 1`、`rc=0`。运行参数为 `-I 100000 -C 60000`（`-b 0 -e 0` 为历史遗留参数，本轮按最新 skill 省略）。

候选程序 1 个 · 有效复现运行 1 次；另保留 1 次未加载 host shim 的诊断运行
- `mtval_wrong_instruction_repro.elf` 反汇编：`case/programs/disasm/mtval_wrong_instruction_repro.disasm`

## 触发条件合取式

(RTL 提交 b381818d9242cd587d9e9ebf8567ad62bfd1d15b)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式（privilegeMode=3）)
∧ (此前 PC=0x80001010 的 fmv.x.d s2, fs7 非法指令异常已由 mtvec=0x80001000 的 handler 按 mepc+4 跳过并 mret 返回 0x80001014)
∧ (执行到 PC=0x8000101c 的 csrrs a3, frm, zero（编码 0x002026f3）)
∧ (csrrs a3, frm, zero 在 CSR 执行级触发非法指令异常 EX_II（mcause=2）)
∧ (更年轻指令 fcvt.l.s a1, fs9, dyn 位于 PC=0x80001024)
∧ (fcvt.l.s a1, fs9, dyn 编码为 0xc02cf5d3)
∧ (fcvt.l.s a1, fs9, dyn 在 decode 阶段被判定为非法指令并进入 TrapInstMod 暂存路径)
∧ (同周期发生更年轻指令的 flush)
∧ (该 flush 未清除已暂存的年轻 trap 信息)
∧ (TrapInstMod 在 flush.valid && valid 分支未将更老 CSR trap 的指令信息写入 trapInstInfo)

完整规则：
(RTL 提交 b381818d9242cd587d9e9ebf8567ad62bfd1d15b) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式（privilegeMode=3）) ∧ (此前 PC=0x80001010 的 fmv.x.d s2, fs7 非法指令异常已由 mtvec=0x80001000 的 handler 按 mepc+4 跳过并 mret 返回 0x80001014) ∧ (执行到 PC=0x8000101c 的 csrrs a3, frm, zero（编码 0x002026f3）) ∧ (csrrs a3, frm, zero 在 CSR 执行级触发非法指令异常 EX_II（mcause=2）) ∧ (更年轻指令 fcvt.l.s a1, fs9, dyn 位于 PC=0x80001024) ∧ (fcvt.l.s a1, fs9, dyn 编码为 0xc02cf5d3) ∧ (fcvt.l.s a1, fs9, dyn 在 decode 阶段被判定为非法指令并进入 TrapInstMod 暂存路径) ∧ (同周期发生更年轻指令的 flush) ∧ (该 flush 未清除已暂存的年轻 trap 信息) ∧ (TrapInstMod 在 flush.valid && valid 分支未将更老 CSR trap 的指令信息写入 trapInstInfo) ⇒ mepc=0x8000101c、mcause=2 的非法指令异常写回 mtval 时，mtval 属于允许集合 {0, 0x00000000002026f3}，不得为年轻指令编码 0xc02cf5d3

## 运行结果

- `mtval_wrong_instruction_repro.elf`（elf，`source/mtval_wrong_instruction_repro.zip:mtval_wrong_instruction_repro/mtval_wrong_instruction_repro.elf`）× spike → `diff_mismatch`（退出码 1，带完整波形运行约 178 s）
  - `mtval different at pc = 0x0080001014, right = 0x00000000002026f3, wrong = 0x00000000c02cf5d3`
  - `Core 0: ABORT at pc = 0x8000103a`
  - `Core-0 instrCnt = 33, cycleCnt = 8532, IPC = 0.003868`
  - 日志确认异常点为 `exception pc 000000008000101c inst 002026f3 cause 0000000000000002`，参考侧 `mtval=0x00000000002026f3`。
- 诊断运行（`run/diagnostics/mtval_wrong_instruction_repro-spike-unmodified/emu.log`）未设置 host shim → `unknown_exit`（退出码 139）
  - 在 guest 首个非法指令路径进入 Spike C++ 异常时，静态链接 EMU 与动态加载库的 TLS 状态冲突，导致 host SIGSEGV；未执行到 difftest mismatch。GDB 回溯见 `run/diagnostics/unmodified_spike_tls_crash.gdb.log`。该诊断运行不计入 `run/result.json:runs` 或交付波形门禁。

## RTL 分析与根因

- 在 `b381818d` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/TrapInstMod.scala:61-94` 中，`valid`/`trapInstInfo` 暂存待报告的 trap 指令信息（L44-L45）。`flush` 为上一拍延迟（L41），而 `when (flush.valid && valid)` 分支（L61-L75）只有在“当前暂存的 trap 被该 flush 清除，且同周期到达更老 CSR trap”时才把 `trapInstInfo` 更新为 `newCSRInst`（L62-L68）。
- 当暂存的是更年轻的 decode 侧非法指令、而 `flush` 未清除它，同时执行级发现更老 CSR 指令的 `EX_II/EX_VI` 时，`newCSRInst` 未在该分支被保存，寄存器保留更年轻的 `trapInstInfo.instr`。`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:183,189-195` 将 decode trap 与 `csrMod.io.out.valid && (EX_II || EX_VI)` 送入 `TrapInstMod`，并由 L119 把 `currentTrapInst` 送给 CSR；`NewCSR/CSREvents/TrapEntryMEvent.scala:55,89,122` 在 `tvalFillInst` 时选择该 `trapInst` 写入 `mtval`。
- 本程序中，更年轻的 decode 侧 `fcvt.l.s a1, fs9, dyn`（PC `0x80001024`，编码 `0xc02cf5d3`）先进入暂存路径；随后更老的 `csrrs a3, frm, zero`（PC `0x8000101c`，编码 `0x002026f3`）在执行级触发 `EX_II`，且同周期发生更年轻 flush，导致 `mtval` 使用年轻指令 `0xc02cf5d3` 而不是故障指令 `0x002026f3`（或 0）。
- 维护者评论（`case/comments.md`，sinceforYy，2026-06-11）确认这是正在修复的 bug，并给出 PR #6084。本地仓库中的修复提交 `48658ded025fe5fd905cbe0ab5871e115f992597`（`fix(TrapInst): fix temporarily stored trapInstInfo generation (#6084)`）新增 `newCSRInstOlder`，并在 `flush.valid && valid` 中增加保留最老 trap 的 `elsewhen` 分支，正对应上述缺陷。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：原始程序在精确匹配的 RTL EMU 上产生 issue 完全相同的 mtval mismatch；RTL `TrapInstMod` 暂存路径缺陷与修复提交、维护者评论和规范一致；程序实际在 RTL EMU 上执行）
- Issue 期望：在 PC=`0x8000101c` 执行 `csrrs a3, frm, zero`（`0x002026f3`）触发非法指令异常时，`mtval` 应为 0 或故障指令编码 `0x00000000002026f3`。
- 实际观察：在 RTL `b381818d` EMU 与 ready-spike 参考库上运行原始镜像，日志第 55 行记录 `exception pc 000000008000101c inst 002026f3 cause 0000000000000002`；第 79 行参考寄存器 `mtval=0x00000000002026f3`；第 90 行报告 `mtval different at pc = 0x0080001014, right = 0x00000000002026f3, wrong = 0x00000000c02cf5d3`，随后 ABORT（`instrCnt=33, cycleCnt=8532`）。
- 理由：错误值 `0xc02cf5d3` 精确等于 PC+8（`0x80001024`）处年轻指令 `fcvt.l.s a1, fs9, dyn` 的编码，与 issue 描述和原始日志逐字段一致；该现象由 RTL 暂存 trap 指令选择错误造成，并已由 PR #6084 修复。
- 替代解释：无。未加载 host shim 时的 exit 139 是静态 EMU 与动态库之间的 host C++ 异常 TLS 环境崩溃，发生前尚未产生 guest 行为差异；修复 host EH TLS 后，同一未修改 EMU、未修改 ready-spike.so 和同一 guest 镜像稳定复现 issue。
  - 证据：L4: `Core  0's Commit SHA is: b381818d92, dirty: 0`
  - 证据：L55: `[26] exception pc 000000008000101c inst 002026f3 cause 0000000000000002 <--`
  - 证据：L79: `mtval: 0x00000000002026f3 stval: 0x0000000000000000 mtvec: 0x0000000080001000`
  - 证据：L90: `mtval different at pc = 0x0080001014, right = 0x00000000002026f3, wrong = 0x00000000c02cf5d3`
  - 证据：L91: `Core 0: ABORT at pc = 0x8000103a`
  - 证据：L92: `Core-0 instrCnt = 33, cycleCnt = 8532, IPC = 0.003868`

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §3.1.16（手册第 52-53 页 / PDF 第 59-60 页）：非法指令异常时 `mtval` 可以写 0，若写非零值则必须包含故障指令编码位（实际指令或其前 ILEN/MXLEN 位），不能用其他指令编码。本轮 `mtval=0xc02cf5d3` 而故障指令为 `0x002026f3`，构成明确规范违背。

## 波形分析

- 分析工具：wavekit 0.8.3；完整波形 `run/wave_full/mtval_wrong_instruction_repro-spike.vcd`（1,673,326,164 bytes，SHA256 `7d6c89f98db6346a0a869f81347451583c7ba98ac040aaaa438db0713ef1288b`，`complete=true`）分析后已清理，元数据保留在运行记录中。
- 关键窗口：`run/wave/mtval_wrong_instruction_repro-spike_window.vcd`、`run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（置信度 `high`）。cycle 8581 观察到 `mcause=0x2`、`mepc=0x8000101c`、`mtval=0xc02cf5d3`，与 issue 报告及运行日志一致。

## 程序重建验证

- 原始附件 `source/mtval_wrong_instruction_repro.zip` 提供预编译 `mtval_wrong_instruction_repro.elf`、`mtval_wrong_instruction_repro.img`、原始 `mtval_wrong_instruction_repro.S` 与 `link.ld`；已保留原始 ELF、IMG、.S、链接脚本及反汇编。保留文件 SHA256 为：ELF `2806491bb95ee9c2f7b2e56e5656463edd65fc64cd5df8cdcac2f896648fcad6`，IMG `cf8b1735b951e08b917ca40ffd63ed5aa000f2f4704de56b42616b10caf2a8f6`，原始 .S 与可回编译 .s 均为 `e5f9257bc7d4433e34dc48b4054c56ab3db01101289fd92c3ccdf9eb957cdd77`。
- 构建脚本：`case/programs/src/build.sh`，按 issue 工具链重建；重建 ELF 与 IMG 均与原附件逐字节一致（`cmp -s` 通过，SHA256 分别相同）。

## 结论

`reproduced`。在 RTL `b381818d9242cd587d9e9ebf8567ad62bfd1d15b`（`DefaultConfig`，1 core）EMU 与精确 RTL 对应的 ready-to-run Spike 参考库下，原始 `mtval_wrong_instruction_repro.img` 精确复现了 issue 的 `mtval` mismatch：故障指令 PC=`0x8000101c` 的 `0x002026f3` 被错误写为年轻指令 `fcvt.l.s` 的 `0xc02cf5d3`。RTL 源码、修复提交 `48658ded02`（PR #6084）、维护者评论与 RISC-V 规范均确认这是有效的运行时 RTL bug，满足交付条件。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis_report.md](spec_analysis_report.md) · [wave_analysis_report.md](wave_analysis_report.md)
