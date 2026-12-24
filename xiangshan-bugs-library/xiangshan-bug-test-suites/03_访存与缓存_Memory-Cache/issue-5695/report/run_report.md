# #5695 带程序复现 · reproduced

核心bug:LoadUnit/StoreUnit 对非幂等（MMIO/uncache，PMA c=0）区域的非对齐访存强制产生 loadAddrMisaligned/storeAddrMisaligned（mcause=4/6），未按 RISC-V Privileged v20260120 §3.6.7 推荐触发 loadAccessFault/storeAccessFault（mcause=5/7），使软件可能以多次更小访问模拟而引发非幂等副作用。

原始 difftest 判定：`reproduced`（`good_trap`；参考模型为 `selfcheck`，未启用 NEMU/difftest）

RTL 提交 `ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec-default`
参考模型：selfcheck（无外部参考模型）

候选程序 1 个 · 实际运行 1 次
- `repro_mmio_misaligned.bin` 反汇编：`case/programs/disasm/repro_mmio_misaligned.disasm`

## 触发条件合取式

(RTL 提交 ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (satp=0)
∧ (PMA 区间 [0x20000000,0x30010000) 具有 r=1、w=1、c=0（非幂等/uncache）)
∧ (mtvec 指向 0x80000224 的 mtrap 处理程序)
∧ (mie=0 且异常未委托到 S 模式)
∧ (执行前 s3=0x20000001)
∧ (执行 lw x5,0(x19) 于 0x80000038)
∧ (lw 访存宽度=4 字节且地址 0x20000001 非对齐)
∧ (执行 sw x5,0(x19) 于 0x80000054)
∧ (sw 访存宽度=4 字节且地址 0x20000001 非对齐)
∧ (mtrap 将 mepc 加 4 后 mret 继续执行)

完整规则：
(RTL 提交 ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (satp=0) ∧ (PMA 区间 [0x20000000,0x30010000) 具有 r=1、w=1、c=0（非幂等/uncache）) ∧ (mtvec 指向 0x80000224 的 mtrap 处理程序) ∧ (mie=0 且异常未委托到 S 模式) ∧ (执行前 s3=0x20000001) ∧ (执行 lw x5,0(x19) 于 0x80000038) ∧ (lw 访存宽度=4 字节且地址 0x20000001 非对齐) ∧ (执行 sw x5,0(x19) 于 0x80000054) ∧ (sw 访存宽度=4 字节且地址 0x20000001 非对齐) ∧ (mtrap 将 mepc 加 4 后 mret 继续执行) ⇒ 非对齐 load 触发 loadAccessFault（mcause=5）且非对齐 store 触发 storeAccessFault（mcause=7），而不是 loadAddrMisaligned（mcause=4）/ storeAddrMisaligned（mcause=6）；本 issue 报告的运行时缺陷是 RTL 分别产生 mcause=4 与 mcause=6

## 输入与程序审查

- 原始 issue `case/issue.json`：标题为 Misaligned accesses to non-idempotent regions raise AddrMisaligned instead of AccessFault；作者 oChunCai；状态 closed；label `module: memory`、`type: bug/fixed`；描述为通过代码检视发现，To Reproduce 为 N/A，未提供运行日志或程序/附件；仅有 1 条评论（Anzooooo，2026-03-18T02:54:32Z），无补充复现步骤。
- 输入目录原始材料已复制到 `case/attachments/original_input/`（`description.md`、`metadata.json`）；issue 的 `source/program-01.scala`～`program-04.scala` 均为 RTL 代码片段，不是可运行程序，因此按 issue 描述构造最小裸机 RV64G 自检程序 `repro_mmio_misaligned`。
- 构造程序四件套：`case/programs/bin/repro_mmio_misaligned.bin`（8252 字节）、`case/programs/elf/repro_mmio_misaligned.elf`（9712 字节，`elf_kind=reconstructed`）、`case/programs/disasm/repro_mmio_misaligned.disasm`（9912 字节）、`case/programs/src/repro_mmio_misaligned.s`（5212 字节）；链接脚本与编译脚本为 `case/programs/src/link.ld`、`case/programs/src/build.sh`；SHA256 与重建记录见 `case/programs/programs.json`。
- 回编译验证：在全新临时目录执行 `bash case/programs/src/build.sh <output-dir>`（xPack GNU RISC-V Embedded GCC 15.2.0，`-march=rv64gcv -mabi=lp64d`），重建 BIN/ELF/DISASM 与包内文件逐字节一致（`cmp -s`，SHA256 相同）。
- 程序自检逻辑：M 模式设置 `mtvec` 指向 `mtrap`、`mie=0`、`satp=0`，将 `x19/s3` 置为 `0x20000001`；先在 `0x80000038` 执行 `lw x5,0(x19)`（4 字节非对齐 load 到非幂等 PMA 区域），再在 `0x80000054` 执行 `sw x5,0(x19)`（4 字节非对齐 store）；`mtrap` 记录 `mcause`/`mtval`、将 `mepc` 加 4 后 `mret`；程序汇总两次 trap 的 cause 与标志，通过 UART `0x40600004` 打印 `RESULT:` 行，最后以平台 good-trap 指令 `0x0005006b` 于 `0x8000021c` 结束。
- 目标配置与地址依据：DefaultConfig 的 PMA 区间 `[0x20000000,0x30010000)` 为 r=w=1、c=0（非幂等/uncache），`SoC.scala:60-74` 以 `!cfg.c` 标识 MMIO；因此 `0x20000001` 同时满足非幂等区域与非对齐 4 字节访存地址条件。

## RTL 分析

RTL 分析基于精确匹配 EMU 的提交 `ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec`（kunminghu-v2，2026-03-17T17:47:02+08:00）：

- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1331-1335`：注释说明在 mmio 处产生 misaligned 异常，`s2_real_exceptionVec(loadAddrMisaligned) := (s2_out.isMisalign || s2_out.isFrmMisAlignBuf) && s2_uncache && !s2_isvec`，即 uncache 非对齐 load 选择 `loadAddrMisaligned`。
- `src/main/scala/xiangshan/mem/lsqueue/LoadMisalignBuffer.scala:515-522`：拆分 load 的响应为 uncache 时，`exceptionVec(loadAddrMisaligned) := true.B`，委托软件处理而非选择 `loadAccessFault`。
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:403`：`s1_out.uop.exceptionVec(storeAddrMisaligned) := s1_out.mmio && s1_in.isMisalign`；`:492`：`s2_out.uop.exceptionVec(storeAddrMisaligned) := s2_actually_uncache && !s2_in.isvec && (s2_in.isMisalign || s2_in.isFrmMisAlignBuf) && !s2_un_misalign_exception`，即 MMIO/uncache 非对齐 store 选择 `storeAddrMisaligned`。
- `src/main/scala/xiangshan/SoC.scala:60-74`：DefaultConfig PMA 对 `[0x20000000,0x30010000)` 配置 r=1、w=1、c=0，并将 `resp.mmio := !cfg.c`，支撑运行时地址 `0x20000001` 走 uncache/MMIO 异常选择路径。
- 上游修复 `cfd6b14162bc195b1362b9dfc662c6325d9756da`（PR #5700，`fix(LoadUnit): raise af for unalign access on MMIO region`）仅包含在 kunminghu-v3、未进入 `origin/kunminghu-v2`，只修改 NewLoadUnit.scala 的 load 侧并说明 store 侧后续重构处理。
- 最小复现构造：`case/programs/src/repro_mmio_misaligned.s`，编译命令 `bash case/programs/src/build.sh <output-dir>`；目标运行命令见下节，反汇编目标 PC `0x80000038` 为 `lw x5,0(x19)`，store 测试 PC 为 `0x80000054` 的 `sw x5,0(x19)`。

## 运行结果

- 运行命令（包内相对路径）：`artifacts/emulator/emu-ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec-default -i case/programs/bin/repro_mmio_misaligned.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/repro_mmio_misaligned.bin-selfcheck.vcd`
- `repro_mmio_misaligned.bin`（constructed-bin，origin `constructed:case/programs/src/repro_mmio_misaligned.s`）× selfcheck → `good_trap`（退出码 0，耗时 220.691 秒，`timed_out=false`）
  - 运行日志 `run/runs/repro_mmio_misaligned.bin-selfcheck/emu.log` 第 4 行：`Core  0's Commit SHA is: ea1c3d0eb5, dirty: 0`
  - 第 7 行：`RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 MTVAL=0000000020000001 0000000020000001 TRAPS=0000000000000002 FLAGS=0000000000000001 0000000000000000 0000000000000001 0000000000000000 STATUS=0000000000000000`
  - 第 29829 行：`[PERF ][time=               Core 0: HIT GOOD TRAP at pc = 0x8000021c`；第 29830 行：`Core-0 instrCnt = 2,927, cycleCnt = 18,876, IPC = 0.155065`
  - 结果含义：非对齐 load（`lw` at `0x80000038`）触发 `mcause=4`（loadAddrMisaligned），非对齐 store（`sw` at `0x80000054`）触发 `mcause=6`（storeAddrMisaligned），两次 `mtval=0x20000001`，共 2 次 trap；`LOAD_AM=1/LOAD_AF=0/STORE_AM=1/STORE_AF=0`，`STATUS=0000000000000000` 表示 issue 报告的 AddrMisaligned 行为已复现；自检正则匹配且 `selfcheck.matches_expected=true`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.98）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 RTL commit/config/cores 的 trace-enabled RTL EMU 上，构造程序实际执行非对齐 load/store 到非幂等 PMA 区域并触发运行时 `mcause=4/6`，与 issue 描述的缺陷机制及运行时异常影响一致，且与静态 RTL 异常选择逻辑和波形证据吻合）
- Issue 期望：非对齐 load 到非幂等（MMIO/uncache）区域应触发 `loadAccessFault`（mcause=5）而非 `loadAddrMisaligned`（4）；非对齐 store 应触发 `storeAccessFault`（mcause=7）而非 `storeAddrMisaligned`（6）。
- 实际观察：两次非对齐访存分别在 0x80000038 与 0x80000054 触发 trap，记录 `mcause=4` 与 `mcause=6`、`mtval=0x20000001`，UART 输出 `LOADCAUSE=4 STORECAUSE=6 TRAPS=2 STATUS=0`；程序正常 good trap 结束，反汇编、日志与波形一致。
- 理由：程序显式在 M 模式、`satp=0` 下设置 `mtvec`，trap handler 正确读取 `mcause/mtval` 并前进 `mepc`；两次 trap 数量与地址精确匹配；EMU 为精确 commit 构建并内嵌 marker `ea1c3d0eb5, dirty: 0`，排除程序、配置或环境错误。
- 替代解释：规范文字位于 v20260120 §3.6.7 NOTE 且使用 `should`，属于推荐性要求而非强制 `must`；但 issue 明确标注 `type: bug/fixed`，上游 PR #5700 接受并修复该方向（仅 kunminghu-v3、仅 load 侧），且运行时行为正是 issue 报告的 `AddrMisaligned instead of AccessFault`。该规范性强度限制已在规范分析与 `run/result.json:warnings` 中如实记录。
  - 证据：`run/runs/repro_mmio_misaligned.bin-selfcheck/emu.log`、`run/runs/repro_mmio_misaligned.bin-selfcheck/result.json`、`run/result.json:ai_triage`、`report/wave_analysis_report.md`。

## RISC-V 规范分析

已按最新核验的官方手册 v20260120（Privileged Architecture, Volume II）核对：

- §3.6.7 Idempotency PMAs（印刷第 69 页 / PDF 第 76 页，NOTE）：`Non-idempotent regions might not support misaligned accesses. Misaligned accesses to such regions should raise access-fault exceptions rather than address-misaligned exceptions, indicating that software should not emulate the misaligned access using multiple smaller accesses, which could cause unexpected side effects.`（issue 引用的 §3.6.1 为旧版编号）。
- 规范判定：`violation`（置信度 `medium`）。非幂等区域上的非对齐访问应触发 access-fault 而非 address-misaligned；运行时观察到 mcause=4/6 而非推荐的 5/7，方向与 NOTE 推荐相反。因原文是 NOTE 内 `should` 推荐而非强制 `must`，判定保留 medium 置信度并明确该限制。
- 完整引用、行为对比与局限见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形在运行期间捕获于 `run/wave_full/repro_mmio_misaligned.bin-selfcheck.vcd`（3,770,326,162 字节，SHA256 `10a89a960ac1f164c12d4f4b01eb26250001ff7ab796a22d6a97ca9642ffaae2`，`complete=true`，`truncated=false`），使用 wavekit 0.8.3 分析后生成 `run/wave/` 派生关键窗口与 `report/wave_analysis.json`、`report/wave_analysis_report.md`，并按策略清理完整波形（`purged=true`、`purged_at=2026-12-24T02:18:05+08:00`、`purge_reason=wave_analysis_report_written`），仅保留路径、字节数、SHA256、`complete`、`purged` 元数据；完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- 波形一致性判定：`bug_consistency.verdict = consistent`（置信度 `high`），检查 C1–C7 全部 `pass`：
  - C1 reproduced/rtl_bug 成立；C2 目标 PC `0x80000038` 由命令行解析；C3 反汇编匹配 `80000038: 0009a283 lw x5,0(x19)`；
  - C4 在 12 个波形事件中观察到目标 PC（如 cycle 8362 ROB commit 调试 PC）；
  - C5 在 cycle 8376 观察到 trap CSR `mcause=0x4, mepc=0x80000038, mtval=0x20000001`；在 cycle 8467 观察到 store trap CSR `mcause=0x6, mepc=0x80000054, mtval=0x20000001`；
  - C6 波形 CSR 与 issue/日志报告的 RTL 实际行为一致（`satp=0x0`、`mcause=0x4`、`mtval=0x20000001`）；
  - C7 cycle 18930 波形 UART 输出包含运行日志结果行 `RESULT: ... STATUS=0000000000000000`。
- 派生关键窗口波形 `run/wave/repro_mmio_misaligned.bin-selfcheck_window.vcd`（49,111 字节，SHA256 `37ca7c6ef0d344ae884b1dca7563d9370a801c467b18c69eef1f2df23a4dc1c6`，cycles 8212..8804，time 16424..17608）与事件文本 `run/wave/text/repro_mmio_misaligned.bin-selfcheck_events.txt`（5666 字节）位于 `run/wave/`，清单位于 `run/wave/wave_manifest.json`（schema_version 2 / wave_policy_version 1）。
- 未覆盖项：自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链；仅覆盖当前选中程序。详见 `report/wave_analysis_report.md`、`report/wave_analysis.json` 与 `run/result.json:wave`。

## 结论

`reproduced`（`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`）。在精确匹配 RTL commit `ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec`、DefaultConfig、1 core 的 trace-enabled RTL EMU 上实际运行构造的最小自检程序，确认非对齐访存到非幂等 PMA 区域（c=0）时 RTL 分别产生 `loadAddrMisaligned`（mcause=4）与 `storeAddrMisaligned`（mcause=6），而非规范推荐的 `loadAccessFault`（5）/`storeAccessFault`（7）；该行为与 issue 报告和静态 RTL 逻辑一致，波形与运行证据互相印证。仍需注意 RTL commit 与 NUM_CORES 为推断值、构造程序与 reconstructed ELF 无原始附件、使用 selfcheck 无外部参考模型，以及规范条款为 NOTE 级 `should` 推荐等限制，详见 `README.md` 与 `run/result.json:warnings`。

产物目录 `.` · [result.json](run/result.json)
