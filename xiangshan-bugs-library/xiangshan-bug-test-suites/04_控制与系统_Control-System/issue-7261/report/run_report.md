# #7261 复现报告

核心bug:NewCSR 的 sstateen0 读路径按 hstateen0/mstateen0 掩码（regOut），但写路径未对 VS 模式按 hstateen0 掩码，VS 对只读零位 C（bit0）的 csrsi sstateen0,1 直接更新共享 backing register reg.C，使该写入在陷阱回 HS 后通过 HS 读 sstateen0 暴露为 bit0=1，而 hstateen0/mstateen0 未被修改，违反 Smstateen/Ssstateen 对只读零位写入忽略的规范要求。

## Issue 与运行环境

- Issue：OpenXiangShan/XiangShan #7261，标题 `Smstateen: VS-mode writes to masked sstateen0.C modify backing register and become visible in HS-mode`，分支 `kunminghu-v3`（issue 说明该问题同时存在于 master 与 kunminghu-v3），URL `https://github.com/OpenXiangShan/XiangShan/issues/7261`，标签 `type: bug/reported`、`module: backend`、`version: kunminghu-v2`、`version: kunminghu-v3`。
- 输入目录：`2026_issue/have_case_issue/kmhv2/issue-7261`（只读，未修改）。
- RTL commit：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`（短 SHA `3c75c53c90`，`dirty=0`）；issue 未填写 `rtl_commit`，但描述引用 `kunminghu-v3` 的 `SupervisorLevel.scala L174-180`，与 `3c75c53c90` 实际行号一致；该 commit 的构建证据与运行内嵌 marker 均匹配。
- EMU：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`
  - SHA256 `75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`，大小 353,009,672 bytes；trace-enabled（`trace=vcd`），`DefaultConfig`，1 core，threads 16，difftest=1，chiseldb=1，status verified。
  - 匹配证据：`artifacts/emulator/local_index.json` 记录共享 verified 条目；`artifacts/emulator/build.log` L514 开始、L786 `--config DefaultConfig`、L787 `--num-cores 1 --with-chiseldb ... --enable-difftest`、L3140-L3141 `[CommitIDModule] SHA=3c75c53c90; dirty=0`、L5498/L5503 `NUM_CORES=1`、L5526 `make complete`、L5527 `unshare/make rc=0 timeout=False`；运行日志 `run/runs/repro_sstateen0.bin-selfcheck/emu.log` L35334 `Core  0's Commit SHA is: 3c75c53c90, dirty: 0`。
  - 共享 `artifacts/emu/`、`artifacts/legacy-build/` 与 issue 输入目录均只读，未修改。
- 参考模型：采用 UART RESULT 自检（`selfcheck`）。issue 附件仅提供代码片段（`program-01.scala`、`program-02.S`），未提供可运行程序或 Spike/NEMU 参考日志；本次运行使用 `--no-diff`，未调用外部参考库。
- 环境：无 sudo；所有 EMU 运行均在包内使用包相对路径、trace-enabled EMU 与 `--dump-wave-full` 采集完整波形，未通过 `--extra-arg` 传波形参数。

## 程序与构建

`case/programs/programs.json` 记录 1 个 bare-metal 程序（`kind=raw`，原始 issue 仅提供 `source/program-02.S` 片段，无原始 BIN/ELF；包内 `repro_sstateen0.elf`/`.disasm` 由验证过的 `repro_sstateen0.s` + `link.ld` 重建，`elf_kind=reconstructed`）：

| 程序 | BIN SHA256 | 作用 |
|---|---|---|
| `repro_sstateen0.bin` | `a44fb6a2d60bc845f5038335a3f33b519995673389f59b74f7735525aa990118` | 主复现：M 态配置 mstateen0/hstateen0，HS 初始化 sstateen0，VS 执行 `csrsi sstateen0,1` 并读回，ecall 委托回 HS 后读 sstateen0 |

- 四件套同 stem：`case/programs/bin/repro_sstateen0.bin`、`case/programs/elf/repro_sstateen0.elf`、`case/programs/disasm/repro_sstateen0.disasm`、`case/programs/src/repro_sstateen0.s`；`programs.json` 与 `run/result.json:programs` 记录四项 SHA256。
- 工具链：`riscv64-unknown-elf-gcc (g6afcc4f6da9) 16.1.0` + `GNU objdump (GNU Binutils) 2.47.20260726`，`-march=rv64gch_zicntr_zihpm_zicbom_zicboz_sstc -mabi=lp64d -nostdlib -nostartfiles -Wl,--no-relax -T case/programs/src/link.ld`；隔离重建与保留文件逐字节一致（`bin_byte_identical=true`）。
- 源文件 `case/programs/src/repro_sstateen0.s`：M 态设置 `mstateen0=0x8000000000000001`（SE0=1,C=1，地址 0x30c）、`hstateen0=0x8000000000000000`（SE0=1,C=0，地址 0x60c）、`medeleg[10]=1`、`stvec=hs_read`、`mepc=hs_begin` 后 `mret` 到 HS；HS 执行 `csrci sstatus,2`、`csrwi sstateen0,0`、预读 sstateen0，随后设置 `hstatus.SPV=1`、`sstatus.SPP=1`、`sepc=vs_probe` 并 `sret` 到 VS；VS 在 `0x800000cc` 执行 `csrrsi x0,sstateen0,1`，在 `0x800000d0` 读回 sstateen0，在 `0x800000e0` 执行 `ecall`；HS 在 `hs_read`（0x800000f0）读取 scause/sepc、后读 sstateen0（0x80000108）与 hstateen0（0x80000110），通过 UART 输出 `RESULT:` 行并以 `li a0,0; .word 0x0005006b` 进入 good trap（0x80000220）。
- 期望输出（issue expected_behavior）：`pre=0`、`vs=0`、`post=0`、`hstateen=0x8000000000000000`、`mstateen=0x8000000000000001`、`scause=0xA`、`sepc=0x800000e0`，即 `PASS`；实际 `post=1` 输出 `BUG_REPRODUCED`。

## 运行结果

唯一 run 使用精确匹配的 trace-enabled EMU（`--no-diff -C 30000 --dump-wave-full --wave-path=run/wave_full/repro_sstateen0.bin-selfcheck.vcd`），完整波形 `complete=true`：

| Run | 结果 | instrCnt / cycleCnt | 关键证据 |
|---|---|---|---|
| `repro_sstateen0.bin-selfcheck` | `exit_code=0`, `outcome=good_trap` | 2,221 / 21,628（IPC 0.102691） | `emu.log` L3 `RESULT:  pre=0000000000000000 vs=0000000000000000 post=0000000000000001 hstateen=8000000000000000 mstateen=8000000000000001 scause=000000000000000A sepc=00000000800000E0 BUG_REPRODUCED`；L35334 commit marker；L35337 `Core 0: HIT GOOD TRAP at pc = 0x80000220` |

- `run/result.json` 记录：`verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`evidence=selfcheck`、`deterministic_verdict=reproduced`、`run_targets` 为 `0x800000cc`、`wave_policy_version=1`、`wave_analysis_required=true`。
- 完整波形：`run/wave_full/repro_sstateen0.bin-selfcheck.vcd`，3,089,924,270 bytes，SHA256 `769a8e7d1b1eb360aec3dcd56ce0d872cfc4807008d5c9c326433decd1b7a92e`，`complete=true`，`truncated=false`；分析/报告完成后清理并保留元数据，不进入 `deliver/`。
- warnings：原始附件仅含代码片段、无原始 BIN/ELF；issue 未声明 CONFIG/NUM_CORES 与参考模型，采用共享 verified 索引的 `3c75c53c90 / DefaultConfig / 1-core` EMU 与 UART 自检。

## AI 语义复核与 RTL 分析

- AI 语义复核判定：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`、`issue_validity=valid`。理由：在精确匹配 RTL commit/config/cores 的 trace-enabled EMU 上，UART RESULT 与 issue 描述逐项一致：VS 读回 `vs=0`（读路径掩码正常），但 HS 后读 `post=1`，而 `hstateen=0x8000000000000000`、`mstateen=0x8000000000000001` 未变；`scause=0xA`、`sepc=0x800000e0` 与故意 VS ecall 委托到 HS 一致；终态 `HIT GOOD TRAP at pc = 0x80000220`，排除程序错误、异常路径错乱与环境问题。
- RTL 分析（RTL `3c75c53c90`）：
  1. `src/main/scala/xiangshan/backend/fu/NewCSR/StateEnBundle.scala`：`Sstateen0Bundle` 的 `C=RW(0)`（bit0），`Hstateen0Bundle` 的 `C` 同为 bit0；`Sstateen0Bundle` 位于 `sMap`/`vsMapS` 之外，读写共享同一 backing register `reg`。
  2. `src/main/scala/xiangshan/backend/fu/NewCSR/SupervisorLevel.scala:174-180`：sstateen0 模块 `regOut := Mux(privState.isVirtual, fromHstateen0.asUInt, fromMstateen0.asUInt) & reg.asUInt`，即仅对读输出 `regOut` 按 `hstateen0`/`mstateen0` 掩码，未在写路径按 `hstateen0` 掩码。
  3. `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`：写循环 `wBundle.wen := wenLegalReg && addr === id.U; wBundle.wdata := wdata`，对所有可写寄存器直接写入；`CSRModule.scala` 的 `RWType()` 通过 `field.addOtherUpdate(wen, wdata.elements(str))` 更新字段。由于 sstateen0 不在 `sMapVS`/`vsMapS` 中，VS 写使能直接到达 `sstateen0.w_wen` 并更新 `reg.C`。
  4. `src/main/scala/xiangshan/backend/fu/NewCSR/CSRPermitModule.scala`：`privilegePermit` 允许 HS/VS 访问 S 级 CSR，`SE0` 访问控制使 VS 访问 sstateen0 合法（本配置 SE0=1），因此缺陷不是权限异常而是写掩码缺失。
  5. 结果：VS 读 `sstateen0` 时 `regOut` 被 `fromHstateen0.C=0` 掩码为 0；但 VS 写 `csrsi sstateen0,1` 更新了共享 `reg.C=1`；返回 HS 后 `privState.isVirtual=0`，`regOut` 改用 `fromMstateen0.C=1` 掩码，故 HS 读 `sstateen0` 得到 bit0=1，而 `hstateen0`/`mstateen0` 本身未被修改。
- 波形直接证据（`report/wave_analysis.json` W5-W8）：cycle 8645-8647 VS 写 `csrMod.io_in_bits_addr=0x10c`、`src=1`、`sstateen0.w_wen=1`、`w_wdata=1`、`fromHstateen0_C=0`，`sstateen0.reg_C` 0→1 而 `regOut_C` 保持 0；cycle 8657 VS 读返回 0；cycle 8684-8685 返回 HS 后 `regOut_C=1`、`scause=0xa`、`sepc=0x800000e0`；cycle 8704 HS 读 `hstateen0=0x8000000000000000`，cycle 8707 HS 读 `sstateen0=0x1`，`hstateen0.reg_C=0`、`mstateen0.reg_C=1`。

## 波形分析摘要

- 报告与数据：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`；派生关键窗口 `run/wave/repro_sstateen0.bin-selfcheck_window.vcd`；完整波形 `run/wave_full/repro_sstateen0.bin-selfcheck.vcd`（仅 workplace 分析用，收尾清理并保留路径/字节数/SHA256/`complete`/`purged` 元数据，不进入 `deliver/`）。
- 工具与范围：`wavekit 0.8.3`，`TOP.clock`，`posedge`；目标 PC `0x800000cc`（`csrrsi x0,sstateen0,1`）；窗口 cycles `8234..8985`；`report/wave_analysis.json:status=pass`、`bug_consistency.verdict=consistent`、`confidence=high`；C1-C4、C6、C7 pass，C5 unknown（目标指令非 trap 指令，窗口内 trap 为故意 ecall `0x800000e0`，其 `sepc=0x800000e0` 与报告一致，不构成矛盾）；`contradictions=[]`。
- 关键波形证据：W1 目标 PC 在译码 `decodeChannels` 被观察到；W2 cycle 8685 trap CSR 快照 `scause=0xa`、`sepc=0x800000e0`、`hstatus=0x200000180`、`sstatus=0x200000100`；W3 cycle 21683 UART 输出与 `emu.log` L3 完全一致；W4 反汇编 `10c0e073` 对应 `csrrsi x0,sstateen0,1`；W5-W8 证明 VS 写更新 `reg.C`、VS 读被掩码为 0、HS 返回后 `regOut_C=1`、HS 读回 1 且 hstateen0/mstateen0 未变。
- 自动脚本初始 C5 因“trap xepc 与目标 PC 不一致”误报 `inconsistent`；已按全量波形人工复核更正为 `unknown`（非 trap 指令不适用），其余检查与深度内部信号证据支持 `consistent`。

## RISC-V 规范分析摘要

- 报告与数据：`report/spec_analysis_report.md`、`report/spec_analysis.json`；手册版本经 `/xs-riscv-manual` 核验为 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120`（`latest_verified`）；`overall_verdict=violation`、`confidence=high`。
- 主要结论：
  - F1 §2.1 CSR Address Mapping Conventions（印刷页 13 / PDF 20）：读写 CSR 中的只读位写入必须被忽略；VS 对只读零位 C 的写入改变了共享 `reg.C` 并在 HS 可见，违反（violation）。
  - F2 §4.1 State Enable Extensions（印刷页 76 / PDF 83）：hstateen 中为 0 的位在 VS 访问 sstateen 时表现为只读零；RTL 仅掩码读输出，写路径泄漏，违反（violation）。
  - F3 §4.1 State Enable Extensions（印刷页 76 / PDF 83）：stateen 位为 WARL 且可为只读零；只读零位不应保留可写底层状态，违反（violation）。
  - F4 §4.2 State Enable 0 Registers（印刷页 78 / PDF 85）：C 位为 bit0，SE0 控制访问；本配置 SE0=1 允许 VS 访问，访问控制正常（compliant），缺陷在写掩码缺失。
- issue 描述引用旧版章节号 §6.1.1、§6.1.2、§2.1、§2.4；在 `v20260120` 中对应 §4.1、§4.2、§2.1（§2.4 为 CSR Field Modulation，本判定不依赖）。

## 结论

- `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；程序在精确匹配 RTL commit `3c75c53c90` / `DefaultConfig` / 1-core 的 trace-enabled EMU 上复现了 issue 描述的 VS 写泄漏到 HS 可见行为；波形一致性与规范分析均支持该结论。
- 交付包将包含 README、manifest、SHA256SUMS、case、artifacts（EMU）、run（不含 `run/wave_full/**`）、report、environment、validation；隔离 `/dev/shm` 复跑由 `scripts/finalize_repro.py` 在收尾阶段执行并写入 `validation/reproduce.json`。

## 已知限制与未验证项

- 原始附件仅提供代码片段 `program-01.scala` 与 `program-02.S`，无原始 BIN/ELF；包内程序为按 issue 描述构造的 bare-metal 自检程序，`elf_kind=reconstructed`，重建 BIN 与保留文件逐字节一致，不声称存在原始 ELF 对照。
- issue 未声明 CONFIG/NUM_CORES 与参考模型；本次使用共享 verified 索引中同 commit/config/1-core 的 trace-enabled EMU，采用 UART RESULT 自检而非外部 Spike/NEMU 参考库。
- 波形覆盖目标 PC、CSR 读写端口、sstateen0/hstateen0/mstateen0 内部寄存器、trap CSR 快照与 UART；未覆盖整条流水线全部控制/数据信号，详见 `report/wave_analysis.json` 的 `unverified`/`not_covered`。
- 未在包内重建并运行修复版 RTL EMU；未运行 ACT4 覆盖审计；未验证 stateen 其他位的 VS 写掩码行为。
- 独立环境复跑由收尾流程在 `/dev/shm` 包副本中执行，结果见 `validation/reproduce.json`。

## 证据文件

- `case/issue.json`、`case/attachments/issue-7261/`、`case/programs/programs.json`
- `run/runs/repro_sstateen0.bin-selfcheck/{emu.log,result.json,command.json,environment.json}`
- `run/version.json`、`run/result.json`、`run/wave/wave_manifest.json`、`run/wave/repro_sstateen0.bin-selfcheck_window.vcd`
- `report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
