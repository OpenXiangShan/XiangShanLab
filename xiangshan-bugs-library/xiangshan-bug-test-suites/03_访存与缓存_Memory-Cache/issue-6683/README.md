# #6683 PMA non-cacheable DRAM access is issued as a CHI Device transaction and aborts in the memory NCB — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（`--no-diff`，程序自检 + RTL assertion）；EMU：`artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config`（SHA256 `d5bb009a32bb1dfc29117135b1785f4d36f4fb9c217058809517d7b4a18a7381`）
- 结论摘要：在精确匹配 commit、包含 `WithCHI`（`EnableCHI=true`）的 1-core trace-enabled EMU 上运行原始附件 `uncache_pma.bin`，PMA 将 `0x80100000` 配置为 `c=0` 后，首个非缓存 store（`0x800000b0: sd t3,0(s0)`）被发往 memory NCB；波形 cycle 4475/4476 观测到 `Addr=0x80100000`、`Opcode=0x1c`（`WriteNoSnpPtl`）、`MemAttr=0x2`（Device）、`Size=3`（8B）及 `debug_IllegalMemAttr_Device=1`。模拟器最终以 `Core 0: ABORT at pc = 0x800000cc`、`instrCnt=50`、`cycleCnt=4,423` 与 `Assertion failed: illegal MemAttr asserted: Device` 结束，与 issue 报告一致。根因是 PMA `c=0` 经 StoreUnit/LoadUnit 与 MMIOBridge 被编码为 CHI Device，而 memory NCB 默认 `acceptMemAttrDevice=false`。

## 目录结构
- `case/`：原始 issue、附件、程序文件（bin/elf/disasm）与可回编译源码
- `artifacts/emulator/`：包内匹配的 `KunminghuV2Config` EMU 二进制、`build.log` 与 `local_index.json`；自检场景无需 `artifacts/references/`
- `run/`：`result.json`、`version.json`、运行日志 `run/runs/uncache_pma-selfcheck/`、派生关键窗口 `run/wave/`（完整波形在分析和报告完成后已按策略清理，仅保留路径、字节数、SHA256 与清理元数据，不随交付包发布）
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
artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config \
  -i case/programs/bin/uncache_pma.bin --no-diff --ram-size=256MB \
  -I 200000 -C 200000 -s 0
```
期望输出：`Core 0: ABORT at pc = 0x800000cc`、`Core-0 instrCnt = 50, cycleCnt = 4,423`、`Assertion failed: illegal MemAttr asserted: Device`（退出码 1）；超时/周期上限：`-I 200000 -C 200000`。正式复现运行（`run/runs/uncache_pma-selfcheck/`）由 `tools/run_emu.py` 执行并生成完整波形到 `run/wave_full/`；快速复跑命令不生成完整波形，完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/uncache_pma-selfcheck/emu.log`（L5 commit SHA；L10 ABORT PC；L11 instrCnt/cycleCnt；L14-L15 `illegal MemAttr asserted: Device`）
- EMU 证据：`artifacts/emulator/build.log`（`--config KunminghuV2Config`、`enableCHI: true`、`--num-cores 1`、`CommitIDModule SHA=42f87803d1`、`build_exit=0`）、`artifacts/emulator/local_index.json`
- 程序与重建：`case/programs/programs.json`、`case/programs/rebuild.log`；本地 GCC 13.3.0 重建 BIN 与原附件逐字节一致，ELF/disasm 为重建产物
- 判定依据：`run/result.json` 的 `verdict`/`reproduced`/`is_rtl_bug`/`deliver`/`deterministic_evidence`、运行日志、反汇编（`0x800000b0` 与 `0x800000cc`）以及波形分析结果

## RISC-V 规范分析
规范判定：`violation`（置信度 `high`）。依据 RISC-V Privileged Architecture v20260120 §3.6（印刷页 64 / PDF 71）、§3.6.1（65 / 72）与 §3.6.6（68 / 75、69 / 76）：cacheability 不应自行改变主存/I/O 分类，非缓存访问必须由存储器本身满足；PMA 失败应产生 access-fault 或 imprecise bus-error，而非内部断言中止。本 issue 仅把主存页 `0x80100000` 的 PMA 设为 `c=0`，实现却将其编码为 CHI Device 并在 memory NCB 触发断言，导致访问无法完成，构成规范违背。手册不规定平台特有 PMA CSR 与 CHI `MemAttr` 编码，上述结论针对架构可见结果与 PMA 分类语义。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形 `run/wave_full/uncache_pma-selfcheck.vcd`（873,289,271 bytes，SHA256 `c75f9ee06a1704dcecc631f80677187b73a6f4a08ecb1acb1f1d5d6c7491a424`）仅保存在 workplace 用于分析；分析和报告完成后已按策略清理，并保留路径/字节数/SHA256/`complete`/清理元数据，不随交付包发布。交付关键窗口见 `run/wave/uncache_pma_window.vcd`（11,234 bytes，SHA256 `095952811d8ca46635ed2311a4f626e70b054e06ab6b6ab06e98261469630ffa`，cycles `4440..4477`，57 个显式信号），事件文本见 `run/wave/text/uncache_pma_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定为 `consistent`（置信度 `high`）：cycle 4456 目标 PC `0x800000cc` 进入 ROB item 1 但 `commit_w=0`、`commitValid_0=0`，未退休；cycles 4458..4477 ROB head 停在 `0x800000b0` 的 `sd t3,0(s0)`；cycle 4475/4476 memory NCB/RXREQ 观测到 `Addr=0x80100000`、`Opcode=0x1c`（WriteNoSnpPtl）、`MemAttr=0x2`（Device）、`Size=3` 与 `debug_IllegalMemAttr_Device=1`，与日志断言完全一致。C5（trap CSR）与 C7（UART 自检行）因 assertion 场景不适用保留 `unknown`，不构成矛盾。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径复跑并通过；`uncache_pma-selfcheck` 耗时 `11.681s`，所有检查项 PASS。
- issue published Hunt Verilator EMU 的 SHA256（`9f402402f5f2e8d15d1ef730650c9437d02a712940f23409b4454b991bfb7c55`）本地不可得；共享 EMU 索引没有 42f87803 的 `KunminghuV2Config` EMU（只有 `DefaultConfig`，`EnableCHI=false` 无法进入 memory NCB 路径），因此本次在隔离 `/dev/shm` 构建同 commit、同 config、1-core 的 trace-enabled EMU（SHA256 `d5bb009a...`），源码 commit/config/core 完全匹配，二进制哈希与 published 不同。
- issue 与本次运行均使用 `--no-diff`，无 NEMU/Spike 参考模型库；裁决依赖原始程序的 `HIT GOOD TRAP` 自检与 RTL assertion。
- 原始附件仅提供预编译 raw BIN 与 `uncache_pma.S`/`link.ld`，未提供原始 ELF；包内 ELF/disasm 是本地 GCC 13.3.0 重建与反汇编产物，重建 BIN 与原附件逐字节一致（SHA256 `643c4ca2146c9b04fddf7c83aff1184e9bf5330bde94eca2d0af891ec34f8129`），详见 `case/programs/rebuild.log`。
- issue metadata `has_comments=false` 且输入目录无 comments 文件，未执行 GitHub 评论抓取。
- 未验证修复后行为、放宽 memory NCB 的 `acceptMemAttrDevice` 或调整 PMB/`memBackTypeMM` 编码的副作用，也未运行完整 RISC-V 合规测试；未对完整 ROB/StoreUnit/MMIOBridge 流水线逐级全信号打点，RTL 根因由波形 NCB/RXREQ 直接证据与源码行号交叉印证。
- 波形 C5/C7 保留 `unknown`：本次为 RTL 内部 assertion abort，不经过 trap/异常路径，也没有在 `HIT GOOD TRAP` 前产生自检 UART 输出。

## 文件来源
- 原始材料：`case/issue.json`、`case/description.md`、`case/metadata.json`、`case/attachments/issue-6683/`
- 程序与源码：`case/programs/programs.json` 索引 `uncache_pma.bin`；`case/programs/src/` 保留 `uncache_pma.S`、可回编译 `uncache_pma.s`、`link.ld` 与 `build.sh`；`case/programs/elf/`、`case/programs/disasm/`、`case/programs/bin/` 与 `case/programs/rebuild.log` 记录重建对比
- 运行产物与 EMU：来自本次 xs-repro 运行记录；匹配的 `KunminghuV2Config` EMU 二进制与构建证据已复制到 `artifacts/emulator/`（隔离构建，不修改共享 `artifacts/emu/` 或 `build/`）
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 打包与独立复跑脚本生成
