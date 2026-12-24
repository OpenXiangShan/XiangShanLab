# #7306 复现报告

核心bug:VLSplitBuffer 给向量 load 8 个元素分配连续 lqIdx=L+splitIdx，故障元素 el4 位于 L+4，超出 LoadQueueReplay 仅检查 ldWbPtr..ldWbPtr+3 的 4 项 oldest 选择窗口；在 TLB need_gpa 状态阻断非 getGpa refill 且 Repeater load_filter 被 48 条更年轻冷标量 load 占满时，el4 的 getGpa PTW 请求无法完成重放，导致 ROB head 冻结在 vlse16.v、核心永久 livelock，不送达 Load Guest Page Fault trap（mcause=21/mepc/mtval/mtval2/vstart 均未按架构更新）。

## Issue 与运行环境

- Issue：OpenXiangShan/XiangShan #7306，标题 `LoadQueueReplay: vector load fault past oldest window livelocks under TLB need_gpa`，分支 `kunminghu-v2`，URL `https://github.com/OpenXiangShan/XiangShan/issues/7306`，标签 `type: bug/reported`、`module: memory`、`version: kunminghu-v2`。
- 输入目录：`2026_issue/have_case_issue/kmhv2/issue-7306`（只读，未修改）。
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（短 SHA `f2145ad6dd`，`dirty=0`）；issue Environment 明确给出 `f2145ad6dd`、`KunminghuV2Config`、1 core。
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`
  - SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`，大小 296,526,280 bytes；trace-enabled（`EMU_TRACE=1`, VCD），`EMU_THREADS=0`，`WITH_CHISELDB=1`，`WITH_CONSTANTIN=0`，`difftest=1`。
  - 匹配证据：`artifacts/emulator/local_index.json` 记录该共享 verified 条目；`artifacts/emulator/build.log` L1 开始、L2 `config KunminghuV2Config`、L489 `make CONFIG=KunminghuV2Config emu ... NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=0 WITH_CHISELDB=1 WITH_CONSTANTIN=0 ...`、L493-L494 firtool `--config KunminghuV2Config --num-cores 1 --with-chiseldb --enable-difftest`、L2055-L2056 `[CommitIDModule] SHA=f2145ad6dd; dirty=0`、L2965 `exit=0`；运行日志 `run/runs/vload-need-gpa-livelock.bin-nemu/emu.log` L4 `Core 0's Commit SHA is: f2145ad6dd, dirty: 0`。
  - 与 issue 构建命令差异：issue 给出 `WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst`；本次使用同 RTL commit/config/cores 的共享 verified EMU 变体（`EMU_THREADS=0`、VCD trace、`WITH_CONSTANTIN=0`），属于构建选项差异；运行结果与 issue 主程序及两个对照签名逐项一致。
- 参考模型：`artifacts/references/ready-nemu.so`，SHA256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`，1,511,392 bytes；来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，提交说明记录 NEMU `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（riscv64-xs-kmhv2）。ready-to-run blob SHA256 已核验（`provenance_verified=true`），二进制内无独立可读 commit 字符串，故 `commit_verified=false`。
- 环境：无 sudo；所有 EMU 运行均在包内使用包相对路径、trace-enabled EMU 与 `--dump-wave-full` 采集完整波形，未通过 `--extra-arg` 传波形参数。

## 程序与构建

`case/programs/programs.json` 记录 3 个 bare-metal 程序（均为 `kind=raw`，原始附件仅提供 BIN + `.S` + `link.ld`，包内 `.elf`/`.disasm` 由原始 `.s` 重建，`elf_kind=reconstructed`；重建 BIN 与原始附件 BIN 逐字节一致 `bin_byte_identical=true`）：

| 程序 | 构建宏 | BIN SHA256 | 作用 |
|---|---|---|---|
| `vload-need-gpa-livelock.bin` | `GPF_ELEM=4 N_YOUNG=48 MUL_N=12` | `aa3c0084a2ac4b58345351ba4aae8bbda4a91b0a6ea6fb57fcfda2a763b79584` | 主复现：`vlse16.v` el4 触发 G-stage fault，后面 48 条年轻冷标量 load |
| `control-elem3.bin` | `GPF_ELEM=3 N_YOUNG=48 MUL_N=12` | `73d93fae63c1235fcb24df6e4738c3550c9ec69202feafed54acc27a2cc1f904` | 对照：故障元素移到 el3（在 oldest 窗口内） |
| `control-no-young.bin` | `GPF_ELEM=4 N_YOUNG=0 MUL_N=12` | `adb5265171e8ae8ecf0ff3126b66301a7cc1bbc5fdc7679ceedf91b530f8e43a` | 对照：去掉 48 条年轻标量 load |

- 工具链：`riscv64-unknown-elf-gcc 16.1.0`（外部 bare-metal 工具链）+ `objcopy`，`-march=rv64gcv_zifencei_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -ffreestanding -O2`，链接脚本 `case/attachments/issue-7306/attachment/link.ld`（`.text.init` 0x80000000、`.text` 0x80001000、`.trap` 0x80002000）。
- 源文件 `case/programs/src/vload-need-gpa-livelock.s`：VS 模式 Sv39 `vsatp` + Sv39x4 `hgatp`；VS_L0 将 VA `0xc0000000 + i*0x1000` 恒等映射到 GPA；G_L0[i] 为 `0xDF`（R/W/X）除 `i==GPF_ELEM` 用 `0xD9`（X-only，load 触发 G-stage 权限 fault）。`vs_warmup` 先执行 9 次 `ld` 触发一次合法 GPF（VA `0xc0004000`）预热 trap 路径；随后 `target_vld_head` 在 `0x800015b8` 执行 `vlse16.v v4,(t6),s9`（`t6=0xc0000000`, `s9=0x1000`, `vl=8`），随后 48 条 `ld zero,...` 年轻标量 load 与 `ecall`。trap handler 在 `s11==0` 时处理 warmup GPF（检查 `mcause==21`、`s0+=1`、`mepc+=4`、`mret`）；`s11==1` 时打印 `C/V/G/W` 并通过 `li a0,0; .word 0x6b` 进入 good trap（`0x800020b0`），否则走 bad trap。
- 期望输出（issue expected_behavior）：主程序 `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001` 且 `HIT GOOD TRAP at pc=0x800020b0`；`control-elem3` `V=00000000c0003000 G=0000000030000c00 W=1`；`control-no-young` `V=00000000c0004000 G=0000000030001000 W=1`。

## 运行结果

三个 run 均使用精确匹配的 trace-enabled EMU + NEMU difftest（`--diff artifacts/references/ready-nemu.so --ram-size=256MB -C 250000 --dump-wave-full --wave-path=run/wave_full/<run>.vcd`），完整波形均 `complete=true`：

| Run | 结果 | instrCnt / cycleCnt | 关键证据 |
|---|---|---|---|
| `vload-need-gpa-livelock.bin-nemu` | `exit_code=1`, `outcome=diff_mismatch` | 144,282 / 69,907 | `emu.log` L9 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`；L29 commit trace 停在 `commit group [15]: pc 00800015b0 cmtcnt 2 <--`；L187-L192 difftest 6 项差异；L193-L194 `ABORT at pc=0x800015d4`；无 UART |
| `control-elem3.bin-nemu` | `exit_code=0`, `outcome=good_trap` | 145,008 / 60,250 | `emu.log` L1 `C=0000000000000015 V=00000000c0003000 G=0000000030000c00 W=0000000000000001`；L27925-L27926 `HIT GOOD TRAP at pc=0x800020b0` |
| `control-no-young.bin-nemu` | `exit_code=0`, `outcome=good_trap` | 145,007 / 60,103 | `emu.log` L1 `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001`；L27925-L27926 `HIT GOOD TRAP at pc=0x800020b0` |

主 run 的 difftest 差异（`emu.log` L187-L192，pc=0x800015d4）：

- `mode right=0x0000000000000003 wrong=0x0000000000000001`
- `mstatus right=0x800004ca00000e00 wrong=0x8000004a00000680`
- `mepc right=0x00000000800015b8 wrong=0x00000000800013cc`
- `v right=0x0000000000000000 wrong=0x0000000000000001`
- `v4_low right=0x0000000000000000 wrong=0xb67162e344c73348`
- `vstart right=0x0000000000000004 wrong=0x0000000000000000`

`run/result.json` 记录：`verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`evidence=diff_mismatch`、`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`、`run_targets` 三个 run 均为 `0x800015b8`、`wave_policy_version=1`、`wave_analysis_required=true`。warnings 记录：重建 ELF、构建选项差异、NEMU `commit_verified=false`、仅运行带 difftest 的三次 trace-enabled 运行（issue README 的 `--no-diff` 未单独重跑，但带 difftest 已复现同一 livelock）。

## AI 语义复核与 RTL 根因

- 语义判定：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`、`issue_validity=valid`。理由：主 run 的失败签名（15000 周期 stuck、commit trace 停在 `0x800015b0`、`ABORT at pc=0x800015d4`、`instrCnt=144,282/cycleCnt=69,907`、`mepc wrong=0x800013cc` vs `right=0x800015b8`）与 issue 描述逐项一致；两个对照在同一 EMU 上正确打印预期 UART 并 `HIT GOOD TRAP at pc=0x800020b0`，排除了程序、页表配置、trap handler、参考模型与环境错误。
- RTL 根因链（RTL `f2145ad6dd`）：
  1. `src/main/scala/xiangshan/mem/vector/VSplit.scala:525-526`：`VLSplitBufferImp` 给向量 load 拆分元素分配 `io.out.bits.uop.lqIdx := issueUop.lqIdx + splitIdx`，8 个元素为 `L+0..L+7`，故障元素 el4 位于 `L+4`。
  2. `src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:232-234,262-269` 与 `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:356-360`：向量 load 表项仅在 `vecLdCommit`（来自 VMergeBuffer 整体完成）时置 `committed`；标量写回提交条件含 `!isvec`；`VMergeBuffer` 仅在 `allocated && entries.allReady()` 时 `uopFinish`。el4 未完成前向量 load 无法提交，`ldWbPtr` 冻结在 `L`。
  3. `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:453-481`：`OldestSelectStride = 4`，program-order oldest 选择仅检查 `ldWbPtr..ldWbPtr+3`（`oldestPtrExt`），el4（`L+4`）永不命中 oldest 窗口，仲裁落到 `AgeDetector`。
  4. `src/main/scala/xiangshan/cache/mmu/Repeater.scala:233-246,296-302`：`Width==4, Size==16` 的 `PTWFilterEntry` 每端口 4 项分区，`canenq(i)` 检查 `v.slice(i*4,(i+1)*4)`，`enqvalid(i)` 依赖 `canenq(i)`，`hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)`。48 条更年轻冷标量 load 先入队占满 load_filter 后，el4 的 `getGpa` PTW 请求无法入队/被丢弃。
  5. `src/main/scala/xiangshan/cache/mmu/TLB.scala:267,599-609`：`refill` 条件含 `!need_gpa`；`need_gpa && !need_gpa_req_match && !resp_gpa_refill` 时对 miss 请求 `io.tlbreplay(idx) := true.B`，不发送无关 PTW 请求。`LoadQueueReplay.scala:632` 被 replay 的年轻 load 复用原 `schedIndex`，`:694-698` 普通 replay 的 `blocking=false`（仅 TLB miss 等特殊原因置位），于是年轻 load 反复 replay 占住调度/过滤资源，el4 的 `getGpa` 请求得不到 PTW 服务，形成永久 livelock。
- 对照验证：`control-elem3`（故障元素 el3 位于 `L+3`，在 oldest 窗口内）与 `control-no-young`（`N_YOUNG=0`，过滤项不被占满）均正确 trap 并打印预期 UART、`HIT GOOD TRAP`，证明缺陷由 el4 超出 `OldestSelectStride` 窗口与年轻标量 load 占满 load_filter / TLB `need_gpa` 交互导致。

## 波形分析摘要

- 报告与数据：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`；派生关键窗口 `run/wave/*_window.vcd`；完整波形 `run/wave_full/`（仅 workplace 分析用，收尾清理并保留路径/字节数/SHA256/`complete`/`purged` 元数据，不进入 `deliver/`）。
- 工具与范围：`wavekit 0.8.3` `VcdReader`，`TOP.clock`，`posedge`；3 个 run 全量波形 + 派生窗口；`report/wave_analysis.json:status=pass`、`bug_consistency.verdict=consistent`、`confidence=high`；23 项检查 22 pass / 1 unknown（`R1.C5`：目标指令永不 trap，无 target xepc 可比对，属于 livelock 缺陷本身）；`contradictions=[]`。
- 关键波形证据：
  - 主 run：`exception_valid` 仅 cycle 0/53975（warmup GPF）；目标 PC `0x800015b8` 仅在 `rob.io_commits_info_*_debug_pc`（cycles 54939..54954）出现，无 `commitValid`；最后 `commitValid` 为 cycle 54955 lane0 `pc=0x800015b0`，此后至 69961 共 15,006 周期无提交；`difftest_uart_out_valid` 全程 0；CSR 在 cycles 54200..69900 冻结为 `mstatus=0x8000004a00000680`、`mepc=0x800013cc`、`privilegeMode=1`、`virtMode=1`、`mcause=0x15`、`mtval=0xc0004000`、`mtval2=0x30001000`，与 difftest `wrong` 侧一致；新增 `R1.C8 livelock_no_commit_no_trap`、`R1.C9 target_pc_not_committed` 记录。
  - `control-elem3`：cycle 55262 trap `mcause=0x15 mepc=0x800015b8`，最终 CSR `mtval=0xc0003000 mtval2=0x30000c00`；全量波形 UART 76 字符（cycles 55343..60267）与 `emu.log` L1 完全一致。
  - `control-no-young`：cycle 55092 trap `mcause=0x15 mepc=0x800015b8`，最终 CSR `mtval=0xc0004000 mtval2=0x30001000`；全量波形 UART 76 字符（cycles 55173..60120）与 `emu.log` L1 完全一致。
- 自动脚本初始 `R1.C5/C6 fail` 已按全量波形人工复核更正（详见 `report/wave_analysis_report.md`）：`R1.C5` 改为 `unknown`（目标不 trap 是缺陷表现）；`R1.C6` 改为 `pass`（最终 stuck CSR 与 difftest wrong 侧一致）。`v4_low`/`vstart`、内部 LSU/TLB 信号未导出，已列入 `unverified`/`not_covered`。

## RISC-V 规范分析摘要

- 报告与数据：`report/spec_analysis_report.md`、`report/spec_analysis.json`；手册版本经 `/xs-riscv-manual` 核验为 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120`（`latest_verified`），补充 Volume I Unprivileged `v20260120`（`latest_verified`）；`overall_verdict=violation`，`confidence=high`。
- 主要结论：
  - F1 §15.2（印刷页 155 / PDF 162）：Load guest-page fault 编码 21；warmup/对照使用 `0x15` 正确（compliant）。
  - F2 §15.5/§15.5.2（印刷页 176 / PDF 183）：G-stage 权限按原始访问类型检查并报告；guest-page fault 应写 `mtval=faulting VA`、`mtval2=GPA>>2`（非隐式 VS-stage 页表访问时非零 `mtval2` 必须对应 `mtval` 的精确 VA）。主 run 未在目标指令 trap，违反（violation）。
  - F3 §15.4.4（印刷页 173 / PDF 180）：guest-page fault 进入 M-mode 时 `mtval2` 写 0 或 faulting GPA>>2；主 run 目标 trap 未发生，残留 `0x30001000` 来自 warmup，违反（violation）。
  - F4 §3.1.16（印刷页 52 / PDF 59）：load page-fault trap 的 `mtval` 应为 faulting VA；主 run 未因目标 fault 写入，违反（violation）。
  - F5 §3.1.14（印刷页 49 / PDF 56）：trap 进入 M-mode 时 `mepc` 应为 faulting 指令 VA `0x800015b8`；主 run 停在 `0x800013cc`，违反（violation）。
  - F6 Volume I §31.3.7（印刷页 286 / PDF 305）与 §31.17（印刷页 370 / PDF 389）：向量 trap 的 `vstart` 应报告故障元素，且实现必须保证该元素最终取得进展；主 run 永久 livelock 且 `vstart=0`，违反（violation）。

## 结论

- `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；主程序在精确匹配 RTL commit `f2145ad6dd` / `KunminghuV2Config` / 1-core 的 trace-enabled EMU 上复现了 issue 描述的 livelock 与 difftest 差异；两个对照正确完成；波形一致性与规范分析均支持该结论。
- 交付包将包含 README、manifest、SHA256SUMS、case、artifacts（EMU 与 NEMU 参考）、run（不含 `run/wave_full/**`）、report、environment、validation；隔离 `/dev/shm` 复跑由 `scripts/finalize_repro.py` 在收尾阶段执行并写入 `validation/reproduce.json`。

## 已知限制与未验证项

- 原始附件仅提供 raw BIN + `.S` + `link.ld`，包内 `.elf`/`.disasm` 为重建（`elf_kind=reconstructed`），重建 BIN 与原始 BIN 逐字节一致。
- 使用的共享 EMU 与 issue 构建命令存在选项差异：`EMU_THREADS=0`（issue 为 8）、VCD trace（issue 为 fst）、`WITH_CONSTANTIN=0`（issue 为 1）；RTL commit、CONFIG、NUM_CORES 均匹配。
- NEMU 参考库 `commit_verified=false`（二进制无独立 commit 字符串），但 ready-to-run blob SHA256 与提交关联已核验（`provenance_verified=true`）。
- 仅运行带 NEMU difftest 的三次 trace-enabled 运行；issue README 的 `--no-diff` 主程序签名未单独重跑（带 difftest 已复现同一 15000 周期 stuck + ABORT + 相同 `instrCnt=144,282`）。
- 波形未导出 `v4_low`、`vstart`、指令码及 LoadQueueReplay/VLSplitBuffer/VirtualLoadQueue/VMergeBuffer/Repeater/TLB 内部状态信号；这些字段的核对分别依赖 difftest 日志与 Chisel 源码推断，已在 `report/wave_analysis.json` 的 `unverified`/`not_covered` 中列明。
- 对照 run 的派生窗口 `run/wave/*_window.vcd` 仅包含 UART 前 4 个字符（`C=00`）；完整 UART 行已在全量波形 `run/wave_full/` 中核对，与 `emu.log` L1 完全一致。

## 证据文件

- `case/issue.json`、`case/attachments/issue-7306/`、`case/programs/programs.json`
- `run/runs/vload-need-gpa-livelock.bin-nemu/{emu.log,result.json,command.json,environment.json}`、`run/runs/control-elem3.bin-nemu/`、`run/runs/control-no-young.bin-nemu/`
- `run/version.json`、`run/result.json`、`run/wave/wave_manifest.json`、`run/wave/*_window.vcd`
- `report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
