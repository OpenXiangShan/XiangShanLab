# #5654 backendExceptionPtr pointer mismatch drops backend fetch page fault and executes aliased low-39-bit address

核心bug:kmhv3 FTQ 的 ifuWbPtr 在重定向时未更新，使 backendExceptionPtr 恒为 0、isBackendException 恒不命中新 FTQ 表项；后端对非规范 Sv39 取指目标 0x0000010040001000 的指令页故障被丢弃，流水线按低 39 位别名 VA 0x40001000 取指并执行 ecall，架构上以 mcause=9、mepc=0x40001000 陷入而非规范要求的 mcause=12。

原始自检判定：`reproduced`（`selfcheck` / `good_trap`）

RTL 提交 `ab5c6ce36326ff5a915808865f1fc52b5730cc94` · Config `DefaultConfig` · `NUM_CORES=1` · EMU `matched` · `artifacts/emulator/emu-ab5c6ce36326ff5a915808865f1fc52b5730cc94-DefaultConfig`
参考模型：`selfcheck`（issue 未指定 Spike/NEMU；程序以 UART `RESULT:` 行按 RISC-V Sv39 规范自检，运行使用 `--no-diff`，未使用外部参考库）
EMU 构建：隔离临时构建的 trace-enabled 静态 ELF，内嵌标记 `Core 0's Commit SHA is: ab5c6ce363, dirty: 0`；SHA256 `ae95ee59b3f466f12f1be58297fbc1685bf3fbdb54cd8cf092c19e68403ee819`（详见 `artifacts/emulator/build_provenance.json`、`artifacts/emulator/local_index.json`）

候选程序 1 个（构造）· 实际运行 1 次
- `repro.bin` → `case/programs/src/repro.s` / `case/programs/elf/repro.elf` / `case/programs/disasm/repro.disasm`
  - SHA256：BIN `c57865cfd22da0edfb7182473bd244ac03b786c3e49dabdbcbcf5ddc4b592d62`；ELF `ef127949adbedbd064b458605af2df189b134b603c05658513413042bb6738b6`；disasm `c0f36d654a7f2305206d30e3dad39240511b6f20b1c262c55b36074f4fd91155`；asm `27ede177a741c98280a23e933cd3d1608746a33e7fb93adc8433b75caafc5987`

## 运行结果

- `repro.bin`（`origin=constructed/issue-5654-sv39-noncanonical-backend-jump`，`kind=built`）× selfcheck → `good_trap`（退出码 0，`outcome=good_trap`，`duration_seconds=53.968`，`timeout=3600`）
  - EMU 命令：`artifacts/emulator/emu-ab5c6ce36326ff5a915808865f1fc52b5730cc94-DefaultConfig -i case/programs/bin/repro.bin --no-diff --ram-size=256MB -I 10000 -C 20000 --dump-wave-full --wave-path=run/wave_full/repro-selfcheck-2.vcd`
  - 日志：`run/runs/repro-selfcheck/emu.log`（第 4 行 commit 标记，第 7 行 RESULT 行，第 31858-31859 行 GOOD TRAP 与计数）
  - 关键输出：`RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`
  - 终止：`Core 0: HIT GOOD TRAP at pc = 0x800002a0`，`instrCnt=1,071`，`cycleCnt=13,096`，`IPC=0.081781`
  - 自检：expect `^RESULT: BUG_REPRODUCED`，forbid `^RESULT: PASS`，outcomes `good_trap`；`matches_expected=true`

程序机制：M-mode 安装 Sv39 页表（`satp=0x8000000000080004`，root PA `0x80004000`；VA `0x40000000`→PA `0x80000000` 代码页，VA `0x40001000`→PA `0x80001000` ecall 见证页），PMP 全放行，`mret` 到 S-mode VA `0x40000200`；payload 执行 `li t0, 0x0000010040001000; jr t0`。按 Sv39，该非规范 VA 应触发 instruction page fault（`mcause=12`, mepc/mtval 为故障 VA），程序会打印 `RESULT: PASS`；缺陷 RTL 丢失该故障并执行低 39 位别名页的 `ecall`，打印 `RESULT: BUG_REPRODUCED mcause=9 mepc=0x40001000 mtval=0`。

## AI 语义复核

- 结论：`matches_issue`（`ai_triage.verdict=matches_issue`，confidence `0.98`）
- issue 有效性：`valid`；目标 issue `type: bug/confirmed`，维护者 2026-03-06 确认 bug，2026-07-28 评论 `Fixed in #6235.`；修复提交记录为 `ec493a5f649b0c7b7789a76915b3d99a85c29dfc`（仅作修复线索，未用于复现）
- 是否为真实 RTL bug：`true`（依据：程序在精确匹配 commit、DefaultConfig、1 核的 trace-enabled EMU 上实际运行并触发运行时缺陷；架构上非规范跳转目标本应取指页故障，实测却执行了别名页 `ecall`，输出与波形/CSR 证据一致，且 RTL 源码定位到 `ifuWbPtr`/`backendExceptionPtr` 指针错配。）
- Issue 期望：`Ftq` 应把后端 redirect 携带的取指异常关联到新 FTQ 条目并在取指/翻译前报出；Sv39 下 S-mode `jr` 到非规范 VA `0x0000010040001000` 应触发 instruction page fault（`mcause=12`, mepc/mtval 为 `0x0000010040001000`），而不是取指执行别名地址。
- 实际观察：匹配 EMU 上输出 `RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`，随后 `HIT GOOD TRAP at pc=0x800002a0`（instrCnt=1071, cycleCnt=13096）；`mcause=9` 表示别名页 VA `0x40001000` 的 `ecall` 被实际执行。
- 理由：与 issue 描述及 RTL 根因一致：`ifuWbPtr` 未被更新使 `backendExceptionPtr` 恒 0，后端 redirect 的 IPF 未标记到 new FTQ 条目且 `isBackendException` 不生效，非规范跳转目标被别名到低 39 位地址执行。
- 替代解释：已排除程序/环境误报：M-mode 中 `pmpcfg0=0x1f` 开放全部物理地址，`satp` 激活 Sv39 且页表映射覆盖代码页与别名页，`mret` 前明确设置 `mstatus.MPP=S`；`mcause=9` 而非 12 且 `mepc=0x40001000` 是别名页 `ecall` 指令地址，`mtval=0` 为规范允许的实现选择，不影响判定。维护者评论确认 bug 并给出修复提交 #6235。

## RTL 分析与最小复现

- 根因源码（commit `ab5c6ce36326ff5a915808865f1fc52b5730cc94`）：
  - `src/main/scala/xiangshan/frontend/ftq/Ftq.scala:88`：`private val ifuWbPtr = RegInit(FtqPtrVec())` 初始化为 0，且该模块中没有任何地方给 `ifuWbPtr` 赋值。
  - `Ftq.scala:129-138`：`backendExceptionPtr = RegInit(FtqPtr(false.B, 0.U))` 恒 0；`when(backendRedirect.valid)` 时若 `exception.hasException` 则 `backendExceptionPtr := ifuWbPtr(0)`（仍为 0）。
  - `Ftq.scala:244-248,259`：`io.toICache.fetchReq.bits.isBackendException := backendException.hasException && backendExceptionPtr === ifuPtr(0)`；重定向后 `ifuPtr(0)` 指向新 FTQ 表项（波形 cycle 8752 为 `0x9`），与恒 0 的 `backendExceptionPtr` 永不相等。
  - `Ftq.scala:302-310`：redirect flush 时更新 `Seq(bpuPtr, ifuPtr, pfPtr)`，唯独遗漏 `ifuWbPtr`。
  - `src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala:47-61`：`redirect.backendIPF := checkPageFault(target)`，`redirect.target/fullTarget` 携带跳转目标；`src/main/scala/xiangshan/frontend/Bundles.scala:197-265` 的 `fromBackend(redirect)` 将 `backendIPF` 映射为 `ExceptionType.Pf`。
- 触发条件（合取式）：
  1. 当前特权态启用 Sv39（`satp.MODE=8`）且页表映射低地址别名页与代码页；
  2. 后端跳转/重定向指令（`jr`/`jalr` 等）计算出的目标虚拟地址为非规范 Sv39 地址（bits 63–39 不全等于 bit 38），本程序使用 `0x0000010040001000`；
  3. `JumpUnit` 为该 redirect 置 `backendIPF=true`（`checkPageFault(target)` 生效）；
  4. FTQ 的 `backendExceptionPtr`（恒 0）与 redirect 新 FTQ 表项指针 `ifuPtr(0)` 不匹配，导致 `isBackendException=0`，取指未携带该异常；
  5. 低 39 位别名 VA（`0x40001000`）可翻译并被取指执行（本程序映射到 `ecall` 见证页）。
- 最小复现构造：在 M-mode 建立 Sv39 页表与 PMP，`mret` 到 S-mode 映射页，执行 `li t0, 0x0000010040001000; jr t0`；别名页放置 `ecall`；trap handler 读 `mcause/mepc/mtval` 并按架构期望（`mcause=12, mepc=target, mtval=target`）打印 `RESULT: PASS` 或 `RESULT: BUG_REPRODUCED` 并打印实际值。`puthex64` 使用 `a1` 作为十六进制字母阈值，避免覆盖 trap handler 保存的 `t0/t1/t2`；修正后日志 `mtval` 与波形 CSR 一致为 0。
- 编译/重建：`TOOLCHAIN_BIN=<riscv64-unknown-elf toolchain bin dir> bash case/programs/src/build.sh <isolated-output-dir>`；使用 `riscv64-unknown-elf-gcc 16.1.0`、`objcopy`、`objdump`，`-march=rv64gc -mabi=lp64`。在隔离临时目录重复构建两次，BIN/ELF/disasm 均 `cmp -s` 逐字节一致（`programs.json:rebuild` 全部为 true）。本程序无原始 ELF/BIN（issue 无附件/程序），四件套均由构造源码生成。
- 验证：`run/runs/repro-selfcheck/result.json` 记录 outcome `good_trap`、selfcheck `matches_expected=true`、退出码 0、完整波形 `complete=true`；`run/result.json` 中 `reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

## 波形分析与规范分析

- 使用 wavekit 0.8.3 对完整波形分析，采样时钟 `TOP.clock` posedge；自动结果按 `report/wave_analysis_report.md` 的人工深层复核更新为 `status=pass`、`bug_consistency.verdict=consistent`（confidence `high`），`run/result.json:wave` 已同步该判定。
- 关键波形证据：cycle 8751 后端 redirect 有效且 `jr t0` 提交；cycle 8752 `ftq.backendException=ExceptionType.Pf`，但 `ftq.ifuPtr(0)=0x9` 而 `isBackendException=0` 全程不触发；cycle 8883/8884/8885 完整非规范 VA `0x10040001000` 出现在 cfVec/rename/dispatch，cycle 8888 ROB 提交 `instr=0x73 (ecall)`；cycle 8901 CSR `mcause=0x9, mepc=0x40001000, mtval=0x0, privilegeMode=0x3`；cycle 13150 UART 输出与日志 `RESULT:` 行一致。`mepc=0x40001000` 来自 `CSREvent.scala:102` `genTrapVA` 对 Sv39 低 39 位的 `SignExt`。
- 完整波形：`run/wave_full/repro-selfcheck-2.vcd`（bytes `1907535434`，SHA256 `224b5c49e62d10a4e692a7589da0d34bd4c4d3c03c7650425e17624292c1a1cd`，`complete=true`，`truncated=false`）；`run/wave_full/**` 不进入 `deliver/`、`manifest.json`、`SHA256SUMS`，分析/报告完成后已清理并保留路径、字节数、SHA256、complete 与 `purged=true`/`purged_at=2026-12-23T18:31:23+08:00`/`purge_reason=analysis_and_report_complete` 元数据。
- 交付派生窗口：`run/wave/repro-selfcheck_window.vcd`（cycles 8751..9201，bytes 101705，SHA256 `37c4975b642680f6bbfab45a6f95863cd8ea6e49d41798fa9082654b4fb9ea39`，64 个选定信号的派生窗口，非二进制截断），事件文本 `run/wave/text/repro-selfcheck_events.txt`，清单 `run/wave/wave_manifest.json`。
- RISC-V 规范分析：见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`，使用 `/xs-riscv-manual` 校验最新正式版 Privileged Architecture `v20260120`：§12.4.1（printed 136 / PDF 143）规定 Sv39 取指地址 bits 63–39 必须等于 bit 38，否则页故障；§3.1.15 Table 16（printed 50 / PDF 57）异常码 12=Instruction page fault、9=Environment call from S-mode；§3.1.14（printed 49 / PDF 56）规定 mepc 写异常指令虚拟地址；§3.1.16（printed 52 / PDF 59）允许 mtval 写 0 或故障 VA。规范判定为 `violation`（high confidence），其中 `mtval=0` 属实现允许，不作独立违背。

## 结论

`reproduced`：精确匹配 RTL commit `ab5c6ce36326ff5a915808865f1fc52b5730cc94`、DefaultConfig、1 核的 trace-enabled EMU 运行构造的最小自检程序，复现了 issue 描述的 `ifuWbPtr` 未更新导致的 `backendExceptionPtr` 错配与后端取指异常丢失；语义复核确认是运行时 RTL 缺陷，`is_rtl_bug=true`，规范判定 `violation`，波形一致性判定 `consistent`，无矛盾项，满足交付门禁。

产物目录 `.` · [result.json](../run/result.json)
