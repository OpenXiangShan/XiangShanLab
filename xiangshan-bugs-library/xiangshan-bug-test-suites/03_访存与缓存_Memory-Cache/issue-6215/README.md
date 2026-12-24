# #6215 Pointer masking (PMLEN=16) not applied to G-stage translation input under vsatp=Bare (onlyStage2) + hgatp=Sv48×4 — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`。
- RTL commit：`61c446f0be59c77e1954b8cef05ba2406f79b310`（issue metadata 未给 rtl_commit，该提交为日期推断并经 shared EMU 内嵌 commit marker 与 build.log 验证）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（`16` 线程，VCD trace-enabled；issue 未给出 CONFIG/NUM_CORES，为可用的精确匹配共享 EMU 推断）。
- 参考模型：`selfcheck (--no-diff)`；EMU：`artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig`（SHA256 `86ff2bc7a38aebcd6030a80126a3a4c7f2162f519549fac20deb98d65b6236d5`）。
- 复现摘要：VS-mode 下 `vsatp=Bare`（onlyStage2）+ `hgatp=Sv48x4` + `henvcfg.PMM=PMLEN16`，带标签地址 `0x0003000080004060` 的 load 在 G-stage 翻译中使用未掩码 raw VPN/GPA，标签位 49:48 污染 Sv48x4 根索引为 `0x600`，读取零 PTE 产生虚假 load guest-page fault（`mcause=21`、`mepc=0x80000164`），程序到达 `bug_triggered` `0x80000300`；untagged 对照程序到达 `spec_passed` `0x80000200`。
- 交付门禁：精确匹配 EMU、程序实际执行、完整波形采集与分析（`bug_consistency=consistent`）、隔离 `/dev/shm` 包副本复跑（`validation/reproduce.json` 状态 `pass`）、严格校验均已纳入收尾流程。

## 目录结构

- `case/`：原始 issue（`issue.json`）、候选 commit 与触发条件、程序四件套（`programs/{bin,elf,disasm,src}`）及 `programs.json`。
- `artifacts/`：包内精确匹配 EMU 及 build.log / provenance 证据（`artifacts/emulator/`）；本案例使用 selfcheck，无外部参考模型库。
- `run/`：`version.json`、`result.json`、各运行日志与结果（`runs/<run-id>/`）、派生关键波形窗口与清单（`wave/`）；完整波形已清理并保留元数据。
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`。
- `environment/`：`versions.json`、`dependencies.json`（运行记录与主机版本/依赖）。
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`（打包完整性、可移植性与独立复跑记录）。

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

修复/分析后如修改了任一文件，使用收尾脚本重新生成 `manifest.json` / `SHA256SUMS` / `validation/*`。

## 快速复跑

在包根目录执行（EMU 为静态可执行文件，使用包内相对路径；`run/wave_full` 可按需创建）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig \
  -i case/programs/bin/vs-onlys2-pm16-tag.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full --wave-path=run/wave_full/vs-onlys2-pm16-tag-selfcheck.vcd
```

期望输出签名：日志出现 `Core 0: HIT GOOD TRAP at pc = 0x80000300`（`instrCnt=110, cycleCnt=8885`），对应 `bug_triggered` marker；trap CSR 为 `mcause=0x15`、`mepc=0x80000164`、`mtval=0x80004060`。超时/周期上限：`-I 100000`（最大指令数）、`-C 60000`（最大周期数）。

对照程序（相同配置，验证 G-stage 映射与 VS-mode 进入正确）：

```bash
artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig \
  -i case/programs/bin/vs-onlys2-pm16-untagged.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full --wave-path=run/wave_full/vs-onlys2-pm16-untagged-selfcheck.vcd
```

期望输出签名：日志出现 `Core 0: HIT GOOD TRAP at pc = 0x80000200`（`instrCnt=105, cycleCnt=8831`），对应 `spec_passed` marker。两次运行均要求 trace-enabled EMU 完整生成 VCD 波形，禁止用 `--extra-arg` 传波形参数或省略全波形采集。

## 证据与判定

- 主复现运行：`run/runs/vs-onlys2-pm16-tag-selfcheck/emu.log`、`run/runs/vs-onlys2-pm16-tag-selfcheck/result.json`；日志显示 `Core 0: HIT GOOD TRAP at pc = 0x80000300`、`instrCnt = 110, cycleCnt = 8885`；反汇编目标 `case/programs/disasm/vs-onlys2-pm16-tag.disasm` 中 `0x80000164: 00053383 ld t2,0(a0)`。
- 对照运行：`run/runs/vs-onlys2-pm16-untagged-selfcheck/emu.log`、`run/runs/vs-onlys2-pm16-untagged-selfcheck/result.json`；日志显示 `Core 0: HIT GOOD TRAP at pc = 0x80000200`、`instrCnt = 105, cycleCnt = 8831`；未加标签 load `0x80000128` 读回 `0x1122334455667788` 后经 VS-mode ecall 到达 `spec_passed`。
- 参考模型/断言：两程序均为自检（`--no-diff`），通过写内存 `MCause`/`MEPC`/`MTVAL` 与 trap handler 判定结果；无 difftest 比较。
- 详细报告：`report/run_report.md`（含触发条件合取式、RTL 分析、最小复现构造与重建、AI 语义复核）。
- 结构化结果：`run/result.json`、`run/version.json`、`case/programs/programs.json`。

## RISC-V 规范分析

- 已通过 `/xs-riscv-manual` 核验最新正式版 Privileged Spec `v20260120`（`latest_verified`，Volume II）；判定为 `violation`（置信度 high）。
- 关键条款：§15.5.4 Interaction with Pointer Masking（printed p177 / PDF p184）；§18.2.2 The “Ignore” Transformation（p196 / PDF p203）；§18.2.6 Memory Accesses Subject to Pointer Masking（p198 / PDF p205）；§15.5.1 / Figure 119 Sv48x4 分区（p175 / PDF p182）；配置条款 §15.2.5、§15.2.10、§15.2.18、§18.2.7 判定为 compliant。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（tag `vs-onlys2-pm16-tag-selfcheck.vcd`，1753360231 字节，SHA256 `b77795aaf753f05bb5bbb1cb97cdc5afde88f1df6ac1a966f11ac5f84f4b2ee2`；untagged `vs-onlys2-pm16-untagged-selfcheck.vcd`，1744077963 字节，SHA256 `2b765a1497ab2e29e40d9d5838c661ffe0dc51a983230c9064ff0109c1d81484`），使用 wavekit 0.8.3 分析，报告写完后已清理 `run/wave_full/`，原始路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 保留在 `run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 元数据中；完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。交付关键窗口位于 `run/wave/`（`vs-onlys2-pm16-tag-selfcheck_window.vcd`、`vs-onlys2-pm16-untagged-selfcheck_window.vcd`、`text/` 事件摘录），波形清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；`bug_consistency.verdict = consistent`（confidence high）。波形证明 TLB `EffectiveVa` 为掩码地址 `0x80004060` 但送 PTW 的 raw VPN 为 `0x3000080004`，HPTW 在 cycle 8866 以 `resp_valid=1, resp_gpf=1` 返回零 PTE 导致的 guest-page fault。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 状态 `pass`（由收尾阶段 `isolated_rerun.py` 在 `/dev/shm` 包副本中校验 `SHA256SUMS`、清除项目环境变量并强制完整波形复跑生成）。
- Issue 输入无原始 POC（仅 RTL 片段 `source/program-01.txt`），两程序均为构造的最小自检程序；原始 issue 未提供 ELF，包内 ELF 由验证过的 `.s` 重建并标记 `elf_kind: "reconstructed"`（clean rebuild 的 bin/elf/disasm 与原包内文件逐字节一致）。
- 基础 RTL commit `61c446f0be59c77e1954b8cef05ba2406f79b310` 为按 issue 日期（2026-07-09）推断，并由精确匹配共享 EMU 的运行 marker 与 build.log 验证；issue metadata 的 branch 为 kunminghu-v2，共 1 个尝试。
- CONFIG=`DefaultConfig`、NUM_CORES=`1` 为从共享索引中精确匹配 commit 的 trace-enabled EMU 推断；issue Environment 仅写 `master`，未提供 CONFIG/NUM_CORES。
- Issue 评论抓取因 GitHub API 超时失败（`has_comments=false`），未包含评论。
- 仅执行 VS-mode 数据 load 场景；同一 raw-vaddr 路径可能影响 store 等其他显式访问，未在本包运行验证；未在 FPGA、其他仿真器或其他 RTL 提交上验证；上游修复 `b917418ef3892430151f08071d68787fbedacf0a` 仅作根因对照，未在 EMU 上运行。
- 波形覆盖 92 个显式信号，未穷尽全部流水线内部状态；UART 无输出，自动检查 R1.C7/R2.C7 为 `unknown`，自检结论由 marker PC、ROB 提交 PC 与 trap CSR 交叉确认。

## 文件来源

- 原始 issue 材料：`case/issue.json`（由 issue 输入目录只读材料整理）、`case/metadata.json` / 描述与 RTL 片段引用（见 `case/issue.json:evidence`）；输入目录未修改。
- 恢复/构造程序源码：`case/programs/src/vs-onlys2-pm16-tag.s`、`case/programs/src/vs-onlys2-pm16-untagged.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；ELF 由 `.s` 重建并标注 reconstructed，重建 BIN 与保留 BIN 逐字节一致。
- 包内 EMU：来自共享 `artifacts/emu` 索引中精确匹配 commit `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 `DefaultConfig-c1-tvcd-th16-db1-ci0-d1` 已验证构建，复制到 `artifacts/emulator/` 并保留 build.log 与 provenance；共享 EMU 目录与索引未修改。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/*`、`validation/*` 及 `run/wave/*` 由收尾/打包脚本生成；分析报告 `report/*_analysis_*` 与 `report/run_report.md`、`report/repro_lesson.md` 基于本包运行证据与规范核验撰写。
