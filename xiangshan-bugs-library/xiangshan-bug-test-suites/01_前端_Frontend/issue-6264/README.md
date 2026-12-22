# #6264 Sequential fetch fall-through across Sv39 canonical boundary does not raise instruction page fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`；CONFIG：`DefaultConfig`（issue 未显式指定，按 kmh2 默认配置推断）；NUM_CORES：`1`
- 参考模型：`nemu`（ready-to-run 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`）；EMU：`artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`（SHA256 `440c23b59a7057a29f1bb98c98ce29f29d73aabbaa4c267e8d0d88011e4d1b18`）
- 结论摘要：在匹配 RTL 7be121c71f 的 DefaultConfig 1-core EMU 上，顺序取指从 `0x0000003FFFFFFFFFFF` 落入非 canonical 地址 `0x0000004000000000` 时不触发 instruction page fault，而是经 root[256] 别名 PTE 执行 PA `0x81200000` 的代码并写入 `flag=0xfa`；difftest 报告 `mcause right=0xc/wrong=0x0`、`mepc/mtval right=0x4000000000/wrong=0x800001cc/0x0`，无 diff 自检打印 `BUG REPRODUCED`。符合 RISC-V 规范 §12.4.1，属于真实 RTL 缺陷。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据
- `artifacts/references/`：包内 NEMU 参考模型库
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、派生关键窗口 `run/wave/`（完整波形分析后清理并在元数据中保留路径/字节数/SHA256/purged 信息）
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

## 快速复跑

```bash
# bug-canonical-fetch-fallthrough-riscv64-xs.bin (nemu, outcome=diff_mismatch)
artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c \
  -i case/programs/bin/bug-canonical-fetch-fallthrough-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=8386560MB -I 100000 -C 30000

# bug-canonical-fetch-fallthrough-riscv64-xs.bin (selfcheck, outcome=bad_trap)
artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c \
  -i case/programs/bin/bug-canonical-fetch-fallthrough-riscv64-xs.bin \
  --no-diff --ram-size=8386560MB -I 100000 -C 50000
```

- 历史运行结果：difftest `diff_mismatch`（instrCnt=6836, cycleCnt=23464, ABORT at `0x80000ff4`）；selfcheck `bad_trap`（instrCnt=13073, cycleCnt=44838, HIT BAD TRAP at `0x800004e4`）
- 周期/指令边界：difftest `-I=100000, -C=30000`；selfcheck `-I=100000, -C=50000`
- 快速复跑命令不生成完整波形；完整波形历史记录（difftest 约 4.6 GiB、selfcheck 约 8.7 GiB）与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu/emu.log`（`model=nemu`, `outcome=diff_mismatch`）
- 运行日志：`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck/emu.log`（`model=selfcheck`, `outcome=bad_trap`）
- 原始日志：`case/original_logs/diff.log`、`case/original_logs/kmhv2.log`、`case/original_logs/nemu.log`
- EMU 证据：`artifacts/emulator/build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）与日志内嵌 marker `Core  0's Commit SHA is: 7be121c71f, dirty: 0`
- 判定依据：`run/result.json` 的 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deterministic_evidence=diff_mismatch`，以及 `report/run_report.md` 的 AI 语义复核与 RTL 分析。

## RISC-V 规范分析
已进行规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Privileged Architecture v20260120：§12.4.1（手册第 136 页 / PDF 第 143 页）规定 Sv39 取指地址 `bit[63:39]` 必须全部等于 `bit[38]`，否则必须发生 page-fault 异常；§3.1.15 Table 16 定义 exception code 12 为 Instruction page fault；§3.1.14/§3.1.16 定义 trap 时的 `mepc` 与 `mtval`（`mtval` 非零值属平台实现选择，本平台期望 `0x4000000000`）。RTL 未在 `0x4000000000` 触发 page fault，构成规范违背。

## 波形分析
使用 wavekit 0.8.3 对两次重跑的完整波形执行分析，生成 `run/wave/` 下的两份派生关键窗口与事件文本、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
完整波形分析/报告完成后已自动清理，并在 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中保留路径、字节数、SHA256、complete 与 `purged`/`purged_at`/`purge_reason` 元数据，不随交付包发布；交付包包含 `run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu_window.vcd`（cycles 23359..23518）、`run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck_window.vcd`（cycles 23359..23922）及对应 `run/wave/text/*_events.txt`。
波形一致性判定：`consistent`（置信度 `high`）。两次 run 均在 ROB commit 观察到目标 PC `0x4000000000`；difftest run 直接给出 `mcause right=0xc/wrong=0x0`，自检 run 的 UART 输出 `alias flag=0xfa` 与 `BUG REPRODUCED`。自检 run 在目标 PC 之后执行别名 stub 的 `ecall` 返回 M-mode，cycle 23547 的 `mcause=0x9` 属于程序主动控制流，自动脚本的 R2.C5/R2.C6 `fail` 误判已人工复核改为 `unknown`，不构成矛盾。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 由 `finalize_repro.py` 执行并写入隔离目录复跑结果。
- issue 未显式指定 CONFIG；本次按 kmh2 默认配置使用同 commit DefaultConfig 1-core verified EMU，MinimalConfig 未单独运行。
- 原始附件为 raw RV64 image（7060 字节，非 ELF）；`case/programs/src/bug-canonical-fetch-fallthrough-riscv64-xs.s` 由实际 BIN 反汇编编码重建，已通过 `build.sh` 逐字节回编译验证；现有 `case/programs/elf/bug-canonical-fetch-fallthrough-riscv64-xs.elf` 由重建 `.s` 与 `build.sh` 确定性生成（SHA256 `651a2609dccc2333dbf40d45c7baa920eae4a2b44cad90624b84dc14f2a2358b`），不声称与原缺失 ELF 一致；原始 `source/main.c` 与 `source/Makefile` 保留在 `case/programs/src/original/`，原 Makefile 依赖 `AM_HOME/Makefile.app` 环境未直接重跑。
- NEMU 参考库来自 RTL 7be121c71f 的 `ready-to-run` 子模块 `e79a6313ecb0`；库 SHA256 已校验，但 NEMU 二进制自身 commit 无法从独立 NEMU 仓库对象验证。
- 完整波形约 14.2 GiB（difftest 4.6 GiB + selfcheck 8.7 GiB），在波形分析完成后自动清理并保留元数据；交付包仅包含派生关键窗口。
- `metadata.json` 标明 `has_comments=false`；issue 输入目录无评论文件，未抓取 GitHub 评论。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6264/`（`metadata.json`、`description.md`、`program-01..06.txt`、原始 ZIP）、`case/attachments/xs-fetch-fallthrough-noncanonical/`、`case/original_logs/`。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留重建汇编、链接脚本、构建脚本与原始 C 源码/Makefile。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生。
- RTL 证据：XiangShan `7be121c71ff0534982ee0521e0b7fe8f2605a67c` 的 `src/main/scala/xiangshan/cache/mmu/TLB.scala`、`src/main/scala/xiangshan/frontend/IFU.scala`、`src/main/scala/xiangshan/frontend/icache/IPrefetch.scala`、`src/main/scala/xiangshan/frontend/NewFtq.scala`、`src/main/scala/xiangshan/Bundle.scala`；上游修复 `104ef2eb1952d7ae7cfa1d79a12748c84024d6f4`、`6a5925fb3d9938f093765867f05f8c3da8ce64a6`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
