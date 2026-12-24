# #7307 Frontend: sinval.vma after prefetch.i G-stage fault leaves iTLB stuck and deadlocks — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`（`artifacts/references/ready-nemu.so`，NEMU commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，`riscv64-xs-kmhv2-ref_defconfig`；`commit_verified=false`，`provenance_verified=true`，来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，其 `riscv64-nemu-interpreter-so` blob SHA256 与包内库一致）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 结论摘要：在匹配 RTL `f2145ad6dd` 的 KunminghuV2Config 1-core trace-enabled EMU 与 NEMU 参考模型下，`sinval-prefetchi-deadlock.bin --no-diff` 在 `pc=0x400c02fc` 报 `EXCEEDING CYCLE/INSTR LIMIT`（instrCnt=14,544，cycleCnt=30,000）；NEMU difftest 报 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`、`s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159` 并 `ABORT at pc = 0x400c02fc`（instrCnt=14,544，cycleCnt=25,354），与 issue 描述逐项一致。对照 `control-sfence.bin` 与 `control-no-gpf.bin` 在两种模式下均打印 `PASS` 并 `HIT GOOD TRAP at pc = 0x80000314`（instrCnt=15,166，cycleCnt=11,469 / 11,373）。根因是连续 `prefetch.i` 触发 `ICache.scala:672-686` 单 `softPrefetch` 覆盖与 `IPrefetch.scala:173-176` 的 `toITLB.valid` 未受 `s0_can_go` 门控而泄漏 `V_gpf` 到 iTLB 并锁存 `need_gpa=1`；`DecodeUnit.scala:448-460` 的 `SINVAL_VMA` 不置 `flushPipe`，`TLB.scala:337-345` 仅在 `isitlb && flush_pipe(i)` 时清除 `need_gpa`/`resp_gpa_refill`，使 `sinval.vma` 后 iTLB 保留 `need_gpa=1`/`resp_gpa_refill=0`；后续正常取指 miss 在 `TLB.scala:599-609` 永久 `tlbreplay` 而不发 PTW 请求，核心停止提交并死锁。

## 目录结构
- `case/`：原始 issue 元数据/描述（`issue.json`、`attachments/issue-7307/` 含 `description.md`、`metadata.json`、`attachment/` 原始 BIN/源/脚本、`source/` RTL 片段与 zip）、程序 `bin/`、`elf/`、`disasm/`、`src/` 与 `programs.json`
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
# 缺陷程序 sinval-prefetchi-deadlock + NEMU difftest（期望 diff_mismatch，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/sinval-prefetchi-deadlock.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000

# 缺陷程序 sinval-prefetchi-deadlock --no-diff（期望 limit，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/sinval-prefetchi-deadlock.bin \
  --no-diff --ram-size=256MB -I 100000 -C 30000

# 对照程序 control-sfence + NEMU difftest（期望 good_trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-sfence.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000

# 对照程序 control-no-gpf + NEMU difftest（期望 good_trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-no-gpf.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000
```
- 期望输出签名：`sinval-prefetchi-deadlock --no-diff` 在 `pc=0x400c02fc` 报 `EXCEEDING CYCLE/INSTR LIMIT`（instrCnt=14,544，cycleCnt=30,000）；`--diff` 报 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`、`s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159`、`Core 0: ABORT at pc = 0x400c02fc`（instrCnt=14,544，cycleCnt=25,354）；`control-sfence` 与 `control-no-gpf` 均输出 `PASS` 并 `HIT GOOD TRAP at pc = 0x80000314`（instrCnt=15,166，cycleCnt=11,469 / 11,373）。
- 超时/周期上限：所有运行均使用 `-I 100000 -C 30000 --ram-size=256MB`，单次超时 1800s；缺陷 `--no-diff` 运行实际耗时约 1361s，difftest 约 552s。
- 快速复跑命令不生成完整波形；历史完整波形采集与清理元数据见下文“波形分析”章节。复跑时需保持 `case/programs/bin/`、`artifacts/emulator/` 与 `artifacts/references/` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 `核心bug` 一行根因、RTL 分析、RISC-V 规范分析、AI 语义复核）
- 运行记录：
  - `run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log`（`outcome=limit`，exit 0，L27922 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x400c02fc`，L27923 instrCnt=14,544，cycleCnt=30,000）
  - `run/runs/sinval-prefetchi-deadlock.bin-nemu/emu.log`（`outcome=diff_mismatch`，exit 1，L9 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`，L187 `s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159`，L188 `Core 0: ABORT at pc = 0x400c02fc`，L189 instrCnt=14,544，cycleCnt=25,354）
  - `run/runs/control-sfence.bin-nodiff/emu.log`（`outcome=good_trap`，exit 0，L1 `PASS`，L27923 `HIT GOOD TRAP at pc = 0x80000314`）
  - `run/runs/control-sfence.bin-nemu/emu.log`（`outcome=good_trap`，exit 0，`diffs=[]`，L1 `PASS`，L27925 `HIT GOOD TRAP at pc = 0x80000314`）
  - `run/runs/control-no-gpf.bin-nodiff/emu.log`（`outcome=good_trap`，exit 0，L1 `PASS`，L27923 `HIT GOOD TRAP at pc = 0x80000314`）
  - `run/runs/control-no-gpf.bin-nemu/emu.log`（`outcome=good_trap`，exit 0，`diffs=[]`，L1 `PASS`，L27925 `HIT GOOD TRAP at pc = 0x80000314`）
- EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=KunminghuV2Config`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=0`、`WITH_CHISELDB=1`、`--enable-difftest`、`exit=0`、`[CommitIDModule] SHA=f2145ad6dd; dirty=0`；运行时 marker 为 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`（`run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log` L4）。
- 原始证据：`case/attachments/issue-7307/description.md`、`case/attachments/issue-7307/source/`（`program-01..06.scala` RTL 片段、`program-07.txt`/`program-08.txt` 构建/运行命令、`itlb-sinval-prefetchi-need-gpa-deadlock.zip`）、`case/attachments/issue-7307/attachment/`（原始 BIN、`sinval-prefetchi-deadlock.S`、`link.ld`、`build.sh`、`SHA256SUMS`）、`case/issue.json`
- RTL 根因证据：`src/main/scala/xiangshan/frontend/icache/ICache.scala:672-686`、`src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:113-116,173-176`、`src/main/scala/xiangshan/backend/decode/DecodeUnit.scala:448-460`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:337-345,599-609` @ `f2145ad6dd`
- 判定依据：精确 RTL/配置/核数匹配、issue 失败签名逐项复现、对照程序正确、AI 语义复核为有效运行时 RTL bug、规范分析 `violation`（Svinval 序列等价性被破坏）、波形一致性 `consistent`（high，含人工复核修正）。

## RISC-V 规范分析
已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（手册 v20260120，经 `/xs-riscv-manual` 核验为最新正式版）。

- F1 Volume I §20.4.2.2（手册第 102 页 / PDF 第 121 页，`compliant`）：`prefetch.i` 为 cache-block prefetch HINT，访问不被允许的页不应触发异常；程序未在 `prefetch.i` 处陷入。
- F2 Volume II §12.9（手册第 143 页 / PDF 第 150 页，`violation`）：`SFENCE.W.INVAL`、`SINVAL.VMA`、`SFENCE.INVAL.IR` 按序执行必须与同参数 `SFENCE.VMA` 等价；程序未到达 `sfence.inval.ir` 并永久停顿。
- F3 Volume II §12.9（手册第 143 页 / PDF 第 150 页，`compliant`）：`SINVAL.VMA` 权限与异常规则同 `SFENCE.VMA`；`hstatus.VTVM=0` 下未触发虚拟指令异常。
- F4 Volume II §15.5（手册第 176 页 / PDF 第 183 页，`violation`）：G-stage 权限检查本身编码正确，但后续合法取指无法完成翻译，破坏两阶段翻译的架构进展语义（与 F2 同根因）。
- F5 Volume II §15.5.3（手册第 176 页 / PDF 第 183 页，`compliant`）：VS 模式 `SFENCE.VMA` 路径由 `control-sfence.bin` 验证正常完成并 `PASS`/`HIT GOOD TRAP`。

## 波形分析
完整波形在分析期间采集于 `run/wave_full/`（6 个 run：`sinval-prefetchi-deadlock.bin-nodiff.vcd` 5,807,893,664 bytes SHA256 `fa53b4549d5296d1633dd3b466095ce6c9e009bfd8d20741161af530cba984c8`；`sinval-prefetchi-deadlock.bin-nemu.vcd` 5,027,074,176 bytes SHA256 `f5766ac732b76857c0778783027462b3dab8b8f6a45103b3fc063e002d1b3ed5`；`control-sfence.bin-nodiff.vcd` 2,748,757,596 bytes SHA256 `268e4ba28c361a4199ca1c96e9ce5c54c7763674b4da12bbf6718c64e5ab3540`；`control-sfence.bin-nemu.vcd` 2,748,757,592 bytes SHA256 `2845418ead28a1055037eca68518e879f6ff6a938aa2ac0325198e2c8d4f3a26`；`control-no-gpf.bin-nodiff.vcd` 2,732,208,936 bytes SHA256 `96ad76fea944b8bd84307c45ae0394ea9f0aedca3a876c00ac8612002e96ae32`；`control-no-gpf.bin-nemu.vcd` 2,732,208,936 bytes SHA256 `96ad76fea944b8bd84307c45ae0394ea9f0aedca3a876c00ac8612002e96ae32`），使用 wavekit 0.8.3 分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `run/wave/wave_manifest.json`、`run/result.json` 与各 run 记录的清理元数据中（`purged=true`、`purged_at`、`purge_reason`），完整波形不进入交付包。

- 交付关键窗口：`run/wave/control-no-gpf.bin-{nemu,nodiff}_window.vcd`（cycles `9852..11304`）、`run/wave/control-sfence.bin-{nemu,nodiff}_window.vcd`（cycles `9855..11405`）、`run/wave/sinval-prefetchi-deadlock.bin-{nemu,nodiff}_window.vcd`（cycles `9855..10305`）；事件摘录见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`，结构化结果：`report/wave_analysis.json`。
- 波形一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），状态 `pass`。自动检查中控制程序 C5 因按 `mepc == 0x400c02fc` 判定而误报；人工复核完整波形后修正为通过并记录 M1–M4 findings。
- 死锁波形人工复核：`sinval-prefetchi-deadlock.bin-nodiff` / `-nemu` 中目标 PC `0x400c02fc` 于 cycle 10005 提交，最后提交为 cycle 10403 的 `0x400f059c`（`addi s8,s8,1`），此后至波形结束（nodiff cycle 30055 / nemu cycle 25408）无提交；iTLB `need_gpa` 自 cycle 10038 保持 1 至结束，`need_gpa_vpn=0x400f1`、`need_gpa_s2xlate=3`，`resp_gpa_refill` 全程 0；`io_ptw_req_0_valid` 最后有效于 cycle 10037；`sinval.vma` 于 cycle 10050 触发 `io_sfence_valid=1`、`io_sfence_flushPipe=0`，`flush_mmu` 在 cycle 10052 单周期脉冲但未清除 `need_gpa`；无 trap CSR 更新。
- 对照波形人工复核：`control-sfence.bin-nodiff` 在 cycle 10050 的 `sfence.vma` 置 `io_sfence_flushPipe=1`，`need_gpa` 区间 `10038..10057` 后清零（第二次 `10747..10766`），`resp_gpa_refill` 在 `10766..10904` 有效，PTW 请求持续至 cycle 10958，cycle 11105 在 ecall（`mcause=0xa`、`mepc=0x400d0008`）进入 M-mode，cycle 11518–11522 提交 `0x80000314`；`control-no-gpf.bin-nodiff` 全程 `need_gpa=0`、`resp_gpa_refill=0`，cycle 11004 进入同一 ecall trap，cycle 11422–11426 提交 `0x80000314`。
- 日志/issue 报告 `pc=0x400c02fc` 与波形提交记录分别记录：日志签名与 issue 一致，波形显示目标 PC 提交后继续进入 `0x400f0000` 并执行 sled，最终在 `0x400f059c` 后停止提交，未到达 `sfence.inval.ir`。

## 已知限制与未验证项
- 独立环境复现：由收尾流程 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本执行并写入 `validation/reproduce.json`（本说明写于收尾前，最终状态见该文件）。
- issue description 的构建命令为 `EMU_THREADS=8`、`EMU_TRACE=fst`；本次使用同 RTL commit `f2145ad6dd`、`KunminghuV2Config`、`NUM_CORES=1` 的共享 verified EMU 变体（`EMU_THREADS=0`、`EMU_TRACE=1` VCD），属构建选项差异；运行得到的 PC、instrCnt、cycleCnt、`s8` 差异与 issue 描述逐项一致。
- 原始附件仅提供 raw BIN（`sinval-prefetchi-deadlock.bin`、`control-sfence.bin`、`control-no-gpf.bin`）与共享 `.S` 源、`link.ld`、`build.sh`，无原始 ELF；包内 `.elf`/`.disasm` 由已验证 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（SHA256 `df610038ba3cb3f2781b9beb3b4f7a8d8c2b4e0806d373d99c722b6b5fbb9787` / `3af661fbbef53222945da760874e0d4ed3054a50bdd6f4d7a3c6cc0c75eb4c40` / `9cc09934a100834747818811c710fb7dc791c225772e6fe02ec2687cd3673962`，见 `case/programs/programs.json`）；`control-sfence.s` 与 `control-no-gpf.s` 仅文件头分别追加 `#define CONTROL_SFENCE 1`、`#define CONTROL_NO_GPF 1`，以等价原 `-D` 宏。
- NEMU 参考库 commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5` 来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8` 提交说明（`riscv64-xs-kmhv2-ref_defconfig`）；包内 `ready-nemu.so` 的 git blob SHA256 与该提交的 `riscv64-nemu-interpreter-so` 一致，二进制内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- 反汇编器中 `prefetch.i` 编码 `0x0005e013`/`0x00066013`/`0x0006e013`（位于 `0x400f0024`/`0x400f002c`/`0x400f0034`）被 xPack `objdump` 显示为 `ori zero,...`，属工具对 HINT 编码的反汇编显示差异，不影响执行语义。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 波形自动检查未证明完整流水线因果链（部分 C6/C7 为 `unknown`），已在 `report/wave_analysis.json:bug_consistency.unverified` 记录；根因由 RTL 源码、完整波形 `need_gpa`/PTW/flushPipe 信号与对照实验共同支撑。
- 未测试 `hstatus.VTVM=1` 的虚拟指令异常路径，也未逐一核对 `HINVAL.VVMA`/`HINVAL.GVMA` 或其他扩展与本缺陷的交互。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7307/`（`description.md`、`metadata.json`、`attachment/` 原始 BIN/`sinval-prefetchi-deadlock.S`/`link.ld`/`build.sh`/`README.md`/`SHA256SUMS`、`source/program-01..08.*` 与 `itlb-sinval-prefetchi-need-gpa-deadlock.zip`）。
- 程序与源码：`case/programs/programs.json` 记录三个同 stem 文件及 SHA256；`case/programs/bin/` 为原始附件 BIN（与重建逐字节一致）；`case/programs/src/` 为原 `.S` 源及 `build.sh`、`link.ld`；`case/programs/elf/`、`case/programs/disasm/` 为由 `.s` 重建的产物（`elf_kind=reconstructed`）。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/`、`report/wave_analysis*` 由 `scripts/wave_analyze.py`（wavekit）从完整波形派生。
- RTL 证据：XiangShan `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/frontend/icache/ICache.scala`、`IPrefetch.scala`、`src/main/scala/xiangshan/backend/decode/DecodeUnit.scala`、`src/main/scala/xiangshan/cache/mmu/TLB.scala`。
- 规范依据：RISC-V Instruction Set Manual v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
