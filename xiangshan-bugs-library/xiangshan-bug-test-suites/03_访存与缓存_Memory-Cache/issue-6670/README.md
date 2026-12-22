# #6670 Leaf PTE high PPN bits with disallowed access: access fault reported instead of permission page fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`nemu`（bundled ready-to-run NEMU interpreter，commit `4cf9983`，源码 commit 未独立验证）；EMU：`artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`（SHA256 `4b35e80c5c31b6be86dc2133a30cf8b7bd1e4c67ed9c9bed0a42a25ab0fb09d0`）
- 结论摘要：在精确匹配 commit/config/cores 的 RTL EMU 上运行 3 个原始附件程序，difftest 稳定复现 issue #6670：四个 4KiB 叶 PTE 的完整 PPN 均为 `0x80000080006`（PTE bit 53 = PPN bit 43，超过 DefaultConfig 的 41-bit PPN），当访问同时不被 PTE 权限允许时，RTL 用 access fault 覆盖了规范要求先发生的权限 page fault：s3 期望 store/AMO page fault `15`、RTL 报 `7`；s4 期望 load page fault `13`、RTL 报 `5`；s5 期望 instruction page fault `12`、RTL 报 `1`。只有权限允许的 s6 才应报 load access fault `5`（issue 描述 NEMU/Spike/RTL 均为 `5`）。RTL 在页表遍历阶段以 `PteBundle.isAf()` 提前生成 `ppn_af`，而 L1 TLB 虽计算 U/SUM/MXR 与 R/W/X 权限失败，却用 `!af` 屏蔽权限 page fault。

## 目录结构
- `case/`：原始 issue、程序附件、反汇编、可回编译源码与 `programs.json`
- `artifacts/emulator/`：包内匹配 EMU 二进制、`build.log` 与 `local_index.json`
- `artifacts/references/`：bundled ready-to-run NEMU difftest 参考库 `ready-nemu-4cf9983.so`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、派生关键窗口 `run/wave/`（三份完整波形分析后已清理，路径/字节数/SHA256 保留在运行记录）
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
# s3：期望 RTL mcause=0x7 vs NEMU 0xf（store/AMO page fault）
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig \
  -i case/programs/bin/xs_ppn_high_perm.bin \
  --diff artifacts/references/ready-nemu-4cf9983.so \
  --ram-size=256MB -I 1500 -C 200000

# s4：期望 RTL mcause=0x5 vs NEMU 0xd（load page fault）
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig \
  -i case/programs/bin/xs_ppn_high_perm_s4.bin \
  --diff artifacts/references/ready-nemu-4cf9983.so \
  --ram-size=256MB -I 1500 -C 200000

# s5：期望 RTL mcause=0x1 vs NEMU 0xc（instruction page fault）
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig \
  -i case/programs/bin/xs_ppn_high_perm_s5.bin \
  --diff artifacts/references/ready-nemu-4cf9983.so \
  --ram-size=256MB -I 1500 -C 200000
```
期望输出：主程序在 `0x800020ea` 报 `mcause right=0xf / wrong=0x7`（`instrCnt=104, cycleCnt=8863`）；s4 在 `0x800020ea` 报 `right=0xd / wrong=0x5`（`104 / 8857`）；s5 在 `0x800020ea` 提交 `jalr` 后于 `0x40003000` 报 `right=0xc / wrong=0x1`（`105 / 8871`）。三例均以 `diff_mismatch`（退出码 1）结束；本次运行耗时分别为 `29.038s`、`33.799s`、`50.198s`（合计 `113.035s`），原始受控运行均由 `tools/run_emu.py` 强制输出完整 VCD 波形。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/xs_ppn_high_perm-nemu/emu.log`、`run/runs/xs_ppn_high_perm_s4-nemu/emu.log`、`run/runs/xs_ppn_high_perm_s5-nemu/emu.log`
- EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- 判定依据：`run/result.json` 的 `verdict`/`reproduced`/`is_rtl_bug`/`deterministic_evidence`、三个程序的 mcause right/wrong 差异、RTL 权限屏蔽逻辑与波形分析。

## RISC-V 规范分析
已进行规范分析，结论 `violation`（置信度 `high`）：Volume II v20260120 §12.3.2 step 6 要求在叶 PTE 先检查 U/SUM/MXR，并在不允许时停止并抛出对应 page fault；step 8 要求检查 R/W/X 并在不允许时停止并抛出对应 page fault；step 10 规定只有翻译成功后才由完整 `pte.ppn` 形成物理地址。§12.4 规定 Sv39 使用同一算法，且不允许忽略高位 PPN；§3.6 与 §3.1 Table 16/17 将物理内存/PMA 违规定义为 access fault，并规定翻译期间以先遇到的 page/access fault 决定异常类型。因此 s3/s4/s5 应报 `15/13/12`，仅权限允许的 s6 才报 load access fault `5`。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
三份完整波形（主程序 `run/wave_full/xs_ppn_high_perm-nemu.vcd` 1,316,722,388 bytes，SHA256 `5dc50c8a2a4c8ddcdffed41c08328d10435191ebb6c08b68435a406da599c558`；s4 `run/wave_full/xs_ppn_high_perm_s4-nemu.vcd` 1,315,640,948 bytes，SHA256 `2ae237be52b1176e8951c0dcaaa37a4431a7dfb842849f7f5e3170063c1b0dc3`；s5 `run/wave_full/xs_ppn_high_perm_s5-nemu.vcd` 1,316,975,937 bytes，SHA256 `1adf64001f91231db965059c96ca3bc57f363626f179a2ddf6f7fd3742d35d35`）已在分析与报告完成后按策略清理，不随交付包发布；交付关键窗口见 `run/wave/xs_ppn_high_perm-nemu_window.vcd`（cycles `8320..8917`）、`run/wave/xs_ppn_high_perm_s4-nemu_window.vcd`（cycles `8320..8911`）、`run/wave/xs_ppn_high_perm_s5-nemu_window.vcd`（cycles `8320..8925`），事件文本见 `run/wave/text/*_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。使用 wavekit 0.8.3 对三个 run 全部执行分析，整体一致性判定为 `consistent`（置信度 `high`）：s3 在 cycle `8913` 观测到 `mcause=0x7, mepc=0x800020ea, mtval=0x40001008`；s4 在 cycle `8907` 观测到 `mcause=0x5, mepc=0x800020ea, mtval=0x40002008`；s5 的 `jalr a4` 跳转至 `0x40003000` 后在 cycle `8921` 观测到取指异常 `mcause=0x1, mepc=0x40003000, mtval=0x40003000`（与 REF `mcause=0xc` 不符，符合 RTL 缺陷行为）。三次运行 C7（UART RESULT）均为 `unknown`，因程序无自检 RESULT 输出，不构成矛盾；s5 的 C5 经人工核对为 `pass`：取指异常发生在间接跳转目标而非 `jalr` 自身 PC。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径对 3 个 run 全部复跑并通过（`54.757s` / `26.760s` / `32.566s`，合计 `114.083s`）。
- issue 分支文本写 `kunminghu-v2`，但 Environment 给出的精确 commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192` 实际位于 `origin/kunminghu-v3` 等分支；本次运行使用 Environment 明确给出的精确 commit，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 未用于运行。
- 原始附件只有 raw BIN，无 ELF/原始源码；重建 `case/programs/src/` 后 3 个 BIN 与附件逐字节一致；3 个现有 ELF 均由重建 `.s` 经 `build.sh` 确定性生成（属重建产物，不声称与原缺失 ELF 一致）。`xs_ppn_high_perm_s4.bin` 与 `xs_ppn_high_perm_s5.bin` 末尾各有一个 32 位字 `0x00000001`，重建源已精确保留。
- 主程序 difftest 在首例 s3 停止，s4/s5 变体分别在各自首例停止；s6 控制例与无 difftest 的 `res_8`（`0x800021c0`）终态未在本包单独运行。issue 描述的 VS-mode G-stage 变体（期望 store guest-page fault `23` 且 `mtval2` 置位，RTL 报 `7`）未随附独立二进制，未直接验证。
- bundled NEMU `.so` 的 SHA256 已核对，但其源码 commit `4cf9983` 无法仅由二进制独立证明，故记录 `commit_verified=false`、`commit_source=user_supplied_unverified`；本包未单独运行 Spike。
- 规范分析说明：手册明确规定权限检查先于物理地址形成，并将 PMA 违规定义为 access fault，但未逐字给出“PTE PPN 超出实现物理地址宽度且权限允许”时的单独异常码条款；本次结合 step 10、§3.6、§3.1 Table 16/17 与 NEMU/Spike 行为判定 s6 为 load access fault `5`。
- RTL 根因由源码与运行/波形可观测证据支持；波形未直接读取页表遍历器/TLB 内部信号，精确修复行需 RTL owner 确认。

## 文件来源
- 原始材料：`case/issue.json`、`case/description.md`、`case/metadata.json`、`case/attachments/xs_ppn_high_perm.bin.zip`、`case/attachments/xs_ppn.zip`、`case/attachments/program-0{1,2,3}.txt`
- 程序与源码：`case/programs/programs.json` 索引 `xs_ppn_high_perm.bin`、`xs_ppn_high_perm_s4.bin`、`xs_ppn_high_perm_s5.bin`；`case/programs/src/` 保留 `startup.s`、三个 `.s`、`link.ld`、`build.sh` 可回编译源，重建 BIN 与原始附件逐字节一致，详见 `case/programs/rebuild.log`
- 运行产物、EMU 与日志：来自本次 xs-repro 运行记录；EMU 二进制与构建证据已复制到 `artifacts/emulator/`，参考库复制到 `artifacts/references/`
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 打包与独立复跑脚本生成
