# #5721 [Bug Report](Mcontrol6): Missing forward dmode check when writing mcontrol6.chain — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`87d03b2cc066980ce7133f4ccbe3030bdf0e6236`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：selfcheck（`--no-diff` 程序内自检）；EMU：`artifacts/emulator/emu-87d03b2cc066980ce7133f4ccbe3030bdf0e6236`（SHA256 `f2ebd608e614e66174cebbbba5e55e08296c8dda3dc525c80738c17872d7babc`）
- 交付状态：满足全部交付门禁，package 位于 `2026_issue_deliver/kmhv3/issue-5721`。

## 目录结构

- `case/`：原始 issue、评论、附件与可回编译程序源码（`case/programs/src/` 含 `.s`、`link.ld`、`build.sh`、`jtag_driver.py`）
- `artifacts/`：包内 EMU 二进制与构建日志（`artifacts/emulator/`）
- `run/`：运行记录（`run/runs/mcontrol6_chain_dmode.bin-selfcheck/`）、版本信息与波形（`run/wave/`、`run/wave/wave_manifest.json`）
- `report/`：复现报告、RISC-V 规范分析与波形分析
- `environment/`：版本与依赖记录
- `validation/`：完整性、可移植性与独立 `/dev/shm` 复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑

在 package 根目录执行（两终端并行，先启动 emu）：

```bash
artifacts/emulator/emu-87d03b2cc066980ce7133f4ccbe3030bdf0e6236 \
  -i case/programs/bin/mcontrol6_chain_dmode.bin \
  --no-diff --ram-size=256MB -C 200000 --dump-wave-full \
  --wave-path=run/wave_full/mcontrol6_chain_dmode.bin-selfcheck.vcd \
  --enable-jtag --remote-jtag-port 23334
```

```bash
python3 case/programs/src/jtag_driver.py \
  --port 23334 \
  --emu-log run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log
```

期望输出：`BOOT`、`READY`、`D` 之后出现
`RESULT: t1_tdata1=6800000000001044 t1_tdata2=0000000080000184 t0_tdata1=6000000000000844 t0_tdata2=00000000DEAD0000 chain=0000000000000001 continued=0000000000000001 BUG_REPRODUCED`
以及 `Core 0: HIT GOOD TRAP at pc = 0x8000017c`。超时/周期上限：`--timeout 3600`、`-C 200000`（实测 13,908 条指令、35,898 周期、约 251 秒）。

## 证据与判定

- 运行：`run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log`
- 判定依据：`run/result.json`、`report/run_report.md`、`report/spec_analysis_report.md`、`report/wave_analysis_report.md`
- 运行日志记录 `Core  0's Commit SHA is: 87d03b2cc0, dirty: 0`，与 RTL commit 匹配；自检 `RESULT` 命中并随后 `HIT GOOD TRAP`。

## RISC-V 规范分析

见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：RISC-V Debug Specification v1.0 Official Release §5.7.12（mcontrol6，手册第 82 页 / PDF 第 87 页）明确要求写 mcontrol6 且 dmode=0 时，若下一个 trigger dmode=1 必须清零 chain；实际 RTL 未清零，判定 `violation`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/mcontrol6_chain_dmode.bin-selfcheck.vcd`（6,490,096,832 bytes，SHA256 `dbabcc7b07cf56c65386ecce7c4ad36e329b68d83766890a7366219676993a5d`），使用 wavekit 分析并生成报告后已清理，路径、字节数、SHA256、complete 与清理元数据保留在 `run/result.json`、`run/wave/wave_manifest.json` 等记录中；交付关键窗口见 `run/wave/mcontrol6_chain_dmode.bin-selfcheck_window.vcd`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（置信度 `high`）。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 状态在收尾阶段由 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本中执行并记录。
- 未复跑 issue 描述中完整的 OpenOCD 命令行流程；使用直接 JTAG DMI 驱动完成等价 halt/PROGBUF/debug_routine/resume 操作。
- 程序为根据 issue 场景与 RTL 构造的纯汇编最小自检程序（输入无预编译 `.bin`/`.elf`）；重建 BIN 逐字节一致，ELF 符号表含 GCC 临时对象名会使 ELF 哈希随构建变化，保留 disasm 首行已规范化为相对 ELF 文件名。
- 缺陷触发依赖 Debug Mode 写入 `trigger[1].dmode=1`，必须同时运行 `case/programs/src/jtag_driver.py`。
- 未对 `trigger[1]` 之后更多 trigger 的链式组合或其他 trigger 类型做额外验证。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（`issue-description.md`、`issue-metadata.json`、`chain-dmode-poc.zip`、`program-01.txt`、`program-02.txt`、`program-03.txt`）
- 恢复源码/重建程序：`case/programs/src/mcontrol6_chain_dmode.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`、`case/programs/src/jtag_driver.py`；对应 `case/programs/{bin,elf,disasm}/mcontrol6_chain_dmode.*`
- 生成元数据与报告：`run/version.json`、`run/result.json`、`run/wave/`、`report/`、`environment/`、`validation/`、`manifest.json`、`SHA256SUMS`
