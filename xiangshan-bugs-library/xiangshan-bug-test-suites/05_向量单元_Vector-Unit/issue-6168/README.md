# #6168 [Bug] debug watchpoint trigger lost on FOF non-first element — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`45eeffeb8061530134449f3c44480f19ba7d2f78`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（未使用 difftest reference；通过 JTAG 进入 Debug Mode 并运行程序内自检）
- EMU：`artifacts/emulator/emu-45eeffeb8061530134449f3c44480f19ba7d2f78`（SHA256 `742f21407420ed47304ea821e328b37fab119cf4a6859d67453c8188d60a41b9`，运行日志确认 `Core  0's Commit SHA is: 45eeffeb80, dirty: 0`）

复现现象：在 Debug Mode 中配置 trigger[0] 为 `tdata1=0x6800000000001041`（type=Mcontrol6、dmode=1、action=1、m=1、load=1）、`tdata2=fof_buf+1` 后，M-mode 以 `vsetvli e8,m1`（`vl=4`）执行 16 字节对齐基址的 `vle8ff.v v1,(fof_buf)`，DUT 将 `vl` 从 4 缩减为 1 且未进入 Debug Mode trap。根因位于 `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:294-305` 的 FOF 非首元素 `.otherwise` 分支只更新 `entry.vl`、未保存 `entry.uop.trigger` 与 `entry.exceptionVec`。

## 目录结构

- `case/`：原始 issue 材料、构造程序四件套与可回编译源码、JTAG 驱动
  - `case/attachments/`：issue 原始描述、metadata 与 `program-01.txt` RTL 片段
  - `case/programs/{bin,elf,disasm,src}/`：`fof_debug_trigger.{bin,elf,disasm,s}`、`link.ld`、`build.sh`、`jtag_driver.py`
- `artifacts/emulator/`：精确匹配的 EMU 二进制与构建日志 `build.log`
- `run/`：运行记录（`run/runs/fof_debug_trigger.bin-selfcheck/`）、版本记录、结果、关键窗口波形与事件文本（`run/wave/`）；完整波形在分析期间位于 `run/wave_full/`，报告完成后已清理并保留元数据
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`
- `environment/`：版本与依赖（打包时生成）
- `validation/`：完整性、可移植性与独立 `/dev/shm` 复跑记录（打包/收尾时生成）

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑

EMU 与 JTAG 驱动需并发运行（EMU 使用包内相对路径；JTAG 驱动等待 UART `BOOT`/`READY`，进入 Debug Mode 执行 `debug_routine` 后恢复 M-mode）：

```bash
# 终端 1：启动带 JTAG Remote Bitbang 的 EMU，并采集完整波形与日志
mkdir -p /tmp/issue6168-run
artifacts/emulator/emu-45eeffeb8061530134449f3c44480f19ba7d2f78 \
  -i case/programs/bin/fof_debug_trigger.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/fof_debug_trigger.bin-selfcheck.vcd \
  --enable-jtag --remote-jtag-port 23334 \
  > /tmp/issue6168-run/emu.log 2>&1

# 终端 2：驱动 JTAG 进入 Debug Mode 并等待程序结束
python3 case/programs/src/jtag_driver.py \
  --port 23334 \
  --emu-log /tmp/issue6168-run/emu.log
```

期望输出签名：`RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`；预期 outcome 为 `good_trap`（退出码 0，`HIT GOOD TRAP at pc = 0x80000104`）。超时/周期上限：EMU `-C 200000`（程序退出使用 `-I` 默认不限；历史运行约 91.9 s、`instrCnt=24,496`、`cycleCnt=32,956`）。运行结束后可核对 `run/wave_full/` 下完整波形文件非空且完整。

## 证据与判定

- 运行记录：`run/runs/fof_debug_trigger.bin-selfcheck/`（`emu.log`、`result.json`、`command.json`、`environment.json`）
- 关键日志：
  - `run/runs/fof_debug_trigger.bin-selfcheck/emu.log:5`：`Core  0's Commit SHA is: 45eeffeb80, dirty: 0`
  - `run/runs/fof_debug_trigger.bin-selfcheck/emu.log:11`：`RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`
  - `run/runs/fof_debug_trigger.bin-selfcheck/emu.log:29901`：`HIT GOOD TRAP at pc = 0x80000104`
- 自检断言：`outcome=good_trap`，`selfcheck.matches_expected=true`，`diffs=[]`（未启用 difftest）；程序读回 trigger 配置并比较 `vl_after==1`，条件满足时输出 `BUG_REPRODUCED`。
- 完整报告：`report/run_report.md`；结构化结果：`run/result.json`；版本与 EMU 证据：`run/version.json`。

## RISC-V 规范分析

已完成规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：

- RISC-V Unprivileged ISA v20260120 §31.7.7（印刷第 309 页 / PDF 第 328 页）：fault-only-first 在首元素之后命中 debug data-watchpoint 时不应缩减 `vl`，而应触发 debug trap。
- RISC-V Debug Specification 1.0 §5.2 Actions、§5.5.2 Combined Accesses、§5.7.12 mcontrol6：确认 `action=1`/`dmode=1`/`load=1`/`match=0`/`m=1` 触发器配置合法，向量元素应逐个匹配，命中后应进入 Debug Mode。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/fof_debug_trigger.bin-selfcheck.vcd`（`7,110,976,110 bytes`，SHA256 `9421cc2e076f6f10cfc450cb3f38a24ff0af3f67439e68fdb4bbdefe551b8c8f`，`complete=true`），已使用 wavekit 0.8.3 分析并生成报告；报告完成后自动清理完整波形，仅在 `run/result.json`、`run/runs/fof_debug_trigger.bin-selfcheck/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 保留路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据。交付关键窗口见 `run/wave/fof_debug_trigger.bin-selfcheck_window.vcd` 与 `run/wave/text/fof_debug_trigger.bin-selfcheck_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（置信度 `high`）。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 状态 `not_run`（收尾阶段由 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本中执行并更新）。
- 原始 issue 输入只有描述、metadata 与 RTL 片段，没有预编译 `.bin`/`.elf`；本包程序为构造的最小自检程序，需配套 JTAG 驱动并发运行。
- issue 未显式指定 CONFIG/NUM_CORES，依据 `45eeffe` 的 Makefile 默认值与 EMU 构建日志推断为 `DefaultConfig`/`NUM_CORES=1`。
- 重建一致性：`case/programs/src/build.sh` 重建 BIN 逐字节一致；ELF `.symtab` 与 disasm 首行会含构建临时路径/对象名，ELF/disasm 文件哈希可能随构建目录变化。
- metadata.json 标注 `has_comments=false`，未抓取 GitHub 评论。
- 波形窗口未读取 `MemTrigger`/`VMergeBuffer` 内部 trigger 信号，C5/C6 为 `unknown`；触发匹配与动作丢弃链路由 RTL 源码、`RESULT` 与 `vl` 变化共同支持。

## 文件来源

- 原始材料：`case/attachments/issue-description.md`、`case/attachments/issue-metadata.json`、`case/attachments/program-01.txt`；`case/issue.json` 由输入 metadata 与运行/规范分析整理
- 重建程序：`case/programs/src/fof_debug_trigger.s`、`link.ld`、`build.sh`、`jtag_driver.py` 及对应 `case/programs/{bin,elf,disasm}/fof_debug_trigger.*`（由 `.s` 编译验证，BIN 重建逐字节一致）
- 匹配 EMU 与构建证据：`artifacts/emulator/emu-45eeffeb8061530134449f3c44480f19ba7d2f78`、`artifacts/emulator/build.log`
- 生成元数据与记录：`run/`、`report/`、`environment/`、`validation/`、`manifest.json`、`SHA256SUMS`
