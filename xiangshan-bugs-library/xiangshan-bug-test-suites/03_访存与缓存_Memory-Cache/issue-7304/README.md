# #7304 DCache: stale BtoT way occupancy drops a committed store after Probe(toN) — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`2`
- 参考模型：`nemu`（ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8`（SHA256 `7621abd9271a594556e3ae3086956547a6d2dfa1cfeeec5ec29e1c30227f9c16`，641,587,960 字节）
- 结论摘要：在匹配 RTL `f2145ad6dd` 的 KunminghuV2Config 2-core EMU 与 NEMU 参考模型下，`btot-lost-store.bin` 触发 `Assertion failed` 与 `[ERROR][time= 9027] ...missQueue.entries_1: BtoT request will never evict a way`；STOP_COND=0 构建继续运行后，Core 0 已提交的 `sd t0,0(s8)`（`0x8000047c`，0x85014800←0x5a5a5a5a5a5a5a5a）因 MissQueue 对 BtoT 占用 way 的按位 OR 折叠产生 `btot_ways_for_set=4'hf`，`PriorityEncoderOH(~4'hf)=4'h0` 被锁存为该非 BtoT store miss 的 `occupy_way`，s3 以 `way_en=0` 完成 `store_hit_resp` 而 data/meta/tag 写全部 no-op，store 被静默丢弃；后续 `ld s4,0(s8)` 读回旧值 0x1111222233334444，difftest 报 `Refill test failed! addr: 85014800 Gold: 5a5a... Core: 1111...`，Core 0 `HIT BAD TRAP at pc = 0x80000570`（instrCnt=9,292，cycleCnt=9,268）。`--no-diff` 同样断言并 HIT BAD TRAP 0x80000570；对照 `control-noprobe.bin` 在相同 EMU 上无断言、HIT GOOD TRAP at `pc=0x8000052c`（instrCnt=9,293，cycleCnt=9,265）。

## 目录结构
- `case/`：原始 issue 元数据/描述（`issue.json`、`attachments/issue-7304/` 含描述、RTL 片段、构建/复现命令与原始附件 zip）、程序 `bin/`、`elf/`、`disasm/`、`src/` 与 `programs.json`
- `artifacts/emulator/`：包内 RTL EMU、`build.log`、`local_index.json`、`metadata.json`、`commit.txt`、`submodules.txt`、`difftest_profile.json`、`emu.sha256`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/<run-id>/`（`command.json`、`environment.json`、`emu.log`、`result.json`）、派生关键窗口与事件 `run/wave/`、`run/wave/wave_manifest.json`（完整波形 `run/wave_full/` 已在分析与报告后清理，仅保留清理元数据）
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`、`repro_lesson.md`
- `environment/`：版本与依赖清单
- `validation/`：完整性、可移植性与独立复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```
- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑
```bash
# 缺陷程序 + NEMU difftest（期望 assertion，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8 \
  -i case/programs/bin/btot-lost-store.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 15000

# 缺陷程序 --no-diff 自检（期望 assertion，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8 \
  -i case/programs/bin/btot-lost-store.bin --no-diff \
  --ram-size=256MB -I 100000 -C 15000

# 对照程序 --no-diff（期望 good_trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8 \
  -i case/programs/bin/control-noprobe.bin --no-diff \
  --ram-size=256MB -I 100000 -C 15000

# 对照程序 + NEMU difftest（期望 good_trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8 \
  -i case/programs/bin/control-noprobe.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 15000
```
- 期望输出签名：缺陷程序日志含 `Assertion failed`、`LogUtils.scala:133`、`[ERROR][time= 9027] ...missQueue.entries_1: BtoT request will never evict a way`；difftest 模式另含 `cacheid=1,mask=ff,realpaddr=0x85014820: Refill test failed!`、`addr: 85014800`、`Gold: 5a5a5a5a5a5a5a5a...`、`Core: 1111222233334444...`、`Core 0: HIT BAD TRAP at pc = 0x80000570`（instrCnt=9,292，cycleCnt=9,268），Core 1 HIT BAD TRAP at `pc = 0x80048144`（instrCnt=6,340，cycleCnt=9,268）；`--no-diff` 模式在断言后继续并同样 HIT BAD TRAP at `pc = 0x80000570`（instrCnt=9,292，cycleCnt=9,268）。对照程序无断言/ERROR/Refill failed，Core 0 `HIT GOOD TRAP at pc = 0x8000052c`（instrCnt=9,293，cycleCnt=9,265），Core 1 `HIT GOOD TRAP at pc = 0x800481dc`（instrCnt=6,412，cycleCnt=9,265）。
- 超时/周期上限：`-I 100000`、`-C 15000`；单次运行约 3-5 分钟（历史耗时 180-299s）。快速复跑命令不生成完整波形；如需完整波形可在命令末尾加 `--dump-wave-full --wave-path=<path>.vcd`（包内历史完整波形采集与清理元数据见下文“波形分析”章节）。复跑时需保持 `case/programs/bin/`、`artifacts/emulator/` 与 `artifacts/references/` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=assertion`、`semantic_verdict=matches_issue`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 `核心bug` 一行根因、RTL 分析、AI 语义复核）
- 运行记录：
  - `run/runs/btot-lost-store.bin-nemu/emu.log`（`outcome=assertion`，exit 1，205.077s，L5/L55 commit SHA `f2145ad6dd, dirty: 0`，L94-L96 `Assertion failed` / `LogUtils.scala:133` / `[ERROR][time= 9027] ...missQueue.entries_1: BtoT request will never evict a way`，L55833-L55840 `Refill test failed!`、`addr: 85014800`、`Gold: 5a5a...`、`Core: 1111...`、Core 0 `HIT BAD TRAP at pc = 0x80000570`、instrCnt=9,292/cycleCnt=9,268、Core 1 `HIT BAD TRAP at pc = 0x80048144`、instrCnt=6,340/cycleCnt=9,268）
  - `run/runs/btot-lost-store.bin-selfcheck/emu.log`（`outcome=assertion`，exit 1，180.716s，L94-L96 相同断言/错误，L55829-L55832 Core 0 `HIT BAD TRAP at pc = 0x80000570` instrCnt=9,292/cycleCnt=9,268、Core 1 `HIT BAD TRAP at pc = 0x80048144` instrCnt=6,340/cycleCnt=9,268）
  - `run/runs/control-noprobe.bin-nemu/emu.log`（`outcome=good_trap`，exit 0，298.583s，无断言，L55833-L55836 Core 0 `HIT GOOD TRAP at pc = 0x8000052c` instrCnt=9,293/cycleCnt=9,265、Core 1 `HIT GOOD TRAP at pc = 0x800481dc` instrCnt=6,412/cycleCnt=9,265）
  - `run/runs/control-noprobe.bin-selfcheck/emu.log`（`outcome=good_trap`，exit 0，224.997s，无断言，L55829-L55832 同上）
- EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=KunminghuV2Config`、`NUM_CORES=2`、`EMU_TRACE=1`、`EMU_TRACE_ALL=1`、`EMU_THREADS=8`、`WITH_CHISELDB=1`、`WITH_CONSTANTIN=1`、`EMU_OPTIMIZE="-O3 -fno-table"`、`STOP_COND=0`、`exit=0`、`[CommitIDModule] SHA=f2145ad6dd; dirty=0`；运行时 marker 为 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0` 与 `Core  1's Commit SHA is: f2145ad6dd, dirty: 0`
- 原始证据：`case/attachments/issue-7304/description.md`、`case/attachments/issue-7304/source/`（`program-01..11.*` RTL 片段、构建/复现命令与原始附件 `dcache-btot-zero-onehot.zip`）、`case/issue.json`
- RTL 根因证据：`src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:282-295,706-715,901-907,1206,1261-1284`、`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:375-394,466-476,508-514,534,743-754,859-880,906-964,1013-1019,1047-1054` @ `f2145ad6dd`
- 判定依据：精确 RTL/配置/核数匹配、issue 失败签名逐项复现（断言模块/time、refill 失配地址与数据、HIT BAD TRAP PC 与周期计数）、对照程序正确、AI 语义复核为有效运行时 RTL bug、规范分析 `violation`、波形一致性 `consistent`（high）。

## RISC-V 规范分析
已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（手册 The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture v20260120，经 `/xs-riscv-manual` 核验为最新正式版）。

- F1 Volume I §2.6 Load and Store Instructions（手册第 33 页 / PDF 第 52 页，`violation`）：Loads copy a value from memory to register rd；Stores copy the value in register rs2 to memory —— 已提交 `sd t0,0(s8)` 必须写入 0x85014800，后续同 hart `ld s4,0(s8)` 应读到该值；DUT 因 `way_en=0` 未写入，load 读回旧值。
- F2 Volume I §18.1.4.1 Load Value Axiom（第 89 页 / PDF 第 108 页，`violation`）：load 返回的每个字节必须是 global memory order 中最新写入该字节的 store 的值；DUT load 返回的旧值不是任何在前的 store 所写。
- F3 Volume I §18.1.4 Memory Model Axioms（第 89 页 / PDF 第 108 页，`violation`）：符合 RVWMO 的执行需存在满足 preserved program order、load value axiom、atomicity axiom、progress axiom 的 global memory order；DUT 执行违反 load value axiom。
- F4 Volume I §18.1 Definition of the RVWMO Memory Model（第 85 页 / PDF 第 104 页，`violation`）：单 hart 从其他访存指令视角按序执行，多 hart 访存顺序由内存模型约束；本 case 同 hart store 后 load 观察旧值不属于允许乱序。
- F5 Volume I §20.4.1.2 Load Values（第 100 页 / PDF 第 119 页，`not_applicable`）：该条针对 CMO invalidate 对 load 返回值的放宽，本 case 的 Probe(toN) 是一致性探针而非 CMO invalidate。
- F6 Volume I §2.6 Load and Store Instructions（第 33 页 / PDF 第 52 页，`not_specified`）：自定义 `0x0005006b`/`0x000bad6b` trap 指令与 HIT BAD TRAP 判定属实现自定义环境，规范未规定。

## 波形分析
完整波形在分析期间采集于 `run/wave_full/`（4 个 run，均为 VCD、`complete=true`、`truncated=false`）：
- `run/wave_full/btot-lost-store.bin-nemu.vcd`：4,530,594,214 bytes，SHA256 `65d68e2fe069e128b6c9d7e0b9cdf23926eb21eadd48b9572625d4bec3fcfe15`
- `run/wave_full/btot-lost-store.bin-selfcheck.vcd`：4,530,594,224 bytes，SHA256 `32f14d18ede14da40bc182cd0a6aad557d2bb0ee119db9503540e2ed75b907b1`
- `run/wave_full/control-noprobe.bin-nemu.vcd`：4,532,909,349 bytes，SHA256 `5917815c63d3ddb339a32c1de5385ef8f96ca62cfac8c128096003b6f630cfbf`
- `run/wave_full/control-noprobe.bin-selfcheck.vcd`：4,532,914,008 bytes，SHA256 `714b674ff4bed16c87da6099df8d6fab6179cbf9c3ac0875673c7420239f707f`

使用 wavekit 0.8.3 分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `run/wave/wave_manifest.json`、`run/result.json` 与各 run 记录的清理元数据中（`purged=true`、`purged_at`、`purge_reason`），完整波形不进入交付包。

- 交付关键窗口：`run/wave/btot-lost-store.bin-nemu_window.vcd`、`run/wave/btot-lost-store.bin-selfcheck_window.vcd`、`run/wave/control-noprobe.bin-nemu_window.vcd`、`run/wave/control-noprobe.bin-selfcheck_window.vcd`；事件摘录见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`，结构化结果：`report/wave_analysis.json`。
- 波形一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），4 个 run 的 C1-C4 均 `pass`，无矛盾项；缺陷 run 深度追踪（R1/R2 一致）观测到：
  - Core 0 目标 store `0x8000047c` 于 cycle 9013 提交，store miss entries_0 于 9020 分配（addr 0x85014800，isBtoT=0，occupy_way=0）；
  - Probe(toN) 0x8500c800 于 8995 到达，s3 于 9000 以 `way_en=0x8` 将 way3 meta 清为 Nothing；entries_1 尚未 `w_grantfirst`，`probe.block=0`；
  - entries_1/2 均占 way3、entries_3 way0、entries_4 way1，`btot_ways_for_set` 于 9036=0xb（PopCount=3 触发 occupy_fail_0/_2），于 9077=0xf；
  - cycle 9076 entries_1 因 `s2_replace_block`（victim line 0x85008800 与 entries_4 请求匹配）收到 `evict_BtoT_way`，occupy_way 0x8→0x4；cycle 9079 entries_0 在 s2 遇到 `btot_ways_for_set=0xf`，`next_evict_way=0`，9080 `miss_fail_cause_evict_btot=1` 且 occupy_way 保持 0；
  - 重试后 s1 9081（fce=1，repl_way_en=0，way_en=0）→ s2 9082（way_en=0）→ s3 9083（way_en=0，data_write valid wmask=0xff、data_0=0x5a5a5a5a5a5a5a5a，meta/tag write valid 但 way_en=0，store_hit_resp valid id=0）；
  - 后续 `ld s4,0(s8)` 于 9247 提交，difftest refill 于 9245 返回 data_0=0x1111222233334444；`bne` 于 9252 提交，XSTrap 0x80000570 于 9320 提交（isXSTrap=1）；store 生命周期内无 redirect/flush。
  - 自动检查中 C5（trap_mepc_matches_target，本 case 为程序自检 XSTrap 而非目标 PC 异常）、C7（uart_matches_run_result，无 UART RESULT）为 `unknown`，作为证据限制记录在 `report/wave_analysis.json:bug_consistency.unverified`；C6 已通过波形 difftest refill 数据与 emu.log 对应确认。

## 已知限制与未验证项
- 独立环境复现：由收尾流程 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本执行并写入 `validation/reproduce.json`（本说明写于收尾前，最终状态见该文件）。
- issue description 的构建命令为 `EMU_THREADS=8 EMU_TRACE=fst`；本次使用同 RTL commit `f2145ad6dd`、`KunminghuV2Config`、`NUM_CORES=2` 的隔离构建 EMU（`EMU_TRACE=1` VCD、`EMU_TRACE_ALL=1`、`EMU_THREADS=8`、`WITH_CHISELDB=1`、`WITH_CONSTANTIN=1`、`STOP_COND=0`）。原静态链接 EMU 在双核 difftest 下因 `dlmopen` 报 `Failed loading so_handler: invalid namespace: Invalid argument`，改为由同一批 Verilator 对象去掉 `-static` 动态重链，二进制 SHA256 `7621abd9271a594556e3ae3086956547a6d2dfa1cfeeec5ec29e1c30227f9c16`；运行结果与 issue 一致。
- issue 默认构建在 `MissEntry.sv:522` ABORT（pc=0x8000036c），本次 STOP_COND=0 构建断言日志统一落在 `LogUtils.scala:133`，断言模块 `missQueue.entries_1` 与 `time=9027` 相同；Core 1 HIT BAD TRAP at pc=0x80048144 为自旋等待点，属程序正常等待行为。
- 原始附件仅提供 raw BIN（`btot-lost-store.bin`、`control-noprobe.bin`）、`.S` 源、`link.ld`、`build.sh`，无原始 ELF；包内 `.elf`/`.disasm` 由已验证 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`btot-lost-store.bin` SHA256 `3e66f7fd838301db320d76eb8b71e6fd91eab9b8f4167c091cb20bf7845c4098`，`control-noprobe.bin` SHA256 `fee7525b4810fa7b0499156aadfc61d31474857e43b4027f9bdd410c70bfe1db`）；构建使用 clang 21.1.2 + riscv64-unknown-linux-gnu-ld/objcopy 2.42 + riscv64-unknown-elf-objdump 15.2.0（`march=rv64gcv_zicboz`、`mabi=lp64d`）。
- NEMU 参考库来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`；包内 `ready-nemu.so` 与其 `riscv64-nemu-interpreter-dual-so` blob 的 SHA256 完全一致（`94e67b5c827774213be16b45963aa7d90015b3807d088af9986ba663031f5501`，9,318,080 字节），但二进制内嵌 NEMU commit 无法从独立仓库对象验证，故 `commit_verified=false`、`provenance_verified=true`。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 波形 VCD cycle 与 emu.log `time=` 存在约 49-50 个 reset 周期偏移（VCD 在 time=100 释放 reset），报告中的 cycle 均按 VCD posedge 采样口径；自定义流式 VCD 解析器与 wavekit 在 `io_btot_ways_for_set` 上做过逐周期一致性校验。
- 未执行可选 ACT4 覆盖审计；未逐一核对 CMO/Svinval 等扩展对 Probe/替换路径的附加规定（测试未启用）。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7304/`（`description.md`、`metadata.json`、`attachment/` 原始 BIN 与 `.S`/`link.ld`/`build.sh`、`source/program-01..11.*` 与原始 zip）。
- 程序与源码：`case/programs/programs.json` 记录四个同 stem 文件及 SHA256；`case/programs/bin/` 为原始附件 BIN（与重建逐字节一致）；`case/programs/src/` 为原 `.S` 源（`btot-lost-store.s`、`control-noprobe.s`）、`link.ld`、`build.sh`；`case/programs/elf/`、`case/programs/disasm/` 为由 `.s` 重建的产物（`elf_kind=reconstructed`）。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/`、`report/wave_analysis*` 由 `scripts/wave_analyze.py`（wavekit）从完整波形派生，并结合深度 VCD 信号追踪补充 `report/wave_analysis.json`。
- RTL 证据：XiangShan `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala` 与 `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala`。
- 规范依据：RISC-V Unprivileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
