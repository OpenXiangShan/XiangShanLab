# #7185 BranchUnit: hardcoded backend fault flags and missing hasBackendFault redirect gate truncate upper bits of epc/tval/htval · reproduced

核心bug:BranchUnit 在分支目标越界触发指令地址错误时没有置位 `backendIAF/IPF/IGPF` 且 `redirect.valid` 只由 `dataModule.io.mispredict` 门控（`BranchUnit.scala:53,65-67` 硬编码 false，示例修复改为 `io.out.valid && (isMisPred || hasBackendFault)` 并对 `addModule.io.target` 调用 check*Fault），warm-BPU 预测命中低目标时不会把完整 64 位目标送入 `TrapTvalMod`/FTQ；前端的截断 PC 经 `CSREvent.genTrapVA` 零扩展，导致指令 guest-page fault 时 `sepc/stval/htval` 高位被截断为 `0x3fffffffc00`/`0x1ffffffffff00`（期望完整 `0xfffffffffffffc00`/`0x3fffffffffffff00`），架构异常状态错误。

原始 issue 判定：issue 报告 kunminghu-v2/v3 的 BranchUnit 在 out-of-range branch target 下产生错误 sepc/stval/htval（Case 1/2/3），并给出 Case 4 JumpUnit 与 Case 5 not-taken/ecall 对照及修复 diff；本包在精确匹配 kmhv2 commit 上实际运行构造自检程序，复现 Case 2 的同类错误。

RTL 提交 `be04022a013780b1c6d81b6dfff0cc9804aa7dd2` · Config `DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-be04022a013780b1c6d81b6dfff0cc9804aa7dd2`
参考模型：`selfcheck`（`--no-diff` 自检程序，无外部 Spike/NEMU 参考库）

候选程序 1 个 · 实际运行 1 次
- `case/programs/bin/branchunit_fault_selfcheck.bin` 反汇编：`case/programs/disasm/branchunit_fault_selfcheck.disasm`

## 运行结果

- `branchunit_fault_selfcheck.bin`（constructed，四件套 `case/programs/{bin,elf,disasm,src}/branchunit_fault_selfcheck.*`）× selfcheck → `bad_trap`（退出码 1）
  - `HIT BAD TRAP at pc = 0x80000320`，`instrCnt = 306`，`cycleCnt = 10,959`，duration 32.55 s，日志 `run/runs/branchunit_fault_selfcheck-selfcheck/emu.log`
  - 程序在 VS-mode 下运行 5 个 case，逐项核对 (scause,sepc,stval,htval)：Case 2（Sv39x4，warm BPU，GPA 0x400 的 `beq x0,x0,-2048`，完整目标 `0xfffffffffffffc00`）返回 `scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00`，与 issue 报告的缺陷值一致；失败掩码 `s2=2`（仅 bit1），`a0=s2+8=10`，在失败分支 `0x80000320: .word 0x0005006b` 触发 BAD TRAP。Case 1/3/4/5 本次在精确 kmhv2 上为正确值（Case 5 对照 `scause=0xa, sepc=0x404, stval=0, htval=0`）。
  - 说明：issue 表格称 kmhv2 下 Case 1/3 也失败；在目标 commit `be04022a0137` 中 `RedirectGenerator.scala:36-44` 会在 `!oldestExuRedirectIsCSR` 时按 `fullTarget` 重算 `backendIAF/IPF/IGPF`，因此错误预测的 Case 1/3 被 EXU redirect 路径修正；Case 2 因 BPU 预测命中使 `BranchUnit` 不产生 redirect，缺陷直接暴露。v3 commit `266718a739ffcc3472c3ecf0d9852ec35aa636aa` 的 `RedirectGenerator` 无此重算块，与 issue 的 v3 表格一致。该差异不改变 BranchUnit 根因缺陷与 `reproduced=true`。

运行均使用 trace-enabled 精确匹配 EMU，命令行（包内相对路径）：
`artifacts/emulator/emu-be04022a013780b1c6d81b6dfff0cc9804aa7dd2 -i case/programs/bin/branchunit_fault_selfcheck.bin --no-diff -C 200000 --dump-wave-full --wave-path=run/wave_full/branchunit_fault_selfcheck-selfcheck.vcd`

EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json` 与 `artifacts/emulator/metadata.json` 记录 commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2`、`DefaultConfig`、`NUM_CORES=1`、`EMU_THREADS=8`、`EMU_TRACE=1`（VCD）、`WITH_CHISELDB=1`，运行时日志含 `Core  0's Commit SHA is: be04022a01, dirty: 0`；二进制 SHA256 `f7578535876053c16bd40845202d3e8b1682c3186907096193c2a32c4b5515b0`，大小 286,004,632 字节。`run/version.json` 中有完整 commit 解析、构建日志与匹配记录；构建日志 `[CommitIDModule] SHA=be04022a01`, `dirty=0`, `build_exit=0`。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：精确匹配 RTL EMU 上实际运行自检程序，实际触发 `EX_IGPF` 并观察到与 issue 缺陷机制/错误数值一致的架构 CSR 截断：`scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00`；非静态构建/配置问题，也非仅内部断言。）
- Issue 期望：BranchUnit 目标越界时应置 backend IAF/IPF/IGPF 并产生 hasBackendFault redirect，使 `TrapTvalMod`/异常路径拿到完整 `fullTarget`；Case 2 期望 `sepc=stval=0xfffffffffffffc00`、`htval=0x3fffffffffffff00`。
- 实际观察：Case 2 实际 `sepc=stval=0x3fffffffc00`、`htval=0x1ffffffffff00`，程序自检失败进入 BAD TRAP；Case 5 对照正确。
- 理由：波形与 RTL 分析确认 `BranchUnit.scala:53` 仅按 mispredict 门控 redirect，`:65-67` 硬编码 backend 指令地址错误为 false；warm-BPU 预测命中时 redirect 被抑制，完整 `addModule.io.target` 未进入 `TrapTvalMod`，截断 PC 经 `CSREvent.genTrapVA` 的 `ZeroExt(addr.take(42),64)` 写入 CSR。
- 替代解释：
  - 程序自身错误/工具链错误：排除。5 个 case 同程序同工具链，Case 4/5 对照正确，仅 warm-BPU Case 2 失败，且失败值与 issue 报告值逐位一致；四件套与 SHA256 记录完整。
  - 参考模型/环境不匹配：排除。使用 RTL commit/DefaultConfig/NUM_CORES 全匹配的 verified trace-enabled EMU；`--no-diff` 自检不依赖 NEMU/Spike。
  - 自检 trap 退出方式误报：排除。pass 路径在 `0x80000328` 写 a0=0 触发 GOOD TRAP，失败路径在 `0x80000320` 写 a0=s2+8>=9 触发 BAD TRAP；实际日志在 `0x80000320` HIT BAD TRAP 且 s2=2，不是退出码协议误判。
  - issue kmhv2 Case 1/3 表格差异：已由 RTL 核对解释（kmhv2 RedirectGenerator 的 fullTarget 重算修正 mispredict Case1/3；v3 缺该块）。

## RTL 分析与最小复现

- RTL 源码（commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2`）：
  - `src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala:37-45`：`pcExtend = Mux(shouldBeSext, SignExt(pc, VAddrBits+2), ZeroExt(pc, VAddrBits+2))`；`:59`：`redirect.bits.fullTarget := addModule.io.target`；`:64`：`redirect.bits.pc := pcExtend(VAddrBits,0)` 对 unsigned 配置截断高位。
  - `BranchUnit.scala:53`：`redirect.valid := io.out.valid && dataModule.io.mispredict`，未包含 backend fault；`:65-67`：`redirect.bits.cfiUpdate.backendIAF/IPF/IGPF := false.B`。
  - 对比 `JumpUnit.scala:35-49`：对 `jumpTarget` 调用 `checkAccessFault/checkPageFault/checkGuestPageFault`，并以 `(needRedirect || hasBackendFault)` 门控 redirect；对应 Case 4 通过。
  - `Bundle.scala:700-708`：`checkAccessFault/checkPageFault/checkGuestPageFault` 与 `shouldBeSext = sv39 || sv48`。
  - `TrapTvalMod.scala:27-48`：`updateFromFlush = flush.valid && cfiUpdate.hasBackendFault`，`tval := flush.fullTarget`，即 tval 更新依赖 backend fault 标志。
  - `CSREvent.scala:76-116`：`genTrapVA` 对 Bare/Sv39x4/Sv48x4 做 `ZeroExt(addr.take(42),64)`/`ZeroExt(addr.take(51),64)`，对 Sv39/Sv48 才 sign-extend；因此进入异常路径的截断 PC 产生零扩展 CSR 值。
  - `RedirectGenerator.scala:36-44`（仅 kmhv2 目标 commit）：对 `!oldestExuRedirectIsCSR` 按 `oldestExuRedirect.bits.fullTarget` 重新计算三项 backend fault；这解释了 Case 1/3 被修正，但 BranchUnit 无 redirect 的 Case 2 无法修复。v3 `266718a7` 的 RedirectGenerator 无该重算块。
- 触发条件合取式：VS-mode + vsatp=Bare + hgatp=Sv39x4（Case2）→ `beq x0,x0,-2048` @GPA 0x400，完整 branch target `0xfffffffffffffc00` 为 canonical 且 G-stage 无映射/越界 → BPU 预测命中（Case2 warm BPU），`BranchUnit` `redirect.valid=false` 且 backend flags=false → 截断 PC `0x3fffffffc00` 进入 IFU/ITLB → `EX_IGPF`，`CSREvent` 零扩展保存 `sepc=stval=0x3fffffffc00`、`htval=0x1ffffffffff00`。
- 上游修复（issue gist `case/attachments/issue-7185-gist/fix.diff`，未在本包运行）：`BranchUnit.scala:57` 改为 `redirect.valid := io.out.valid && (isMisPred || redirect.bits.hasBackendFault)`，`:68-70` 改为对 `addModule.io.target` 调用 `checkAccessFault/checkPageFault/checkGuestPageFault`。
- 程序：issue gist 提供 `repro_branchunit.S` 源码（无原始 BIN/ELF）；包内 `branchunit_fault_selfcheck.s` 由该附件适配，把失败码改为 s2 5-bit 掩码并以 `.word 0x0005006b`（a0=0 → GOOD TRAP，a0=s2+8 → BAD TRAP）终止，5 个 case 的 CSR 期望核对逻辑保持。四件套与重建说明见 `case/programs/programs.json`；失败分支位于 `0x80000320`，通过分支位于 `0x80000328`，反汇编见 `case/programs/disasm/branchunit_fault_selfcheck.disasm`。
- 规范分析：`report/spec_analysis_report.md` 与 `report/spec_analysis.json`，基于 `/xs-riscv-manual` 已核验最新正式版 v20260120，`overall_verdict=violation`，高置信度（sepc/stval 必须能保存合法虚拟地址、htval 对应 faulting GPA>>2、Sv39/Sv48 canonical 规则）。
- 波形分析：`report/wave_analysis.json` 与 `report/wave_analysis_report.md`；完整波形在 `run/wave_full/` 采集，分析后清理，元数据保留于 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`。

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。精确匹配 kmhv2 RTL EMU 上实际运行自检程序复现了由 BranchUnit 缺少 backend 指令地址错误检查及 `hasBackendFault` redirect 门控导致的越界目标 CSR 高位截断缺陷；规范检查为 `violation`（高置信度）。本包按 issue 的 kmhv2 入口使用精确匹配 commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2`，记录了 kmhv2 RedirectGenerator 与 v3 的机制差异；修复版 RTL 未运行。

产物目录 `.` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis_report.md](wave_analysis_report.md) · [spec_analysis_report.md](spec_analysis_report.md)
