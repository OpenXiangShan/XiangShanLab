# #6885 [Bug] Kunminghu-v2: Incorrect mtval2/htval for implicit VS PTE fetch faults due to instruction-fetch offsets — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`；EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`）
- 结论摘要：程序在精确匹配 commit 1fd6f25746 与 KunminghuV2Config（1 core）的 RTL EMU 上实际执行，于 PC=0x80200000 跨页取指触发隐式 VS-stage PTE 读取的 instruction guest-page fault（cause=20），但 DUT 将 mtval2/htval 报告为 0x2000fbf1（对应 GPA 0x8003efc4），而非规范允许的 0 或正确值 0x2000fc00（故障 PTE GPA 0x8003f000 >> 2），直接违反 H extension 1.0 对隐式 VS-stage PTE 访问的 htval/mtval2 要求；根因对应 IPrefetch 减 fetch-port 偏移、GPAMem 加 instruction offset 时未排除 isForVSnonLeafPTE。维护者评论确认 v2 修复已合并。

## 目录结构
- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据（如适用）
- `artifacts/references/`：包内参考模型库与 host shim（如适用）
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、波形与波形文本 `run/wave/`（如适用）
- `report/`：`run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json` 与复用经验 `repro_lesson.md`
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
# IGPFOFF01.elf (nemu, outcome=diff_mismatch)
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2 -i case/programs/elf/IGPFOFF01.elf --diff artifacts/references/ready-nemu.so --ram-size=256MB --max-cycles=50000 --max-instr=20000 --no-squash --seed=1 --flash=case/programs/bin/boot.bin
# IGPFOFF06.elf (nemu, outcome=diff_mismatch)
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2 -i case/programs/elf/IGPFOFF06.elf --diff artifacts/references/ready-nemu.so --ram-size=256MB --max-cycles=50000 --max-instr=20000 --no-squash --seed=1 --flash=case/programs/bin/boot.bin
```

- 历史运行结果：IGPFOFF01.elf(nemu): `diff_mismatch`; IGPFOFF06.elf(nemu): `diff_mismatch`
- 周期/指令边界：--max-cycles=50000, --max-instr=20000, cycleCnt=6369, instrCnt=435, cycleCnt=6403, instrCnt=444
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/IGPFOFF01.elf-nemu/emu.log`（program=`IGPFOFF01.elf`, model=`nemu`, outcome=`diff_mismatch`）
- 运行日志：`run/runs/IGPFOFF06.elf-nemu/emu.log`（program=`IGPFOFF06.elf`, model=`nemu`, outcome=`diff_mismatch`）
- EMU 证据：`artifacts/emulator/build.log`
- EMU 证据：`artifacts/emulator/difftest_profile.json`
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`

## RISC-V 规范分析
规范判定：`violation`（置信度 `high`）。依据 RISC-V Privileged Architecture v20260120 §15.2.8（印刷页 161 / PDF 168）与 §15.4.4（印刷页 173 / PDF 180）：guest-page fault 时 `htval/mtval2` 可写 0，若写非零值则必须是故障 guest physical address 右移 2 位；隐式 VS-stage 访问必须报告该隐式访问的地址。§15.5.2（印刷页 176 / PDF 183）规定跨页取指的 guest-page fault 需按页边界地址写 `mtval/stval`，并写 0 或右移后的故障 GPA。本次两条程序都正确报告 `cause=20`、`xepc=0x80200000`、`xtval=0x80200000` 与 `mtinst/htinst=0x3000`（§15.6.3，印刷页 185 / PDF 192；Table 56 的 RV64 隐式读项位于印刷页 186 / PDF 193），但 `mtval2/htval` 写成 `0x2000fbf1`（对应 GPA `0x8003efc4`），既非 0 也非故障隐式 PTE GPA `0x8003f000 >> 2 = 0x2000fc00`，构成规范违背。手册不定义 XiangShan 内部 `IPrefetch/GPAMem` 偏移实现，该算术仅用于解释错误值来源。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形 `run/wave_full/IGPFOFF01.elf-nemu.vcd`（1,271,615,682 bytes，SHA256 `6642f102683784ee25291ad469a68299c9247a016cf699dfaab8b13bf0c35d92`）与 `run/wave_full/IGPFOFF06.elf-nemu.vcd`（1,278,741,805 bytes，SHA256 `9fbeb389fcbd287603384e31e366356306d828ff171fcddb4653581a0905cf99`）仅保存在 workplace 用于分析；分析/报告完成后已按策略清理并保留路径/字节数/SHA256/`complete`/清理元数据，不随交付包发布。交付关键窗口为 `run/wave/IGPFOFF01.elf-nemu_window.vcd`（10,565 bytes，cycles `6260..6423`）与 `run/wave/IGPFOFF06.elf-nemu_window.vcd`（9,975 bytes，cycles `6294..6457`），事件文本在 `run/wave/text/`，清单见 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定为 `consistent`（置信度 `high`）：两条 run 都在目标 PC `0x80200000` 观察到 `cause=20` 的 trap CSR，且波形中的 `mtval2/htval=0x2000fbf1` 与日志 `wrong` 值逐位一致。深层波形探测在 run1 cycles `6200..6423` 与 run2 cycles `6284..6457` 加载 GPAMem/IFU/Prefetcher 显式信号，闭合了 `0x8003f000 -> GPAMem 基址 0x8003efc0 -> ftqOffset=2 读值 0x8003efc4 -> mtval2/htval 0x2000fbf1` 的地址链；`0x8003efc4 >> 2 = 0x2000fbf1`，与日志和 CSR 值完全一致。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径复跑并通过；`IGPFOFF01.elf-nemu` 耗时 `16.005s`、`IGPFOFF06.elf-nemu` 耗时 `18.892s`，2/2 检查项 PASS。
- 6885 的 GitHub 评论附件 incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip 仅含预编译 IGPFOFF01.elf、IGPFOFF06.elf、原始日志和 FST，无源码；已保留原始 ELF、从 LOAD 段导出 BIN，并从反汇编恢复可回编译 .s。重建的 IGPFOFF01.bin 与 IGPFOFF06.bin 均与原 BIN 逐字节一致（SHA256 分别为 07dc72f7dc02d18156dff2cb413836d09cdd057c1ef5bceeca17f5557d09bec9 与 0908633df4fca30de55f2e0259534652911904b219876926b70f46932c400eb3）；重建 ELF 因 ELF/链接元数据差异未与原 ELF 逐字节一致（IGPFOFF01 59 字节差异：重建 45ca77c02978ef679fb1c9498c0b0d4199cd5dbbb93ca4e565fe72805684af10 vs 原 7cb9b0aef8cd87b48720022b4660d926c7d3040365fe51f61c30cc99080f5712；IGPFOFF06 60 字节差异：重建 0167979b904351bd2807b29c0fb4a40c26d7bad3c12cb80e208bdfbe32db9732 vs 原 71d460086b0ed0fc9749ea9ca5aef627edf2dc9cc3d038a997e0ca1d21e3200a）。
- 必须显式传入 --flash=boot.bin。Native Difftest 在未指定 flash 时对 KMHV2 使用 6 条指令内置 boot flash（difftest/src/test/csrc/common/flash.cpp L63-L75）；NEMU 112f2fd1 未指定 flash 时使用 3 条指令内置 boot flash（src/device/Kconfig L215-L217），会造成第一条指令后立即出现非目标差异。已按 DUT 内置序列构造并保留 `case/programs/src/boot.s`、`case/programs/bin/boot.bin` 与 `case/programs/elf/boot.elf`；重建 boot.bin 逐字节一致（SHA256 `02dc30a731b855987e452409b608251133dd4cc40cc40c82f7c7c5e68fbcb6ac`），`boot.elf` 由 `boot.s` 确定性构建（SHA256 `30e34bdb2e8f9e34c752f999d62c7cbb45e6de12257a621cfa9b897980d51242`），原 issue 无 boot ELF。
- 输入 metadata.json 标 has_comments=false，但 GitHub issue 实际有 2 条评论（作者附件、维护者确认 v2 修复已合并且 v3 不复现）；已抓取并保留到 case/comments.json 与 case/comments.md，case/issue.json 中已将 has_comments 更新为 true。
- 固定 build 中只有同 commit 1fd6f257 的 DefaultConfig EMU，缺少 issue 要求的 KunminghuV2Config EMU；本次在隔离 worktree 从精确 commit 1fd6f257469ba99a00004595c92a3e5d482e9619 以 `trace=1 difftest=1` 重建 KunminghuV2Config/1 core trace-enabled EMU（`build.log` L2/L680/L684-L685/L1072/L3153，build exit 0，embedded marker 1fd6f25746, dirty: 0，difftest_profile.json 记录 cpu=XIANGSHAN_KMHV2、numCores=1，SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`），并仅使用该精确配置 EMU 重跑两条程序；两条运行（19.178 s / 13.069 s）均复现相同的 mtval2/htval mismatch。
- 维护者评论确认该 v2 缺陷的修复已合并且 v3 正在 review；作者原始 testcase 在 v3 上因新的 BP/prefetch/FtqOffset 定义总偏移为 0 而不复现。本次结论严格针对 kunminghu-v2 commit 1fd6f257。
- 深层波形已闭合 GPAMem/IFU/Prefetcher 的隐式 PTE 地址链，但未证明 PTW、页表遍历与 CSR 提交之间的完整逐周期因果链（PTW 宽窗口仅观测到零散记录）；交付窗口 VCD 只包含有限 PC/CSR/UART 信号，不包含 GPAMem/IFU/Prefetcher 深层信号。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `IGPFOFF01.elf`：origin=`comments.md:incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip:IGPFOFF01.elf`
  - `IGPFOFF06.elf`：origin=`comments.md:incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip:IGPFOFF06.elf`
  - `boot.bin`：origin=`constructed/boot.s`
- 运行产物、EMU、参考模型与日志来自原 xs-repro 运行记录；EMU/参考模型已复制或移动到包内 `artifacts/`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
