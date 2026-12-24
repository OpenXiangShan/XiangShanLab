# #7234 Unit-stride vector load/store hitting non-zero-element mcontrol6 trigger sets vstart > 0 without committing lower elements — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- EMU：`artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`（sha256 `f67e5409ab45a3aa9b007afa045a25ac70ac21df1209c8ddf0d4c989dbb75b32`）
- 参考模型：NEMU（ready-to-run，`artifacts/references/ready-nemu.so`，sha256 `f0c3361bb8f3e186ad55567918a7e8b93c28341366e02ba354229e825cfb8d0f`）
- 核心问题：向量访存元素1命中单条 mcontrol6 地址 trigger 时 DUT 报告 `vstart=1` 陷入，但 Store 路径 `StoreQueue.scala:1261` 的 `toSbufferVecValid` 因异常标志把整个 16 字节请求 `vecValid` 置 0，`Sbuffer.scala:529,538` 门控后元素0从未写入；Load 路径在 `LoadUnit.scala:929,964,968,984` 已 kill DCache 后仍用被 kill 的 `s3_merged_data_frm_pipe` 驱动 `vecldout`，`VMergeBuffer.scala:443-449` 将垃圾合并进元素0，`mret` 从 `vstart=1` 重执行后元素0永久丢失/破坏。

## 目录结构

- `case/`：原始 issue 附件（`case/attachments/issue-7234/`）、`case/issue.json`、程序四件套（`case/programs/{bin,elf,disasm,src}/`）、`case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU（`artifacts/emulator/`，含 `build.log`、`commit.txt`、`emu.sha256`、`local_index.json`、`metadata.json`）与参考模型（`artifacts/references/ready-nemu.so`）
- `run/`：`run/version.json`、`run/result.json`、每 run 记录（`run/runs/<run>/{command,environment,result}.json` 与 `emu.log`）、关键窗口（`run/wave/`，含 `wave_manifest.json` 与 `text/`）；`run/wave_full/` 完整波形已按策略清理并保留清理元数据
- `report/`：`report/run_report.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/repro_lesson.md`
- `environment/`、`validation/`：打包时生成的版本、依赖、完整性与隔离复跑记录
- 交付包不包含 `run/wave_full/**`，也不包含完整波形原始文件。

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 ~/.claude/skills/xs-repro/scripts/build_delivery_package.py --check .
python3 ~/.claude/skills/xs-repro/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（包内相对路径，不依赖外部工作区）：

```bash
# NEMU difftest（四个程序逐一替换 <stem>）
artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  -i case/programs/bin/<stem>.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/<stem>.bin-nemu.vcd

# --no-diff 自检
artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  -i case/programs/bin/<stem>.bin \
  --no-diff --ram-size=256MB -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/<stem>.bin-nodiff.vcd
```

- 两个 `<stem>`：`s1_vse32_single_elem1_mret`、`s2_vle32_single_elem1_mret`。
- 期望 NEMU difftest 输出：
  - `s1_vse32_single_elem1_mret`：`Mismatch for store commits`、REF `data 0x00000000aaaaaaaa, mask 0x0f, pc 0x0000000080000080` 对 DUT `data 0xbbbbbbbb00000000, mask 0xf0`、`DUT origin: ... mask:0xfff0`，随后 `Core 0: ABORT at pc = 0x800000a2`，退出码 1。
  - `s2_vle32_single_elem1_mret`：`v8_low different at pc = 0x008000009c, right = 0xbbbbbbbb11111111, wrong = 0xbbbbbbbbb639f6c8`，随后 `Core 0: ABORT at pc = 0x8000009c`，退出码 1。
- 期望 `--no-diff` 输出：`s1` 为 `Core 0: HIT BAD TRAP at pc = 0x800000e4`（`bug_elem0_lost+2`）；`s2` 为 `Core 0: HIT BAD TRAP at pc = 0x800000d8`（`bug_elem0_corrupt+2`），退出码 1。
- 周期上限：`-C 30000`；本包实测 NEMU run 在 8,588–8,681 cycles 内结束，自检 run 在 8,722–8,806 cycles 内结束。完整波形约 1.6–1.7 GB/run，注意磁盘空间。
- 若只需快速验证、不采集完整波形，可去掉 `--dump-wave-full --wave-path=...`；但正式复跑必须保留完整波形采集。

## 证据与判定

- 汇总结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`、`deterministic_verdict=reproduced`）。
- NEMU difftest 证据：
  - `run/runs/s1_vse32_single_elem1_mret.bin-nemu/emu.log:12-16`（store commit mismatch、`DUT origin ... mask:0xfff0`、ABORT at pc `0x800000a2`）
  - `run/runs/s2_vle32_single_elem1_mret.bin-nemu/emu.log:163,175,185-186`（REF v8 `0xddddddddcccccccc_bbbbbbbb11111111`、vstart=1、`v8_low different ... wrong = 0xbbbbbbbbb639f6c8`、ABORT at pc `0x8000009c`）
- 自检证据：`run/runs/s1_vse32_single_elem1_mret.bin-nodiff/emu.log:29844` 与 `run/runs/s2_vle32_single_elem1_mret.bin-nodiff/emu.log:29844` 均 `HIT BAD TRAP`。
- 说明：`s1` difftest 的 runner `base_outcome` 为 `unknown_exit`，因为解析器未识别 `Mismatch for store commits` 文本；该 run 的 selfcheck 已用三条正则确认预期失败，非环境错误。
- 详细报告：`report/run_report.md`（含 RTL 机制、程序构造与逐 run 表格）。

## RISC-V 规范分析

已进行，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。总体判定 `violation`（high confidence）：RISC-V Unprivileged Architecture v20260120 §31.3.7（手册第 286 页 / PDF 第 305 页）规定 `vstart` 为恢复元素下标且之前元素不得被破坏；§31.17/§31.17.1（手册第 369–370 页 / PDF 第 388–389 页）要求精确向量陷阱中 `vstart` 之前元素结果已提交；§31.7.7（手册第 308 页 / PDF 第 327 页）只放宽陷入元素之后的 load 覆盖，不适用于 `vstart` 之前的元素0；Debug Spec 1.0 §5.6（手册第 64–65 页 / PDF 第 69–70 页）要求多状态变更指令部分执行后重执行接近单次执行。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`，报告写完后已清理，原始路径、字节数和 SHA256 保留在各 JSON 的清理元数据中（`purged=true`、`purged_at`、`purge_reason`）；完整波形不进入交付包。交付关键窗口见 `run/wave/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。使用 wavekit 0.8.3 分析全部 4 个 run，`bug_consistency.verdict=consistent`（confidence=high，contradictions=[]）；人工深度核对逐周期确认元素1 trigger、`vstart=1`、Store `vecValid=0` 门控与重执行 mask `0xfff0`、Load 被 kill 的 `vecldout` 数据合并及重执行后元素0仍为 `0xb639f6c8`，并确认 trap/mret 前端重定向与 `0x80000080` 重取。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本隔离复跑状态（由收尾流程生成）。
- 程序来源：issue 仅提供 `.S`/`.txt` 源码，没有预编译 ELF/BIN；包内两个程序均由 `case/programs/src/build.sh` 从 `.s` 重建（`elf_kind=built_from_issue_source`），无原始二进制可逐字节对比。`s1_vse32_single_elem1_mret.s` 来自 issue `program-02.S`，`s2_vle32_single_elem1_mret.s` 按 issue description 构造（issue 未单独提供 load 源码）。为传播 XSTrap 退出码，`.4byte 0x0000006b` 改为 `.4byte 0x0005006b`，地址不变。
- 配置差异：issue 指定 `DefaultConfig`、1 core、Verilator emu、NEMU ready-to-run；包内共享 EMU 为同一 RTL commit/config/cores 的已验证 trace-enabled 构建，构建选项为 `EMU_THREADS=16`、`EMU_TRACE=1`（VCD）、`WITH_CONSTANTIN=0`。issue 未说明线程数/Constantin 选项，存在构建选项差异。
- 参考模型：`artifacts/references/ready-nemu.so` 从 ready-to-run commit `c5a45bc861b64db88e7048a62f6ed350c75639cf` 提取，sha256 与记录一致；NEMU commit 来自提交信息（`de1cb67b1a1d1c946ac0e985b869e04470d1719e`），库内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- 未测试范围：未覆盖 masked vector（`v0.t`）、vl>4 多 beat、strided 对照程序（issue 的 s3–s6 未在本包重复运行）、issue 提到的 v3 commit `04d38fe2acf604921bc3fe74b34e39a93a0115bc` 与最新 HEAD；未运行修复版 RTL 对照（issue 无修复 commit）。
- 工具链差异：issue 使用 GCC 14.2.0，本包使用 GCC 15.2.0，PC 地址与 issue 日志不同（如 s1 test_insn `0x80000080` vs issue `0x8000008a`，s2 `0x80000080` vs issue `0x800000a6`），触发条件一致。
- 波形限制：VCD 中不存在 `inner_LoadUnit_{0,1,2}.io_vecldout_ready` 与 `inner_vlMergeBuffer.pipelineOut_2_valid`；重执行实际 `vecldout` 观测在 `LoadUnit_2`；C7（UART/RESULT）无对应信号或自检行。

## 文件来源

- 原始材料：`case/issue.json`、`case/attachments/issue-7234/{description.md,metadata.json,source/program-01..06}`（原样复制，未改动）。
- 恢复/重建程序：`case/programs/src/{link.ld,build.sh,s1_vse32_single_elem1_mret.s,s2_vle32_single_elem1_mret.s}`；`link.ld` 来自 issue `program-01.txt`，`s1` 来自 `program-02.S`（仅 XSTrap 退出码字修改），`s2` 为按 description 构造的 load 变体；`case/programs/{bin,elf,disasm}/` 由 `build.sh` 生成。
- 运行产物：`run/runs/*/{command,environment,result}.json`、`run/runs/*/emu.log`、`run/result.json`、`run/version.json`、`run/wave/*`；完整波形 `run/wave_full/*` 已清理，仅保留元数据。
- 生成元数据：`report/*`（除原始 issue 外均为本包生成）、`environment/*`、`validation/*`、`manifest.json`、`SHA256SUMS`（由打包脚本生成）。
