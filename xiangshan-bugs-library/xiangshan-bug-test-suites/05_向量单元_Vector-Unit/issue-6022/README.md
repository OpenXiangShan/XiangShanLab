# #6022 `vlse64.v` fails to trigger Load Access Fault upon illegal address access — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`abd0f867a86b66a92d4fc5d3c6d62944725c747f`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`nemu`（`ready-to-run` 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`，`commit_verified=false`）；EMU：`artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f`（SHA256 `9a0b806ed0f357251e04eac0ec4b1d74b617adae074ef9a7e6e6bf518da36736`）
- 结论摘要：在匹配 RTL `abd0f867a8` 的 DefaultConfig 1-core EMU 与 NEMU 参考库下，`seeds_221_.elf` 在 `pc=0x80001348` 执行 `vlse64.v v16,(s5),a6` 时未触发期望的 load access fault，随后出现 15000 cycles 无提交，并在 `pc=0x008000110c` 报四项 CSR 差异：参考侧 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`，DUT 侧仍保留旧非法指令异常的 `mcause=2`、`mepc=0x8000133c`、`mtval=0x4923a657`。评论确认该问题由 vec load hang 引起并已由 PR #6020（`6af73d2b6a`）修复。

## 目录结构
- `case/`：原始 issue 元数据、评论、预编译 ELF、生成的反汇编/raw BIN 与可回编译源码 `src/seeds_221_.s`、链接脚本和构建脚本
- `artifacts/emulator/`：包内匹配 EMU 与构建证据 `build.log`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/seeds_221_.elf-nemu/`、派生波形窗口 `run/wave/` 与事件文本
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`
- `environment/`：版本与依赖清单
- `validation/`：完整性、可移植性与隔离复跑记录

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

- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑

```bash
# seeds_221_.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f \
  -i case/programs/elf/seeds_221_.elf \
  --diff artifacts/references/ready-nemu.so
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=537`，`cycleCnt=26052`，`Core 0: ABORT at pc = 0x8000110c`，本次带波形运行耗时约 476 s）。
- 期望输出签名：`No instruction of core 0 commits for 15000 cycles, maybe get stuck`，随后在 `pc=0x008000110c` 报 `mstatus`、`mepc`、`mtval`、`mcause` 四项差异；`mepc` 的 right/wrong 为 `0x80001348`/`0x8000133c`，`mcause` 为 `5`/`2`。
- 超时/周期上限：本次命令未设置 `-I`/`-C`，外层超时为 7200 s；旧版 `-b 0 -e 0` 会让波形过早截断，当前复跑命令已移除。如需限制运行规模，可在确认不会截断关键窗口后添加 `-I`/`-C`。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/seeds_221_.elf-nemu/emu.log`
  - L5：`Core  0's Commit SHA is: abd0f867a8, dirty: 0`
  - L14：`No instruction of core 0 commits for 15000 cycles, maybe get stuck`
  - L68：最后提交的 `mulhu` 位于 `pc=0x8000133c`，写入 `s5=0x000000000000ffff`
  - L94：NEMU 侧 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`
  - L192-L195：`pc=0x008000110c` 的 `mstatus`/`mepc`/`mtval`/`mcause` 四项差异
  - L197：`instrCnt=537`、`cycleCnt=26052`
- 反汇编证据：`case/programs/disasm/seeds_221_.disasm` 中 `80001348: 0b0af807 vlse64.v v16,(s5),a6`
- EMU 证据：`artifacts/emulator/build.log`（`CONFIG=DefaultConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、内嵌 commit `abd0f867a8, dirty: 0`）
- 判定依据：精确 RTL/config/core 匹配、同一 ELF 与参考库复现出与 issue 一致的失败 PC 和四项 CSR 差异、语义复核匹配 issue、规范分析判定违背、波形一致性判定 `consistent`。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume I §31.7.2、§31.7.5（v20260120，手册第 303、306 页 / PDF 第 322、325 页）：`vlse64.v` 的第一个元素访问地址由 `rs1` 决定；本例 `s5=0xffff`，必须对该地址完成访问或精确报告异常。
- Volume II §3.6（手册第 64 页 / PDF 第 71 页）与 §3.1.14-§3.1.16（手册第 49-52 页 / PDF 第 56-59 页）：平台对非法物理访问应精确报告 access fault；load access fault 应设置 `mcause=5`，`mepc` 指向异常指令 `0x80001348`，非零 `mtval` 记录 faulting virtual address `0xffff`。
- Volume I §31.17、§31.17.1（手册第 369-370 页 / PDF 第 388-389 页）：向量同步异常必须锚定到 trapping vector instruction，并保证被报告元素最终获得前进进展；DUT 挂起且保留旧异常状态违反该要求。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/seeds_221_.elf-nemu.vcd`（4,941,147,755 bytes，SHA256 `96075086f9697424cf463dae3337791ad19e3aa41f58d6d1ce2bd3acf58918a0`，`complete=true`），使用 wavekit 0.8.3 完成分析后已清理，原始路径、字节数和 SHA256 保留在清理元数据中；交付关键窗口见 `run/wave/seeds_221_.elf-nemu_window.vcd`（cycles `9433..11390`），事件文本见 `run/wave/text/seeds_221_.elf-nemu_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。
- 人工复核要点：目标 PC `0x80001348` 在 ROB commit-debug PC 信号中出现（cycles `11071-11078`、`11083-11090`）；目标窗口结束后的 CSR 仍为 `mcause=2`、`mepc=0x8000133c`、`mtval=0x4923a657`，从未出现期望的 `mcause=5` 或 `mepc=0x80001348`；这与 issue 描述的“缺失 load access fault”一致，且波形中的 DUT 状态与日志 L192-L195 的 wrong 值逐字段一致。
- 自动检查说明：C5 因假定目标 PC 已发生 trap 而不适用于本缺陷，人工标记为 `unknown`；C6 已按日志/缺陷语义复核为 `pass`；`bug_consistency.verdict` 最终为 `consistent`。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 是隔离 `/dev/shm` 包副本复跑的权威门禁记录；交付前 `finalize_repro.py` 会执行真实复跑并刷新该文件，通过时状态为 `pass`。
- 原始附件仅提供预编译 ELF，无原始源码；`case/programs/src/seeds_221_.s` 由反汇编恢复并回编译，导出的 BIN 与原 BIN 逐字节一致，重建 ELF 仅符号表、RISC-V 属性与对齐等元数据不同。
- NEMU 参考库来自 `ready-to-run` 子模块 `e79a6313ecb0`，但共享库二进制本身无法独立验证 commit，故 `commit_verified=false`。
- 波形保留的关键窗口只包含有限 PC/CSR/UART 信号，不含 `vstart`、向量寄存器、ROB `valid` 与 LSQ/DCache 内部状态；因此可确认架构层的“目标 PC 未触发 load access fault 并停滞后报 mismatch”，但未仅凭保留窗口给出模块级 hang 的完整微架构因果链。
- 评论确认 PR #6020（`6af73d2b6a`）已修复该问题；本次仅复现缺陷版 RTL，未另行构建修复版 EMU 做对照运行。
- GitHub API 直连抓取评论超时，随后通过仓库代理成功抓取 1 条评论；评论数据完整。
- 未运行完整 RISC-V 架构合规测试套件。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`；程序来源 `source/seed.zip:seeds_221_.elf`。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/seeds_221_.bin`、`case/programs/disasm/seeds_221_.disasm` 与 `case/programs/src/seeds_221_.s` 由原始 ELF 生成或恢复，`src/build.sh` 记录重建命令。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- 规范依据：RISC-V Instruction Set Manual v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
