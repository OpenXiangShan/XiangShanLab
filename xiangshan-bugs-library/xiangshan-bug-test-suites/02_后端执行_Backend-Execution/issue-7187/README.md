# #7187 vsetvl with rd != x0: the difftest commit record has no register write (wen 0), although rd is written — 交付说明

## 结论

- 审计结论：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`issue_validity=valid`，`semantic_verdict=matches_issue`，`deterministic_verdict=reproduced`，`evidence=difftest_commit_trace`。
- 复现环境：XiangShan commit `ab00d4358062c21b334d02e8df73a0a0c8ddd766`、Config `MinimalConfig`、NUM_CORES `1`；包内 trace-enabled EMU `artifacts/emulator/emu-ab00d4358062c21b334d02e8df73a0a0c8ddd766-MinimalConfig`（SHA256 `5fefa2956f9f06f25efa2f8656c5490ebeaaece0ccdd10172f88ea2508ae8120`）为精确 `matched`。
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`；commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5` 来自 ready-to-run 子模块 commit message，但二进制无法独立核验，记录 `commit_verified=false`。
- 复现签名：运行 59 条指令、1524 cycles，`HIT GOOD TRAP`（PC `0x800000aa`），`diffs=[]`；3 条 `vsetvl x9, ...` 提交记录为 `wen 0 dst 00`，紧随读回 `addi x20,x9,0` 提交 `data 4/4/0`；对照 `vsetvli` 为 `wen 1 dst 09 data 4`。`run/runs/vset_rd-nemu/emu.log` 的关键 8 行与 `case/attachments/issue-7187/source/program-02.txt` 逐字节一致。
- 根因：`ab00d4358` 的 `DecodeUnitComp.scala:340-353` 将 `vsetvl` 拆成 uop0（写 vl，`rfWen=false`、`ldest=Vl_IDX`）与 uop1（写 rd，`rfWen=true`、`ldest=dest`）；ROB 仅锁存 firstUop 字段（`RobBundles.scala:149,159-160`、`Rob.scala:195,202`），提交级 `Rob.scala:1558-1570` 用其生成 `DiffInstrCommit`，使 `rfwen=0/wdest=0` 泄漏到提交记录。官方修复 commit `609d04c7162de02e2d9044e4db215bcd44cc8a51`（#7189）在 ROB 追踪并覆盖 vsetvl uop1 目的。
- `report/run_report.md` 为完整复现报告；`report/repro_lesson.md` 为复现经验；详细字段见 `run/result.json`。

## 目录结构

```text
issue-7187/
├── README.md
├── case/
│   ├── issue.json
│   ├── attachments/issue-7187/{metadata.json,description.md,source/program-01.S,source/program-02.txt}
│   └── programs/
│       ├── programs.json
│       ├── bin/vset_rd.bin
│       ├── elf/vset_rd.elf
│       ├── disasm/vset_rd.disasm
│       └── src/{vset_rd.s,build.sh}
├── artifacts/
│   ├── emulator/{emu-ab00d4358062c21b334d02e8df73a0a0c8ddd766-MinimalConfig,build.log,local_index.json}
│   └── references/ready-nemu.so
├── run/
│   ├── version.json
│   ├── result.json
│   ├── runs/vset_rd-nemu/{command.json,environment.json,emu.log,result.json}
│   └── wave/
│       ├── wave_manifest.json
│       ├── vset_rd_window.vcd
│       └── text/vset_rd_events.txt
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
artifacts/emulator/emu-ab00d4358062c21b334d02e8df73a0a0c8ddd766-MinimalConfig \
  -i case/programs/bin/vset_rd.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 60000 \
  --dump-commit-trace -s 1
```

预期退出码 0，无 difftest 差异，最终输出 `HIT GOOD TRAP`（PC `0x800000aa`、59 条指令、1524 cycles），并出现以下关键提交行：

```text
[16] commit pc 0000000080000042 inst 811174d7 wen 0 dst 00 data 5555aaaa5555b000 idx 010
[17] commit pc 0000000080000046 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 011
[21] commit pc 0000000080000062 inst 0d0174d7 wen 1 dst 09 data 0000000000000004 idx 015
[27] commit pc 0000000080000082 inst 811074d7 wen 0 dst 00 data 0005555aaaa5555b idx 01b
[32] commit pc 00000000800000a2 inst 812174d7 wen 0 dst 00 data 0005555aaaa5555b idx 020
```

需要复现完整波形时追加 `--dump-wave-full --wave-path=run/wave_full/vset_rd-nemu.vcd`，并在分析后清理。issue 原始命令中的 `-b 0 -e 60000` 窗口参数已按全波形策略省略。

## 证据与判定

- 输入：`case/attachments/issue-7187/metadata.json`、`description.md`、`source/program-01.S`、`source/program-02.txt`；`has_comments=false`，未抓取或伪造评论。
- 程序：`case/programs/src/vset_rd.s` 与 `program-01.S` 逐字节一致；四件套 BIN/ELF/disasm/src 的 SHA256 均记录在 `case/programs/programs.json` 与 `run/result.json:programs`；`case/programs/src/build.sh` 隔离重建逐字节一致。
- 构建与匹配：`artifacts/emulator/build.log` 记录 `config MinimalConfig`、`--num-cores 1`、`[CommitIDModule] SHA=ab00d43580 dirty=0`、`build_exit=0`；EMU 内嵌 marker 与 `run/version.json` 证明确切匹配。
- 运行：`run/runs/vset_rd-nemu/emu.log`、`result.json`、`command.json`、`environment.json` 记录完整命令、日志与指标；`run/result.json` 记录 AI 语义复核与最终判定。
- 根因与修复：`report/run_report.md` 给出 RTL 源码行号及官方修复 commit `609d04c7162de02e2d9044e4db215bcd44cc8a51` 核对。
- 判定：`reproduced=true`、`is_rtl_bug=true`（程序在 RTL EMU 上实际触发运行时提交记录缺陷）、`deliver=true`。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本缺陷是 `DiffInstrCommit` 提交记录元数据遗漏，vsetvl 的架构寄存器写回与向量 CSR 状态均正确且 difftest 无差异；判定不依赖规范性 RISC-V 规则的版本或章节核验，未调用 `/xs-riscv-manual`，未生成空的规范记录文件。

## 波形分析

- 完整波形：运行期在 `run/wave_full/vset_rd-nemu.vcd` 采集，286,596,907 bytes、SHA256 `c8a505b117454b81fa7d2adf223dbbce3c0650bfc9546c19500f6169a0f85400`、`complete=true`；分析报告完成后按策略清理，仅保留元数据，不随本包交付。
- 关键窗口：`run/wave/vset_rd_window.vcd`（cycles `1335..1579`，44,685 bytes，SHA256 `11691de9f608e984c431019de6d5dda65271b2b476721f420f7afcb658da3d68`，81 个信号），事件文本 `run/wave/text/vset_rd_events.txt`；清单见 `run/wave/wave_manifest.json`。
- 分析工具与结论：wavekit 0.8.3，按 `TOP.clock` 上升沿采样；`report/wave_analysis_report.md` 与 `report/wave_analysis.json` 记录 `status=pass`、`bug_consistency=consistent`（置信度 `high`）。C1/C2/C3/C4/C6 通过；C5（无 trap）、C7（无 UART/RESULT 自检）为 `unknown`。
- 关键波形证据：cycle 1492 目标 vsetvl `0x80000042` lane0 为 `valid=1 rfwen=0 wdest=0x00 wpdest=0x01`，ROB `isVset=1 rfWen=0 ldest=0 pdest=1 vd=9`；cycle 1505 读回 `0x80000046` 为 `rfwen=1 wdest=0x14(20)`；cycle 1514 对照 vsetvli `0x80000062` lane1 为 `rfwen=1 wdest=0x09 wpdest=0x1d`，lane2 读回共享物理目的 p29；cycle 1576 ebreak 正常结束。

## 已知限制与未验证项

- NEMU 参考库 `artifacts/references/ready-nemu.so` 为用户提供，commit `75ef4aed...` 仅由 ready-to-run 子模块 commit message 提供线索，`commit_verified=false`，存在来源不可独立验证的限制。
- issue 未显式给出 NUM_CORES，按 `MinimalConfig`/1-core 的 verified EMU 索引行、`build.log --num-cores 1` 与单 Core 0 运行日志采用 1 core。
- 原始附件只含汇编源 `program-01.S` 与 trace 快照 `program-02.txt`，BIN/ELF/disasm 由 `.s` 构建（`kind=built`、`elf_kind=built_from_issue_source`），重建逐字节一致。
- 本地 GCC 16.1.0 将读回 addi 压缩为 `c.mv`，RTL trace 展开为 `00048a13`；4 个关键 `vset*` 地址与指令字一致，但 `li` 常量展开导致指令总数与 issue 快照不同。
- 未做修复版 EMU 对照运行；根因依据 RTL 源码与官方修复 commit 核对。
- 波形 C5/C7 因程序无 trap 与无自检输出保持 `unknown`；未直接探测译码/重命名内部 uop 通道，uop 机制由 RTL 源码核对。
- 未进行 RISC-V 规范分析；完整波形已按策略清理，仅保留元数据（路径、字节数、SHA256、complete、purged）。
- 隔离复跑结果以 `validation/reproduce.json` 为准。

## 文件来源

- Issue 输入：`case/attachments/issue-7187/`，来自只读 issue 输入目录，未修改；`metadata.json` 标明 `has_comments=false`，无评论文件。
- 程序：`case/programs/` 由 issue 附件 `source/program-01.S` 复制/构建；BIN、ELF、disasm、src 四件套及构建脚本哈希见 `case/programs/programs.json`。
- 共享构建产物：`artifacts/emulator/` 复制自只读 verified 索引（commit `ab00d43580` / `MinimalConfig` / 1 core / trace=vcd）；`artifacts/references/ready-nemu.so` 为用户提供的参考库副本；均未修改共享目录。
- 运行与分析：`run/`、`report/` 由本包运行与 wavekit 分析生成；`environment/`、`validation/`、`manifest.json`、`SHA256SUMS` 由打包与收尾脚本生成。
