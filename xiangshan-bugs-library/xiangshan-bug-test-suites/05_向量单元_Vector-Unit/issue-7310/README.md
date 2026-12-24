# #7310 TLB: stale GPA after vleff non-zero element fault corrupts mtval2 across sfence.vma — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`（ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 结论摘要：在匹配 RTL `f2145ad6dd` 的 KunminghuV2Config 1-core EMU 与 NEMU 参考模型下，`vle8ff.v` 非零元素 G-stage fault 后经 `sfence.vma` 重映射，随后 `ld`（`0x8000014c`）触发 Load Guest Page Fault（mcause=21）时，DUT `mtval2=0x30000c8e`（旧映射 GPA `0xC0003238>>2`），NEMU 期望 `0x1000148e`（新映射 GPA `0x40005238>>2`），difftest 报 `mtval2 different` 并 ABORT（instrCnt=74, cycleCnt=5,296）；`--no-diff` 自检打印 `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010` 并 HIT BAD TRAP at `pc=0x800002d0`；对照 `control-no-vleff.bin` 输出正确 `mtval2=0x1000148e` 并 HIT GOOD TRAP at `pc=0x800002c4`。

## 目录结构
- `case/`：原始 issue 元数据/描述（`issue.json`、`attachments/issue-7310/` 含描述、RTL 片段、构建/复现命令与原始附件 zip）、程序 `bin/`、`elf/`、`disasm/`、`src/` 与 `programs.json`
- `artifacts/emulator/`：包内 RTL EMU、`build.log`、`local_index.json`、`metadata.json`、`commit.txt`、`submodules.txt`、`difftest_profile.json`、`emu.sha256`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/<run-id>/`（`command.json`、`environment.json`、`emu.log`、`result.json`）、派生关键窗口与事件 `run/wave/`、`run/wave/wave_manifest.json`（完整波形 `run/wave_full/` 已在分析与报告后清理，仅保留清理元数据）
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`、`repro_lesson.md`
- `environment/`：版本与依赖清单
- `validation/`：完整性、可移植性与独立复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```
- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑
```bash
# 缺陷程序 + NEMU difftest（期望 outcome=diff_mismatch，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/vleff-stale-mtval2.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 30000

# 缺陷程序 --no-diff 自检（期望 outcome=bad_trap，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/vleff-stale-mtval2.bin --no-diff \
  --ram-size=256MB -I 100000 -C 30000

# 对照程序 --no-diff（期望 outcome=good_trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-no-vleff.bin --no-diff \
  --ram-size=256MB -I 100000 -C 30000
```
- 期望输出签名：缺陷程序 difftest `mtval2 different at pc = 0xffff941e8d3ffa31, right = 0x000000001000148e, wrong = 0x0000000030000c8e` 后 `Core 0: ABORT`（instrCnt=74，cycleCnt=5,296）；缺陷程序 `--no-diff` UART `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010` 后 `HIT BAD TRAP at pc = 0x800002d0`（instrCnt=801，cycleCnt=10,331）；对照程序 UART `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000020` 后 `HIT GOOD TRAP at pc = 0x800002c4`（instrCnt=797，cycleCnt=10,219）。
- 超时/周期上限：`-I 100000`、`-C 30000`、单次超时 1800s。
- 快速复跑命令不生成完整波形；历史完整波形采集与清理元数据见下文“波形分析”章节。复跑时需保持 `case/programs/bin/`、`artifacts/emulator/` 与 `artifacts/references/` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`、`semantic_verdict=matches_issue`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 `核心bug` 一行根因、RTL 分析、AI 语义复核）
- 运行记录：
  - `run/runs/vleff-stale-mtval2.bin-nemu/emu.log`（`outcome=diff_mismatch`，exit 1，L184 `mtval2 different ... right = 0x000000001000148e, wrong = 0x0000000030000c8e`，L185 `Core 0: ABORT`，L186 `instrCnt = 74, cycleCnt = 5,296`）
  - `run/runs/vleff-stale-mtval2.bin-nodiff/emu.log`（`outcome=bad_trap`，exit 1，L1 UART `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`，L27923 `HIT BAD TRAP at pc = 0x800002d0`，L27924 `instrCnt = 801, cycleCnt = 10,331`）
  - `run/runs/control-no-vleff.bin-nemu/emu.log`（`outcome=good_trap`，exit 0，`diffs=[]`，L1 `G=000000001000148e L=0000000000000020`，L27925 `HIT GOOD TRAP at pc = 0x800002c4`，instrCnt=797，cycleCnt=10,219）
  - `run/runs/control-no-vleff.bin-nodiff/emu.log`（`outcome=good_trap`，exit 0，同上）
- EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=KunminghuV2Config`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=0`、`WITH_CHISELDB=1`、`exit=0`、`[CommitIDModule] SHA=f2145ad6dd; dirty=0`；运行时 marker 为 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`
- 原始证据：`case/attachments/issue-7310/description.md`、`case/attachments/issue-7310/source/`（`program-01..04.scala` RTL 片段、`program-05.txt` 构建命令、`program-06.txt` 复现命令、`tlb-vleff-need-gpa-stale-mtval2.zip`）、`case/issue.json`
- RTL 根因证据：`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:69,331-380,410-436` @ `f2145ad6dd`
- 判定依据：精确 RTL/配置/核数匹配、issue 失败签名逐项复现、对照程序正确、AI 语义复核为有效运行时 RTL bug、规范分析 `violation`、波形一致性 `consistent`（high）。

## RISC-V 规范分析
已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（手册 Privileged/Unprivileged Architecture v20260120，经 `/xs-riscv-manual` 核验为最新正式版）。

- F1 Volume II §15.5.2 Guest-Page Faults（手册第 176 页 / PDF 第 183 页，`violation`）：非隐式 VS-stage 访存引起的 guest-page fault 中，非零 `mtval2` 必须对应 `mtval` 中精确 VA 的 faulting GPA；DUT 写入旧映射 GPA `0xC0003238>>2`。
- F2 Volume II §15.4.4 mtval2（第 173 页 / PDF 第 180 页，`violation`）：M-mode guest-page fault 的 `mtval2` 应为 0 或实际 faulting GPA>>2；DUT 写入另一地址的值。
- F3 Volume II §15.5.3 Memory-Management Fences（第 176 页 / PDF 第 183 页）与 §12.2.1（第 127 页 / PDF 第 134 页，`violation`）：`sfence.vma` 后的 VS-stage 翻译必须观察新 PTE；DUT 仍报告旧映射 GPA。
- F4 Volume I §31.7.7 Fault-Only-First Loads（第 308 页 / PDF 第 327 页，`compliant`）：`vle8ff.v` 非零元素 fault 截断 `vl` 且不 trap 本身合规。
- F5 Volume II §15.2（第 155 页 / PDF 第 162 页，`compliant`）：`mcause=21` Load guest-page fault 编码正确。

## 波形分析
完整波形在分析期间采集于 `run/wave_full/`（4 个 run：`vleff-stale-mtval2.bin-nemu.vcd` 1,053,364,848 bytes SHA256 `89c89297a1f015479efb8b2f8fae678892f4ea3788f5e8905b0c9454290df90d`；`vleff-stale-mtval2.bin-nodiff.vcd` 2,011,750,223 bytes SHA256 `a3641a0283958285c41fc3a2b909f009da6eb22d019d00474329202f504d0c48`；`control-no-vleff.bin-nemu.vcd` 与 `control-no-vleff.bin-nodiff.vcd` 各 1,987,139,306 bytes SHA256 `7b03a8951bf461c0f5d2125422217f8465ba106f4bc74288804ac57f9ff1fbed`），使用 wavekit 0.8.3 分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `run/wave/wave_manifest.json`、`run/result.json` 与各 run 记录的清理元数据中（`purged=true`、`purged_at`、`purge_reason=wave_analysis_report_written`），完整波形不进入交付包。

- 交付关键窗口：`run/wave/vleff-stale-mtval2.bin-nemu_window.vcd`（cycles `5072..5350`）、`run/wave/vleff-stale-mtval2.bin-nodiff_window.vcd`（cycles `5072..5646`）、`run/wave/control-no-vleff.bin-nemu_window.vcd` 与 `run/wave/control-no-vleff.bin-nodiff_window.vcd`（cycles `4928..5536`）；事件摘录见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`，结构化结果：`report/wave_analysis.json`。
- 波形一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），4 个 run 的 C1-C5 均 `pass`；缺陷 run 波形在 cycle 5346 观测到 `mcause=0x15, mepc=0x8000014c, mtval=0x40001238, mtval2=0x30000c8e`（与 difftest wrong 值一致），对照 run 在 cycle 5236 观测到 `mtval2=0x1000148e`；C6/C7 的部分 `unknown`（无自检 RESULT 行或波形 UART 信号不可用）作为证据限制记录，无矛盾项。

## 已知限制与未验证项
- 独立环境复现：由收尾流程 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本执行并写入 `validation/reproduce.json`（本说明写于收尾前，最终状态见该文件）。
- issue description 的构建命令为 `EMU_THREADS=8 EMU_TRACE=fst`；本次使用同 RTL commit `f2145ad6dd`、`KunminghuV2Config`、`NUM_CORES=1` 的共享 verified EMU 变体（`EMU_THREADS=0`、`EMU_TRACE=1` VCD），属构建选项差异；issue 描述该缺陷不依赖多线程调度，运行结果与 issue 完全一致。
- 原始附件仅提供 raw BIN（`vleff-stale-mtval2.bin`、`control-no-vleff.bin`）与共享 `.S` 源、`link.ld`、`build.sh`，无原始 ELF；包内 `.elf`/`.disasm` 由已验证 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`vleff-stale-mtval2.bin` SHA256 `df8d5bfc995709ff63c7874c8c6e0e6328a87df8b07cf1187170211d838f3c0b`，`control-no-vleff.bin` SHA256 `aae8f3761809b22b64feb9ea6542c28b99101424007d820322b8b26f6f8be3e8`）；`control-no-vleff.s` 仅文件头追加 `#define CONTROL_NO_VLEFF 1` 以等价原 `-DCONTROL_NO_VLEFF`。
- NEMU 参考库来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`；包内 `ready-nemu.so` 与其 `riscv64-nemu-interpreter-so` blob SHA256 完全一致，但 NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证，故 `commit_verified=false`。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范分析未逐一核对 Ssdbltrap/Svinval 等扩展对 `mtval2`/TLB flush 的附加规定（测试未启用）；未以 `mtinst` 取值作为判据。
- 波形自动检查未提供完整流水线微架构因果链（C6/C7 部分 `unknown`），已在 `report/wave_analysis.json:bug_consistency.unverified` 记录；根因由 RTL 源码与波形 CSR 值、对照实验共同支撑。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7310/`（`description.md`、`metadata.json`、`attachment/` 原始 BIN 与 `.S`/`link.ld`/`build.sh`、`source/program-01..06.*` 与原始 zip）。
- 程序与源码：`case/programs/programs.json` 记录四个同 stem 文件及 SHA256；`case/programs/bin/` 为原始附件 BIN（与重建逐字节一致）；`case/programs/src/` 为原 `.S` 源（`control-no-vleff.s` 追加 `#define CONTROL_NO_VLEFF 1`）、`link.ld`、`build.sh`；`case/programs/elf/`、`case/programs/disasm/` 为由 `.s` 重建的产物（`elf_kind=reconstructed`）。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/`、`report/wave_analysis*` 由 `scripts/wave_analyze.py`（wavekit）从完整波形派生。
- RTL 证据：XiangShan `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala` 与 `src/main/scala/xiangshan/cache/mmu/TLB.scala`。
- 规范依据：RISC-V Privileged/Unprivileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
