# #7031 MMU/PTW: PtwCache L0 hit stage1 响应使用实时 l0cfs 导致 MBMC bitmap 拒绝页绕过 access fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`9c53db086a3b5bfe7a95a57e18de0e9662d64a38`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`（`artifacts/references/ready-nemu.so`，NEMU 源码 commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`，`riscv64-xs-ref_defconfig` + `CONFIG_RV_MBMC=y`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1`（SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`）
- 结论摘要：在匹配 RTL `9c53db086a` 的 KunminghuV2Config 1-core trace-enabled EMU 与启用 MBMC 的 NEMU 参考模型下，`mbmc` CSR 0xbc2 = `0x100000004`（BME=1，CMODE=0），bitmap 基址 `0x1_0000_0000` 拒绝 PA `0x80305000` 与 `0x8030d000`。`repro_ld.bin --no-diff` 中 S0 page 5 store 正确 trap，但 S1 page 5 load 未触发 access fault，HIT BAD TRAP at `pc=0x800002ac`（code 1，instrCnt=6457，cycleCnt=7017）；`repro_st.bin --no-diff` 的 store 目标未触发 fault，ABORT at `pc=0x800002c8`（code 2，instrCnt=6455，cycleCnt=7055）；`control.bin --no-diff` 两个目标访问均正确 trap，HIT GOOD TRAP at `pc=0x8000029c`（code 0，instrCnt=6463，cycleCnt=7159）。NEMU difftest 下 `repro_ld.bin` 报 `a3`/`mode`/`mstatus`/`mepc`/`mtval`/`mcause` 差异并 ABORT（instrCnt=6438，cycleCnt=6935），`repro_st.bin` 报 `Mismatch for store commits` 并 ABORT（instrCnt=6424，cycleCnt=6796），`control.bin` 无差异并 HIT GOOD TRAP（instrCnt=6463，cycleCnt=7159）。根因是 `PageTableCache.scala:829` 对 L0 hit 的 stage1 响应直接使用当前 check 级的实时 `l0cfs`，而非锁存的 `resp_res.l0.bitmapCheck.cfs`；在 MBMC bitmap 检查下 `L2TLB.scala:881` 的 `cf_equal` 将被拒绝的 sibling lane 5 标为有效，L1 DTLB 命中后绕过 access fault。

## 目录结构
- `case/`：原始 issue 元数据/描述（`issue.json`、`attachments/issue-7031/` 含描述、RTL 片段、构建/复现命令与原始附件 zip）、程序 `bin/`、`elf/`、`disasm/`、`src/` 与 `programs.json`
- `artifacts/emulator/`：包内 RTL EMU、`build.log`、`local_index.json`、`metadata.json`、`commit.txt`、`submodules.txt`、`emu.sha256`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`、`provenance.json`、`relink.log`、`build.log`、`nemu.config`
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
# 缺陷程序 repro_ld + NEMU difftest（期望 outcome=diff_mismatch，退出码 1）
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 \
  -i case/programs/bin/repro_ld.bin \
  --diff artifacts/references/ready-nemu.so -C 400000

# 缺陷程序 repro_ld --no-diff 自检（期望 outcome=bad_trap，退出码 1）
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 \
  -i case/programs/bin/repro_ld.bin --no-diff -C 200000

# 缺陷程序 repro_st + NEMU difftest（期望 store commit mismatch，退出码 1）
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 \
  -i case/programs/bin/repro_st.bin \
  --diff artifacts/references/ready-nemu.so -C 400000

# 对照程序 control + NEMU difftest（期望 outcome=good_trap，退出码 0）
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 \
  -i case/programs/bin/control.bin \
  --diff artifacts/references/ready-nemu.so -C 400000
```
- 期望输出签名：`repro_ld --diff` 中 NEMU 记录 `isa mbmc check failed, vaddr=0x000000008060d000, paddr=0x000000008030d000, len=0x8, type=0x1, mode=0x1`，随后 difftest 报 `a3 different ... right = 0x0, wrong = 0x5a5a00008030d000`、`mstatus`/`mepc`/`mtval`/`mcause`/`mode` 差异并 `ABORT at pc = 0x80000094`（instrCnt=6438，cycleCnt=6935）；`repro_ld --no-diff` 打印 `HIT BAD TRAP at pc = 0x800002ac`（instrCnt=6457，cycleCnt=7017）；`repro_st --diff` 报 `Mismatch for store commits`（REF pc `0x80000234`、DUT pc `0x80000240`，addr `0x80305000`）并 `ABORT at pc = 0x8000005c`（instrCnt=6424，cycleCnt=6796）；`repro_st --no-diff` 打印 `ABORT at pc = 0x800002c8`（instrCnt=6455，cycleCnt=7055）；`control` 打印 `HIT GOOD TRAP at pc = 0x8000029c`（instrCnt=6463，cycleCnt=7159）。
- 超时/周期上限：`--no-diff` 使用 `-C 200000`，difftest 使用 `-C 400000`，单次超时 1800s（difftest 3600s）。
- 快速复跑命令不生成完整波形；历史完整波形采集与清理元数据见下文“波形分析”章节。复跑时需保持 `case/programs/bin/`、`artifacts/emulator/` 与 `artifacts/references/` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`、`semantic_verdict=matches_issue`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 `核心bug` 一行根因、RTL 分析、RISC-V 规范分析、AI 语义复核）
- 运行记录：
  - `run/runs/repro_ld.bin-nodiff/emu.log`（`outcome=bad_trap`，exit 1，L27926 `HIT BAD TRAP at pc = 0x800002ac`，L27927 instrCnt=6457，cycleCnt=7017）
  - `run/runs/repro_st.bin-nodiff/emu.log`（`outcome=unknown_exit`，exit 1，L8 `ABORT at pc = 0x800002c8`，L9 instrCnt=6455，cycleCnt=7055）
  - `run/runs/control.bin-nodiff/emu.log`（`outcome=good_trap`，exit 0，L27926 `HIT GOOD TRAP at pc = 0x8000029c`，L27927 instrCnt=6463，cycleCnt=7159）
  - `run/runs/repro_ld.bin-nemu/emu.log`（`outcome=diff_mismatch`，exit 1，L44 `[14] exception pc 0000000080000238 inst 01d9b023 cause 0000000000000007`，L64 `isa mbmc check failed, vaddr=0x000000008060d000, paddr=0x000000008030d000`，L88 REF `mcause=5 mepc=0x80000244 mtval=0x8060d000`，L187–192 difftest 差异，L193 `ABORT at pc = 0x80000094`，L194 instrCnt=6438，cycleCnt=6935）
  - `run/runs/repro_st.bin-nemu/emu.log`（`outcome=unknown_exit`，exit 1，L12 `Mismatch for store commits`，L13–15 REF/DUT store commit 对照，L16 `ABORT at pc = 0x8000005c`，L17 instrCnt=6424，cycleCnt=6796）
  - `run/runs/control.bin-nemu/emu.log`（`outcome=good_trap`，exit 0，`diffs=[]`，L27928 `HIT GOOD TRAP at pc = 0x8000029c`，L27929 instrCnt=6463，cycleCnt=7159）
- EMU 证据：`artifacts/emulator/build.log` 记录 `CONFIG=KunminghuV2Config`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=16`、`WITH_CHISELDB=1`、`--enable-difftest`、`exit=0`、`[CommitIDModule] SHA=9c53db086a; dirty=0`；运行时 marker 为 `Core  0's Commit SHA is: 9c53db086a, dirty: 0`
- 原始证据：`case/attachments/issue-7031/description.md`、`case/attachments/issue-7031/source/`（`program-01..04.scala` RTL 片段、`program-05.txt` 构建命令、`ptwcache-l0-cf.zip`）、`case/issue.json`
- RTL 根因证据：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:528,553,566,598,605,610,692,696,739,829`、`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:713,719,848,880-881`、`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:220`、`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:166-167,1257-1259` @ `9c53db086a`
- 判定依据：精确 RTL/配置/核数匹配、issue 失败签名逐项复现、对照程序正确、AI 语义复核为有效运行时 RTL bug、规范分析 `not_covered`（MBMC 自定义扩展）、波形一致性 `consistent`（high，含人工复核修正）。

## RISC-V 规范分析
已完成规范分析，总体判定 `not_covered`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（手册 Privileged Architecture v20260120，经 `/xs-riscv-manual` 核验为最新正式版）。

- F1 Volume II §2.1 CSR Address Mapping Conventions（手册第 15 页 / PDF 第 22 页，`not_covered`）：标准将 CSR 地址 0xBC0–0xBFF 划为 Custom read/write；`mbmc` CSR 0xbc2 位于该自定义段，标准手册检索 `mbmc` 匹配 0 页，未定义 MBMC/bitmap check 语义，因此标准不规定 bitmap 拒绝的页必须触发何种异常。实现自身契约（`PageTableWalker.scala:166-167,1257-1259` 与 NEMU `paddr.c:317-327`）将 bitmap 拒绝映射为 access fault。
- F2 Volume II §3.1 Machine-Level CSRs（手册第 50 页 / PDF 第 57 页，`compliant`）：已发生的 access fault 使用标准 cause 5/7 编码。
- F3 Volume II §3.7 Physical Memory Protection（手册第 72 页 / PDF 第 79 页，`compliant`）：权限拒绝映射为 load/store access-fault 与标准语义一致（仅作异常类别对照，本测试未配置 PMP 拒绝）。
- F4 Volume II §3.6 Physical Memory Attributes（手册第 64 页 / PDF 第 71 页，`compliant`）：物理属性检查失败归类为 access-fault 而非 page fault。
- F5 Volume II §3.1.16 Machine Trap Value (mtval) Register（手册第 52 页 / PDF 第 59 页，`compliant`）：已发生 access fault 的 mtval 写入 faulting VA（NEMU `0x8060d000`，DUT `0x80605000`）。
- F6 Volume II §3.1.6.4 Memory Privilege in mstatus Register（手册第 35 页 / PDF 第 42 页，`compliant`）：标准 M-mode 检查条款只覆盖 PMP/PMA/mseccfg；自定义 bitmap check 不在标准条款覆盖范围内。

## 波形分析
完整波形在分析期间采集于 `run/wave_full/`（6 个 run：`repro_ld.bin-nodiff.vcd` 1,584,554,670 bytes SHA256 `2baf33fc113853ea019e83634d15066b28013a51d68faf471c0913cfeba098e2`；`repro_st.bin-nodiff.vcd` 1,592,459,276 bytes SHA256 `9f0765a0b0448525b21408083647ebcf03a972f172122f487fe67ba2d763c1d0`；`control.bin-nodiff.vcd` 1,614,434,604 bytes SHA256 `216d078c6048c30968ea9a008a94044749a7621fdcc2fb4a5bfbf91c62b4b8f3`；`repro_ld.bin-nemu.vcd` 1,566,754,025 bytes SHA256 `fce471dbe9e867fe41c0df323ed6cf36d554ce1ed51553fc8476af8734838641`；`repro_st.bin-nemu.vcd` 1,537,741,718 bytes SHA256 `08ffc8b77681def509242578b82f0500ad59997528095dc8e5f11c0d1d70b5cc`；`control.bin-nemu.vcd` 1,614,428,229 bytes SHA256 `be2e70d6988c569eeac786528d12a132216783fbc5a5984d7f5e922ee7110e65`），使用 wavekit 0.8.3 分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `run/wave/wave_manifest.json`、`run/result.json` 与各 run 记录的清理元数据中（`purged=true`、`purged_at`、`purge_reason=wave_analysis_report_written`），完整波形不进入交付包。

- 交付关键窗口：`run/wave/repro_ld.bin-nemu_window.vcd`（cycles `6688..6989`）、`run/wave/repro_ld.bin-nodiff_window.vcd`（cycles `6688..7072`）、`run/wave/repro_st.bin-nemu_window.vcd`（cycles `6688..6850`）、`run/wave/repro_st.bin-nodiff_window.vcd`（cycles `6735..7109`）、`run/wave/control.bin-nemu_window.vcd` 与 `run/wave/control.bin-nodiff_window.vcd`（cycles `6767..7214`）；事件摘录见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`，结构化结果：`report/wave_analysis.json`。
- 波形一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），5 个 run 的 C1–C5 为 `pass`，`repro_st.bin-nemu` 为 `partially_consistent`（C1–C4 通过；C5 因其在 store commit mismatch 后立即 ABORT，窗口内未产生 trap CSR 快照）。人工复核 `repro_ld.bin-nemu`：自动 C6 只比较 trap 入口快照，未包含 mret 后的 CSR 快照；窗口波形显示 cycle 6870（trap 入口）`mstatus=0x40a00000800`、`mepc=0x80000238`、`mcause=0x7`、`mtval=0x80605000`，cycle 6930 `mepc=0x8000023c`，cycle 6938（mret 返回 S-mode）`mstatus=0x0a00000080`、`privilegeMode=0x1`，与 difftest wrong `mstatus=0xa00000080` 一致，已在 `report/wave_analysis.json` 中修正并记录 M1 finding；无矛盾项，C7/部分 C6 的 `unknown` 作为证据限制记录。

## 已知限制与未验证项
- 独立环境复现：由收尾流程 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本执行并写入 `validation/reproduce.json`（本说明写于收尾前，最终状态见该文件）。
- issue description 的 EMU 参数未指定 `EMU_THREADS` 与波形格式；本次使用同 RTL commit `9c53db086a`、`KunminghuV2Config`、`NUM_CORES=1` 的共享 verified EMU 变体（`EMU_THREADS=16`、`EMU_TRACE=1` VCD，`difftest=1`），属构建选项差异；运行结果与 issue 描述一致。
- 原始附件仅提供 raw BIN（`repro_ld.bin`、`repro_st.bin`、`control.bin`）与共享 `repro.S`、`build.sh`，无原始 ELF；包内 `.elf`/`.disasm` 由已验证 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`repro_ld.bin` SHA256 `a3d93d670a917a192eddbce3be33c1b1b3740e63ad280ab2e81cce570517b756`，`repro_st.bin` SHA256 `47d19bbe90f1f2e30630e7b802f3edb3ee56cbc188981c94579de9cc70ee5756`，`control.bin` SHA256 `cfa6f0f95da5b1b5037576bad767d25957ae044932d8a775b16cb31b7ce39bfe`）；`repro_st.s` 仅文件头追加 `#define SKEW 1`，`control.s` 仅文件头追加 `#define CTL_SEP 1`，以等价原 `-DSKEW`/`-DCTL_SEP`。
- NEMU 参考库由源码 commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e` 配合 `riscv64-xs-ref-mbmc_defconfig`（含 `CONFIG_RV_MBMC=y`）构建；初次构建的静态 NEMU 在 difftest 退出 `dlclose` 时因 GCC 13.3.0 静态 libstdc++ 的 `std::ios_base::Init::~Init()` 崩溃，包内 `ready-nemu.so` 为相同对象加 `-Wl,-z,nodelete` 重链，SHA256 `c40a0452ede258017b61914f2de5a3de955cf8df2c9304096300410093a0d844`；重链原因、日志与验证记录见 `artifacts/references/provenance.json` 与 `relink.log`。NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证，故 `commit_verified=false`、`provenance_verified=true`。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- `repro_st.bin-nemu` 在 store commit mismatch 后立即 ABORT，波形窗口内无 trap CSR 快照；其行为由 `repro_st.bin --no-diff` 退出码与 difftest 日志共同确认。
- 波形自动检查未提供完整流水线微架构因果链（C6/C7 部分 `unknown`），已在 `report/wave_analysis.json:bug_consistency.unverified` 记录；根因由 RTL 源码、波形 CSR 值与对照实验共同支撑。
- 标准手册未定义 MBMC/bitmap check；未找到 XiangShan MBMC 的正式规范文档，实现契约依据 RTL 源码与 NEMU 参考实现。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7031/`（`description.md`、`metadata.json`、`attachment/` 原始 BIN 与 `repro.S`/`build.sh`/`README.md`/`SHA256SUMS`、`source/program-01..05.*` 与 `ptwcache-l0-cf.zip`）。
- 程序与源码：`case/programs/programs.json` 记录三个同 stem 文件及 SHA256；`case/programs/bin/` 为原始附件 BIN（与重建逐字节一致）；`case/programs/src/` 为原 `repro.S` 源（`repro_st.s` 追加 `#define SKEW 1`，`control.s` 追加 `#define CTL_SEP 1`）与 `build.sh`；`case/programs/elf/`、`case/programs/disasm/` 为由 `.s` 重建的产物（`elf_kind=reconstructed`）。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/`、`report/wave_analysis*` 由 `scripts/wave_analyze.py`（wavekit）从完整波形派生。
- RTL 证据：XiangShan `9c53db086a3b5bfe7a95a57e18de0e9662d64a38` 的 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`、`L2TLB.scala`、`MMUBundle.scala`、`PageTableWalker.scala`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
