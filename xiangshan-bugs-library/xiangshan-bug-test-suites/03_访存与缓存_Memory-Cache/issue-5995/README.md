# #5995 [BUG]kunminghu-v2 HLVX does not check final PMA/PMP execute permission — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`4d1d56db9374d8163c1475e0ebf41265ec85d240`；CONFIG：`XSNoCTopConfig`；NUM_CORES：`1`
- 参考模型：`nemu`；EMU：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`（SHA256 `590ed1b2a56a9cbc9f42503d0d0090796bbeb062ee89b02009b5d9226aa30cc8`，配置证据 `artifacts/emulator/build.log`）
- 结论摘要：附件自检程序复现 HLVX 绕过最终 PMA/PMP 执行权限检查（trap_count=0、hlvx=0xc33ca55a、FAIL hlvx bypassed PMA execute permission），与实际 RTL 缺陷一致。

## 目录结构
- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据（如适用）
- `artifacts/references/`：包内参考模型库与 host shim（如适用）
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、波形与波形文本 `run/wave/`（如适用）
- `report/`：`run_report.md`，以及预留的 `spec_analysis_report.md` / `wave_analysis_report.md`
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
# hlvx-pma-xperm-riscv64-xs.elf (nemu, outcome=assertion; log ends with HIT BAD TRAP at pc = 0x800002ca)
artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240 -i case/programs/bin/hlvx-pma-xperm-riscv64-xs.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 200000 --max-instr=500000
```

- 历史运行结果：hlvx-pma-xperm-riscv64-xs.elf(nemu): `assertion`（日志末尾 `HIT BAD TRAP at pc = 0x800002ca`，退出码 1）
- 周期/指令边界：--max-instr=500000, cycleCnt=38136, instrCnt=7956
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/hlvx-pma-xperm-riscv64-xs-nemu/emu.log`（program=`hlvx-pma-xperm-riscv64-xs.elf`, model=`nemu`, outcome=`assertion`）
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。

## RISC-V 规范分析
未进行 RISC-V 规范分析。本包已预留 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
未包含波形分析。本包已预留 `run/wave/`、`run/wave/text/`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行独立环境验收。
- EMU 哈希说明：历史记录 SHA256 为 `2bbe8ec99a0c5d76dc2e2c9c8eeebf76315896fc5f8e992f56df0439fbad6ea4`，当前打包的 XSNoCTopConfig EMU 为真实重新构建产物（SHA256 `590ed1b2a56a9cbc9f42503d0d0090796bbeb062ee89b02009b5d9226aa30cc8`）；历史值保留在 `run/version.json`，未伪造历史运行记录。
- Issue 指定 `XSNoCTopConfig --enable-difftest`：已由 `artifacts/emulator/build.log` 核验 `CONFIG=XSNoCTopConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、`WITH_CHISELDB=1`、difftest 开启且 `-static` 链接；EMU 内嵌 commit marker 为 `4d1d56db93, dirty: 0`，与 Issue 指定的 RTL 提交一致。
- NEMU 参考模型不建模该测试动态写入的 PMA CSR，因此本次 difftest 未出现 mismatch；复现依据是 PoC 自检输出 trap_count=0 mcause=0 hlvx=0xc33ca55a、FAIL hlvx bypassed PMA execute permission 及 HIT BAD TRAP at pc = 0x800002ca。
- raw emu.log 中 'Core 0: HIT BAD TRAP at pc = 0x800002ca' 与一条未换行的 [PERF ] 行拼接，通用解析器初判为 unknown_exit；当前逐次运行记录按同日志中的 Assertion fail 归类为 `assertion`，并保留 `HIT BAD TRAP at pc = 0x800002ca` 作为终止事件。
- 本次使用已核验的 16 线程 XSNoCTopConfig EMU 运行；逐次运行记录 `duration_seconds=125.962` 秒，顶层 `run/result.json` 的 `seconds=19.1` 秒（口径不同）。此前的 DefaultConfig EMU 运行记录（cycleCnt=34474）已由当前运行记录替代。
- 附件原始 pre-fix 日志记录 EMU 为 `4d1d56db93, dirty: 1`；本次使用固定 build 中 clean 的 XSNoCTopConfig EMU（`4d1d56db93, dirty: 0`），仍复现出完全一致的失败签名。
- 5995 的原始 ELF 含 DWARF 调试信息与原始符号/属性元数据；由反汇编恢复的 hlvx-pma-xperm-riscv64-xs.s 经 build.sh 重建后导出 BIN 与原 BIN 逐字节一致（SHA256 f0ce97dfc0278301f760669bf6daf5ec2442368c44331ee50a54566968e06ca8），但重建 ELF 因调试信息/符号/属性段不同而不与原 ELF 逐字节一致（重建 dd7e48a291e800024faab12bd1a059fdae3b23ad535177ff9697ccce87ee34fc vs 原 4b611f98e510835819578f6a265d36dd15c2721719688b8d5ca6e6decd2993db）。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `hlvx-pma-xperm-riscv64-xs.elf`：origin=`source/hlvx-pma-xperm-upload-review.zip:hlvx-pma-xperm-upload-review/hlvx-pma-xperm-upload-review/binaries/hlvx-pma-xperm-riscv64-xs.{bin,elf}`
- 运行产物、EMU、参考模型与日志来自原 xs-repro 运行记录；EMU/参考模型已复制或移动到包内 `artifacts/`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
