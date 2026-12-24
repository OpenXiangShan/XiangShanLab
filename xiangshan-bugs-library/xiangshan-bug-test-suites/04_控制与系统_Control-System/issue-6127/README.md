# #6127 HPerfCounter out-of-bounds dynamic index: CSR-writable event selector beyond range counts the wrong event — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`（issue metadata 无 rtl_commit，按 issue 创建日期 2026-06-24 与共享 exact_verified_reuse EMU 内嵌 marker `2acbf327cf, dirty: 0` 推断并核对分支/日期/源路径）
- CONFIG：`DefaultConfig`；NUM_CORES：`1`（配置与核数按共享 verified EMU 构建日志推断匹配：build.log 记录 DefaultConfig、`--num-cores 1`、`trace=1`）
- 参考模型：`selfcheck`（无外部参考模型，未启用 NEMU/difftest）；EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`（SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`，284,704,056 字节）
- 程序：1 个构造程序 `case/programs/bin/repro_hperf_oob_selector.bin`（最小自检 RV64G 裸机程序，四件套齐全，ELF 为 `reconstructed`）；运行 1 次，结果 `good_trap`，`STATUS=ALIAS_REPRODUCED`
- 波形一致性：`consistent`（置信度 `high`）；规范综合判定：`implementation_defined`（高置信度，v20260120 Privileged Volume II）

## 目录结构

- `case/`：`case/issue.json`、`case/attachments/original_input/` 原始 issue 材料、`case/programs/` 四件套程序（`bin/`、`elf/`、`disasm/`、`src/`）与 `case/programs/programs.json`
- `artifacts/`：`artifacts/emulator/` 包内精确匹配 EMU 二进制、`build.log` 与 `local_index.json` 证据
- `run/`：`run/version.json`、`run/result.json`、`run/runs/repro_hperf_oob_selector.bin-selfcheck/` 运行记录（command/environment/emu.log/result）、`run/wave/` 派生关键窗口 VCD、事件文本与 `wave_manifest.json`（完整波形 `run/wave_full/**` 已分析后清理，仅保留元数据，不交付）
- `report/`：`report/run_report.md`、`report/repro_lesson.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- `environment/`：`environment/versions.json`、`environment/dependencies.json`（收尾生成）
- `validation/`：`validation/integrity.json`、`validation/portability.json`、`validation/reproduce.json`（收尾生成，独立 `/dev/shm` 复跑记录）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑

```bash
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 \
  -i case/programs/bin/repro_hperf_oob_selector.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full --wave-path=run/wave_full/repro_hperf_oob_selector.bin-selfcheck.vcd
```

期望输出：运行日志含 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`，UART 输出含 `RESULT: RB27=000000000000000e RB28=000000000000008e RB29=0000000000000064 RB30=0000000000000000 RB31=00000000000000c4 C27=0000000000000014 C28=0000000000000014 C29=0000000000000000 C30=0000000000000000 C31=0000000000000000 ALIAS=1 NOEVENT_ZERO=1 READBACK_OK=1 TRAP=0000000000000000 TRAPCNT=0000000000000000 STATUS=ALIAS_REPRODUCED`，并以 `Core 0: HIT GOOD TRAP at pc = 0x80000294` 终止（实测 instrCnt=4062、cycleCnt=23714，耗时约 375 秒）。超时/周期上限：超时 3600 秒，`-I 100000`（最大指令数）、`-C 60000`（最大周期数）。

## 证据与判定

- 运行：`run/runs/repro_hperf_oob_selector.bin-selfcheck/emu.log`（L5 内嵌 commit marker，L8 RESULT 行，L29830 `Core 0: HIT GOOD TRAP at pc = 0x80000294`，L29831 `instrCnt = 4,062, cycleCnt = 23,714, IPC = 0.171291`）
- 运行记录：`run/runs/repro_hperf_oob_selector.bin-selfcheck/result.json`，`outcome=good_trap`、`exit_code=0`、`timed_out=false`、`selfcheck.matches_expected=true`、`diffs=[]`、`assertions=[]`
- 判定证据：写 `mhpmevent27..31` selector 为 `14/142/100/0/196`，`READBACK_OK=1` 表明 CSR 回读保持原值；相同负载下合法 selector 14 与越界 selector 142 计数均为 `0x14`（`ALIAS=1`），越界 selector 100/196 与 noEvent 0 均为 0（`NOEVENT_ZERO=1`），与 10-bit 动态索引 68 项 Vec 的 CIRCT 低 7 位截断及越界补零语义一致
- 详细报告：`report/run_report.md`（含 RTL 分析、AI 语义复核与最小复现说明）
- 元数据：`run/result.json`、`run/version.json`、`case/issue.json`、`case/programs/programs.json`

## RISC-V 规范分析

已调用 `/xs-riscv-manual` 核对最新验证官方版 v20260120 Privileged Volume II：§3.1.10（印刷 p46 / PDF p53）规定 `mhpmevent3-mhpmevent31` 为 64-bit WARL 事件选择 CSR、event 0 为 noEvent，未规定具体事件含义；§2.3.3（印刷 p25 / PDF p32）说明 WARL 非法写入可返回任意确定性合法值且不触发异常；§14.1（印刷 p148 / PDF p155）指出规范未标准化 mhpmevent 内部字段。综合判定 `implementation_defined`（高置信度）：越界事件选择器行为属实现定义，XiangShan 未提供明确文档化处理而静默别名，观察到的 event 0 noEvent 行为合规。完整引用与逐条判定见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在运行期间生成于 `run/wave_full/repro_hperf_oob_selector.bin-selfcheck.vcd`（4,756,968,146 字节，SHA256 `590152a7d131fe42e5512925b84bfa3305b64734cda472179a12c3a75cd32c52`，`complete=true`），已用 wavekit 0.8.3 解析分析；报告写完后完整波形已清理（`purged=true`，`purged_at=2026-12-23T21:43:22+08:00`，`purge_reason=wave_analysis_report_written`），原始路径、字节数、SHA256 与清理元数据保留在 `run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json`，完整波形不进入 manifest/SHA256SUMS/deliver。交付关键窗口见 `run/wave/`（窗口 VCD cycles `8380..9420`、SHA256 `b240be73f1a7f0b0d9130d39b1959ffbfad4209e195c7c3beb2bd3279b1029d6`、事件文本），清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `bug_consistency.verdict = consistent`（置信度 `high`，目标 PC `0x800000d8` 与反汇编及 UART RESULT 行在波形中均验证通过，C5/C6 因无陷阱/无原始日志标为 unknown，无矛盾）。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本实际复跑结果（isolated_rerun 校验 SHA256SUMS、清除项目环境变量、仅执行包内相对命令并强制完整波形）。
- RTL commit 推断：issue metadata 的 `rtl_commit` 为空且描述为静态分析自动检测、无原始程序/日志；commit 依据 issue 创建日期 2026-06-24 与共享 exact_verified_reuse EMU 内嵌 marker `2acbf327cf, dirty: 0` 推断，并核对提交日期 2026-06-24 14:24:27 +0800、`kunminghu-v2` 分支与 RTL 引用路径一致。
- CONFIG 与核数推断：issue 未显式提供配置；`DefaultConfig` 与 1 core 来自共享 verified EMU 的构建日志（`make config=DefaultConfig threads=0 trace=1 difftest=1`、`--num-cores 1`）及内嵌 Core 0 commit marker；共享索引中 threads 为 16 而 build.log 为 0，模拟为单核 Core 0。
- 构造程序与重建 ELF：issue 无原始 BIN/ELF，程序由 `case/programs/src/repro_hperf_oob_selector.s` 构造，ELF 为 `reconstructed` 并由 `case/programs/src/build.sh` 重建，重建 BIN/ELF/反汇编与包内文件逐字节一致；该 ELF 不声称匹配不存在的原始 ELF。
- 参考模型：采用程序内自检（UART RESULT 标记与 good-trap），无 NEMU/spike 外部参考模型与 difftest 对比；结论依赖自检逻辑与直接计数器/CSR 观测。
- 规范判定为 `implementation_defined`：规范未强制规定越界 mhpmevent selector 的处理方式，issue 期望的明确文档化行为属实现质量/健壮性缺陷，交付依据运行时 RTL 行为与 issue 描述一致。
- 波形自动分析的 C5/C6 检查项为 `unknown`：程序按预期无 trap CSR 更新，issue 无原始日志中的 CSR 实际值可映射；C1-C4、C7 为 pass，完整因果解释基于 RTL 源码与运行计数对照。
- 共享 EMU 二进制 `build.log` 含构建环境绝对路径 provenance 记录，未写入交付报告/JSON 的路径字段；包内运行与复跑均仅使用包内相对路径。

## 文件来源

- 原始材料：`case/issue.json`、`case/attachments/original_input/description.md`、`case/attachments/original_input/metadata.json`（来自 issue 输入目录，未提供原始程序或附件）
- 构造程序与源码：`case/programs/src/repro_hperf_oob_selector.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`、`case/programs/bin/repro_hperf_oob_selector.bin`、`case/programs/elf/repro_hperf_oob_selector.elf`（reconstructed）、`case/programs/disasm/repro_hperf_oob_selector.disasm`，记录见 `case/programs/programs.json`
- 运行制品：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`、`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`（从共享 verified EMU 复制，输入/共享目录保持只读）；`run/runs/repro_hperf_oob_selector.bin-selfcheck/*` 运行记录
- 波形与报告：`run/wave/*` 由 wavekit 从完整波形派生；`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/run_report.md`、`report/repro_lesson.md` 为本次分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/*`、`validation/*` 由 xs-repro 收尾工具生成
