# #6399 `mtval` mismatch on scalar store access fault after a vector store access fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e12436c7cba86b195deec24981976d78bc263661`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 Makefile 默认值与 verified EMU 记录推断）
- 参考模型：`nemu`（ready-to-run 子模块 `99e62ba9611235caa1faa56e7ad61cbdf21f56a2`，NEMU commit `79b303160c8b64f940ce8a709edc1f456d713f2e`）；EMU：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`（SHA256 `94bbacdba9cd5d11b3eae3570a4d10a5a6e9845ed587757946a8d1991546da65`）
- 结论摘要：在匹配 RTL `e12436c7c` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，`0x8000102c` 的 `vsse32.v v11,(t4),s1` 与随后 `0x8000105c` 的 `sb sp,-1918(t6)` 均触发 Store/AMO access fault；第二次 fault 的 DUT `mtval=0x0`、REF `mtval=0x917af882bf507110`，difftest 报 `mtval different at pc = 0x0010000008` 后 ABORT，`instrCnt=299, cycleCnt=8791`，与原始日志逐项一致。RTL 根因是 VLS exception redirect 被降级为 `flushAfter` 导致 `StoreExceptionBuffer` 旧记录残留；上游提交 `195b433c32` 明确 `Fixes #6399`。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/t_min.log`、`t_min.elf`/`t_min.bin`、反汇编与可回编译源码（`src/t_min.s`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/t_min.elf-nemu/`、派生关键窗口 `run/wave/`（完整波形分析后清理并在元数据中保留路径/字节数/SHA256/purged 信息）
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

- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑

```bash
# t_min.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 \
  -i case/programs/elf/t_min.elf \
  --diff artifacts/references/ready-nemu.so
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=299`，`cycleCnt=8791`，ABORT at `0x10000008`，耗时 115.032s）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/elf/t_min.elf`、`artifacts/emulator/emu-e12436c7...` 与 `artifacts/references/ready-nemu.so` 的相对位置；如需调整运行上限，可追加 `-I`/`-C` 参数，但本次复现使用默认设置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/t_min.elf-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `mtval right=0x917af882bf507110, wrong=0x0`
- 原始日志：`case/original_logs/t_min.log`（L52/L64 trap，L90 REF 状态，L188 mismatch，L190 `instrCnt=299, cycleCnt=8791`）
- 原始证据：`case/attachments/issue-6399/description.md`、`case/attachments/issue-6399/metadata.json`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`make complete`/`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: e12436c7cb, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1422`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:73-144,228-230`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala:251-257` @ `e12436c7c`；上游修复 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，`Fixes #6399, #6482, #6540`）
- 判定依据：精确 RTL/配置/核数匹配、原始失败签名逐项复现、AI 语义复核为有效 RTL bug、波形一致性 `consistent`（high）、规范复核已完成。

## RISC-V 规范分析
已完成规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- Volume II v20260120 §3.1.15（手册第 50 页 / PDF 第 57 页）：exception code 7 = Store/AMO access fault；本次两次 trap 的 `mcause=0x7` 正确。
- Volume II §3.1.14（手册第 49 页 / PDF 第 56 页）：trap 进入 M-mode 时 `mepc` 写入异常指令虚拟地址；第二次 trap `mepc=0x8000105c` 正确。
- Volume II §3.1.16（手册第 52 页 / PDF 第 59 页）：硬件平台规定哪些异常向 `mtval` 写入信息、哪些可恒为零；若非零写入，则必须为 faulting virtual address。本平台 NEMU 参考模型明确选择写入 `0x917af882bf507110`，DUT 输出 `0x0` 是 `StoreExceptionBuffer` 旧记录残留导致的平台契约违背；就 ISA 文本本身而言 `mtval=0` 属实现定义行为，因此总体规范判定为 `implementation_defined`。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/t_min.elf-nemu_window.vcd`（cycles `8584..8845`，time `17168..17690`）、`run/wave/text/t_min.elf-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 均为 `pass`；C7 `uart_matches_run_result` 为 `unknown`（difftest 无 `RESULT:` 自检行），不构成矛盾。
- 人工复核：cycle `8759` VLS exception redirect 输入 `level=1(flush), robIdx=144`，cycle `8760` 被 MemBlock 改为 `level=0(flushAfter)`，`StoreExceptionBuffer` 旧记录 `req_valid=1, robIdx=144, fullva=0x0` 保持到 cycle `8844`；cycle `8830-8831` 标量 store fault 新记录 `robIdx=155, fullva=0x917af882bf507110` 到达，cycle `8838` 的 redirect 未能清掉更老的旧记录，`selectOldest` 未选中新记录；cycle `8841` CSR 锁存 `mcause=0x7, mepc=0x8000105c, mtval=0x0`。
- 完整波形 `run/wave_full/t_min.elf-nemu.vcd`（1,740,713,174 bytes，SHA256 `99a1356cf2d489c0297801b6a17981a9bede392c720ed920d07657f4cd60c35d`）在分析/报告完成后已清理并保留元数据，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU 与单 Core 0 运行日志采用 1 core。
- 原始附件仅提供预编译 `t_min.elf`，无原始源码；`case/programs/src/t_min.s` 由 ELF 反汇编编码重建，回编译 BIN 逐字节一致，重建 ELF 仅符号表/属性元数据不同。
- NEMU 参考库来自 RTL `e12436c7c` 的 ready-to-run 子模块 `99e62ba96112`；库 SHA256 已校验，但 NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 完整波形约 1.74 GB，在分析/报告完成后已清理并仅保留元数据；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范层面 `mtval` 是否非零属平台定义；本报告按本平台 NEMU 期望记录为 `0x917af882bf507110`，未在独立平台配置下另行验证；未覆盖虚拟内存开启（`satp!=0`）时的 `stval` 同类路径。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6399/`（`metadata.json`、`description.md`）、`case/original_logs/t_min.log`、`case/programs/elf/t_min.elf`（来自 `source/t_min.zip`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/t_min.bin`、`case/programs/disasm/t_min.disasm` 与 `case/programs/src/` 由原始 ELF 生成/重建。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `e12436c7cba86b195deec24981976d78bc263661` 的 `src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`；上游修复 `195b433c321c50f4db1417050adb619e29897816`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
