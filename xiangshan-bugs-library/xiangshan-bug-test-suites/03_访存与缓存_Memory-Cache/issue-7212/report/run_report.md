# #7212 带程序复现 · reproduced

核心bug:跨页 PMA→PBMT=NC 非对齐 load/store 拆分后，无异常 head 与触发 AddrMisaligned 的 4 KiB 对齐 NC tail 在 S3 拼接时，LoadUnit/StoreUnit 仅按 head 是否存在异常选择异常地址，错误取用 tail 的 fullva（0x...2000）写入 exceptionInfo/mtval，使 cause 4/6 报告页对齐尾页地址而非指令非对齐有效虚拟地址。

## 结论

- Issue #7212：`[BUG] LSU: cross-page PMA -> Svpbmt NC misaligned load/store reports 4 KiB page-aligned tail address in xtval on AddrMisaligned`
- 判定：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`
- 语义判定：`matches_issue`；确定性结果：`reproduced`；程序自检：`good_trap`
- 输入：issue 描述与元数据从原始 issue 目录只读摄取并复制到 `case/attachments/issue-7212/`；issue 无 archive 附件，复现所需文件从 issue 指向的 gist 原始 URL 逐文件下载（gist API 请求超时，未取得 gist 元数据）。
- 结论仅基于包内已检查文件、EMU 运行日志、完整波形与官方 RISC-V 手册核验。

## Issue 与匹配 RTL

- 来源元数据：`case/attachments/issue-7212/metadata.json`；issue 状态 `open`，创建时间 `2026-12-13T08:35:29Z`，labels 包含 `module: memory`、`version: kunminghu-v2`、`version: kunminghu-v3`，`has_comments=false`。
- 目标 RTL commit：`47611becf66bebe8e48856b1accb5993ba71ff23`（`kunminghu-v3` HEAD，`DefaultConfig`）。issue 还指出全核 XSTop 在 `3c75c53c90` 上复现且 head/tail fullva 拼接逻辑一致；本包选用 issue 给出的最新验证 commit `47611...`。
- 精确匹配 EMU：`artifacts/emulator/emu-47611becf66bebe8e48856b1accb5993ba71ff23`
  - embedded commit `47611becf6`, dirty `0`；运行期 marker `Core 0's Commit SHA is: 47611becf6, dirty: 0`（`run/runs/repro-misaligned-pbmt-selfcheck/emu.log` 第 35291 行）
  - config `DefaultConfig`，NUM_CORES `1`，trace `vcd=1`，threads `16`，difftest build flag `1`，chiseldb `1`，constantin `0`
  - SHA256 `895ca6a9e756b5fb5469a65a205b0e0df195653fcc84cc46821f301b6423baa2`，大小 346,491,184 bytes，索引状态 `verified`；证据见 `artifacts/emulator/{metadata.json,local_index.json,commit.txt,emu.sha256,submodules.txt,build.log}`
  - `build.log` 关键行：worktree checkout `47611...`（L9/L14）、`make ... NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=16 WITH_CHISELDB=1 WITH_CONSTANTIN=0 USER_LDFLAGS=-static -j16`（L250）、mill 构建（L254）、`[CommitIDModule] SHA=47611becf6`（L2620）、`exit=0 timeout=0`/`build_exit=0`（L5006/L5007）。
- 未修改共享 `artifacts/emu/`、`artifacts/legacy-build/` 或 issue 输入目录；无须 `/xs-static-emu` 预构建。

## 程序构造与重建

- issue 未提供原始可执行附件；程序由 gist `repro_misaligned_pbmt.S` 构造（gist `e89e9d51e15a8d9296341ca46cf9e6c3`，原始文件保存在 `case/attachments/issue-7212/gist/`）。保留 Sv39、`menvcfg.PBMTE=1`、PMP、8 个 case 与 trap 记录逻辑，并增加 UART 签名打印与 `E 000` 后 `HIT GOOD TRAP` 退出路径。
- 程序固定同 stem 四件套：
  - `case/programs/bin/repro_misaligned_pbmt.bin`（892 bytes，SHA256 `2ed04841a0e17e1ade45e0401157cda6594b54cc172093e3a04b45721bea62c9`）
  - `case/programs/elf/repro_misaligned_pbmt.elf`（13,888 bytes，SHA256 `7282f57dc40d1bf042ca566bcdb7f79ebfd75a8ebe659e45d435e3fa9e378a79`）
  - `case/programs/disasm/repro_misaligned_pbmt.disasm`（12,062 bytes，SHA256 `474c1760e7c359ce900ef56f2e896be3494e2c01e1dad6d5e6337ae423661d12`）
  - `case/programs/src/repro_misaligned_pbmt.s`（SHA256 `d0d5fc76deff258fd8b53538e53548ea93164bc830878c454311f9b4317ba043`）
- 构造/构建来源位于 `case/programs/src/build.sh`（SHA256 `3e45b539a367f9d6c266c6aec05adcf5535cb4a5362b6d773e51c42406be71be`）和 `case/programs/src/link.ld`（SHA256 `5448a5ceb83148fdccbdd60be5ee7667a30f7aa4946583c6fd87cbefbd9ab82a`）。`programs.json` 记录 `kind=built`、`origin=constructed/adapted ...`、`elf_kind=constructed`；在 `/dev/shm` 两个独立输出目录用 `build.sh` 重建，BIN/ELF/disasm 三者逐字节一致（`rebuild.bin_byte_identical=true`、`cmp_s_bin=true`）。
- 关键反汇编（工具链 `clang-19` + `riscv64-linux-gnu-ld` + `llvm-objcopy-19` + `riscv64-unknown-elf-objdump`，`-march=rv64gc -mabi=lp64d -mno-relax`）：
  - `0x8000015c ld t3,0(a0)`（C1）
  - `0x80000188 sd t3,0(a0)`（C2）
  - `0x80000194 lh t3,0(a0)`（C3）
  - `0x800001a0 sh t3,0(a0)`（C4）
  - `0x800001ac ld t3,0(a0)`（C5）
  - `0x800001b8 ld t3,0(a0)`（C6）
  - `0x800001c4 sd t3,0(a0)`（C7）
  - `0x800001f4 ld s1,0(a0)`、`0x800001fc ld s2,0(a0)`、`0x80000200 ecall`（C8/退出）
- 程序内存场景：M-mode `0x80000000` 启动，PMP entry 7 覆盖内存，置 `menvcfg.PBMTE`（bit62），Sv39 映射 VA `0x0000`→PA `0x80020000`（PMA）、`0x1000`→`0x80021000`（PMA）、`0x2000`→`0x80022000`（PBMT=NC, bit61）、`0x3000`→`0x80023000`（PMA）、`0x4000` 未映射；S-mode 执行探针，M-mode trap recorder 记录 `{mcause, mtval}` 并经 UART 输出。

## 运行命令与结果

- run id：`repro-misaligned-pbmt-selfcheck`；命令数组（`run/runs/repro-misaligned-pbmt-selfcheck/command.json`）：
  - `artifacts/emulator/emu-47611becf66bebe8e48856b1accb5993ba71ff23`
  - `-i case/programs/bin/repro_misaligned_pbmt.bin`
  - `--no-diff`
  - `-C 30000`
  - `--dump-wave-full`
  - `--wave-path=run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`
- 结果（`run/runs/repro-misaligned-pbmt-selfcheck/result.json`）：`outcome=good_trap`、`exit_code=0`、`timed_out=false`、`duration_seconds=92.046`；`instrCnt=1885`、`cycleCnt=19831`、`HIT GOOD TRAP at pc = 0x80000324`；无 difftest 分叉（`--no-diff`，`reference=null`，`diffs=[]`）。
- UART 实际输出（来自 `run/runs/repro-misaligned-pbmt-selfcheck/emu.log`，与波形 `run/wave/text/repro-misaligned-pbmt-selfcheck_events.txt` `[uart output]` 一致）：
  ```text
  C1 04 00002000
  C2 06 00002000
  C3 04 00002000
  C4 06 00002000
  C5 04 00002ffd
  C6 0d 00004000
  C7 0f 00004000
  C8 deadbeefcafebabe 0000000000000000
  E 000
  ```
- 与 issue 对照：
  - C1 期望 `(4,0x1ffd)`，实际 `(4,0x2000)` —— 复现缺陷
  - C2 期望 `(6,0x1ffd)`，实际 `(6,0x2000)` —— 复现缺陷
  - C3 期望 `(4,0x1fff)`，实际 `(4,0x2000)` —— 复现缺陷
  - C4 期望 `(6,0x1fff)`，实际 `(6,0x2000)` —— 复现缺陷
  - C5 对照期望/实际均 `(4,0x2ffd)` —— 通过
  - C6 对照期望/实际均 `(13/0xd,0x4000)` —— 通过
  - C7 对照期望/实际均 `(15/0xf,0x4000)` —— 通过
  - C8 对照 0 trap、`s1=0xdeadbeefcafebabe` —— 通过；`s2` 实测 `0`（初始内存为 `0x5566778899aabbcc`），issue/gist 仅断言 `s1` 与 0 trap，记录为诊断观察，不作为本次判定依据或缺陷扩展。
- 目标 PC：`0x8000015c`（C1 的 `ld`），`case/issue.json` 与 `run/result.json:run_targets` 记录一致；所有 8 个 case 均由程序自检 UART 与 `E 000` 确认。

## RTL 分析（缺陷机制，commit `47611becf66bebe8e48856b1accb5993ba71ff23`）

仓库相对路径：`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`、`src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`。

1. **拆分与 NC 异常**：S0/S1 将跨 4 KiB 页的非对齐访问拆成 head（如 `0x1ffd`，PMA）与 4 KiB 对齐 tail（`0x2000`，NC）。LoadUnit L947-958：
   ```scala
   val am = !in.align.get && accessType.isScalar() && isNC && !pmpUnaccessable
   exceptionVec(loadAddrMisaligned) := TraceRTLDontCareValue(am)
   ```
   StoreUnit L639-657 同理 `val am = !align && isScalar && isNC && !pmpInaccessible`，将 `storeAddrMisaligned` 置位。因此 head 无异常，tail 触发 cause 4/6。
2. **S3 拼接时地址选择条件错误**：LoadUnit S3 L1431/L1449/L1456-1459：
   ```scala
   val vaddr = Mux(s4HeadValid, s4HeadVAddr, in.vaddr)
   val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
   val exceptionVaNeedExt = Mux(s4HeadValid && s4HeadHasException,
     s4Head.tlbException.get.vaNeedExt, in.tlbException.get.vaNeedExt)
   ```
   `exceptionFullva` 写入 `lqWrite.fullva`（L1587）和 `exceptionInfo.vaddr`（L1703）。当 head 无异常（`s4HeadHasException=false`）而 tail 因 `am` 触发异常时，选择 `in.fullva=0x2000`，而非 head 的非对齐有效地址 `0x1ffd/0x1fff`。
3. **StoreUnit 同样问题**：L762-769：
   ```scala
   val headValid = io.unalignConcat.valid
   val head = io.unalignConcat.bits
   val headHasException = headValid && head.hasException.get
   wbData.fullva := Mux(headHasException, head.fullva, in.fullva)
   wbData.hasException.get := hasException || headHasException
   wbData.tlbException.get := Mux(headHasException, head.tlbException.get, in.tlbException.get)
   ```
   `wbData.fullva` 经 delayPipe 到 `sxData`（L796），`io.exceptionInfo.bits.vaddr := sxData.fullva`（L834）；head 无异常时错误取 tail `0x2000`。
4. **S4 保持 head**：LoadUnit S4 L1886-1896 与 StoreUnit S4 L850-860 均通过 `io.unalignConcat.valid := io.pipeIn.get.valid; io.unalignConcat.bits := io.pipeIn.get.bits` 把 head 传给 S3（波形中为 `s3.io_unalignConcat_*`）。
5. **架构影响**：`exceptionInfo.vaddr` 汇入 trap 上下文，导致 `mtval`/`stval`/`vstval` 在 cause 4/6 时报告页对齐尾页地址 `0x2000` 而非故障非对齐 VA；依赖 `*tval` 模拟非对齐访问的软件（如 OpenSBI misaligned handler）会按错误有效地址读写，产生 `+3` 字节偏移。issue 的 `fix.diff` 提议在 head 无异常但 `exceptionVec(loadAddrMisaligned/storeAddrMisaligned)` 置位时仍选择 head.fullva 与 vaNeedExt；本复现未应用修复补丁，仅验证缺陷版 RTL 行为。

## 波形分析状态

- 强制波形分析已完成并通过：`report/wave_analysis_report.md`、`report/wave_analysis.json`，`bug_consistency.verdict=consistent`（置信度 `high`）。
- wavekit `0.8.3` 解析完整波形 `run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`（bytes `2882067968`，SHA256 `0814f4abb3196f54f0d02c9123717aa2d19ba021d4041badc3f2376efdbc7329`，`complete=true`）；派生交付窗口 `run/wave/repro-misaligned-pbmt-selfcheck_window.vcd`（cycles `8258..9838`）及事件文本 `run/wave/text/repro-misaligned-pbmt-selfcheck_events.txt`、`run/wave/wave_manifest.json`。
- 深层追踪直接确认：
  - C1/C3 LoadUnit：head 无异常，tail `0x2000` 在 S3 产生 cause 4，`exceptionFullva=0x2000`，`lqWrite.fullva/exceptionInfo.vaddr=0x2000`，CSR `mtval=0x2000`（cycles 8845-8857 / 9010-9020）。
  - C2/C4 StoreUnit：head `0x1ffd/0x1fff` 无异常，tail `0x2000` 产生 cause 6，`exceptionInfo.vaddr=0x2000` 而 `stout_toRob.debugInfo.vaddr=0x1ffd/0x1fff`，CSR `mtval=0x2000`（cycles 8928-8939 / 9091-9102）。
  - C5 对照：head `0x2ffd` 自身带异常时选择 head.fullva，`mtval=0x2ffd`（cycles 9173-9183）。
  - C6/C7 对照：page-fault 时选择 tail 部分地址 `0x4000`（cycles 9254-9264 / 9335-9346），符合规范。
  - C8：跨页 PMA→PMA 与对齐 NC load 无异常，`ecall` 前无额外 trap，UART `s1` 正确。
- 完整波形将在分析/报告完成后清理，按策略保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据；`run/wave_full/**` 永不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- 未导出信号限制：通用 S1–S4 pipe 只导出 valid，未导出通用 ready；所选 stage scope 无专用 FSM/state 寄存器；报告未对未导出状态或全局 bubble 数做推测。具体见 `report/wave_analysis_report.md`。

## RISC-V 规范分析状态

- 已完成最新正式版核验并写入 `report/spec_analysis_report.md`、`report/spec_analysis.json`：官方手册版本 `v20260120`（latest_verified），Volume II §3.1.15 mcause（手册 p50 / PDF p57）、§3.1.16 mtval（手册 p52 / PDF p59）、§12.1.9 stval（手册 p121 / PDF p128）。
- 规范判定：`overall_verdict=violation`，置信度 `high`。mtval 必须为 faulting virtual address 的规则（cause 4/6 address-misaligned）要求 `0x1ffd/0x1fff`，实际为 `0x2000`；cause 4/6 编码本身合规；C6/C7 page-fault 的 `0x4000` 符合“引发 fault 部分访问 VA”的第二段规则。
- 未直接实测 S/VS 委派路径的 `stval/vstval` 值（陷阱在 M-mode 记录），以及 Sv48/Sv57、AMO/向量、PMP access-fault 组合等；详见规范分析报告“覆盖范围与未确认项”。

## 交付与校验

- 交付状态：`deliver=true`；将保留 workplace 并通过 `scripts/finalize_repro.py` 执行严格校验、`/dev/shm` 隔离复跑、知识库回写、测试库分类复制（`03_访存与缓存_Memory-Cache`）及清单同步；收尾状态以最终命令输出与 `run/result.json` 为准。
- 可选 `report/repro_lesson.md` 已同步写入（在 `finalize_repro.py` 之前），内容基于证据并使用包内相对路径。

## AI 语义复核

- 语义判定：`matches_issue`；`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。
- 依据：运行程序是 issue 场景的最小构造复现（`kind=built`，`origin=constructed/adapted ...`），不是 issue 原始附件；8 个探针的架构可观察结果与 issue 表一致，其中 C1–C4 直接命中缺陷，C5/C6/C7/C8 对照均通过。
- 运行时缺陷判定：在精确匹配 RTL commit `47611becf66bebe8e48856b1accb5993ba71ff23` 的 trace-enabled EMU 上实际执行并触发；不是构建期/配置期问题，也不是参考模型或环境不匹配；规范分析确认 `mtval=0x2000` 对 cause 4/6 构成规范违背（v20260120 §3.1.16）。
- 波形复核：wavekit 深层追踪确认 head/tail 拆分、tail 触发 cause 4/6、异常地址选择器取 tail `in.fullva=0x2000` 写入 `exceptionInfo.vaddr` 并形成 CSR `mtval=0x2000`；`bug_consistency.verdict=consistent`（high）。
- 未扩大结论：C8 `s2=0` 为 issue/gist 未断言的诊断观察；未将内部 `uop_pc` 偏移或未导出 ready/FSM 信号作为缺陷证据。
- 交付门禁：规范与波形分析均已完成且一致，满足自动交付条件；最终严格校验/隔离复跑/回写/测试库复制/清单状态以收尾输出为准。
