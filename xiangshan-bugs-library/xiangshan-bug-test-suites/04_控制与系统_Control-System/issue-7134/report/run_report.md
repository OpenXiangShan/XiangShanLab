# #7134 带程序复现 · reproduced

核心bug:NewCSR 的 VirtualSupervisorLevel 在 menvcfg.DTE 或 henvcfg.DTE 为 0 时只把组合读输出 regOut.SDT 掩零，未阻止底层 CSRModule 的 reg.SDT 随写使能锁存写入值，也未在 writeSDT=0 时清除 reg.SIE，导致 DTE 重新使能后 vsstatus 同时暴露 SDT=1 与 SIE=1，并可通过 VS 模式 sstatus 别名被 guest 读到，违反 Ssdbltrp 的 DTE=0 只读零与 SDT/SIE 互斥要求。

原始 selfcheck 判定：`reproduced`（`selfcheck`，UART RESULT 行匹配 `^RESULT: .* BUG_REPRODUCED$` 且以 good trap 结束）

RTL 提交 `3c75c53c90d86bcff671db46bfe981d3d2845c6f` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`
参考模型：`selfcheck`（`--no-diff`，bare-metal UART 自检；issue 未提供原始可执行程序或参考模型日志）

候选程序 1 个 · 实际运行 1 次
- `repro_vsstatus_sdt.bin` 反汇编：`case/programs/disasm/repro_vsstatus_sdt.disasm`

## 运行结果

- `repro_vsstatus_sdt.bin`（raw，constructed from issue description/program-02.S）× selfcheck → `good_trap`（退出码 0）
  - UART `RESULT` 行：`RESULT:  r0=0000000001000002 r1=0000000001000002 r2=0000000001000002 scause=000000000000000A sepc=0000000080000140 BUG_REPRODUCED`
  - 运行日志：`run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log`；运行内嵌 commit marker 为 `Core  0's Commit SHA is: 3c75c53c90, dirty: 0`（L35334）
  - 终态：`Core 0: HIT GOOD TRAP at pc = 0x8000025c`（L35337）；`instrCnt = 1,613, cycleCnt = 18,098, IPC = 0.089126`（L35338）
  - 用时：184.069 s（timeout 2400 s）；exit_code=0、timed_out=false；运行命令和完整环境记录在 `run/runs/repro_vsstatus_sdt.bin-selfcheck/command.json` 与 `environment.json`
  - 期望/实际：在 `menvcfg.DTE==0` 或 `henvcfg.DTE==0` 窗口向 `vsstatus` 写入 `SDT|SIE` 后，规范要求 SDT 写入被忽略、DTE 使能后 R0/R1/R2 掩码值为 `0x2`；本次三个子测试均读到 `0x01000002`（SDT=1 且 SIE=1），与 issue 报告一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：在匹配 RTL commit 3c75c53c90 的 1-core DefaultConfig trace-enabled EMU 上实际运行复现程序，观测到 issue 描述的 `0x01000002` 非法状态；RTL 源码定位到 NewCSR `VirtualSupervisorLevel.scala:40-50` 的掩码只作用于组合输出而不阻止底层 `reg.SDT` 写入，属于运行时 RTL 缺陷而非构建、配置或参考模型问题）
- Issue 期望：`Ssdbltrp` 下 `menvcfg.DTE==0` 或 `henvcfg.DTE==0` 时 `vsstatus.SDT`（bit 24）为 read-only zero，写入忽略；`SDT` 与 `SIE` 不得同时为 1；VS 模式 `csrr sstatus` 应读到 `0x2`。
- 实际观察：R0（menvcfg.DTE=1, henvcfg.DTE=0 窗口写）读回 `0x01000002`；R2（两个 DTE=0 窗口写）读回 `0x01000002`；R1（live VS-mode，V=1 经 sstatus 别名读取）读回 `0x01000002`；trap 记录 `scause=0xa`、`sepc=0x80000140` 为程序故意 `vs_ecall`。
- 理由：波形直接显示 `cycle=8538/8612/8722` 时底层 `vsstatus.reg_SDT=1` 且 `reg_SIE=1`，同时组合 `regOut_SDT=0`（DTE=0）；DTE 使能（cycle 8550/8636/8734）后 `regOut_SDT=1`，读回 0x01000002；VS 态 cycle 8962 经 sstatus 别名读回同值，与日志 RESULT 行一致。
- 替代解释：非构建/配置错误（EMU commit/DefaultConfig/1-core/内嵌 marker 全部匹配且 `--no-diff` 自检运行成功）；非参考模型不匹配（未使用外部参考库，以规范推导和 UART 自检判定）；非 trap 恢复错误（目标写指令是非 trap CSR 写，故意 ecall 用于从 VS 返回并打印签名）。
  - 证据：`run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log`、`run/version.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`。

## RTL 分析与最小复现

- 缺陷位置：`src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50` @ `3c75c53c90`。
- 机制：`writeSDT := Mux(menvcfg.DTE && henvcfg.DTE, w.wdataFields.SDT.asBool, 0.U)`；当 DTE 条件为假时，`when (!(menvcfg.DTE && henvcfg.DTE)) { regOut.SDT := false.B }` 只把组合读输出 `regOut.SDT` 置零，底层 `CSRModule` 的 `reg.SDT` 仍随 `w.wen` 锁存写入值 `1`；同时 `when (writeSDT && w.wen) { reg.SIE := false.B }` 因 `writeSDT=0` 不执行，`reg.SIE` 保留写入的 `1`。因此底层同时保存 `SDT=1` 与 `SIE=1`，待 `menvcfg.DTE=1` 且 `henvcfg.DTE=1` 时 `regOut.SDT` 不再被屏蔽，`vsstatus` 读出非法值 `0x01000002`，并在 V=1 时经 sstatus 别名对 guest 可见。
- 触发条件：在 `menvcfg.DTE==0` 或 `henvcfg.DTE==0` 期间执行 `csrw vsstatus, (1<<24)|(1<<1)`，随后使能 `menvcfg.DTE` 与 `henvcfg.DTE`，再读取 `vsstatus` 或在 VS 态读取 `sstatus`。
- 构造程序：`case/programs/src/repro_vsstatus_sdt.s`（按 issue 描述与 `case/attachments/issue-7134/source/program-02.S` 的 R0 序列及 R1/R2 表格构造；含 M/HS/VS 态切换、PMP 开放、UART 输出和 trap 处理），链接脚本 `case/programs/src/link.ld`，构建脚本 `case/programs/src/build.sh`。
- 四件套及 SHA256：
  - BIN：`case/programs/bin/repro_vsstatus_sdt.bin` = `a319acecb6daa1dc46bad18bce8b62e031fb2625edc77cb219b5f868fc78b4a1`
  - ELF：`case/programs/elf/repro_vsstatus_sdt.elf` = `7a241051bdefd2919af3e0cadd29ab90e8cf07210679037f0d07f82644541d27`
  - 反汇编：`case/programs/disasm/repro_vsstatus_sdt.disasm` = `d885fe58c41f7b1b7676285b70d805d2f682cd2354903bb3aff687f3a3feff7c`
  - 源码：`case/programs/src/repro_vsstatus_sdt.s` = `b121272b82fa4616b357ba2e2cf82be2f8ad22eb846b9ab1b139386422019cbd`
- 重建验证：由源码在隔离目录重建 BIN/ELF/disasm，与保留文件逐字节一致（`bin_byte_identical=true`、`cmp_s_bin=true`）；由于输入 issue 只有代码片段、没有原始 BIN/ELF，本包 ELF 明确标为 `elf_kind: "reconstructed"`，不声称与不存在的原始 ELF 一致。参见 `case/programs/programs.json`。
- 关键地址：入口 `0x80000000`；R0 写 vsstatus `0x80000074`（`csrrw x0,vsstatus,x9`）、读回 `0x8000007c`；R2 写 `0x80000094`；R1 VS 态读 `0x8000012c`；故意 `vs_ecall` `0x80000140`；UART 打印/退出 `0x8000025c`。

## 波形分析摘要

- 已按强制策略捕获完整波形 `run/wave_full/repro_vsstatus_sdt.bin-selfcheck.vcd`（2,586,195,263 bytes，SHA256 `d2d00a492e8410f01b95c6fbcb7f435ce071f82fb8ee0cd7e6a33ee8334ef513`，complete=true，truncated=false），并使用 wavekit 0.8.3 在 `TOP.clock` posedge 采样分析。
- 自动检查 C5 因目标 PC `0x80000074` 是非 trap CSR 写而不适用（窗口内 trap 是程序故意的 VS 态 ecall，`sepc=0x80000140`、`scause=0xa`），人工复核将其记为 `unknown`，并新增内部 CSR 写/读/DTE/VS 别名检查 C8-C11（全部 pass）；一致性判定 `consistent`，置信度 `high`。
- 关键窗口为 `run/wave/repro_vsstatus_sdt.bin-selfcheck_window.vcd`（cycles 8150..9289，92 信号，含 28 个 csrMod 内部信号），文本摘录 `run/wave/text/repro_vsstatus_sdt.bin-selfcheck_events.txt`；详细证据见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。完整波形仅在分析期间位于 `run/wave_full/`，报告完成后清理并保留路径、字节数、SHA256 与清理元数据，不进入 deliver；交付使用 `run/wave/` 派生窗口。

## RISC-V 规范分析摘要

- 最新正式版核验：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, `v20260120 Official Release`（通过 `/xs-riscv-manual` 在线核验，核验时间 `2026-12-23T11:24:12+08:00`；详细记录见 `report/spec_analysis_report.md` 和 `report/spec_analysis.json`）。
- 总体判定：`violation`（置信度 `high`）。
- 关键条款：§2.1 CSR Address Mapping Conventions（印刷页 13 / PDF 页 20）只读位写入忽略；§3.1.18 menvcfg（印刷页 56 / PDF 页 63）menvcfg.DTE=0 时 vsstatus.SDT 只读零；§15.2.5 henvcfg（印刷页 160 / PDF 页 167）henvcfg.DTE=0 时 vsstatus.SDT 只读零；§15.2.11 vsstatus（印刷页 163 / PDF 页 170）V=1 时 sstatus 访问替换为 vsstatus；§12.1.1.5 Double Trap Control（印刷页 115 / PDF 页 122）SDT=1 时 SIE 必须清零/不能同时为 1。
- 观测的三子测试 `0x01000002` 直接违反上述只读零与 SDT/SIE 互斥要求，且 R1 证明对 VS 态 guest 可见。

## 结论

- `verdict=reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`。
- 证据闭环：运行成功触发 issue 所述非法状态；精确匹配 EMU commit/config/1-core；RTL 源码解释底层锁存机制；波形直接证明 `reg_SDT/reg_SIE` 锁存与 `regOut_SDT` 掩码及后续暴露；RISC-V 规范明确判为违规。
- 产物目录 `2026_issue_kmhv2/workplace/issue-7134`（交付候选 `2026_issue_kmhv2/deliver/issue-7134`）· [result.json](../run/result.json)

## 已知限制与未验证项

- 原始 issue 只提供 `source/program-01.scala` 与 `source/program-02.S` 片段，未提供可运行 BIN/ELF；本包程序是基于 issue 描述构造的 bare-metal 自检程序，ELF 为 reconstructed，不声称与原始二进制一致。
- issue 未明确列出 CONFIG/NUM_CORES 与完整参考模型日志；本次采用共享 verified 索引中 commit/config/core 完全匹配的 3c75c53c90 DefaultConfig 1-core trace-enabled EMU，并采用 `--no-diff` UART 自检（未运行外部 Spike/NEMU 参考库）。
- 规范核验依赖 `v20260120` 最新正式版；issue 表格中的子测试 R3（M/HS 直接 CSR 写）未单独实现；未触发 double-trap 异常交付路径；未验证 vsstatus 的其他字段（WPRI、FS、VS、XS、SD 等）。
- 只使用一个程序、一次运行和单个核心配置；完整波形很大（约 2.59 GB），分析完成后已按策略清理并保留元数据，交付包只包含 `run/wave/` 下的关键窗口与文本摘录。
- 独立环境复跑由 `finalize_repro.py` 的 isolated rerun 在 `/dev/shm` 包副本上执行，结果记录在 `validation/reproduce.json`。

## 证据文件

- `case/issue.json`、`case/attachments/issue-7134/`（issue 原始描述、元数据与代码片段）
- `case/programs/programs.json`、`case/programs/{bin,elf,disasm,src}/repro_vsstatus_sdt.*`
- `run/version.json`、`run/result.json`
- `run/runs/repro_vsstatus_sdt.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`
- `run/wave/wave_manifest.json`、`run/wave/repro_vsstatus_sdt.bin-selfcheck_window.vcd`、`run/wave/text/repro_vsstatus_sdt.bin-selfcheck_events.txt`
- `report/run_report.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
- `validation/reproduce.json`、`validation/integrity.json`、`validation/portability.json`、`environment/versions.json`、`environment/dependencies.json`（由打包收尾生成/刷新）
