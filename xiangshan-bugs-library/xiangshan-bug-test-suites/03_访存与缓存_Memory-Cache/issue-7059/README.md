# #7059 [Bug] Misaligned scalar stores and vector segment loads compare internal split addresses against mcontrol6 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`；EMU_THREADS：`8`；trace：`vcd`
- 参考模型：`selfcheck`（`--no-diff`，无 NEMU/Spike，与 issue 设置一致）；EMU：`artifacts/emulator/emu`（SHA256 `d6e2f0389df5c6836a88302d6f69b61a2a847d05fed84728e05d55725334521a`）
- 结论依据：两个 issue 探针在精确匹配的 trace-enabled RTL EMU 上均复现 `FALSE_HIT_COUNT=1`、`mcause=0x3`、`mepc` 为 probe 指令 PC、`mtval=tdata2`（架构访问地址之外）；RTL 确认内部拆分/对齐地址被送入 mcontrol6 比较，波形一致性判定 `consistent`（高置信度）。

## 目录结构
- `case/`：issue 元数据（`case/issue.json`）、附件与原始 BIN/重建 ELF/反汇编/可回编译源码（`case/programs/`）、`case/programs/programs.json`
- `artifacts/`：包内匹配 EMU（`artifacts/emulator/emu`）、构建/提交证据；`artifacts/references/` 无参考模型（selfcheck）
- `run/`：运行记录（`run/runs/*/emu.log`、`result.json`）、`run/result.json`、`run/version.json`、`run/wave/` 派生关键窗口与事件文本、`run/wave/wave_manifest.json`；完整波形已清理并保留清理元数据
- `report/`：`report/run_report.md`、`report/spec_analysis_report.md`+`report/spec_analysis.json`、`report/wave_analysis_report.md`+`report/wave_analysis.json`、`report/repro_lesson.md`
- `environment/`：版本与依赖记录
- `validation/`：完整性、可移植性与独立环境复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
在包根目录下（需 trace-enabled 匹配 EMU，命令内置完整波形输出）：
```bash
artifacts/emulator/emu -i case/programs/bin/store_misalign_trigger.bin --no-diff --ram-size=128MB -C 1000000 --dump-wave-full --wave-path=run/wave_full/store_misalign_trigger-selfcheck.vcd
artifacts/emulator/emu -i case/programs/bin/vector_misalign_trigger.bin --no-diff --ram-size=128MB -C 1000000 --dump-wave-full --wave-path=run/wave_full/vector_misalign_trigger-selfcheck.vcd
```
期望输出（stdout/UART 行，随后到达 `HIT GOOD TRAP` 终止符）：
- store：`STORE_FALSE_HIT_COUNT=0000000000000001`、`TRAP_MCAUSE=0000000000000003`、`TRAP_MEPC=0000000080000188`、`TRAP_MTVAL=00000000800003B8`、`TDATA2_READ=00000000800003B8`；`HIT GOOD TRAP at pc = 0x80000294`（参考指令数 1296，周期数 14263）。
- vector：`VECTOR_FALSE_HIT_COUNT=0000000000000001`、`TRAP_MCAUSE=0000000000000003`、`TRAP_MEPC=0000000080000198`、`TRAP_MTVAL=00000000800003C8`、`TDATA2_READ=00000000800003C8`；`HIT GOOD TRAP at pc = 0x800002a4`（参考指令数 1305，周期数 14411）。
- 超时/周期上限：store 和 vector 均设置 `-C 1000000`（1,000,000 cycles）；两次实际运行均在约 1.4 万 cycle 内完成并正常 halt（退出码 0）。不要省略 `--dump-wave-full`；每次运行需有足够磁盘与时间生成约 2.7 GB VCD。

## 证据与判定
- 运行 1：`run/runs/store_misalign_trigger-selfcheck/emu.log`（结果 `run/runs/store_misalign_trigger-selfcheck/result.json`；程序 `case/programs/bin/store_misalign_trigger.bin`）
- 运行 2：`run/runs/vector_misalign_trigger-selfcheck/emu.log`（结果 `run/runs/vector_misalign_trigger-selfcheck/result.json`；程序 `case/programs/bin/vector_misalign_trigger.bin`）
- 自检断言：issue 探针期望 `FALSE_HIT_COUNT=0`；实际两者均为 `1`，并记录 `mcause=0x3`（断点）与 `mtval=tdata2`。trap handler 在记录 CSR 后关闭 trigger 并继续至 `platform.halt`，故日志结尾为 `HIT GOOD TRAP`，不否定误命中。
- EMU 匹配：`run/version.json` 记录 commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`、嵌入式标记 `5c94a1cc10, dirty: 0`、`KunminghuV2Config`、1 核、`EMU_THREADS=8`、vcd trace，`status=matched`。
- 详细报告：`report/run_report.md`；RTL 根因引用见该报告（`StoreMisalignBuffer.scala:488-498`、`StoreUnit.scala:349`、`VSegmentUnit.scala:431-440,540`、`Debug.scala:234-347`、`TLB.scala:254-259`、`Trigger.scala:82-110`，commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`）。

## RISC-V 规范分析
判定 `violation`（置信度 `high`）：RISC-V Debug Specification（issue 引用 commit `40e5c3546638279f6b7ca189b0bdcc0dcfe1c8b3`）要求 `mcontrol6.select=0` 比较值包含架构访问的最低虚拟地址，且向量组合访问按独立 SEW 访问匹配；两探针的 `tdata2=EA-5` 不在架构访问字节内却触发断点。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（含 `/xs-riscv-manual` 最新正式版 `v20260120` 核验说明及其不含 Sdtrig 的范围说明；页码以官方源文件字段/章节+行号锚点定位，未虚构页码）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/`（store：2,718,800,788 字节，SHA256 `97ae20468a44bc73af085d34c0d08f25ab71659fab341cd759c59c067eead667`；vector：2,751,111,713 字节，SHA256 `863993c6dd3921a522baa99eecd57281722848f981a5847b3883e6a2c4c2b9a9`，`complete=true`），使用 wavekit 0.8.3 分析，报告写完后已清理，路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据保留在 `run/result.json`、各 run `result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中；交付关键窗口见 `run/wave/`（两个自检 run 的派生窗口 VCD 与 `run/wave/text/` 事件摘录），波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `consistent`（置信度 `high`）：两 run 的目标 PC 在波形中精确观测、trap 时 `mcause=0x3` 且 `mepc` 等于目标 PC、与日志/issue 报告的实际行为一致（C7 UART 对照因无 RESULT 行显示为 `unknown`）。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态由收尾流程在 `/dev/shm` 包副本强制完整波形复跑后写入（本交付包应记录 `pass`，详见该文件与 `validation/portability.json`）。
- 原始 issue 附件只给 raw BIN；`case/programs/elf/` 下的 ELF 是从验证过的 `.s` 重建并明确标记 `elf_kind=reconstructed`，不声称与不可得的原始 ELF 字节一致；重建 BIN 与原始 BIN 逐字节一致（SHA256 相同），反汇编一致。
- 重建使用 xPack GNU RISC-V Embedded GCC 15.2.0 + GNU ld（上游 Makefile 使用 clang + ld.lld-17），因本机缺少 `ld.lld`；`.s`、`link.ld` 可回编译。
- issue 注释不可得（`has_comments=false`）；issue 提及的 kunminghu-v3 commit `120f2540` 标量结果与未测向量未在本次 kmhv2 审计中运行验证。
- 参考模型未使用（无 NEMU/Spike，按 issue 设置 `--no-diff`）；判定依据为自检 UART/CSR、波形与 RTL/规范分析，不依赖参考模型。
- 波形报告 C7（UART 与 RESULT 对照）为 `unknown`（程序无自检 RESULT 行）；其余一致性检查均为 `pass`。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.*`（issue 无评论，未生成）、`case/attachments/trigger-misalign-repro.zip`、`case/attachments/trigger-misalign-repro-README.md`、`case/attachments/trigger-misalign-repro-SHA256SUMS`、`case/attachments/*.original.disasm.txt`
- 原始程序二进制：`case/programs/bin/` 下两个 `.bin` 原样来自 issue 附件（未改动）
- 恢复源码/重建程序：`case/programs/src/store_misalign_trigger.s`、`case/programs/src/vector_misalign_trigger.s`、`case/programs/src/link.ld`、`case/programs/src/Makefile` 与重建容器 `case/programs/elf/*.elf`、重建反汇编 `case/programs/disasm/*.disasm`（重建 BIN 与原始 BIN 逐字节一致；详见 `case/programs/programs.json`）
- 生成元数据：`run/result.json`、`run/version.json`、`artifacts/emulator/*`、`report/*`、`environment/*`、`validation/*`、`manifest.json`、`SHA256SUMS`
