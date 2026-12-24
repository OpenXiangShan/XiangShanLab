# #7305 软件预取清除 PBMT=NC 导致 L1D 陈旧读与 MMIO 非法 AcquireBlock — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：NEMU `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 结论摘要：`prefetch.w` 访问 `PTE.PBMT=NC` 页时，`LoadUnit.scala:1037` 的 `!s1_prf` 清除了 NC 属性，导致 `s2_actually_uncache`/`io.dcache.s2_kill` 为 false，预取进入 DCache 并分配 L1D 缓存行；DRAM 场景经可缓存别名读到陈旧值 `0x1111222233334444`（应为 `0xdeadbeefcafebabe`），MMIO 场景发出 TileLink `AcquireBlock` 触发 `DCacheWrapper.scala:1718` `PmemRanges` 断言。PBMT=IO 对照因 `s1_out.mmio` 未被屏蔽而正确通过。
- 交付状态：满足交付门禁，保留 `deliver/issue-7305`。

## 目录结构

- `case/`：原始 issue（`case/issue.json`）、附件（`case/attachments/issue-7305/`，含原始 BIN、`.S`、`link.ld`、`build.sh`）、程序索引 `case/programs/programs.json`，以及 `bin/`、`elf/`、`disasm/`、`src/` 四件套。
- `artifacts/`：`artifacts/emulator/` 为精确匹配的 trace-enabled EMU 二进制、`build.log`、`commit.txt`、`metadata.json` 等；`artifacts/references/` 为 `ready-nemu.so`。
- `run/`：`run/version.json`、`run/result.json`、`run/runs/<run-id>/`（命令、环境、emu.log、单次结果）、`run/wave/`（交付的派生关键窗口 VCD、文本事件和 `wave_manifest.json`）。完整波形分析期间位于 `run/wave_full/`，报告完成后已清理，不进入交付包。
- `report/`：`report/run_report.md`、`report/repro_lesson.md`、`report/spec_analysis_report.md`/`spec_analysis.json`、`report/wave_analysis_report.md`/`wave_analysis.json`。
- `environment/`：`versions.json`、`dependencies.json`。
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`。

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑

以下命令均在包根目录执行，使用包内相对路径。所有运行带 `--ram-size=256MB -I 100000 -C 30000`，记录的超时上限为 3600 秒；实际观测周期数均小于 16000。

1. `prefetch-nc-dram.bin` + NEMU difftest（期望 `diff_mismatch`，退出码 1）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/prefetch-nc-dram.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/prefetch-nc-dram.bin-nemu.vcd
```

期望签名：`t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`，随后 `ABORT at pc = 0x80000d04`，`instrCnt = 1,706, cycleCnt = 10,121`（`run/runs/prefetch-nc-dram.bin-nemu/emu.log` L63、L187–L189）。

2. `prefetch-nc-dram.bin` + `--no-diff`（期望 `bad_trap`，退出码 1）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/prefetch-nc-dram.bin \
  --no-diff --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/prefetch-nc-dram.bin-nodiff.vcd
```

期望签名：`NC_VAL=deadbeefcafebabe`、`ALIAS_VAL=1111222233334444`、`ALIAS_LAT=000000000000000d`、`TRAPS=0000000000000000`，`HIT BAD TRAP`，`instrCnt = 2,749, cycleCnt = 15,286`（`run/runs/prefetch-nc-dram.bin-nodiff/emu.log` L1–L6、L27928–L27929）。

3. `prefetch-nc-mmio.bin` + `--no-diff`（期望 `assertion`，退出码 1）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/prefetch-nc-mmio.bin \
  --no-diff --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/prefetch-nc-mmio.bin-nodiff.vcd
```

期望签名：`BEFORE_PREFETCH`，`Assertion failed at DCache.sv:2031`（issue 表格记为 `DCache.sv:2032`，对应 `DCacheWrapper.scala:1718` `PmemRanges` 断言），`ABORT at pc = 0x800005c0`，`instrCnt = 540, cycleCnt = 6,054`（`run/runs/prefetch-nc-mmio.bin-nodiff/emu.log` L1、L8–L15）。

4. `control-io-dram.bin` + NEMU difftest（期望 `good_trap`，退出码 0）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-io-dram.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/control-io-dram.bin-nemu.vcd
```

期望签名：`NC_VAL=deadbeefcafebabe`、`ALIAS_VAL=deadbeefcafebabe`、`ALIAS_LAT=000000000000003f`、`TRAPS=0000000000000000`，`HIT GOOD TRAP`，`instrCnt = 2,765, cycleCnt = 15,378`（`run/runs/control-io-dram.bin-nemu/emu.log` L1–L6、L27930–L27931）。

5. `control-io-mmio.bin` + NEMU difftest（期望 `good_trap`，退出码 0）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-io-mmio.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/control-io-mmio.bin-nemu.vcd
```

期望签名：`BEFORE_PREFETCH`、`TRAPS=0000000000000000`、`HIT GOOD TRAP at pc = 0x80000dcc`，`instrCnt = 1,370, cycleCnt = 7,829`（`run/runs/control-io-mmio.bin-nemu/emu.log` L1–L2、L27926–L27927）。

## 证据与判定

- 运行记录与日志：
  - `run/runs/prefetch-nc-dram.bin-nemu/emu.log`：difftest `t1` 分叉与 `ABORT`。
  - `run/runs/prefetch-nc-dram.bin-nodiff/emu.log`：`ALIAS_VAL=1111222233334444`、`HIT BAD TRAP`、`miss_req_prefetch_allocate=1`、`s2_prefetch_accept=1`。
  - `run/runs/prefetch-nc-mmio.bin-nodiff/emu.log`：`DCacheWrapper.scala:1718` `PmemRanges` 断言、`ABORT`。
  - `run/runs/control-io-dram.bin-nemu/emu.log` 与 `run/runs/control-io-mmio.bin-nemu/emu.log`：PBMT=IO 对照均 `HIT GOOD TRAP`，预取未分配。
- 结构化判定：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`）；版本与 EMU 匹配证据见 `run/version.json`。
- 完整报告：`report/run_report.md`；复现经验：`report/repro_lesson.md`。
- 程序四件套与重建记录：`case/programs/programs.json`；重建 BIN 与原始附件逐字节一致。

## RISC-V 规范分析

已执行规范分析，判定 `violation`（置信度 `high`），依据 RISC-V Instruction Set Manual v20260120 Official Release：

- Privileged §12.8 "Svpbmt" Extension for Page-Based Memory Types：手册第 141 页 / PDF 第 148 页（Table 43，PBMT=NC 覆盖 PMA）、第 142 页 / PDF 第 149 页（不同 cacheability 别名导致一致性丢失）。
- Unprivileged §20.4.2.2：手册第 102 页 / PDF 第 121 页；§20.6.3：第 107 页 / PDF 第 126 页至第 108 页 / PDF 第 127 页；§20.7.7 `prefetch.w`：第 111 页 / PDF 第 130 页。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

5 个 run 均由 trace-enabled EMU 在 `run/wave_full/` 生成完整波形；报告完成后已清理完整波形，原始路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据保留在 `run/runs/*/result.json`、`run/result.json`、`run/wave/wave_manifest.json` 和 `report/wave_analysis.json` 中。

- 分析工具：wavekit 0.8.3 `VcdReader`，`TOP.clock` 上升沿采样；自动分析 5 个 run 并生成 `run/wave/*_window.vcd`、`run/wave/text/*_events.txt`、`run/wave/wave_manifest.json`。
- 深度追踪：对 `prefetch-nc-dram.bin-nodiff`、`prefetch-nc-mmio.bin-nodiff`、`control-io-dram.bin-nemu` 读取 227 个 LoadUnit/DCache/missQueue/mainPipe 信号，逐周期证明 `s1_out.nc` 清除、`s2_kill` 缺失、L1D 分配、A 通道 `AcquireBlock` 与 PBMT=IO 对照 kill/nack。
- 一致性判定：`bug_consistency.verdict = consistent`（置信度 `high`，无已证实矛盾；自动 C1–C7 与手工 M 系列检查一致）。
- 报告与结构化结果：`report/wave_analysis_report.md`、`report/wave_analysis.json`。

## 已知限制与未验证项

- EMU 构建选项差异：issue 描述使用 `EMU_THREADS=8`、`EMU_TRACE=fst`；本包使用同 RTL commit `f2145ad6dd`、`KunminghuV2Config`、1 core 的共享 verified EMU 变体（`EMU_THREADS=0`、VCD trace）。结果与 issue 完全一致；差异已记录在 `run/version.json` 与 `run/result.json:warnings`。
- 参考模型提交验证：NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e` 来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`；包内 `ready-nemu.so` 的 blob SHA256 与该提交一致，但二进制内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- 程序重建：原始附件仅提供 raw BIN、`.S` 和 `link.ld`，无原始 ELF；包内 `.elf/.disasm` 由 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始 BIN 逐字节一致。
- 断言行号差异：issue 表格记录 `DCache.sv:2032`，本包 EMU 日志打印 `DCache.sv:2031`；二者对应同一 Chisel 断言 `DCacheWrapper.scala:1718`。
- 波形目标 PC 说明：`prefetch-nc-dram.bin-nemu` 的 difftest 报告 PC 为 `0x0080000d04`（`puthex64` 比较分支），实际产生陈旧值的 load 提交于 `0x80000bf8`（`run/runs/prefetch-nc-dram.bin-nemu/emu.log` L63）；该 run 波形目标取 `0x80000bf8`，其余到达 ecall 的 run 以 ecall PC 为目标，具体见 `run/result.json:run_targets` 与 warnings。
- 波形分析限制：深度追踪有 10 个信号未在波形中找到（`ldu_2.io_prefetch_flag_write_bits_source`、`mainPipe.io_miss_req_bits_pf_source`、`mainPipe.io_meta_resp_0..3_prefetch`、`dcache.auto_uncache_in_a_{valid,ready,bits_address,bits_opcode}`）；`control-io-mmio.bin-nemu` 未做流水线级深度追踪；`prefetch-nc-dram.bin-nemu` 未做独立深度追踪（由同程序 nodiff 覆盖）；未导出 GPR/FPR/vector 架构寄存器与 difftest load/store event 波形；未找到/未导出显式 FSM 状态枚举信号；自动检查 C5/C6/C7 的 `unknown` 项由手工检查覆盖或记录在未验证项中。
- 独立环境复跑：已由收尾阶段 `scripts/isolated_rerun.py` 在包副本中校验 `SHA256SUMS` 并强制完整波形复跑，状态 `pass`（5/5 run 通过），详见 `validation/reproduce.json`。
- 包内 `artifacts/emulator/metadata.json` 保留共享 EMU 构建时的历史绝对路径记录，`build_delivery_package.py --check` 报 1 条 portability 警告；运行所需二进制与参考库均在包内。
- 其他未确认项：未进一步核对平台 PMA 表的具体条目；未逐一验证其他 PBMT 编码或硬件预取器是否共享同一 `!s1_prf` 屏蔽表达式。

## 文件来源

- 原始 issue 材料：`case/issue.json`（issue 描述与元数据）、`case/attachments/issue-7305/`（原始附件 zip 解包内容：`prefetch-nc-dram.bin`、`prefetch-nc-mmio.bin`、`control-io-dram.bin`、`control-io-mmio.bin`、`prefetch-nc-pbmt-nc.S`、`build.sh`、`link.ld`、`README.md`、`SHA256SUMS`）。
- 恢复/保留源码：`case/programs/src/*.s`（原始 `.S` 源按程序重命名保留）、`case/programs/src/link.ld`、`case/programs/src/build.sh`。
- 重建程序：`case/programs/elf/*.elf` 与 `case/programs/disasm/*.disasm` 由已验证 `.s` + `link.ld` 重建；`case/programs/bin/*.bin` 与原始附件 BIN 逐字节一致。
- 运行产物：`artifacts/emulator/` 为共享 verified EMU 的包内副本（含 `build.log`、`commit.txt`、`metadata.json`、`local_index.json`）；`artifacts/references/ready-nemu.so` 为 RTL ready-to-run 参考库副本；`run/runs/*` 为本次 EMU 运行日志与结果。
- 生成元数据与报告：`run/result.json`、`run/version.json`、`run/wave/`、`report/*.md`/`*.json`、`README.md`、`manifest.json`、`SHA256SUMS`、`environment/*`、`validation/*` 由复现流程或收尾脚本生成。
