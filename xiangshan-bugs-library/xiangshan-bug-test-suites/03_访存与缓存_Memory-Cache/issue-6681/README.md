# #6681 Address-specific hfence.gvma leaves the G-stage non-leaf page-table cache valid — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`nemu`（difftest，`--diff artifacts/references/ready-nemu.so`）；EMU：`artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（SHA256 `8a897e670fbdf4b0cc83bba70b0fe5b1364cf16c799405454680a066b8d4e638`）
- 结论摘要：在精确匹配 commit/config/cores 的 trace-enabled RTL EMU 上运行原始附件 `gvma_addr_sel.bin`，目标加载 `0x800000d0: ld s2,0(a0)` 提交 `s2=0x2222222222222222`；随后 difftest 在 `0x80000112` 报 `s2 different`（right=`0x3333333333333333`，wrong=`0x2222222222222222`），Core 0 ABORT，instrCnt=147、cycleCnt=9097。与 issue 报告的差异签名一致。RTL 根因位于 `PageTableCache.scala:1215-1256`：地址限定 `hfence.gvma`（matching VMID）的 onlyStage2 分支只更新 `l0v`/`spv`，未清 `l1v`/`l2v` non-leaf 缓存。

## 目录结构
- `case/`：原始 issue、附件、程序文件（bin/elf/disasm）与可回编译源码
- `artifacts/emulator/`：包内匹配 EMU 二进制、`build.log` 与 `local_index.json`
- `artifacts/references/`：`ready-nemu.so` 参考模型库
- `run/`：`result.json`、`version.json`、运行日志 `run/runs/gvma_addr_sel-nemu/`、派生关键窗口 `run/wave/`（完整波形在 workplace `run/wave_full/` 捕获，分析/报告完成后清理并保留路径、字节数、SHA256、`complete` 与 purge 元数据，不随交付包发布）
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json` 与复用经验 `repro_lesson.md`
- `environment/`：版本与依赖清单（由打包脚本生成）
- `validation/`：完整性、可移植性与独立复跑记录（由打包/独立复跑脚本生成）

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
artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89 \
  -i case/programs/bin/gvma_addr_sel.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 200000 -C 200000 -s 0
```
期望输出：`s2 different at pc = 0x0080000112, right = 0x3333333333333333, wrong = 0x2222222222222222`、`Core 0: ABORT at pc = 0x80000112`、`instrCnt = 147, cycleCnt = 9,097`（退出码 1）；超时/周期上限：`-I 200000 -C 200000`。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/gvma_addr_sel-nemu/emu.log`
- EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- 程序与重建：`case/programs/programs.json`、`case/programs/rebuild.log`
- 判定依据：`run/result.json` 的 `verdict`/`reproduced`/`is_rtl_bug`/`deterministic_evidence`、运行日志 L6/L69/L197-L199、反汇编 `0x800000d0` 与 `0x80000112`、波形分析结果。

## RISC-V 规范分析
已进行规范分析，结论 `violation`（置信度 `high`）：RISC-V Privileged Architecture v20260120 §15.3.2（手册第 170 页 / PDF 第 177 页）要求地址 + VMID 匹配的 `HFENCE.GVMA` 失效匹配的 G-stage 转换缓存项；§15.5.1（手册第 175 页 / PDF 第 182 页）规定 Sv39x4 沿用 Sv39 页表遍历算法；§12.3（手册第 135 页 / PDF 第 142 页）允许缓存 step-2 隐式读取但要求 fence 后使相关缓存失效。RTL 的 onlyStage2 地址限定分支只更新 `l0v`/`spv`、保留 `l1v`/`l2v`，导致根 non-leaf 更新后仍沿旧下一级指针读到 `0x2222...`。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形 `run/wave_full/gvma_addr_sel-nemu.vcd`（1,803,802,377 bytes，SHA256 `d8a63685c9e267d82ae211971faf89241aac17d0a1b08fd89bfcb26426636a9f`）已在波形分析与报告完成后按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与 purge 元数据，不随交付包发布；交付关键窗口见 `run/wave/gvma_addr_sel_window.vcd`（26,088 bytes，cycles `8956..9151`，76 个显式信号），事件文本见 `run/wave/text/gvma_addr_sel_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定为 `consistent`（置信度 `high`）：cycle 9146 目标加载 `0x800000d0`（`0x00053903`）通过 `difftest_commit_valid` 正式提交并写 `x18/s2`，其数据来自 cycle 9145 ROB writeback port 22（`pdest=107`、`data=0x2222222222222222`）与 `intRegFilePart0..3` 写端口，物理寄存器 107 在 cycle 9146 读出 `0x2222222222222222`，与日志 L69 及 issue mismatch 的 wrong 值完全一致。C5（trap CSR）与 C7（UART 自检行）因本 issue 为 difftest mismatch 而不适用，保留 `unknown`，不构成矛盾。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径复跑并通过；`gvma_addr_sel-nemu` 耗时 `18.900s`，所有检查项 PASS。
- issue published Hunt Verilator EMU 的 SHA256（`9f402402f5f2e8d15d1ef730650c9437d02a712940f23409b4454b991bfb7c55`）本地不可得；本次使用本地 verified 的 commit `42f87803` + `DefaultConfig` + 1-core EMU，二进制 SHA256 为 `8a897e67...`。
- issue published NEMU 的 SHA256（`848dc936d074b78675628cd08a4d12daee3ba326706eb55b13ed83521f0b5b85`）本地不可得；本次使用 `artifacts/references/ready-nemu.so`（SHA256 `a7c3c3e3...`，commit `38f4687b...` 标记为 `user_supplied_unverified`），其在目标指令给出与 issue 一致的 right 值 `0x3333333333333333`。
- issue 的 `program-01.txt` 报告 cycleCnt=5024，本地运行为 9097；instrCnt=147、mismatch 寄存器 `s2`、right/wrong 值与 ABORT PC 均一致，周期计数差异不影响复现判定。
- 本地 GCC 13.3.0 重建 BIN 与原附件逐字节一致；ELF/disasm 因工具链版本和路径元数据不同而不逐字节一致，需 `-march=rv64gcvh` 才能汇编 `hfence.gvma`，详见 `case/programs/rebuild.log`。
- issue metadata `has_comments=false` 且输入目录无 comments 文件，未执行 GitHub 评论抓取。
- 波形 C5/C7 保留 `unknown`：本 issue 为 difftest mismatch，不含 trap 或自检 RESULT 行；完整 TLB refill 逐级因果链未逐级打点，由 RTL 源码与日志 L17-L30 REF walk 交叉印证。
- 未运行完整 RISC-V 架构合规测试套件，仅运行 issue 原始附件程序。

## 文件来源
- 原始材料：`case/issue.json`、`case/description.md`、`case/metadata.json`、`case/attachments/issue-6681/`
- 程序与源码：`case/programs/programs.json` 索引 `gvma_addr_sel.bin`；`case/programs/src/` 保留 `gvma_addr_sel.S`、可回编译 `gvma_addr_sel.s`、`link.ld` 与 `build.sh`；`case/programs/elf/`、`case/programs/disasm/`、`case/programs/bin/` 与 `case/programs/rebuild.log` 记录重建对比
- 运行产物、EMU 与参考库：来自本次 xs-repro 运行记录；EMU 二进制与构建证据已复制到 `artifacts/emulator/`，NEMU 参考库位于 `artifacts/references/`
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 打包与独立复跑脚本生成
