# #7233 AtomicsUnit cache error 漏置 atom_override_xtval 导致 mtval 错误 — 交付说明

## 结论

- `verdict`: `reproduced`
- `reproduced`: `true`
- `is_rtl_bug`: `true`
- `program_reproduced`: `true`
- `deliver`: `true`
- `semantic_verdict`: `matches_issue`
- 精确 RTL 提交：kunminghu-v2 `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`（issue 同时报告 v3 `04d38fe2acf604921bc3fe74b34e39a93a0115bc`），`DefaultConfig`，1 core
- 运行结果：`atom-cache-error-mtval.bin` × selfcheck → `bad_trap`（UART 输出 `0000000000000013`、`0000000020000000`，`HIT BAD TRAP at pc = 0x8000021c`）

核心缺陷：`AtomicsUnit` 在 `s_cache_resp_latch` 处理 DCache `tl_denied`/`tl_corrupt` 缓存错误时置位 `loadAccessFault`/`storeAccessFault`/`hardwareError`，但漏置 `atom_override_xtval := true.B`，使 `io.exceptionInfo.valid=0`；`MemBlock` 因此忽略 AtomicsUnit 的 AMO vaddr，改用 `lsq.io.exceptionAddr.vaddr` 的陈旧地址 `0x20000000` 写入 `mtval`，违反 RISC-V Privileged §3.1.16（hardware error 的 mtval 应为故障虚拟地址 `0x80010000`）。

## 目录结构

```text
issue-7233/
├── README.md
├── case/
│   ├── issue.json
│   ├── attachments/issue-7233/        # 原始 issue 描述、元数据与 8 个 Scala 单元测试附件
│   └── programs/
│       ├── programs.json              # 四件套路径与 SHA256、reconstructed ELF 说明
│       ├── bin/atom-cache-error-mtval.bin
│       ├── elf/atom-cache-error-mtval.elf
│       ├── disasm/atom-cache-error-mtval.disasm
│       └── src/atom-cache-error-mtval.s, link.ld, build.sh
├── artifacts/emulator/                # 精确匹配的 v2 EMU 及构建元数据（只读来源）
├── run/
│   ├── result.json                    # 判定、证据、程序、运行与波形摘要
│   ├── version.json                   # RTL/EMU 匹配与版本信息
│   ├── runs/atom-cache-error-mtval.bin-selfcheck/  # command/environment/emu.log/result
│   └── wave/                          # 关键窗口波形、事件文本、wave_manifest.json
├── report/
│   ├── run_report.md
│   ├── wave_analysis.json, wave_analysis_report.md
│   └── spec_analysis.json, spec_analysis_report.md
└── validation/                        # finalize 生成的完整性与校验记录
```

## 快速校验

```bash
python3 "$HOME/.claude/skills/xs-repro/scripts/finalize_repro.py" --check .
```

校验包完整性、路径可移植性、程序四件套、波形与规范报告字段；本包已通过严格校验。

## 快速复跑

在包根目录执行（EMU 为 trace-enabled，运行会生成完整 VCD）：

```bash
artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  -i case/programs/bin/atom-cache-error-mtval.bin \
  --no-diff --ram-size=256MB -I 100000 -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/atom-cache-error-mtval.bin-selfcheck.vcd
```

或使用项目运行器（自动采集波形并记录结果，完整命令记录见 `run/runs/atom-cache-error-mtval.bin-selfcheck/command.json`）：

```bash
python3 "$HOME/xs_workspace/TASK/XiangShan-bug-repro/tools/run_emu/run_emu.py" \
  --sha 7a1bbc60873e61307c0c8cbe7c7242392f9c07bb --config DefaultConfig --cores 1 \
  --program case/programs/bin/atom-cache-error-mtval.bin \
  --emu artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  --emu-sha256 f67e5409ab45a3aa9b007afa045a25ac70ac21df1209c8ddf0d4c989dbb75b32 \
  --instructions 100000 --cycles 20000 --ram-size 256MB \
  --expect-outcome bad_trap --expect-regex '^0000000000000013$' \
  --expect-regex '^0000000020000000$' \
  --out-dir run/runs/atom-cache-error-mtval.bin-selfcheck
```

期望结果：退出码 1（`HIT BAD TRAP`），UART 输出 `0000000000000013` 与 `0000000020000000`，日志含 `Core  0's Commit SHA is: 7a1bbc6087, dirty: 0`。修复后行为应为 Stage 1 `mtval=0x80010000` 并走 good 分支 `HIT GOOD TRAP at pc = 0x800001d0`、无 UART 输出。

重建程序：

```bash
case/programs/src/build.sh /tmp/build-out
# 重建 BIN 与 case/programs/bin/atom-cache-error-mtval.bin 逐字节一致
```

## 证据与判定

- Issue 原始证据：附件为 Scala/Verilator 单元测试，报告 `V2_BUG_CONFIRMED=1`、`V3_BUG_CONFIRMED=1`。
- 运行时证据：`run/runs/atom-cache-error-mtval.bin-selfcheck/emu.log` L3/L4（UART `mcause`/`mtval`）、L29843（commit marker）、L29846（`HIT BAD TRAP at pc = 0x8000021c`）、L29847（instrCnt 577, cycleCnt 10826）；`run/result.json` 记录 `outcome=bad_trap`、`matches_expected=true`。
- 触发链：Stage 0 用锁定 TOR PMP 拒绝 M 态访问 `[0x20000000,0x20001000)`，`ld` @ `0x80000044` 触发 cause 5 并留下陈旧 `exceptionAddr=0x20000000`；Stage 1 填充 4-way set 并注入 L1D 数据伪错误，load B 驱逐脏行产生 corrupt ReleaseData 使 L2 标记 dataErr；Stage 2 `amoadd.d` @ `0x80000170`（s1=0x80010000）miss 后收到 corrupt GrantData，触发 cause 19；trap handler 发现 `mtval != s1`，打印并进入 `stale_mtval`。
- 源码位置（@ `7a1bbc6087`）：`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:390-394`（缓存错误 exceptionVec）、`:421`（redirect 清 override）、`:436-437`（valid/vaddr）；`src/main/scala/xiangshan/mem/MemBlock.scala:1886-1933`（`atomicsException` 与 `exceptionVaddr` 选择）。
- v3 说明：v3 `AtomicsUnit.scala` 存在同一漏置，但 `ExceptionInfoGen.scala` 在全无效时选最后一组最后端口（port 7 = AtomicsUnit），整机 mtval 偶然正确；issue 的 v3 证据为单元级 `io.exceptionInfo.valid==0`。

## RISC-V 规范分析

总体判定 `violation`（置信度 high），手册 The RISC-V Instruction Set Manual, Volume II: Privileged Architecture `v20260120`（最新正式版）：

- §3.1.16 Machine Trap Value (mtval) Register，手册第 52 页 / PDF 第 59 页：load/store 上 hardware-error 异常的 `mtval` 应保存故障虚拟地址；期望 `0x80010000`，实际 `0x20000000`。
- §3.1.15 mcause 编码表，手册第 50 页 / PDF 第 57 页：cause 19 = Hardware error，确认异常类别。
- §12.1.9 Supervisor Trap Value (stval) Register，手册第 121 页 / PDF 第 128 页：S 态 `stval` 同样应保存故障虚拟地址；源码级违反，未单独执行 S 态运行时复现。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形 `run/wave_full/atom-cache-error-mtval.bin-selfcheck.vcd`（2,154,278,124 字节，SHA256 `beaa1924c547cf54d12b35ae9fa6c0d47143603ad67f1b1f494e1c8a17ac3f15`，`complete=true`、`truncated=false`）仅用于分析；分析/报告完成后按策略清理，不在交付包中。
- 关键窗口：`run/wave/atom-cache-error-mtval.bin-selfcheck_window.vcd`（cycle 8263..9567），事件文本 `run/wave/text/atom-cache-error-mtval.bin-selfcheck_events.txt`，清单 `run/wave/wave_manifest.json`。
- 分析结论：`bug_consistency=consistent`（high）。C1-C6 pass：目标 PC `0x80000170` 在反汇编与波形提交事件中匹配（cycle 9234-9241）；cycle 9267 CSR 快照 `mcause=0x13, mepc=0x80000170, mtval=0x20000000`；cycle 8413 Stage 0 `mcause=0x5, mepc=0x80000044, mtval=0x20000000`。C7 unknown：本程序使用 UART 而非自检 RESULT 行，波形 UART 信号未解析。

详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项

- 原始 issue 仅提供 Scala/Verilator 单元测试，无原始裸机 BIN/ELF；本包程序为基于 RTL 源码分析构造，ELF 标为 `reconstructed`，重建 BIN 与包内 BIN 逐字节一致。
- NEMU/Spike 不建模 L1D 数据伪错误注入与 L2 corrupt 传播，故使用 `--no-diff` selfcheck 判据；未使用外部参考模型。
- S 态 `stval` 暴露为源码级结论，未单独运行 S 态复现。
- v3 整机缺陷被 `ExceptionInfoGen` 端口选择掩盖，v3 未作为交付运行目标（仅作为诊断对照）。
- 运行环境限制：无 sudo；`wave_analyze.py` 需通过 wavekit venv Python 直接调用（`$HOME/.claude/tools/wavekit-venv/bin/python`），避免系统 Python 丢失 venv site-packages。

## 文件来源

- Issue 输入：`case/attachments/issue-7233/`（原始描述、metadata.json 与 program-01..08.scala，只读复制）。
- EMU：`artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`，SHA256 `f67e5409ab45a3aa9b007afa045a25ac70ac21df1209c8ddf0d4c989dbb75b32`，285,875,104 字节；构建记录见 `artifacts/emulator/`。
- 程序：`case/programs/src/atom-cache-error-mtval.s`、`link.ld`、`build.sh`（本包构造）；四件套 SHA256 见 `case/programs/programs.json`。
- 运行与波形：`run/runs/atom-cache-error-mtval.bin-selfcheck/`、`run/wave/`、`report/wave_analysis.*`。
- 规范：官方 v20260120 手册 PDF（https://docs.riscv.org/reference/isa/v20260120/），引用页 URL 见 `report/spec_analysis.json`。
