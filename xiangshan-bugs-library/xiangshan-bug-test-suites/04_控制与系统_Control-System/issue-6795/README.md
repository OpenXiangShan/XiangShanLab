# #6795 kunminghu-v2: sstatus.SIE cannot be set after menvcfg.DTE is disabled — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`（分支 `kunminghu-v2`）；CONFIG：`KunminghuV2Config`（推断配置，issue 未给出精确 CONFIG）；NUM_CORES：`1`
- 参考模型：`selfcheck`（`--no-diff`）；EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled）
- 核心现象：先置 `menvcfg.DTE=1` 并通过 sstatus alias 设置 SDT，再置 `menvcfg.DTE=0`；之后 `csrsi sstatus,2` 无法将 `sstatus.SIE` 置 1，程序到达 `bug_triggered@0x80000200` 并以 `HIT GOOD TRAP` 结束（instrCnt=55，cycleCnt=4,376）。

## 目录结构
- `case/`：原始 issue 材料（`issue.json`、`attachments/issue-6795/`）与程序四件套（`programs/bin`、`programs/elf`、`programs/disasm`、`programs/src`）及 `programs.json`
- `artifacts/`：包内 trace-enabled EMU 二进制、校验值、build.log 与本地索引记录
- `run/`：`runs/dte-sdt-sie-selfcheck/` 运行记录与日志、`result.json`、`version.json`、`wave/` 派生关键窗口与文本事件、`wave_manifest.json`；`wave_full/` 为完整波形路径（分析后清理，仅保留元数据）
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_{report.md,json}`、`wave_analysis_{report.md,json}`
- `environment/`：打包时生成的版本与依赖记录
- `validation/`：打包时生成的完整性、可移植性与隔离复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/bin/dte-sdt-sie.bin --no-diff --ram-size=256MB \
  -I 100000 -C 60000 --dump-wave-full \
  --wave-path=run/wave_full/dte-sdt-sie-selfcheck.vcd
```
期望输出：`Core 0: HIT GOOD TRAP at pc = 0x80000200`，instrCnt=55、cycleCnt=4,376；超时/周期上限：`-I 100000` 指令、`-C 60000` 周期，退出码 0。若到达 `0x80000100` 表示规范期望的 SIE 已置 1；到达 `0x80000300` 表示意外 trap 或路径异常。

## 证据与判定
- 运行 ID：`dte-sdt-sie-selfcheck`；日志：`run/runs/dte-sdt-sie-selfcheck/emu.log`
  - 关键日志摘录：`Core  0's Commit SHA is: 1fd6f25746, dirty: 0`、`Core 0: HIT GOOD TRAP at pc = 0x80000200`、`Core-0 instrCnt = 55, cycleCnt = 4,376`
- 判定断言：selfcheck 期望正则 `HIT GOOD TRAP at pc = 0x80000200` 匹配，`outcome=good_trap`、`exit_code=0`、`startup_error=false`、`timed_out=false`；无 difftest diff
- 结构化结果：`run/result.json`、`run/runs/dte-sdt-sie-selfcheck/result.json`
- 复现报告：`report/run_report.md`（含 RTL 分析、最小复现与 AI 语义复核）

## RISC-V 规范分析
见 `report/spec_analysis_report.md`（结构化：`report/spec_analysis.json`）。最新正式版 Privileged Architecture v20260120 判定 `violation`（high）：`menvcfg.DTE=0` 时实现应表现为未实现 Ssdbltrp（§3.1）；可见 SDT=0 且本次写未将 SDT 置 1 时显式写 SIE=1 应成功（§12.1.1.5）；隐藏 SDT 参与写副作用不能由 §2.4 授权。

## 波形分析
强制波形分析已执行。完整波形在分析期间生成于 `run/wave_full/`（路径 `run/wave_full/dte-sdt-sie-selfcheck.vcd`，870,641,347 bytes，SHA256 `b1cd6819040c796308fc8542d66700860e22f0e9fe9c9b73ba53ceddcf89a439`，complete=true），使用 `wavekit` 0.8.3 解析并分析，报告写完后已清理完整波形，原始路径、字节数、SHA256、complete 与清理元数据保留在记录中且不进入交付包。交付关键窗口见 `run/wave/dte-sdt-sie_window.vcd` 与 `run/wave/text/dte-sdt-sie_events.txt`，清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `bug_consistency.verdict=consistent`（confidence high），关键证据为 cycle 4329 原始 `reg_SDT=1`、cycle 4352 DTE=0 后可见 `sstatus_SDT=0` 而隐藏 `reg_SDT=1`、cycle 4394 `csrsi sstatus,2` alias 写数据 `0x200000002`、`w_wen=0`，cycle 4395 `reg_SIE=0`，cycle 4425 提交 `0x80000200`。

## 已知限制与未验证项
- 独立环境复现：由收尾时对包副本在 `/dev/shm` 执行校验与复跑生成，状态见 `validation/reproduce.json`（写入 README 时尚未执行，最终以该文件为准）。
- CONFIG/cores：issue Environment 只给出 `kunminghu-v2`、单核 CHI VIP 环境，未给精确 CONFIG；`KunminghuV2Config`/1 core 依据同 commit 只读索引候选与同 commit issue-7229 运行证据推断，`config_source=inferred`，未声称 issue 显式指定。
- 程序来源：issue 未提供原始 ELF `kunminghu-v2-dte-disable-after-enable-gates-reads.ELF`（报告 MD5 `958bf9843a9c08572ddd0c5ccc966439`）；`case/programs/src/dte-sdt-sie.s` 依据 `program-01.S` 触发序列构造，ELF 标记 `reconstructed`，重建 BIN 与包内 BIN 逐字节一致；原报告失败地址 `fail_013@0x800003e4` 与本次独立 marker 地址不同。
- 参考模型：原报告 NEMU `112f2fd1e68d1c8978f964f6a2846104dcd928e8` 同样保留 mstatus.SDT 并在 DTE=0 时清 SIE，difftest 可能漏检；本包采用 `--no-diff` 自检程序直接检查架构 CSR readback，未运行 NEMU/Spike 或修复版 RTL。
- 候选修复与 Spike 补丁未在本次构建/执行；波形只覆盖推出的 63 个信号及关键窗口，未遍历完整流水线所有内部信号。
- 完整波形已按策略清理，未保留 870MB 的原始 VCD，仅保留派生窗口与文本事件。

## 文件来源
- 原始 issue 材料：`case/issue.json`（OpenXiangShan/XiangShan issue #6795）、`case/attachments/issue-6795/description.md`、`metadata.json`、`source/program-01.S`、`source/program-02.scala`、`source/program-03.txt`；评论文件未提供（`has_comments=false`）。
- 恢复/重建程序：`case/programs/src/dte-sdt-sie.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；对应产物 `case/programs/{bin,elf,disasm}/dte-sdt-sie.{bin,elf,disasm}` 由上述源码重建，哈希记录在 `case/programs/programs.json`。
- EMU 与构建证据：`artifacts/emulator/` 中二进制、`emu.sha256`、`commit.txt`、`build.log`、`local_index.json` 复制自共享只读构建产物，包内 `run/version.json` 记录 build.log 与内嵌 commit 校验证据。
- 生成元数据与报告：`run/result.json`、`run/version.json`、`run/runs/dte-sdt-sie-selfcheck/`、`report/`、`run/wave/`、`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`。
