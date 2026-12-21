# #6498 Misaligned store crossing into Sv39 non-canonical hole is not page-faulted — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2e148b41d52307bb90d0e7812462dacd90bc8b33`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`NEMU`（`artifacts/references/ready-nemu.so`，SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`）
- EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`）
- 结论摘要：Sv39 开启且处于 S-mode 时，程序在 PC `0x800003de` 执行 `sd a5,0(a4)`（有效地址 `0x0000003ffffffffc`）。跨页拆分后的高半有效地址 `0x0000004000000000` bits 63–39 不全等于 bit 38，按规范必须触发 Store/AMO page fault（cause 15）；RTL 的 misalign-buffer 拆分流将 `checkfullva` 置 0，DTLB 未产生 `prepf`/`pf.st`，高半最终按 50-bit 地址别名翻译为 `0x80009000`（P_HI）并提交。difftest 在目标 store 报 `Mismatch for store commits`，判定为真实运行时 RTL bug。

## 目录结构
- `case/`：原始 issue（`case/issue.json`）、原始附件（`case/attachments/`）与最小复现程序（`case/programs/`，含 BIN、反汇编、可回编译汇编源码与构建脚本）
- `artifacts/`：包内匹配的 verified EMU（`artifacts/emulator/`）与 NEMU 参考库（`artifacts/references/`）
- `run/`：运行记录（`run/result.json`、`run/version.json`、`run/runs/`）、workplace 专用完整波形 `run/wave_full/`，以及交付用派生关键窗口 `run/wave/`（`run/wave/wave_manifest.json`、窗口 VCD、事件文本）
- `report/`：复现报告（`report/run_report.md`）、RISC-V 规范分析（`report/spec_analysis_report.md` / `report/spec_analysis.json`）与波形分析（`report/wave_analysis_report.md` / `report/wave_analysis.json`）
- `environment/`：历史运行环境与当前主机版本/依赖清单
- `validation/`：完整性、可移植性与独立复跑记录（`validation/reproduce.json` 当前为 `not_run`）

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 "<xs-repro-skill-dir>/scripts/build_delivery_package.py" --check .
python3 "<xs-repro-project-dir>/tools/validate_repro.py" . --strict
```

## 快速复跑
```bash
artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
  -i case/programs/bin/misalign-canon-min-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 -C 100000
```

- 期望输出签名：`Store Commit Event` / `Mismatch for store commits`，其中 DUT commits `addr 0x0000000080008ff8, data 0x4433221100000000, mask 0x00f0, pc 0x00000000800003de, robidx 0x1a`；随后 `Core 0: ABORT at pc = 0x80001f72`，退出码 1。
- 备注：REF 行打印的 `pc 0x00000000800003a8` 是上一笔成功匹配的初始化 store，不是目标指令；`run_emu.py` 的日志解析器未识别 store-commit mismatch 字符串，因此原始逐次运行记录保留 `outcome=unknown_exit`。
- 超时/周期边界：`timeout=3600s`，`-I 100000 -C 100000`；本次实际 `instrCnt=7973, cycleCnt=18872`，耗时约 271 秒。
- 完整波形复跑（仅 workplace，需要约 4.2 GB 空间；deliver 不包含 `run/wave_full/`）：
```bash
mkdir -p run/wave_full
artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
  -i case/programs/bin/misalign-canon-min-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 -C 100000 \
  --dump-wave-full \
  --wave-path=run/wave_full/misalign-canon-min-riscv64-xs.bin-nemu.vcd
```

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`、`wave.bug_consistency=consistent`）与 `run/version.json`
- 运行日志：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log`
  - L5：`Core  0's Commit SHA is: 2e148b41d5, dirty: 0`
  - L12–L16：`Store Commit Event` / `Mismatch for store commits`；DUT commits `addr 0x0000000080008ff8, data 0x4433221100000000, mask 0x00f0, pc 0x00000000800003de, robidx 0x1a`
  - L17–L18：`Core 0: ABORT at pc = 0x80001f72`；`Core-0 instrCnt = 7973, cycleCnt = 18872`
- 原始附件证据：`case/attachments/misalign-canon-poc-results/run_nodiff.log` 显示 T3 `sd @3ffffffffc` 的 `traps=0 cause=0 tval=0` 且 P_HI 被写入 `55 66 77 88`；`run_diff_nemu.log` 显示 `NEMU does not commit any store instruction`。
- 复现报告：`report/run_report.md`
- 波形因果链摘要：初始发射路径（`StoreUnit_1`/DTLB requestor 1）检查 canonical；拆分后的 misalign-buffer 流（`StoreUnit_0`/requestor 0）经 `checkfullva=0` 跳过 prefault，高半 `0x4000000000` 被翻译为 `0x80009000`；SBuffer 在 cycle 18920 产生两笔拆分 store，ROB 在 cycle 18921 提交目标 PC 且无任何 trap CSR 更新。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）
- 核心依据：RISC-V Privileged Architecture v20260120 Official Release，Volume II §12.4.1 Addressing and Memory Protection（Sv39，手册第 136 页 / PDF 第 143 页）规定有效地址 bits 63–39 必须全部等于 bit 38，否则必须触发 page-fault exception；§12.1.8 / Table 37（手册第 121 页 / PDF 第 128 页）给出 Store/AMO page fault cause 15。
- §12.1.9（手册第 121 页 / PDF 第 128 页）说明 `stval` 是否写入 faulting VA 由平台规定，因此本报告不把 `stval=0` 本身单独当作违背；违背点是根本未触发 page fault 且目标 store 被提交。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
- 完整波形：`run/wave_full/misalign-canon-min-riscv64-xs.bin-nemu.vcd`（4,205,720,786 bytes，SHA256 `40d5558204a5716e5831e6ea669527e24b75f814c234e3970012bf3d4455d282`），只保留在 workplace，不随交付包发布。
- 交付窗口：`run/wave/misalign-canon-min-riscv64-xs_window.vcd`（cycles `18594..18925`，40 个 PC/CSR/UART 选定信号派生窗口）与 `run/wave/text/misalign-canon-min-riscv64-xs_events.txt`；清单见 `run/wave/wave_manifest.json`。
- 分析工具：`wavekit` 0.8.3，时钟 `TOP.clock`，`posedge` 采样；深挖查询窗口 cycles `18680..18925`。
- 波形一致性判定：`consistent`（置信度 `high`）；报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复跑：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- 配置推断：issue 未显式指定 CONFIG/NUM_CORES；本次使用同 commit 的 `DefaultConfig` 1-core verified EMU，未单独运行 `MinimalConfig`。
- 构造程序：原始附件 harness 同时包含 T1 非 canonical 起始地址 trap，会干扰关键 PC 锚定；本次使用最小程序 `case/programs/src/minimal/main.c` 隔离 T3 store，原始 harness 保留但未重新构建或运行。
- 重建 ELF：`case/programs/elf/misalign-canon-min-riscv64-xs.elf` 由 `case/programs/src/misalign-canon-min-riscv64-xs.s`（保留 BIN 的逐字节重建汇编）经 `case/programs/src/build.sh` 确定性生成（SHA256 `fde543a4aff26725fbb6ca2504087fb246cda984725d1cbdeae549f8813e1c0e`），不声称对应原始 ELF（附件未提供 ELF）。
- 路径覆盖：本次只实跑/分析 T3 store 路径，未在本次运行中单独执行 load（T4）与 `sh`（T5）路径；`Sv48` 仅作代码/规范背景，本次最小程序实际使用 Sv39（`satp=0x8000000000080003`）。
- 参考模型：NEMU 库来自 RTL `2e148b41d5` 的 `ready-to-run` 子模块 `e79a6313ecb0`，SHA256 已校验；RTL 提交信息记录的 NEMU commit `67da68a2590e3402d81729c7f9103fb1041fff80` 无法从独立 NEMU 仓库对象验证，`commit_verified=false`。
- 原始运行记录保留：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/result.json` 保持 `outcome=unknown_exit`，未篡改；语义判定依据 `emu.log` 中的明确 store-commit mismatch 与 ABORT。
- 波形覆盖：深挖分析读取 `run/wave_full/` 完整波形中的 SMB/StoreUnit/DTLB/SBuffer/ROB/CSR 信号；未直接读取物理内存阵列以核对最终字节，也未追踪前端取指/重命名/发射队列的全部字段。
- issue metadata 标明 `has_comments=false`，未抓取或伪造评论。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/misalign-canon-poc-results/`（`ISSUE.md`、`run_nodiff.log`、`run_diff_nemu.log`、`poc/main.c`、`poc/Makefile`）。
- 最小复现源码：`case/programs/src/minimal/main.c`、`case/programs/src/minimal/Makefile`；原始 harness 副本位于 `case/programs/src/original/poc/`。
- 可回编译汇编与构建脚本：`case/programs/src/misalign-canon-min-riscv64-xs.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`、`case/programs/src/rebuild_asm.py`；`case/programs/bin/misalign-canon-min-riscv64-xs.bin`（SHA256 `0913bb2aeb4f60355444aa32dca1eccb63337e2638f3d75da76d9bcbb98c33b8`）经重建验证与原 BIN 逐字节一致（`cmp -s` 通过）。
- 运行产物：EMU、`ready-nemu.so`、逐次运行日志与日志事件均来自本次匹配运行记录，已复制到包内 `artifacts/` 与 `run/`。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `build_delivery_package.py` 生成；波形分析由 `wavekit` 0.8.3 对完整波形查询与派生产生。
