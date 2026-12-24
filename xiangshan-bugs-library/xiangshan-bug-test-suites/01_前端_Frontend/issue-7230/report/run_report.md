# #7230 带程序复现 · reproduced

核心bug:IFU 在 Svpbmt PBMT=NC 跨页取指时将 crossPageException 并入 exception 并用 `!ExceptionType.hasException(exception)` 抑制 needResend，使 mmio_has_resend 与 crossPageIPFFix(0) 为 false，后端异常处理把 mtval 写成指令起始 PC 0x40000ffe 而非第二半字地址 0x40001000。

原始 difftest 判定：`reproduced`（`--dump-commit-trace` 在 trap handler 0x8000014c 的 `csrr t6,mtval` 读回：IFUNCTV01/IFUNCTV03 为 0x40000ffe（错误），IFUNCTV02 PBMT=PMA 对照为 0x40001000（正确）；difftest diffs 为空，因 Difftest 在 trap 时同步/复制 mtval）

RTL 提交 `1fd6f257469ba99a00004595c92a3e5d482e9619` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`
参考模型：nemu `0544597c107064dbcf43997c0209bebd53627483`（`artifacts/references/ready-nemu.so`，`commit_verified=false`，来源为精确 commit 的 ready-to-run 子模块 blob）

候选程序 3 个 · 实际运行 3 次
- `IFUNCTV01.elf` 反汇编：`case/programs/disasm/IFUNCTV01.disasm`
- `IFUNCTV02.elf` 反汇编：`case/programs/disasm/IFUNCTV02.disasm`
- `IFUNCTV03.elf` 反汇编：`case/programs/disasm/IFUNCTV03.disasm`

## 运行结果

- `IFUNCTV01.elf`（elf，PBMT=NC / Page1 V=0 故障案例）× nemu → `limit`（退出码 0）
  - `run/runs/IFUNCTV01-kv2/emu.log:5` commit marker `1fd6f25746, dirty: 0`
  - `run/runs/IFUNCTV01-kv2/emu.log:67-69` trap handler 读回 `mcause=0xc`、`mepc=0x40000ffe`、`mtval=0x40000ffe`（期望 `0x40001000`）
  - `run/runs/IFUNCTV01-kv2/emu.log:78-79` 从 `0x80000180` 分支到失败循环 `0x800001a0`
  - `instrCnt=1,115, cycleCnt=6,000`；difftest diffs 为空
- `IFUNCTV02.elf`（elf，PBMT=PMA / Page1 V=0 对照）× nemu → `limit`（退出码 0）
  - `run/runs/IFUNCTV02-kv2/emu.log:67-69` trap handler 读回 `mcause=0xc`、`mepc=0x40000ffe`、`mtval=0x40001000`（正确）
  - `run/runs/IFUNCTV02-kv2/emu.log:78-79` 从 `0x80000184` 到达成功循环 `0x80000188/0x8000018c`
  - `instrCnt=2,118, cycleCnt=6,000`；difftest diffs 为空
- `IFUNCTV03.elf`（elf，PBMT=NC / Page1 X=0 故障案例）× nemu → `limit`（退出码 0）
  - `run/runs/IFUNCTV03-kv2/emu.log:67-69` trap handler 读回 `mcause=0xc`、`mepc=0x40000ffe`、`mtval=0x40000ffe`（期望 `0x40001000`）
  - `run/runs/IFUNCTV03-kv2/emu.log:78-79` 从 `0x80000180` 分支到失败循环 `0x800001a0`
  - `instrCnt=1,115, cycleCnt=6,000`；difftest diffs 为空

说明：程序按 issue 的 mtval 自检分支设计为在成功/失败循环中持续执行，因此 `-C 6000` 运行以 `EXCEEDING CYCLE/INSTR LIMIT` 结束；判定依据是 trap handler 的 CSR 读回与程序最终进入的循环，而非是否触发 difftest mismatch。

## AI 语义复核

- 结论：`matches_issue`（置信度 `0.99`）
- 是否为真实 RTL bug：`true`（依据：issue 为 open 且 `type: bug/confirmed`；精确匹配 commit 的三个原始程序行为与 issue 表格逐项一致，PBMT=NC 两种故障形态均错、PBMT=PMA 对照正确；RISC-V Privileged v20260120 §3.1.16 明确要求 `mtval` 指向故障指令部分地址；RTL `IFU.scala:752-771,1072-1075` 的 `crossPageException`/`needResend` 逻辑直接解释该偏差，且上游 `origin/fix-7230` 修复同一路径）
- Issue 期望：32 位跨页指令在第二页触发 Instruction Page Fault 时 `mcause=12`、`mepc=0x40000ffe`、`mtval=0x40001000`。
- 实际观察：`IFUNCTV01` 与 `IFUNCTV03`（PBMT=NC）`mtval=0x40000ffe`（错误），进入失败循环 `0x800001a0`；`IFUNCTV02`（PBMT=PMA 对照）`mtval=0x40001000`（正确），进入成功循环 `0x80000188`。
- 理由：现象与 issue 描述表格完全一致；故障指令 `addi s5,s5,1`（`0x001a8a93`）位于 `0x80300ffe`，经 Sv39 映射到 VA `0x40000ffe`，其第二半字地址为 `0x40001000`；规范明确要求可变长指令故障时 `mtval` 指向故障部分。
- 替代解释：Difftest 在 trap 时同步/复制 `mtval`，因此 `emu --diff` 不报告差异；该机制只说明为何 difftest 漏报，不能解释软件 `csrr` 与 commit trace 中 `mtval=0x40000ffe` 与 PBMT=PMA 对照的差异。
  - 证据：`run/runs/IFUNCTV01-kv2/emu.log:68-69,78-79`；`run/runs/IFUNCTV02-kv2/emu.log:69,78`；`run/runs/IFUNCTV03-kv2/emu.log:68-69,78-79`；`report/spec_analysis_report.md`；`report/wave_analysis_report.md`。

## RTL 分析与程序说明

- 根因位置：`src/main/scala/xiangshan/frontend/IFU.scala:752-771` 的 `m_waitResp` 分支中，`crossPageException = Mux(!isRVC && isLastInLine(f3_paddrs(0)), f3_exception(1), ExceptionType.none)` 被并入 `exception`，随后 `needResend = !isRVC && f3_paddrs(0)(2,1) === 3.U && !ExceptionType.hasException(exception)` 在 `f3_exception(1)` 为页故障时变为 false；`IFU.scala:1072-1075` 的 `crossPageIPFFix(0) := mmio_has_resend && ExceptionType.hasException(mmio_exception)` 因此为 false，后端 trap handler 使用 `trapPC` 而不是 `trapPC+2` 写入 `mtval`。
- 上游修复对照：`origin/fix-7230` commit `5b8400fc44e85831f467b88479ed0efaf4109178` 引入 `mmio_faultInSecondHalf := needResend || !hasBusException && ExceptionType.hasException(crossPageException)`，在 `!hasBusException && crossPageException === ExceptionType.gpf` 时捕获 `mmio_resend_gpaddr`/`mmio_resend_isForVSnonLeafPTE`，并将 `crossPageIPFFix(0)` 改为 `mmio_faultInSecondHalf && ExceptionType.hasException(mmio_exception)`。本包未在修复 commit 上回归；该对照仅用于根因确认。
- 最小复现：未新构造程序；使用 issue 附件 `IFUNCTV_01_02_03_ELF.zip` 中原始三个 ELF。三者共享 `text0` 启动/trap handler、`text1` 跨页指令区和 `data0` 页表；`IFUNCTV02` 仅将 Page0 的 PBMT 从 NC 改为 PMA。
- 静态备注（issue 提及、未动态测试）：`IFU.scala:1020` 的 `gpaddrMem_wdata.gpaddr := Mux(f3_req_is_mmio, mmio_resend_gpaddr, f3_gpaddr)` 可能在 `crossPageException === ExceptionType.gpf` 时转发 `mmio_resend_gpaddr=0` 而非 `f3_gpaddr`；`IFUNCTV01..03` 未覆盖该路径。

## 程序与回编译

- 保留四件套：
  - `case/programs/elf/IFUNCTV01.elf`、`case/programs/bin/IFUNCTV01.bin`、`case/programs/disasm/IFUNCTV01.disasm`、`case/programs/src/IFUNCTV01.s`
  - `case/programs/elf/IFUNCTV02.elf`、`case/programs/bin/IFUNCTV02.bin`、`case/programs/disasm/IFUNCTV02.disasm`、`case/programs/src/IFUNCTV02.s`
  - `case/programs/elf/IFUNCTV03.elf`、`case/programs/bin/IFUNCTV03.bin`、`case/programs/disasm/IFUNCTV03.disasm`、`case/programs/src/IFUNCTV03.s`
- 原始 ELF 来自 issue 附件（`elf_kind=original`）；flat BIN 由 `riscv64-unknown-elf-objcopy -O binary` 从原始 ELF 提取；`.s` 由 ELF/反汇编重建。
- 回编译命令：
  ```bash
  RISCV_TOOLCHAIN_PREFIX=/path/to/riscv64-unknown-elf- bash case/programs/src/build.sh <output-dir>
  ```
  其中 `build.sh` 使用 `riscv64-unknown-elf-as -march=rv64g_zifencei` 汇编 `.s`，再由 `case/programs/src/build_elf.py` 按原 ELF 头部/段表/节表生成精确容器，最后 `objcopy -O binary` 生成 BIN。
- 重建一致性：三个程序的隔离重建 ELF 与 BIN 均与包内保留文件逐字节一致（`cmp -s` 与 SHA256 均一致）；SHA256 见 `case/programs/programs.json` 与 `run/result.json:programs`。

## 结论

`reproduced`：在精确匹配 RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`、`KunminghuV2Config`、1 core 的 trace-enabled RTL EMU 与配套 NEMU 参考库上，issue 原始 `IFUNCTV01`/`IFUNCTV03` 稳定复现 PBMT=NC 跨页取指 `mtval=0x40000ffe` 的错误，`IFUNCTV02` PBMT=PMA 对照正确返回 `0x40001000`。程序实际在 RTL 上执行并触发真实架构 CSR 缺陷；RISC-V Privileged v20260120 §3.1.16 判定为 `violation`；波形一致性判定 `consistent`。满足交付门禁，产物目录 `deliver/issue-7230`（workplace 为 `workplace/issue-7230`）· [result.json](../run/result.json)
