# #7266 IPrefetch s1 `itlbFlushPipe` is wired to the IFU blocking iTLB port; a legal PBMT=NC `jalr` commits `mcause=12` — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`（issue Environment 未写 `NUM_CORES`，由精确匹配该 commit/config 的共享 verified trace-enabled 索引行与 `artifacts/emulator/build.log` 的 `NUM_CORES=1` 确认）
- 参考模型：`nemu`（`artifacts/references/ready-nemu.so`，NEMU commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，`riscv64-xs-kmhv2-ref_defconfig`；`commit_verified=false`，`provenance_verified=true`，来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，其 `riscv64-nemu-interpreter-so` blob SHA256 与包内库一致）；同目录另提供 `ready-spike.so` 作兼容性诊断（见已知限制）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（trace=vcd，difftest=1，EMU_THREADS=0；SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 结论摘要：在匹配 RTL `f2145ad6dd` 的 KunminghuV2Config 1-core trace-enabled EMU 上，`repro.bin --no-diff` 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001`，随后 `HIT GOOD TRAP at pc = 0x800002b8`（instrCnt=5,491，cycleCnt=108,303，`bpu_s1_flush=521`）；NEMU difftest 在提交 PC `0x010000040e` 报 mode/mepc/mtval/mcause 差异（另有参考版本差异导致的 mstatus 行）并 `ABORT at pc = 0x10000040e`（instrCnt=4,261，cycleCnt=102,154，exit=1），与 issue 的 trap/diff 签名一致。根因是 `IPrefetch.scala:470-474` 在 BPU stage-3 s1 flush 时拉高 `itlbFlushPipe`，`Frontend.scala:177-184` 将其广播到包括阻塞式 `ifu.io.iTLBInter` 在内的全部 iTLB 端口；程序在 S-mode Sv39 下使用合法 PBMT=NC 叶 PTE 对 `PC[2:0]==6` 的 32 位非 RVC `ret`（VA `0x10000041e`）取指，`IFU.scala:764-765` 进入阻塞重译路径；`TLB.scala:701-714` 在 `flush_pipe` 下伪造 `pf.instr=1`、`pbmt=0` 响应，`IFU.scala:782-791` 合并异常后以 page fault 优先提交，最终产生非法的 `mcause=12`、`mepc=0x10000041e`、`mtval=0x100000420`。

## 目录结构
- `case/`：原始 issue 元数据/描述（`issue.json`、`attachments/issue-7266/` 含 `description.md`、`metadata.json`、`attachment/` 原始 BIN/`repro.S`/`link.ld`/`Makefile`/`README.md`、`source/` RTL 片段与 zip）、程序 `bin/`、`elf/`、`disasm/`、`src/` 与 `programs.json`
- `artifacts/emulator/`：包内 RTL EMU、`build.log`、`local_index.json`、`metadata.json`、`commit.txt`、`submodules.txt`、`difftest_profile.json`、`emu.sha256`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so` 与诊断用 `ready-spike.so`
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
# 缺陷程序 --no-diff（期望 good_trap 且打印 SPURIOUS_TRAP/BUG_HITS=1，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/repro.bin --no-diff -C 250000 --force-dump-result

# 缺陷程序 + NEMU difftest（期望 diff_mismatch，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/repro.bin --diff artifacts/references/ready-nemu.so -C 250000

# Spike 参考库兼容性诊断（期望在第一条提交后 tinfo 差异 ABORT，退出码 1；非 issue 复现证据）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/repro.bin --diff artifacts/references/ready-spike.so -C 250000
```
- 期望输出签名：`--no-diff` 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001`，`HIT GOOD TRAP at pc = 0x800002b8`（instrCnt=5,491，cycleCnt=108,303）；NEMU difftest 在 `pc = 0x010000040e` 报 `mode right=0x1/wrong=0x3`、`mepc right=0x80000144/wrong=0x10000041e`、`mtval right=0x0/wrong=0x100000420`、`mcause right=0x0/wrong=0xc`（另有 `mstatus` 行），`Core 0: ABORT at pc = 0x10000040e`（instrCnt=4,261，cycleCnt=102,154）；Spike 诊断在首条提交后报 `tinfo different ... right=0x40, wrong=0x1000040` 并 ABORT（instrCnt=1，cycleCnt=1,089）。
- 超时/周期上限：所有运行均使用 `-C 250000`；原始采集运行单次超时 28800s，`--no-diff` 实际约 3820s、NEMU difftest 约 4121s、Spike 诊断约 167s。快速复跑命令不生成完整波形；历史完整波形采集与清理元数据见下文“波形分析”章节。复跑时需保持 `case/programs/bin/`、`artifacts/emulator/` 与 `artifacts/references/` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 `核心bug` 一行根因、RTL 分析、RISC-V 规范分析、AI 语义复核）
- 运行记录：
  - `run/runs/repro.bin-nodiff/emu.log`（`outcome=good_trap`，exit 0，L1-L2 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420` 与 `BUG_HITS=0000000000000001`，L16 `prefetcher: bpu_s1_flush, 521`，L27921 运行时 commit marker `f2145ad6dd, dirty: 0`，L27924-L27925 `HIT GOOD TRAP at pc = 0x800002b8`、instrCnt=5,491、cycleCnt=108,303）
  - `run/runs/repro.bin-nemu/emu.log`（`outcome=diff_mismatch`，exit 1，L4 commit marker，L184-L188 在 `pc = 0x010000040e` 报 mode/mstatus/mepc/mtval/mcause 差异，L189 `Core 0: ABORT at pc = 0x10000040e`，L190 instrCnt=4,261、cycleCnt=102,154）
  - `run/runs/repro.bin-spike/emu.log`（`outcome=diff_mismatch`，exit 1，L4 commit marker，L49 `tinfo different at pc = 0xfffeb5ea4c67e9b6, right = 0x40, wrong = 0x1000040`，L50 `ABORT at pc = 0xfffeb5ea4c67e9b6`，L51 instrCnt=1、cycleCnt=1,089；首条提交后即失败，仅作诊断）
- EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=KunminghuV2Config`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=0`、`WITH_CHISELDB=1`、`--enable-difftest`、`exit=0`、`[CommitIDModule] SHA=f2145ad6dd; dirty=0`；运行时 marker 为 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`（`run/runs/repro.bin-nodiff/emu.log` L27921）。
- 原始证据：`case/attachments/issue-7266/description.md`、`case/attachments/issue-7266/source/`（RTL 片段与原始附件 zip）、`case/attachments/issue-7266/attachment/`（原始 `repro.bin`、`repro.S`、`link.ld`、`Makefile`、`README.md`）、`case/issue.json`
- 程序重建：原始附件仅提供 raw BIN 与 `repro.S`，无原始 ELF；`case/programs/elf/repro.elf` 与 `case/programs/disasm/repro.disasm` 由 `case/programs/src/repro.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`cmp -s` 返回 0，SHA256 `2d408885333cf6334ef844b4fd5aa231e6aedad2885ff203a8c7180f1607e5bf`），详见 `case/programs/programs.json`。
- RTL 根因证据：`src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:470-474`、`src/main/scala/xiangshan/frontend/Frontend.scala:177-184`、`src/main/scala/xiangshan/frontend/IFU.scala:764-765,782-791,851-860`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:701-714` @ `f2145ad6dd`
- 判定依据：精确 RTL/配置/核数匹配、issue 失败签名逐项复现、AI 语义复核为有效运行时 RTL bug、规范分析 `violation`（合法 PBMT=NC 叶 PTE 取指不得产生 page fault）、波形一致性 `consistent`（high，含人工因果复核）。

## RISC-V 规范分析
已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（手册 v20260120，经 `/xs-riscv-manual` 核验为最新正式版）。

- F1 Volume II §12.4 / §12.8（印刷页 136 / PDF 第 143 页、印刷页 141 / PDF 第 148 页，`violation`）：Sv39 叶 PTE 的 bits 62-61 在 `menvcfg.PBMTE=1` 下编码 PBMT，Table 43 定义值 1=NC；bits 60-54 为保留位，bits 62-61=3 才是保留值。程序的 `0xcf | (1<<61)` 是合法可执行叶 PTE，PBMT=NC 不是 page-fault 条件，但 DUT 在 `0x10000041e` 报 `mcause=12`。
- F2 Volume II §3.1.15 / §12.1.8（印刷页 50 / PDF 第 57 页、印刷页 120–121 / PDF 第 127–128 页，`violation`）：mcause/scause 表定义 code 12=`Instruction page fault`、code 1=`Instruction access fault`、code 9=`Environment call from S-mode`。合法取指却提交 `mcause=0xc`，异常原因码与实际条件不符。
- F3 Volume II §3.6 / §3.7（印刷页 64 / PDF 第 71 页、印刷页 72 / PDF 第 79 页，`violation`）：PMA 违例应为 access-fault（cause 1），PMP 无执行权限也应为 instruction access-fault；程序 `pmpcfg0=0x1f` 全允许、目标 PA `0x8002041e` 是普通主存，DUT 却报 cause 12，说明该异常既不是合法翻译失败也不是 PMA/PMP 拒绝，而是 iTLB flush 路径伪造的 page fault。
- 未确认项：`mtval=0x100000420` 落在 32 位 `ret`（`0x10000041e`–`0x100000421`）内部，§12.1.9 允许取指 page fault 的 stval/mtval 指向导致异常的指令片段，因此不单独判为违规；规范未定义微架构 `flushPipe`/`itlbFlushPipe`/`needResend` 内部握手，其机制依据 exact-commit RTL 与波形确认。

## 波形分析
完整波形在分析期间采集于 `run/wave_full/`（3 个 run：`repro.bin-nodiff.vcd` 20,517,271,033 bytes SHA256 `ad800a8ec2c15242d10d6b4b0b598d7a4275e44cde6189da51df9ab1965fd8f0`；`repro.bin-nemu.vcd` 19,355,332,923 bytes SHA256 `f9a7eb9962ad979bb3c072d2e6a9ba74ac759b38d460889b331c135dc2cc6dc8`；`repro.bin-spike.vcd` 291,458,634 bytes SHA256 `d5a0918211edc12a020fca7f970475104e17f4de06c3e021c8b214fca2c7e67a`，均 `complete=true`），使用 wavekit 0.8.3 分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `run/wave/wave_manifest.json`、`run/result.json` 与各 run 记录的清理元数据中（`purged=true`、`purged_at`、`purge_reason`），完整波形不进入交付包。

- 交付关键窗口：自动窗口 `run/wave/repro.bin-nodiff_window.vcd` / `run/wave/repro.bin-nemu_window.vcd`（cycles `88545..91545`）、`run/wave/repro.bin-spike_window.vcd`（cycles `643..1143`）；人工补充因果窗口 `run/wave/repro.bin-nodiff_causal_window.vcd`（cycles `102180..102215`）与 `run/wave/repro.bin-nemu_causal_window.vcd`（cycles `102180..102208`），含 `IPrefetch`/`iTLB`/`IFU`/`backend redirect` 额外信号；事件摘录见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`，结构化结果：`report/wave_analysis.json`。
- 波形一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），状态 `pass`，`contradictions=[]`。自动检查中 nodiff/NEMU 的 C1、C2、C4、C5、C6 均为 `pass`；C3 为 `unknown`（反汇编按物理地址布局，目标 PC 为虚拟地址，对应 PA `0x8002041e` 的 `ret`，非矛盾）；C7 为 `unknown`（程序无 RESULT 自检行，波形 UART 未匹配到可比较文本，输出由 `emu.log` L1-L2 提供）；Spike 诊断运行 C4-C7 为 `unknown`。
- 人工因果复核：nodiff 与 NEMU 完整波形在 `cycle=102192` 观察到唯一一次 `prefetcher.io_itlbFlushPipe=1`（`s1_valid=1`、`s1_flush=1`、`from_bpu_s1_flush_probe=1`、`io_flushFromBpu_s3_valid=1`）与 `itlb.req_out_v_2=1`（`req_out_2_vaddr=0x100000420`）及 `ifu.needResend=1` 重合；`itlb.io_flushPipe_0/1/2=1`；同周期 TLB 返回 `resp_valid=1`、`resp_bits_excp_0_pf_instr=1`、`resp_bits_pbmt_0=0`、`resp_bits_paddr_0=0x80020420`，IFU 收到 `tlb_exception=1`；`cycle=102193` `ifu.mmio_exception=1`、`mmio_state=0xa`；`cycle=102204` trap CSR 更新为 `mcause=0xc`、`mepc=0x10000041e`、`mtval=0x100000420`、`mstatus=0x40a00000800`、`privilegeMode=0x3`；`cycle=102205` backend redirect 有效且 `target=0x80000244`（`mtvec`）。该因果链与日志 L1-L2/L184-L190 一致。

## 已知限制与未验证项
- 独立环境复现：由收尾流程 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本执行并写入 `validation/reproduce.json`（本说明写于收尾前，最终状态见该文件）。
- issue Environment 给出 branch/commit/CONFIG，未写 `NUM_CORES`；本包使用同 commit/config 的共享 verified trace-enabled EMU 行 c1（th0），并由 `artifacts/emulator/build.log` 的 `NUM_CORES=1` 确认。issue 的构建命令未完整保留时，EMU_THREADS=0、EMU_TRACE=1（VCD）属共享构建变体，运行得到的 trap/diff 签名与 instrCnt/cycleCnt 与 issue 描述一致。
- 原始附件仅提供 raw BIN（`repro.bin`，142,302 字节，加载地址 `0x80000000`）与 `repro.S`、`link.ld`、`Makefile`、`README.md`，无原始 ELF；包内 `.elf`/`.disasm` 由已验证 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`cmp -s` 返回 0，SHA256 `2d408885333cf6334ef844b4fd5aa231e6aedad2885ff203a8c7180f1607e5bf`，见 `case/programs/programs.json`）；重建必须使用 binutils 2.42 的 `riscv64-unknown-linux-gnu-as` 以保持 `.nc_text` 尾部零填充（更新 binutils 会改变末尾 198 字节）。
- NEMU 参考库 commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5` 来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8` 提交说明（`riscv64-xs-kmhv2-ref_defconfig`）；包内 `ready-nemu.so` 的 git blob SHA256 与该提交的 `riscv64-nemu-interpreter-so` 一致，二进制内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- NEMU 路额外报告一行 `mstatus different`（`right=0x0000000a00000080, wrong=0x0000040a00000800`），属参考库版本差异；issue 描述的核心 diff 签名（mode/mepc/mtval/mcause）与 ABORT 均复现。
- 共享 `ready-spike.so` 的 Spike 诊断运行在第一条提交后即因 `tinfo` trigger-CSR 差异（`right=0x40, wrong=0x1000040`）ABORT，未进入程序主体，与 issue 描述的 mcause/mepc/mtval 差异不同；该运行保留在 `run/runs/repro.bin-spike` 并明确标记为诊断，不作为复现成功证据。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 波形自动检查未证明完整流水线因果链（C3/C7 为 `unknown`，Spike 为诊断运行），已在 `report/wave_analysis.json:bug_consistency.unverified` 记录；根因由 exact-commit RTL 源码、完整波形 `itlbFlushPipe`/`req_out_v_2`/`needResend`/`pf.instr`/`pbmt`/trap CSR 信号与人工因果复核共同支撑。
- 仅验证附件程序使用的 PBMT=NC 叶映射，未覆盖其他 PBMT 编码、其他特权级或两阶段翻译组合；`mmio_state` 数字编码未在规范或源码注释中定义为公开枚举，仅按波形值记录。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7266/`（`description.md`、`metadata.json`、`attachment/` 原始 `repro.bin`/`repro.S`/`link.ld`/`Makefile`/`README.md`、`source/` RTL 片段与原始附件 zip）。
- 程序与源码：`case/programs/programs.json` 记录同 stem 文件及 SHA256；`case/programs/bin/` 为原始附件 BIN（与重建逐字节一致）；`case/programs/src/` 为原 `repro.s` 及 `build.sh`、`link.ld`；`case/programs/elf/`、`case/programs/disasm/` 为由 `.s` 重建的产物（`elf_kind=reconstructed`）。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/`、`report/wave_analysis*` 由 `scripts/wave_analyze.py`（wavekit）从完整波形派生，人工因果窗口同样由 wavekit 从完整波形派生并登记在 `run/wave/wave_manifest.json`。
- RTL 证据：XiangShan `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala`、`src/main/scala/xiangshan/frontend/Frontend.scala`、`src/main/scala/xiangshan/frontend/IFU.scala`、`src/main/scala/xiangshan/cache/mmu/TLB.scala`。
- 规范依据：RISC-V Instruction Set Manual v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
