# #6214 Pointer masking not applied to debug address-trigger comparison (MemTrigger compares raw vaddr) — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL 提交：`61c446f0be59c77e1954b8cef05ba2406f79b310`（kunminghu-v2，issue 日期推断并经精确 EMU `CommitIDModule` 标记与源码行核对）
- CONFIG/核数：`DefaultConfig` / 1 核（16 线程，VCD trace，difftest/chiseldb 构建）
- 参考模型：`selfcheck`（`--no-diff`；程序使用显式 `HIT GOOD TRAP` 标记 PC 自检）
- EMU：`artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig`（SHA256 `86ff2bc7a38aebcd6030a80126a3a4c7f2162f519549fac20deb98d65b6236d5`）
- 核心bug：LoadUnit/StoreUnit 将未经指针掩码归一化的原始带标签虚拟地址送入调试地址触发器比较，PMLEN16 下带标签 load 漏触发 M-mode breakpoint 异常。
- 上游修复参考：PR #6311 / `130149fc5f9547e735e8f1b647790d9409ff7e88` 将 LoadUnit.scala:1137 的 `s1_vaddr` 改为 `s1_out.fullva`，StoreUnit.scala:347 的 `s1_in.vaddr` 改为 `s1_fullva`。

## 目录结构

- `case/`：`issue.json`（含 `trigger_conditions`）、`comments.md/json`、`programs/` 四件套程序与 `src/` 可回编译源码
- `artifacts/emulator/`：精确匹配的 trace-enabled EMU 二进制、`build.log`、`commit.txt`、`metadata.json`、索引与 provenance 文件
- `run/`：`version.json`、`result.json`、`runs/` 两条运行记录、`wave/` 派生关键窗口与 `wave_manifest.json`
- `report/`：`run_report.md`、`spec_analysis_report.md/json`、`wave_analysis_report.md/json`、`repro_lesson.md`
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：打包元数据、依赖/版本、完整性与隔离复跑校验（由打包脚本生成）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

在 workplace 上可通过 `scripts/finalize_repro.py --check` 与 `tools/validate_repro/validate_repro.py --strict` 复核。

## 快速复跑

两条程序均为自检，使用包内 EMU 与相对路径：

```bash
artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig \
  -i case/programs/bin/pm-load-trigger-len16.bin --no-diff --ram-size=256MB \
  -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/pm-load-trigger-len16-selfcheck.vcd
artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig \
  -i case/programs/bin/trigger-control-untagged.bin --no-diff --ram-size=256MB \
  -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/trigger-control-untagged-selfcheck.vcd
```

主程序预期输出 `HIT GOOD TRAP at pc = 0x80000300`（缺陷标记 `bug_triggered`，表示期望的 breakpoint 未发生）；对照组预期输出 `HIT GOOD TRAP at pc = 0x80000100`（`spec_passed`，断点正常触发）。程序可用 `case/programs/src/build.sh` 重建，重建 BIN/ELF 与包内文件逐字节一致。

## 证据与判定

- 主运行：`run/runs/pm-load-trigger-len16-selfcheck/emu.log`（`HIT GOOD TRAP at pc = 0x80000300`，`instrCnt=97, cycleCnt=8623`）与 `run/runs/pm-load-trigger-len16-selfcheck/result.json`；程序 `case/programs/src/pm-load-trigger-len16.s` 配置 `mseccfg.PMM=PMLEN16`、mcontrol6 load EQ 触发器 `tdata2=0x80001030`，在 `0x800000c8` 执行带标签 load `a0=0x0003000080001030`，无 trap 则进入 `bug_triggered`。
- 对照运行：`run/runs/trigger-control-untagged-selfcheck/emu.log`（`HIT GOOD TRAP at pc = 0x80000100`，`instrCnt=83, cycleCnt=8547`）与 `run/runs/trigger-control-untagged-selfcheck/result.json`；`mseccfg.PMM=0`、`a0=0x80001030` 的 load 在 `0x80000098` 正常命中触发器并进入断点异常。
- RTL 证据：提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1137` 将原始 `s1_vaddr` 送入 `loadTrigger`，而 `s1_out.fullva`（:1011）已有 TLB 掩码后地址；`Trigger.scala:239-249` 对低 `VAddrBits=50` 位做比较，导致 tag bits 49:48 使匹配失败；`StoreUnit.scala:347` 有对称缺陷。详见 `report/run_report.md`。
- 精确 EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=DefaultConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、`CommitIDModule SHA=61c446f0be dirty=0`、`build_exit=0`；两份模拟日志均记录 `Core  0's Commit SHA is: 61c446f0be, dirty: 0`。

## RISC-V 规范分析

已进行，判定 `violation`（置信度 `high`）。依据 RISC-V Privileged Architecture v20260120（`latest_verified`）§18.2.6（手册第 200 页 / PDF 第 207 页）：“Pointer masking is also applied, when applicable, to the memory access address when matching address triggers in debug.” 另引用 §18.2.2（printed 196 / PDF 203）、§18.2.6（printed 198 / PDF 205）与 §3.1.19（printed 58 / PDF 65）。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（trace-enabled EMU 采集），已使用 wavekit 0.8.3 分析并在报告完成后清理，原始路径、字节数和 SHA256 保留在清理元数据中；交付关键窗口位于 `run/wave/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `consistent`（置信度 `high`）：主运行 `loadTrigger` 比较地址为原始 `0x0003000080001030` 而 TLB/tdata2 为 `0x80001030`，无命中/无 trap，load 返回 `0x1122334455667788` 并到达 `bug_triggered 0x80000300`；对照组比较 `0x80001030==0x80001030` 命中并在 cycle 8557 触发 `mcause=0x3, mepc=0x80000098, mtval=0x80001030`。

## 已知限制与未验证项

- 本包仅执行 load 触发路径；`StoreUnit.scala:347` 的对称 store 触发缺陷由源码与上游修复 diff 确认，未运行 store 触发程序。
- Issue 原始附件只有 RTL 片段，两个程序为根据 issue 描述构造的最小自检复现/对照程序；ELF 由验证过的 `.s` 重建并逐字节核对 BIN/ELF。
- Issue 未提供 CONFIG/NUM_CORES/rtl_commit 字段，采用日期推断且经源码行与精确 EMU 标记核对的提交 `61c446f0be59c77e1954b8cef05ba2406f79b310`、DefaultConfig、1 核；Issue 评论中提到的 Sdtrig 窄 `tdata2` 符号扩展问题（oChunCai）与本复现路径不同，未纳入验证。
- 波形 UART 信号不可用，程序自检通过显式 marker PC 与日志 `HIT GOOD TRAP` 完成；完整波形已清理，仅保留元数据与派生关键窗口，关键窗口非二进制截断。
- 规范判定仅核验 Privileged v20260120 相关章节；Debug Spec v1.0 Sdtrig 5.5.4 的独立宽度/符号扩展语义未在本次分析中核验。

## 文件来源

- Issue 输入：`2026_issue_origion/kmhv2/issue-6214/`（只读），包括 `description.md`、`metadata.json`、`source/program-01.txt`、`source/program-02.txt`；评论抓取到 `case/comments.md` 与 `case/comments.json`。
- 程序：`case/programs/src/{pm-load-trigger-len16.s,trigger-control-untagged.s,link.ld,build.sh}` 构造并编译为 `case/programs/{bin,elf,disasm}/` 四件套（SHA256 见 `case/programs/programs.json` 与 `run/result.json:programs`）。
- 其中 `trigger-control-untagged.bin` SHA256 `4414007c95368c3d25983ef89ca57344f90f9d7c39efc2c77b01c524efd892ea`，`pm-load-trigger-len16.bin` SHA256 `9b535233381e50caac9ff6c7db67c6782261e3a3351d2ed47435561d1de73cb4`；`case/programs/src/build.sh` SHA256 `f93b72475dff1efceb07cd5fd85993528b9a1fc7852704f3c48fcdf4ad9a04ca`。
- EMU：从共享精确匹配构建复制到 `artifacts/emulator/`，二进制、`build.log`、`commit.txt`、`metadata.json`、`local_index.json` 等保持原样；运行与波形派生记录见 `run/` 与 `report/`。
