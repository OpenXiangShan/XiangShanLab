# #5958 Kunminghu-v2: LoadQueueReplay assertion on translated cross-page vector byte load/store — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`4d1d56db9374d8163c1475e0ebf41265ec85d240`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`；EMU：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`（SHA256 `750e105f1c5fe64f450efa435765ea9068962e1d794f1012194179ce8050cb8f`）
- 结论摘要：复现 LoadQueueReplay 断言 'vector load, should not have replay entry 8 when commit or flush.'（ABORT pc=0x80000258，instrCnt=5361，cycleCnt=7468），为跨页向量访存 replay entry 未释放的真实 RTL 缺陷。

## 目录结构
- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据（如适用）
- `artifacts/references/`：包内参考模型库与 host shim（如适用）
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、波形与波形文本 `run/wave/`（如适用）
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`
- `environment/`：版本与依赖清单
- `validation/`：完整性、可移植性与独立复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
CHECKER="${XS_REPRO_TOOL:-}"
dir="$PWD"
while [ -z "$CHECKER" ] && [ "$dir" != "/" ]; do
  [ ! -f "$dir/tool/build_delivery_package.py" ] || CHECKER="$dir/tool/build_delivery_package.py"
  dir="$(dirname "$dir")"
done
[ -n "$CHECKER" ] || CHECKER="$HOME/.codex/skills/xs-repro/scripts/build_delivery_package.py"
test -f "$CHECKER" || { echo "build_delivery_package.py not found" >&2; exit 1; }
python3 "$CHECKER" --check .
```

## 快速复跑

```bash
# kmh-v2-vector-replay-min-poc.bin (nemu, outcome=assertion)
artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240 \
  -s 241027 -i case/programs/bin/kmh-v2-vector-replay-min-poc.bin \
  --diff artifacts/references/ready-nemu.so -C 200000
```

- 历史运行结果：kmh-v2-vector-replay-min-poc.bin(nemu): `assertion`
- 周期/指令边界：cycleCnt=7468, instrCnt=5361
- 期望输出：`LoadQueueReplay` 断言 `vector load, should not have replay entry 8 when commit or flush.`，`ABORT at pc = 0x80000258`，退出码 1；周期上限 `-C 200000`。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- RISC-V 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`
- 波形分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 运行日志：`run/runs/kmh-v2-vector-replay-min-poc-nemu/emu.log`（program=`kmh-v2-vector-replay-min-poc.bin`, model=`nemu`, outcome=`assertion`）
- EMU 证据：`artifacts/emulator/build.log`
- EMU 配置证据：`artifacts/emulator/difftest_profile.json`
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。

## RISC-V 规范分析
已按 RISC-V v20260120 官方手册完成 Volume I §31.7、§31.8、§31.17/§31.17.1 的核对，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。总体判定为 `not_covered`：ISA 不规定 `LoadQueueReplay` entry、VL merge buffer 反馈或内部 `XSError` 生命周期；`vle8.v`/`vse8.v` 的 1 字节元素跨页访问满足 §31.8 对齐规则，且该失败未进入架构 trap，因此不适用精确向量 trap 的 CSR 更新要求。

## 波形分析
已对完整波形执行 wavekit 0.8.3 分析并人工复核微架构因果链：`run/wave_full/` 下原始完整波形在报告完成后已清理，路径、字节数、SHA256、`complete` 与清理元数据保留；交付关键窗口见 `run/wave/kmh-v2-vector-replay-min-poc-nemu_window.vcd`，事件文本见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。`bug_consistency.verdict=consistent`（置信度 `high`）：cycle 7521 `inner_vlMergeBuffer` 发出匹配 `robIdx=0x4a/uopIdx=0` 的 `COMMIT` 反馈时，`LoadQueueReplay` entry 8 仍 allocated，直接触发 `LoadQueueReplay.scala:746` 断言；entry 8 到 cycle 7522 才由 redirect 释放。

## 已知限制与未验证项
- 独立环境复现：最终以 `validation/reproduce.json` 记录为准；`finalize_repro.py` 会将包复制到 `/dev/shm` 隔离目录，校验 `SHA256SUMS` 后仅执行包内相对命令复跑原始 BIN，并强制生成完整波形。
- EMU 哈希漂移：原始历史记录 SHA256 为 `2bbe8ec99a0c5d76dc2e2c9c8eeebf76315896fc5f8e992f56df0439fbad6ea4`；迁移时共享 `build/` 中同 commit 的 EMU 为 `DefaultConfig`（SHA256 `54adcd23c32f04a03a6e0519de3ad9cac0a29b0f3ac4e922d9ebfa47d1821ac1`），不满足 issue 评论要求的 `KunminghuV2Config`，未作为最终复现证据。本包已按精确 commit `4d1d56db93` + `KunminghuV2Config` + `NUM_CORES=1` 在隔离工作区重建 EMU（SHA256 `750e105f1c5fe64f450efa435765ea9068962e1d794f1012194179ce8050cb8f`）；历史 SHA 仅保留在 `run/version.json` 的 `historical_sha256` 字段，`hash_matches_recorded=false`，未伪造历史运行记录。
- issue 评论确认报告者使用 `CONFIG=KunminghuV2Config NUM_CORES=1`；本包使用按同 commit 重建的 `KunminghuV2Config` / 1 core EMU 重跑原始 BIN，在 seed 241027 与 NEMU 参考库下于 pc=0x80000258 触发 LoadQueueReplay 断言，instrCnt=5361、cycleCnt=7468、time=7472，与 issue 原日志逐项一致。
- 5958 的保留 ELF 由附件源码 Makefile 重建，与源码构建结果逐字节一致；反汇编恢复的 kmh-v2-vector-replay-min-poc.s 经 build.sh 重建后导出 BIN 与原 BIN 逐字节一致（SHA256 be312ebce2e5e091d4938e3742d19f6df5c3a95165a5dfcad9f59a782336d34e），但重建 ELF 因 .rodata/.comment/符号表等链接元数据不同不与保留 ELF 逐字节一致（重建 02edef05d190a15bcdd14e6c1b76eac7b9f686b8c67c98dd188bf18ccba48ef1 vs 保留 ecaac421bc57f6fab2c8c5946acf9c8e5c345728be4b314538ccd1b96c8e5636）。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `kmh-v2-vector-replay-min-poc.bin`：origin=`kmh-v2-vector-replay-issue.tar.gz:attachments/bin/kmh-v2-vector-replay-min-poc.bin`
- 参考模型与原始运行记录来自原 xs-repro 运行记录；EMU 由同 commit `4d1d56db93` 在隔离工作区按 `KunminghuV2Config` / 1 core 重建，并与参考模型一并放入包内 `artifacts/`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
