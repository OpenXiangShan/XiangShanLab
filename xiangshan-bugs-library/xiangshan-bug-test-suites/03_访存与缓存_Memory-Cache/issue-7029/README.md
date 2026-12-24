# #7029 VirtualLoadQueue: a late NC load writeback marks a reused slot as committed — 交付说明

## 结论

- 审计结论：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`issue_validity=valid`，`semantic_verdict=matches_issue`，`deterministic_verdict=reproduced`，`evidence=perf_counter_contrast_with_control`。
- 复现环境：XiangShan commit `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`、Config `KunminghuV2Config`、NUM_CORES `1`；包内 trace-enabled EMU `artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config`（SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`）为精确 `matched`。
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`（SHA256 `f0c3361bb8f3e186ad55567918a7e8b93c28341366e02ba354229e825cfb8d0f`）；ready-to-run 子模块 commit message 记录 NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`，但二进制无法独立核验，记录 `commit_verified=false`。
- 复现签名：单核 `repro-fill71.bin` 运行 16,505 条指令、26,857 cycles，`HIT GOOD TRAP`（PC `0x80000338`），`diffs=[]`，`[PERF] loadQueueRAR: ld_ld_violation, 0`；对照 `control-fill70.bin` 运行 16,405 条指令、30,526 cycles，`HIT GOOD TRAP`（PC `0x80000334`），`diffs=[]`，`ld_ld_violation, 171`。两程序均打印 `i 0000000000000064`，与 issue 表格一致。
- 根因：`9c53db086a` 中 `LoadQueueUncache.scala:364` 将无数据 NC pass 入队、`LoadUnit.scala:1617` 仍置 `updateAddrValid`；`VirtualLoadQueue.scala:251-258` 写回仅按旧 `lqIdx.value` 非幂等置 `committed`，未校验槽位复用；`LoadQueueUncache.scala:205-209` 在数据返回时携带旧 `lqIdx` 再次回写，提前置位复用槽位 B 的 `committed`，`VirtualLoadQueue.scala:138,155` 使 `ldWbPtr/deqPtr` 越过 B，`LoadQueueRAR.scala:142,200-205` 释放或漏收较年轻同址 C，导致 ld-ld 冲突回滚缺失（双核场景下可出现读读一致性违背）。
- `report/run_report.md` 为完整复现报告；`report/repro_lesson.md` 为复现经验；详细字段见 `run/result.json`。

## 目录结构

```text
issue-7029/
├── README.md
├── case/
│   ├── issue.json
│   ├── attachments/issue-7029/{metadata.json,description.md,attachment/vlq-nc-stale-commit/...}
│   └── programs/
│       ├── programs.json
│       ├── bin/{repro-fill71,control-fill70,repro-2core-fill71,control-2core-fill70}.bin
│       ├── elf/{repro-fill71,control-fill70,repro-2core-fill71,control-2core-fill70}.elf
│       ├── disasm/{repro-fill71,control-fill70,repro-2core-fill71,control-2core-fill70}.disasm
│       └── src/{repro-fill71,control-fill70,repro-2core-fill71,control-2core-fill70}.s + build.sh + link.ld
├── artifacts/
│   ├── emulator/{emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config,build.log,local_index.json}
│   └── references/ready-nemu.so
├── run/
│   ├── version.json
│   ├── result.json
│   ├── runs/{repro-fill71-nemu,control-fill70-nemu}/{command.json,environment.json,emu.log,result.json}
│   └── wave/
│       ├── wave_manifest.json
│       ├── repro-fill71-nemu_window.vcd
│       └── control-fill70-nemu_window.vcd
├── report/
│   ├── run_report.md
│   ├── repro_lesson.md
│   ├── wave_analysis.json
│   └── wave_analysis_report.md
├── environment/{versions.json,dependencies.json}
├── validation/{portability.json,reproduce.json,integrity.json}
├── manifest.json
└── SHA256SUMS
```

- `run/wave_full/**` 为分析期完整波形，按策略在报告完成后清理，仅保留路径、字节数、SHA256、complete、purged 元数据；不进入本交付包、`manifest.json` 或 `SHA256SUMS`。

## 快速校验

在交付包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 "${XSREPRO_SKILL_DIR:-$HOME/.claude/skills/xs-repro}/scripts/build_delivery_package.py" --check .
```

预期 `sha256sum` 全部 `OK`，包校验输出 `result: PASS`、`errors: 0`。`validation/integrity.json` 记录生成时完整性校验结果；`validation/reproduce.json` 记录隔离 `/dev/shm` 复跑验证；`report/run_report.md` 与 `run/result.json` 记录运行证据与判定。

## 快速复跑

在包根目录执行（相对路径，无需修改环境变量）：

```bash
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config \
  -i case/programs/bin/repro-fill71.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 400000
```

预期退出码 0，无 difftest 差异，输出 `i 0000000000000064`，最终 `HIT GOOD TRAP at pc = 0x80000338`（16,505 条指令、26,857 cycles），PERF 计数为 `loadQueueRAR: ld_ld_violation, 0`。

对照复跑：

```bash
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config \
  -i case/programs/bin/control-fill70.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 400000
```

预期退出码 0，无 difftest 差异，输出 `i 0000000000000064`，最终 `HIT GOOD TRAP at pc = 0x80000334`（16,405 条指令、30,526 cycles），PERF 计数为 `loadQueueRAR: ld_ld_violation, 171`。

需要复现完整波形时追加 `--dump-wave-full --wave-path=run/wave_full/<run>.vcd`，并在分析后清理；不得用 `-b/-e` 缩短波形窗口。

## 证据与判定

- 输入：`case/attachments/issue-7029/metadata.json`、`description.md` 与附件 `attachment/vlq-nc-stale-commit`；`has_comments=false`，未抓取或伪造评论。
- 程序：四个程序四件套 BIN/ELF/disasm/src 的 SHA256 均记录在 `case/programs/programs.json` 与 `run/result.json:programs`；附件仅提供 raw BIN、共享 `.S` 与 `build.sh`，包内 ELF/disasm 由验证过的 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致。
- 构建与匹配：`artifacts/emulator/build.log` 记录 `--config KunminghuV2Config`、`--num-cores 1`、`--enable-difftest`、`[CommitIDModule] SHA=9c53db086a dirty=0`、`build_status=done`；EMU 运行内嵌 marker 与 `run/version.json` 证明确切匹配。
- 运行：`run/runs/repro-fill71-nemu/emu.log` 与 `run/runs/control-fill70-nemu/emu.log` 的 L3、L5958、L27924、L27929、L27930 记录 UART、RAR 计数、commit marker、good trap、指令/周期数；`result.json`、`command.json`、`environment.json` 记录完整命令与指标。
- 判定：`reproduced=true`、`is_rtl_bug=true`（单核程序在 RTL EMU 上实际触发运行时 RTL 缺陷，表现为 `ld_ld_violation` 从 171 降为 0）、`deliver=true`；issue 未提供修复 commit/PR（`fix_commit=null`），本次未做修复版对照。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 的判定依据是 issue 预期的 RAR PERF 计数器对照、运行时 RTL 波形证据与 RTL commit `9c53db086a` 源码机制，不依赖规范性 RISC-V 规则的版本、章节或印刷页核验；未调用 `/xs-riscv-manual`，未生成空的规范记录文件。

## 波形分析

- 完整波形：运行期在 `run/wave_full/repro-fill71-nemu.vcd`（6,044,807,560 bytes，SHA256 `4cb01431f994620615e8b418762fe511cba192619c61ae669d296646f9d3aa2d`，`complete=true`）与 `run/wave_full/control-fill70-nemu.vcd`（6,888,879,550 bytes，SHA256 `892370084db9559f94d620eb87dd4d91af89f1bf71d439a8ffaf6777637b2338`，`complete=true`）采集；分析报告完成后按策略清理，仅保留元数据，不随本包交付。
- 关键窗口：`run/wave/repro-fill71-nemu_window.vcd`（201,692 bytes，SHA256 `69e205779adc04893fcba2c57a9d00ee00e0643d892eea1ad064051037bfee84`）与 `run/wave/control-fill70-nemu_window.vcd`（234,659 bytes，SHA256 `8eaff56fbae0d399081fec3a49e889ddb3daea4ad0221a52001706a8ffb0928f`），cycles `6545..9545`；清单见 `run/wave/wave_manifest.json`。
- 分析工具与结论：wavekit 0.8.3，按 `TOP.clock` 上升沿采样；`report/wave_analysis_report.md` 与 `report/wave_analysis.json` 记录 `status=pass`、`bug_consistency=consistent`（置信度 `high`）。C1/C2/C3/C4/C6 通过；C5（无 trap CSR 更新）、C7（无自检 RESULT 行）为 `unknown`。
- 关键波形证据：repro 中 A（`0x800001c8`）首趟 cycle 6632 `ldin2 lqIdx=3` 置 `committed[3]`，cycle 6684 迟到回写 `ldin2 lqIdx=3` 再次置位复用槽位 3（cycle 6685），VLQ `ldWbPtr/deqPtr` cycle 6687 由 3 跳到 5，早于 B 自身 cycle 6690 `ldin0 lqIdx=3`；全周期 RAR 计数无有效脉冲，与 PERF 0 一致。对照组 B 使用 `lqIdx=2`，C 已占用并提交槽位 3，迟到回写只重写 C；B cycle 6690 写回、cycle 6693 指针由 2 推进到 4；全周期 RAR 计数 171 个有效脉冲（首脉冲 cycle 6913..6914，末脉冲 cycle 29137..29138），与 PERF 171 一致。

## 已知限制与未验证项

- 双核程序 `repro-2core-fill71.bin` 与 `control-2core-fill70.bin` 已提供完整四件套，但本次未运行：双核环境为 `f7e05ec27c`、`NUM_CORES=2`、无 difftest，每次完整 VCD 波形预计约 111 GB，超过当前 NFS 可用空间（约 79–84 GB），未使用 `/dev/shm` 绕过；双核 read-read coherence 现象未实测。
- NEMU 参考库 `artifacts/references/ready-nemu.so` 为用户提供，commit `de1cb67b...` 来自 ready-to-run 子模块 commit message，二进制无可独立读取 commit 字符串，`commit_verified=false`。
- 原始附件仅提供 raw BIN、共享 `.S` 与 `build.sh`，包内四个 ELF/disasm 由 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致，不声称与不存在的原始 ELF 逐字节一致。
- 单核程序仅在 RAR PERF 计数器上暴露缺陷，架构寄存器输出与 difftest 无差异；单核未直接观测到架构读读一致性错误，架构影响依据 issue 描述、双核场景说明与 RTL 源码分析。
- 未做修复版 EMU 对照；issue 无修复 commit/PR。
- 波形 C5/C7 因程序以自定义 EXIT 指令结束、无 trap CSR 更新且无自检 RESULT 行保持 `unknown`；未直接探测 LoadUnit 内部所有流水级信号，NC 回写与 `ldin` 的对应关系由端口信号与 RTL 源码交叉核对。
- 未进行 RISC-V 规范分析；完整波形已按策略清理，仅保留元数据（路径、字节数、SHA256、complete、purged）。
- 隔离 `/dev/shm` 复跑结果以 `validation/reproduce.json` 为准。

## 文件来源

- Issue 输入：`case/attachments/issue-7029/`，来自只读 issue 输入目录，未修改；`metadata.json` 标明 `has_comments=false`，无评论文件。
- 程序：`case/programs/` 由附件 `vlq-nc-stale-commit` 的 raw BIN 与共享汇编源复制/构建；四件套及构建脚本哈希见 `case/programs/programs.json`。
- 共享构建产物：`artifacts/emulator/` 复制自只读 legacy-build/verified 索引（commit `9c53db086a` / `KunminghuV2Config` / 1 core / difftest=1 / trace=vcd）；`artifacts/references/ready-nemu.so` 为用户提供参考库副本；均未修改共享目录。
- 运行与分析：`run/`、`report/` 由本包运行与 wavekit 分析生成；`environment/`、`validation/`、`manifest.json`、`SHA256SUMS` 由打包与收尾脚本生成。
