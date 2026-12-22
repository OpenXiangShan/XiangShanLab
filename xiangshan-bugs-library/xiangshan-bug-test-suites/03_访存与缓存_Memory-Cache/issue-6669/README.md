# #6669 Leaf PTE PPN bits above the physical address width is used at the truncated address without access fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`nemu`（bundled ready-to-run NEMU interpreter，commit `4cf9983`，源码 commit 未独立验证）；EMU：`artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`（SHA256 `4b35e80c5c31b6be86dc2133a30cf8b7bd1e4c67ed9c9bed0a42a25ab0fb09d0`）
- 结论摘要：在精确匹配 commit/config/cores 的 RTL EMU 上运行原始附件 `xs_ppn_high_seq_g.bin`，先经 `l0[0..6]` 预热同一 8-PTE 块后，`l0[7]` 的高 PPN 叶 PTE 被截断为 `0x80006`（完整 PPN 应为 `0x40000080006`），目标 `0x8000213a: ld t4,0(a4)` 提交 `t4=0x1122334455667788` 而非触发 load access fault；difftest 报告 `mcause` right 5 / wrong 0、`mepc` right `0x8000213a` / wrong `0x800020ec`、`mtval` right `0x40007000` / wrong 0。RTL 的 L0 页表缓存 `PtwEntries` 仅以 38 位保存 PPN 且不保留 PPN 高位/`ppn_af` 状态，L0 命中路径返回截断 PPN 且 `af=false`，与观察到的访问历史敏感性一致。

## 目录结构
- `case/`：原始 issue、程序附件、反汇编、可回编译源码与 `programs.json`
- `artifacts/emulator/`：包内匹配 EMU 二进制、`build.log` 与 `local_index.json`
- `artifacts/references/`：bundled ready-to-run NEMU difftest 参考库 `ready-nemu-4cf9983.so`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、派生关键窗口 `run/wave/`（完整波形仅在 workplace 的 `run/wave_full/`）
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
# 期望复现 RTL bug 签名：L1 TLB REF/DUT PPN mismatch 且 difftest 报 mcause/mepc/mtval 差异
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig \
  -i case/programs/bin/xs_ppn_high_seq_g.bin \
  --diff artifacts/references/ready-nemu-4cf9983.so \
  --ram-size=256MB -I 1000 -C 200000
```
期望输出：`l1tlb resp test` 报 `vpn = 0x40007`、`REF ppn 0x40000080006 != DUT ppn 0x80006`，随后在 `instrCnt = 127` 出现 `mcause` right 5 / wrong 0、`mepc` right `0x8000213a` / wrong `0x800020ec`、`mtval` right `0x40007000` / wrong 0，进程以 `diff_mismatch`（退出码 1）结束；超时/周期上限：`-C 200000`，本次运行时间 `33.730s`（约 34 秒）。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/xs_ppn_high_seq_g-nemu/emu.log`
- EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- 判定依据：`run/result.json` 的 `verdict`/`reproduced`/`is_rtl_bug`/`deterministic_evidence`、difftest 的 L1 TLB PPN 截断与 CSR 差异、波形分析。

## RISC-V 规范分析
已进行规范分析，结论 `violation`（置信度 `high`）：Volume II §12.4.1 明确不允许窄物理地址实现忽略高位 PPN；§12.3.2 step 10 与 §12.4 规定物理页号直接来自 `pte.ppn`；§3.6 与 §3.1 Table 16/17 将物理内存/PMA 违规定义为 access fault（load 对应 `mcause=5`）。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形 `run/wave_full/xs_ppn_high_seq_g-nemu.vcd`（1,462,770,495 bytes，SHA256 `9bc10ae4844f6288792a4e942e0a00d525c73afc1ab17dd0c076b5957e062be9`）已在分析/报告完成后按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与清理元数据，不随交付包发布；交付关键窗口见 `run/wave/xs_ppn_high_seq_g-nemu_window.vcd`（cycles `8324..9670`），事件文本见 `run/wave/text/xs_ppn_high_seq_g-nemu_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定为 `consistent`（置信度 `high`）：目标 PC `0x8000213a` 在 cycle `8474..8566` 被观察到，CSR 快照为 `mcause=0x0, mepc=0x800020ec, mtval=0x0, mstatus=0xa00000080`，与 difftest 报告的 RTL 实际状态一致。C5（trap mepc 对应目标 PC）与 C7（UART RESULT）为 `unknown`，因缺陷 RTL 未进入 trap 且程序无自检 RESULT 输出；不构成矛盾。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径复跑并通过，耗时 `37.115s`。
- issue 分支文本写 `kunminghu-v2`，但 Environment 给出的精确 commit `09453ff8f44e` 实际包含于 `origin/kunminghu-v3` 等分支；本次运行使用 Environment 明确给出的精确 commit，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 未用于运行。
- issue 描述伪代码写 `ld t3,0(a4)`，实际附件 ELF/BIN、反汇编与运行日志为 `ld t4,0(a4)`（dst 29）；不影响复现结论。
- bundled NEMU `.so` 的 SHA256 已核对，但其源码 commit `4cf9983` 无法仅由二进制独立证明，故记录 `commit_verified=false`、`commit_source=user_supplied_unverified`。
- RTL 根因由源码与运行/波形证据支持：L0 页表缓存 `PtwEntries` 宽度与命中路径是源码推断，波形未直接读取内部 cache 信号；精确修复行需 RTL owner 确认。
- 规范分析说明：手册明确规定不得忽略高位 PPN，并将 PMA 违规定义为 access fault，但未逐字给出“PTE PPN 超出实现物理地址宽度”时的单独异常码条款；本次结合 §12.4.1、§3.6、§3.1 表 16/17 与 NEMU/Spike 行为判定为 load access fault（`mcause=5`）。
- 本次仅覆盖 Sv39 load 访问与 `xs_ppn_high_seq_g.bin`；store/instruction 与 VS-mode G-stage 变体属于 issue-6670，未在本包验证。

## 文件来源
- 原始材料：`case/issue.json`、`case/description.md`、`case/metadata.json`、`case/attachments/xs_ppn_high_seq_g.elf.zip`、`case/attachments/program-0{1,2,3}.*`
- 程序与源码：`case/programs/programs.json` 索引 `xs_ppn_high_seq_g.bin`；`case/programs/src/` 保留 `startup.s`、`xs_ppn_high_seq_g.s`、`link.ld`、`build.sh` 可回编译源，重建 ELF/BIN 与原附件逐字节一致，详见 `case/programs/rebuild.log`
- 运行产物、EMU 与日志：来自本次 xs-repro 运行记录；EMU 二进制与构建证据已复制到 `artifacts/emulator/`，参考库复制到 `artifacts/references/`
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 打包与独立复跑脚本生成
