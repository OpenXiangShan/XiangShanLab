# #5792 NewLoadUnit matchInvalid/vp_match_fail replay cause retention — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；原始自检 outcome `good_trap`（`selfcheck`，`matches_expected=true`）
- RTL commit：`89261767d3f8d6d358c9b9411d833f0e09607496`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（issue 未指定 Spike/NEMU；构造程序以 UART `RESULT: PASS` 与 trap CSR 自检，运行 `--no-diff`）
- EMU：`artifacts/emulator/emu-89261767d3f8d6d358c9b9411d833f0e09607496`（从共享只读 `artifacts/legacy-build` 精确匹配复用并原样复制，静态 trace-enabled ELF，SHA256 `fc35b831c55bb3efbe5dbcf846c2d148bee170a31a8342a664b38942b408e23f`，内嵌标记 `Core  0's Commit SHA is: 89261767d3, dirty: 0`，status `matched`）
- 核心问题：kmhv3 NewLoadUnit 在 s3 阶段 `matchInvalid/vp_match_fail` 回滚生效的同一周期仍置 `lqWriteValid`，未清除 `lqWriteCause` 就将优先级编码后的非零 replay cause 写入 LSQ/LRQ 并在同周期建立 replay 入队，使回滚 redirect 与 replay 两条终态路径并存并依赖后续 flush 掩盖，违背单终态契约。
- 规范判定：未进行（issue 明确 not a RISC-V ISA question，未调用 `/xs-riscv-manual`，不生成 `report/spec_analysis.*`）
- 波形一致性：`consistent`（high confidence，见 `report/wave_analysis_report.md`）

## 目录结构

- `case/`：issue 元数据、评论、附件（`case/attachments/test_MemBlock_replay.py` 等）、构造程序的四件套与可回编译源码（`case/programs/{bin,elf,disasm,src}/repro.*`）
- `artifacts/`：包内匹配 EMU、构建日志与来源记录（`artifacts/emulator/`）
- `run/`：运行记录、版本、结果与派生波形窗口（`run/runs/`、`run/wave/`、`run/result.json`、`run/version.json`）
- `report/`：复现报告、波形分析、复现经验
- `environment/`、`validation/`：版本与依赖、完整性与隔离复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 不包含 `run/wave_full/**` 完整波形（完整波形已清理，仅保留元数据）。

## 快速复跑

```bash
mkdir -p run/wave_full
timeout 120 artifacts/emulator/emu-89261767d3f8d6d358c9b9411d833f0e09607496 \
  -i case/programs/bin/repro.bin \
  --no-diff --ram-size=256MB \
  -I 10000 -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/repro-selfcheck-rerun.vcd
```

期望输出（退出码 0）：UART 行 `RESULT: PASS`，随后 `Core 0: HIT GOOD TRAP at pc = 0x80000340`，`Core-0 instrCnt = 208, cycleCnt = 9,612, IPC = 0.021640`。本地实测本次完整运行约 22 秒（`duration_seconds=22.046`，含 VCD 写出）；外层 120 秒超时仅作示例，慢机器可适当放宽。复跑会生成完整波形，验证后可按策略清理。

## 证据与判定

- 运行：`run/runs/repro-selfcheck/emu.log`（命令、环境与结果见同目录 `command.json`、`environment.json`、`result.json`）；`RESULT: PASS` 在日志 L8，commit 标记在 L5，GOOD TRAP/计数在 L34544–L34545
- 报告：`report/run_report.md`、`report/wave_analysis_report.md`
- RTL 根因：RTL commit `89261767d3f8d6d358c9b9411d833f0e09607496` 的 NewLoadUnit s3 `rollbackValid`/`lqWriteValid`/`lqWriteCause` 逻辑与 `LoadQueueReplay` cause 枚举；修复分支 `origin/fix-matchinvalid-replay` 提交 `0fc006cf395ca722eaf1012c1cb9a92a91dd7dc9` 仅作修复线索（未用于运行）
- 语义复核：`run/result.json:ai_triage.verdict=matches_issue`（confidence 0.96），`is_rtl_bug=true`，`reproduced=true`

## RISC-V 规范分析

未进行。issue 描述明确该缺陷属于内部流水线 replay/rollback 契约问题而非 RISC-V ISA 问题，因此未调用 `/xs-riscv-manual`，本包不包含 `report/spec_analysis_report.md` 或 `report/spec_analysis.json`；复现程序按 issue 描述正常完成，触发证据来自 RTL 源码与完整波形。

## 波形分析

完整波形生成于 `run/wave_full/repro-selfcheck.vcd`（bytes `1729793560`，SHA256 `43d948f61c2db5a121199d3d91aafe744f43a7c03ad688c71c18b955964441c4`，`complete=true`，`truncated=false`），使用 wavekit 0.8.3 按 `TOP.clock` posedge 分析后已按策略清理，并在 `run/result.json`、`run/runs/repro-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留完整元数据，不进入 `deliver/`、`manifest.json`、`SHA256SUMS`。交付关键窗口为 `run/wave/repro_window.vcd`（cycles 8880..8980，bytes 38353，SHA256 `56e02c13759d72af4d12a9bf167d24afd7da485d5891e01d4bed59b27617773b`，105 个选定信号的派生窗口，非二进制截断）与事件文本 `run/wave/text/repro_events.txt`。波形与日志/issue 一致性：`bug_consistency.verdict=consistent`（confidence `high`）；深层探针确认 cycle 8895 `StoreQueue.forwardModule` 返回 `matchInvalid` 且 `s2PaddrMatchVec=1/s2CanForward=1/s2DataInValid=1/s2SafeForward=1`，cycle 8896 `LoadUnit_0.s3` 同周期 `matchInvalid=1`、`rollbackValid_probe=1`、`lqWriteValid=1`、`lqWriteCause_6=1`（C_DM）、`lqWriteCause_8=1`（C_BC）、`lqWriteCauseOH_enc=0x40`、`io_lqWrite_bits_rep_info_cause_6=1`、`robIdx=68`、`vaddr=0x40400000`、`paddr=0x88000000`，且同周期 `loadQueueReplay.io_enq_0_valid=1`、`needEnqueue_0=1`、`enqIndex=3`、`io_enq_0_bits_rep_info_cause_6=1`；rollback redirect 晚 3 周期于 cycle 8899 到达；cycle 8892 正常 replay 与 cycle 8956 仅 matchInvalid（cause=0）对照支持该触发机制。

## 已知限制与未验证项

- issue 输入提供 `case/attachments/test_MemBlock_replay.py`（作者用于说明 `sq_datainvalid_matchinvalid_nuke` 场景的 Python DUT 测试代码），但没有可直接运行的 RISC-V `.bin/.elf`；`case/programs/{bin,elf,disasm}` 均由构造的 `case/programs/src/repro.s` 在隔离临时目录重建两次并与保留产物逐字节一致，无原始 ELF/BIN 可比对，四件套同 stem 完整。
- 本缺陷为内部流水线契约/断言类：程序按 issue 描述以 `RESULT: PASS`、GOOD TRAP 正常完成，后续 redirect flush 掩盖架构结果；触发证据来自精确匹配 EMU 的完整波形与分析窗口。
- issue 未声明 CONFIG/NUM_CORES；本包按 `inferred_default` 使用 `DefaultConfig`、`NUM_CORES=1`，与共享只读 `artifacts/legacy-build` 中精确匹配的 trace-enabled EMU 一致；未修改共享 EMU 索引或构建目录，也未触发新构建。
- 构造程序使用 Sv39 别名虚拟页（VA `0x40000000` 与 `0x40400000` 均映射 PA `0x88000000`）在 StoreQueue 转发掩码不匹配时触发 `matchInvalid` 与冷未命中 replay cause 同周期，复现的是 issue 同一 `matchInvalid` + `lqWriteCause` 保留机制；issue 原 Python 场景中的 nuke/bank-conflict 细节未逐信号重放。
- 波形的 `uop_pc` 字段存在与反汇编不一致的异常取值，本包报告不引用 `uop_pc`；目标指令由反汇编地址 `0x8000029c`、`robIdx=68`、`vaddr/paddr` 与信号时序交叉确认。
- wavekit cycle 编号与日志 `cycleCnt` 存在约 54 周期偏移（日志 9612 对应波形终止约 9666），通过 UART `RESULT: PASS` 与 GOOD TRAP 终止事件对应。
- 未运行修复提交 `0fc006cf395ca722eaf1012c1cb9a92a91dd7dc9` 的对照程序；仅作为修复线索引用。
- 仅覆盖当前构造程序与 Sv39 S-mode 别名页路径，未覆盖 Sv48/Sv57、VS 模式或其他 `vp_match_fail` 组合。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（`issue-description.md`、`issue-metadata.json`、`test_MemBlock_replay.py`、`manifest.json`）
- 构造程序：`case/programs/src/repro.s`、`repro.ld`、`build.sh`；四件套 `case/programs/bin/repro.bin`、`elf/repro.elf`、`disasm/repro.disasm`、`src/repro.s`
- 构建与运行：`artifacts/emulator/`（EMU、`build.log`、`build_provenance.json`、`local_index.json`）、`run/version.json`、`run/runs/repro-selfcheck/`、`run/result.json`
- 分析报告：`report/run_report.md`、`report/wave_analysis.json`、`report/wave_analysis_report.md`、`report/repro_lesson.md`
- 衍生元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`、`run/wave/`
