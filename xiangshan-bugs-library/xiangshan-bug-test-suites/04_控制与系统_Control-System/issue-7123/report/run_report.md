# #7123 带程序复现 · reproduced

核心bug:MachineLevel.scala:302 将 PLIC 的 platformIRP.MEIP 与 IMSIC 的 aiaToCSR.meip 直接相或且未用 machine-level eidelivery 门控 PLIC 路径，导致 eidelivery=0 禁用外部中断投递时 PLIC 仍置位 mip.MEIP 并可能触发本应禁用的 M 态外部中断。

原始 selfcheck 判定：`reproduced`（`selfcheck`，UART RESULT 行匹配 `^RESULT: .* BUG_REPRODUCED$` 且以 good trap 结束）

RTL 提交 `3624cdcaa6e8db6f969120fb983d800a2d9005d7` · Config `XSNoCTopConfig`/`XSNoCTopConfig` · EMU `matched`（包内隔离精确构建） · `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`
参考模型：`selfcheck`（`--no-diff`，bare-metal UART 自检；issue 仅做 static RTL inspection，未提供可执行程序或参考模型日志）

候选程序 1 个 · 实际运行 1 次
- `repro_plic_eidelivery.bin` 反汇编：`case/programs/disasm/repro_plic_eidelivery.disasm`

## 运行结果

- `repro_plic_eidelivery.bin`（raw，constructed from issue description/program-01.scala）× selfcheck → `good_trap`（退出码 0）
  - UART `RESULT` 行：`RESULT:  eidelivery=0000000000000000 pending=0000000000000002 mip=0000000000000800 mie=0000000000000000 BUG_REPRODUCED`
  - 运行日志：`run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log`；运行内嵌 commit marker 为 `Core  0's Commit SHA is: 3624cdcaa6, dirty: 0`（L27920）
  - 终态：`Core 0: HIT GOOD TRAP at pc = 0x800001a0`（L27923）；`instrCnt = 1,753, cycleCnt = 13,915, IPC = 0.125979`（L27924）
  - 用时：77.502 s（timeout 2400 s）；exit_code=0、timed_out=false；运行命令和完整环境记录在 `run/runs/repro_plic_eidelivery.bin-selfcheck/command.json` 与 `environment.json`
  - 期望/实际：machine-level IMSIC `eidelivery` 写 0 并读回 0 后，AIA §3.8.1 要求外部中断投递禁用；即使 PLIC source 1 pending 且已使能给 context 0，`mip.MEIP`（bit 11）也必须为 0。本次实际读回 `mip=0x800`（`MEIP=1`）、`mie=0`、PLIC `pending=0x2`，程序输出 `BUG_REPRODUCED`，与 issue 描述一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`，`ai_triage.confidence=0.98`）
- 是否为真实 RTL bug：`true`（依据：在匹配 RTL commit 3624cdcaa6 的 XSNoCTopConfig 1-core trace-enabled EMU 上实际运行复现程序，观测到 issue 描述的 `eidelivery=0` 时 `mip.MEIP=1`；RTL 源码定位到 NewCSR `MachineLevel.scala:302` 将 PLIC `platformIRP.MEIP` 与 IMSIC `aiaToCSR.meip` 无条件相或而未对 PLIC 路径做 `eidelivery` 门控，属于运行时 RTL 缺陷而非构建、配置或参考模型问题）
- Issue 期望：按 RISC-V AIA v1.0 §3.8.1，machine-level `eidelivery=0` 时 `mip.MEIP` 必须保持 0；本实现 `eidelivery` 仅接受 0/1，不支持可选 `0x40000000` PLIC 直连模式。
- 实际观察：`eidelivery=0000000000000000`、`pending=0000000000000002`（PLIC source 1）、`mie=0000000000000000`、`mip=0000000000000800`（MEIP=1）；终态 good trap `0x800001a0`，无意外 trap。
- 理由：波形显示窗口内 `eidelivery=0`、IMSIC `toCSR_pending=0`、`fromAIA_meip=0`、`aiaToCSR_meip=0` 全程未贡献 MEIP；PLIC `pending_0` 在 cycle 5739 升 1、context 0 输出 `auto_int_out_0_0` 在 5740 升 1、backend 外部中断在 5742 升 1、`platformIRP_MEIP` 与 `mip.regOut_MEIP/rdataFields_MEIP` 在 5743 升 1；目标 `csrrs x20,mip,x0` 在 cycle 5992..6004 提交，CSR 读端口 cycle 5993/5994 读 `mip`（addr `0x344`）返回 `0x800`、cycle 6002/6003 读 `mie`（addr `0x304`）返回 `0`，UART 输出与日志一致。
- 替代解释：非构建/配置错误（EMU commit/配置/1-core/内嵌 marker 全部匹配且 `--no-diff` 自检运行成功，build.log 记录 `XSNoCTopConfig`、`--num-cores 1`、`--trace`、`[CommitIDModule] SHA=3624cdcaa6 dirty=0`、`build_exit=0`）；非参考模型不匹配（未使用外部参考库，以规范推导、波形和 UART 自检判定）；非 mstatus.MIE 影响（`mie=0` 且程序未使能 M 态中断）；非 PLIC 配置错误（波形确认 source 1 priority=1、context 0 enable bit0=1、threshold=0、pending=1，输出已到达 core）。
  - 证据：`run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log`、`run/version.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`artifacts/emulator/build.log`。

## RTL 分析与最小复现

- 缺陷位置：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302` @ `3624cdcaa6`；相关连接 `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:170,234`，`ChiselAIA/src/main/scala/IMSIC.scala:258,262,324` @ `b24aa023aa44632dbfb12c46100b91dceb085b24`。
- 机制：`MachineLevel.scala:302` 为 `regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip`。其中 `platformIRP.MEIP` 来自 `csrIn.externalInterrupt.meip`（PLIC context 0 外部中断），`aiaToCSR.meip` 来自 `imsic.toCSR.pendings(0)`（IMSIC）。ChiselAIA `fixEIDelivery(x) = x & 1.U` 只允许写入 0/1，`toCSR.pending := (eidelivery(xlen-1,1) === 0.U) && eidelivery(0) && (toCSR.topei =/= 0.U)` 在 `eidelivery=0` 时门控 IMSIC 侧；但 `platformIRP.MEIP` 直接与 `aiaToCSR.meip` 相或，未受 `eidelivery` 门控，导致 PLIC 请求在 `eidelivery=0` 时仍置位 `mip.MEIP`，并可能触发本应禁用的 M-mode 外部中断。
- 触发条件：machine-level `eidelivery=0`（`miselect=0x70`、`mireg=0` 写并读回 0），PLIC source 1 配置 priority=1、context 0 enable=1（bit 1）、threshold=0 且 source 1 pending；此时读取 `mip` 得到 `MEIP=1`（即使 `mie=0`）。
- 构造程序：`case/programs/src/repro_plic_eidelivery.s`（按 issue 描述与 `case/attachments/issue-7123/source/program-01.scala` 的缺陷行构造；M 态清零 mstatus/mie/mideleg/medeleg，开放 PMP，写 `0x40070000` intrGen 清零，写/读 `eidelivery`，配置 PLIC source 1/context 0，写 intrGen bit0 触发、轮询 PLIC pending bit1、延迟后读 `mip`/`mie` 并按结果输出 `RESULT` 行，最后经 AM trap exit 进入 good trap），链接脚本 `case/programs/src/link.ld`，构建脚本 `case/programs/src/build.sh`。
- 四件套及 SHA256：
  - BIN：`case/programs/bin/repro_plic_eidelivery.bin` = `0655ab8d30d9470c86dad8de58118849bc5cfad71632b912d51e39d24a196b8f`
  - ELF：`case/programs/elf/repro_plic_eidelivery.elf` = `bc6586ed79d824e51d2b8e7255be84fa148487aef68bfa3942e12224fdb2ca99`
  - 反汇编：`case/programs/disasm/repro_plic_eidelivery.disasm` = `c4bc120f5067df1b8343552f2091c9b642d9cf180fdc9f79156d5d63c17035c6`
  - 源码：`case/programs/src/repro_plic_eidelivery.s` = `a819f19416184da845e02d608bae1cf3ecade3cef7495543b006cb21b5e569f5`
- 重建验证：由源码在隔离目录重建 BIN/ELF/disasm，与保留文件逐字节一致（`bin_byte_identical=true`、`elf_byte_identical=true`、`disasm_byte_identical=true`、`cmp_s_bin=true`）；输入 issue 仅提供描述与一行 Scala 片段，没有原始 BIN/ELF，本包 ELF 明确标为 `elf_kind: "reconstructed"`，不声称与不存在的原始 ELF 一致。参见 `case/programs/programs.json`。
- 关键地址：入口 `0x80000000`；`miselect=0x70` 写 `0x80000048`；`mireg` 写 `eidelivery=0` `0x8000004c`、读回 `0x80000050`；PLIC source 1 priority `0x80000060`；context 0 enable `0x8000006c`；threshold `0x80000074`；intrGen bit0 触发 `0x80000084`；轮询 PLIC pending `0x80000098`；读 mip `0x800000c8`（`csrrs x20,mip,x0`）；读 mie `0x800000cc`；分类/打印 `0x800000f8`/`0x80000104`；AM trap exit `0x800001a0`；`m_trap` `0x800001a8`。

## 波形分析摘要

- 已按强制策略捕获完整波形 `run/wave_full/repro_plic_eidelivery.bin-selfcheck.vcd`（2,685,129,371 bytes，SHA256 `889d917ae9ad539ba67d00e70ea1d3c39e3973a84cf16e8ebfda2fed87c09415`，complete=true），并使用 wavekit 0.8.3 在 `TOP.clock` posedge 采样分析。
- 自动检查 C5 因目标 PC `0x800000c8` 是非 trap CSR 读指令且窗口内无 trap 而标记 `unknown`，人工复核确认不适用；C6 人工复核依据波形 mip 读回 `0x800` 与日志/issue 一致改为 `pass`；新增内部 PLIC/IMSIC/CSR 读回检查 C8-C11（全部 pass）；一致性判定 `consistent`，置信度 `high`。
- 关键窗口为 `run/wave/repro_plic_eidelivery_window.vcd`（48,186 bytes，58 信号，绝对 cycles 5650..6304，含 PLIC source1 priority/enable/threshold/pending/output、backend external meip、csrMod platformIRP/fromAIA/mip.*、IMSIC eidelivery/toCSR_pending 等内部信号），文本摘录 `run/wave/text/repro_plic_eidelivery_events.txt`；详细证据见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。完整波形仅在分析期间位于 `run/wave_full/`，报告完成后清理并保留路径、字节数、SHA256、`complete` 与清理元数据，不进入 deliver；交付使用 `run/wave/` 派生窗口。

## RISC-V 规范分析摘要

- 最新正式版核验：先调用 `/xs-riscv-manual` 检查 RISC-V Privileged ISA Manual 最新正式版 `v20260120`（checked_at `2026-12-23T14:58:38+08:00`，`latest_verified`），该卷仅 CSR listing 提及 `eidelivery`，不含 AIA §3.8.1 规范正文；随后直接核验官方 `The RISC-V Advanced Interrupt Architecture`（AIA）`v1.0` 文档与官方 PDF（`https://docs.riscv.org/reference/aia/v1.0/index.html`、`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf`）。
- 总体判定：`violation`（置信度 `high`）。
- 关键条款：AIA v1.0 §3.8.1 External interrupt delivery enable register (eidelivery)（印刷页 27 / PDF 页 28）规定 `eidelivery` 控制外部中断是否出现在 hart 的 `*ip`（如 `mip.MEIP`）以及来源，`0 = Interrupt delivery is disabled`，`0x40000000 = Interrupt delivery from a PLIC or APLIC is enabled (optional)`；§3.10 Interrupt delivery and handling（印刷页 30 / PDF 页 31）规定 `eidelivery = 0` 时中断信号保持 de-asserted。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 本设计 `fixEIDelivery(x)=x & 1.U` 未实现可选的 `0x40000000` 直连模式；实际运行写入并读回 `eidelivery=0` 后 `mip.MEIP` 仍被 PLIC 置 1，直接违反上述要求。

## 结论

- `verdict=reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`。
- 证据闭环：运行成功触发 issue 所述 `eidelivery=0` 时 `mip.MEIP=1`；精确匹配的 RTL commit 与 `XSNoCTopConfig`/1-core 隔离构建 trace-enabled EMU；RTL 源码解释 PLIC 路径绕过 `eidelivery` 门控；波形直接证明 PLIC pending → context 0 输出 → backend → `platformIRP_MEIP` → `mip.regOut_MEIP/rdataFields_MEIP` → CSR 读回 `0x800`，且 IMSIC 路径全 0；RISC-V AIA 规范明确判为违规。
- 产物目录 `2026_issue_kmhv2/workplace/issue-7123`（交付候选 `2026_issue_kmhv2/deliver/issue-7123`）· [result.json](../run/result.json)

## 已知限制与未验证项

- 原始 issue 仅提供 `description.md` 与 `source/program-01.scala`（一行缺陷代码片段），未提供可运行 BIN/ELF 或具体复现程序；本包程序是基于 issue 描述构造的 bare-metal 自检程序，ELF 为 reconstructed，不声称与原始二进制一致。
- 共享 EMU 索引在 3624cdcaa6 仅有 DefaultConfig 1-core 与 legacy KunminghuV2Config，缺少 issue 指定的 XSNoCTop + PLIC + IMSIC 配置；按流程先做只读 `/xs-static-emu --dry-run` 规划（reused=1，config_source=assumed），未修改共享 `artifacts/emu/`、`artifacts/legacy-build/` 或 issue 输入；随后在共享目录之外隔离 worktree 按精确 commit 构建 `CONFIG=XSNoCTopConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=16` trace-enabled EMU，构建日志、内嵌 commit marker、配置参数与 SHA256 已校验并复制到 `artifacts/emulator/`。
- `src/test/scala/top/SimTop.scala` 的 `XiangShanSim` harness 始终构造 `XSTop`，而非 `TopMain` 按 `UseXSNoCTop` 选择 `XSNoCTop`；本次 elaboration config 为 `UseXSNoCTop=true` 的 `XSNoCTopConfig`，`build.log` 确认 PLIC interrupt map `[1,64]=>plicSource`、`[65,65]=>beu` 与 IMSIC/APLIC 均例化并连接。
- issue 未附带 Spike/NEMU 参考库；本次采用 `--no-diff` UART RESULT 自检与规范推导裁决，未运行外部 Spike/NEMU 参考模型。
- 规范分析基于官方 AIA v1.0；未核对 PLIC 独立规范细节、S/U/VS 级 eidelivery 与可选 `0x40000000` 模式行为。
- 只运行一个程序、一次运行、单核配置；完整波形约 2.69 GB，分析完成后清理并在各记录保留路径、字节数、SHA256、`complete` 与清理元数据，交付包只包含 `run/wave/` 下的关键窗口与文本摘录。
- 独立环境复跑由 `finalize_repro.py` 的 isolated rerun 在 `/dev/shm` 包副本上执行，结果记录在 `validation/reproduce.json`。

## 证据文件

- `case/issue.json`、`case/attachments/issue-7123/`（issue 原始描述、元数据与代码片段）
- `case/programs/programs.json`、`case/programs/{bin,elf,disasm,src}/repro_plic_eidelivery.*`
- `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- `run/version.json`、`run/result.json`
- `run/runs/repro_plic_eidelivery.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`
- `run/wave/wave_manifest.json`、`run/wave/repro_plic_eidelivery_window.vcd`、`run/wave/text/repro_plic_eidelivery_events.txt`
- `report/run_report.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
- `validation/reproduce.json`、`validation/integrity.json`、`validation/portability.json`、`environment/versions.json`、`environment/dependencies.json`（由打包收尾生成/刷新）
