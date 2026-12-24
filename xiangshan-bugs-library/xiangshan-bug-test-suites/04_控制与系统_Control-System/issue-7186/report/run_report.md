# #7186 带程序复现 · reproduced

核心bug:同槽位 flushItself 非故障冲刷未清理 TrapTvalMod（clearFromFlush 仅检查严格 isBeforeSlot），使已冲刷的推测 jalr 目标滞留并污染后续架构取指异常的 sepc/stval。

原始 difftest 判定：未启用（`--no-diff`）；程序自检判定：`reproduced`（`selfcheck`）

RTL 提交 `3c75c53c90d86bcff671db46bfe981d3d2845c6f` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`

参考模型：`selfcheck`（UART `RESULT` 自检；原始 Spike 参考日志保存在 `case/attachments/issue-7186/source/xstop_vs_spike.log`）

候选程序 1 个 · 实际运行 1 次
- `repro_traptval.bin` 反汇编：`case/programs/disasm/repro_traptval.disasm`

## 触发条件合取式

(RTL 提交 3c75c53c90d86bcff671db46bfe981d3d2845c6f)
∧ (CONFIG=DefaultConfig)
∧ (NUM_CORES=1)
∧ (RV64，XLEN=64)
∧ (启用 Sv39 分页（satp.MODE=Sv39）并以 S 模式执行)
∧ (启用 Sstc 且 menvcfg.STCE=1，mcounteren.TM=1)
∧ (menvcfg.CBCFE=3，允许 S-mode 执行 cbo.flush)
∧ (mideleg 将 STIP（bit 5）委托给 S-mode)
∧ (medeleg 将 Instruction page fault（code 12）委托给 S-mode)
∧ (平台契约：委托给 S-mode 的取指页错误向异常 CSR 报告实际 faulting virtual address，而非固定写零)
∧ (执行 3 条依赖链式 ld，地址依次 0x80100000、0x80110000、0x80120000)
∧ (在更老 load 尚未完成时执行 spec_jalr（0x800001b4 的 jalr x0,0(x9)）)
∧ (STIP 中断在 spec_jalr 所在 ROB 槽位发生（与 spec_jalr 同槽位）)
∧ (中断处理程序重定向到 case3_arch_jalr 标签 0x800001b8 处继续执行)
∧ (执行 0x800001c0 的架构 jalr x0,0(x18))
∧ (s1(x9)=0xDEADBEEF00001000（spec_jalr 的跳转基址）)
∧ (s2(x18)=0xCAFEBABE00002000（架构 jalr 的跳转基址）)
∧ (0xDEADBEEF00001000 与 0xCAFEBABE00002000 均为 Sv39 非规范虚拟地址（bits 63–39 不等于 bit 38）)
∧ (0x80010000 处的 Sv39 页表将 0x80000000–0xBFFFFFFF 映射为 S-mode RWXAD 的 1 GiB 叶页)
∧ (执行前 sstatus.SIE=0)
∧ (执行前 sie.STIE=1)
∧ (执行前 stimecmp=0，STIP 已处于 pending 状态)
∧ (执行前 stvec=0x80000248)
∧ (执行前 0x80100000、0x80110000、0x80120000 的缓存行已由 cbo.flush 清出缓存)
∧ (执行前 PC=0x8000019c（开启 sstatus.SIE 的 csrrs 指令）)
∧ (执行前 TrapTvalMod.valid=0)
∧ (从 spec_jalr 被冲刷到架构取指异常之间指令数少于 160 项（ROB 窗口未回绕覆盖旧槽位）)

完整规则：
(RTL 提交 3c75c53c90d86bcff671db46bfe981d3d2845c6f) ∧ (CONFIG=DefaultConfig) ∧ (NUM_CORES=1) ∧ (RV64，XLEN=64) ∧ (启用 Sv39 分页（satp.MODE=Sv39）并以 S 模式执行) ∧ (启用 Sstc 且 menvcfg.STCE=1，mcounteren.TM=1) ∧ (menvcfg.CBCFE=3，允许 S-mode 执行 cbo.flush) ∧ (mideleg 将 STIP（bit 5）委托给 S-mode) ∧ (medeleg 将 Instruction page fault（code 12）委托给 S-mode) ∧ (平台契约：委托给 S-mode 的取指页错误向异常 CSR 报告实际 faulting virtual address，而非固定写零) ∧ (执行 3 条依赖链式 ld，地址依次 0x80100000、0x80110000、0x80120000) ∧ (在更老 load 尚未完成时执行 spec_jalr（0x800001b4 的 jalr x0,0(x9)）) ∧ (STIP 中断在 spec_jalr 所在 ROB 槽位发生（与 spec_jalr 同槽位）) ∧ (中断处理程序重定向到 case3_arch_jalr 标签 0x800001b8 处继续执行) ∧ (执行 0x800001c0 的架构 jalr x0,0(x18)) ∧ (s1(x9)=0xDEADBEEF00001000（spec_jalr 的跳转基址）) ∧ (s2(x18)=0xCAFEBABE00002000（架构 jalr 的跳转基址）) ∧ (0xDEADBEEF00001000 与 0xCAFEBABE00002000 均为 Sv39 非规范虚拟地址（bits 63–39 不等于 bit 38）) ∧ (0x80010000 处的 Sv39 页表将 0x80000000–0xBFFFFFFF 映射为 S-mode RWXAD 的 1 GiB 叶页) ∧ (执行前 sstatus.SIE=0) ∧ (执行前 sie.STIE=1) ∧ (执行前 stimecmp=0，STIP 已处于 pending 状态) ∧ (执行前 stvec=0x80000248) ∧ (执行前 0x80100000、0x80110000、0x80120000 的缓存行已由 cbo.flush 清出缓存) ∧ (执行前 PC=0x8000019c（开启 sstatus.SIE 的 csrrs 指令）) ∧ (执行前 TrapTvalMod.valid=0) ∧ (从 spec_jalr 被冲刷到架构取指异常之间指令数少于 160 项（ROB 窗口未回绕覆盖旧槽位）) ⇒ 允许的架构结果：在 S-mode 触发 Instruction page fault（scause=12），sepc=0xCAFEBABE00002000，stval=0xCAFEBABE00002000（实际架构取指目标地址）

## 运行结果

- `repro_traptval.bin`（raw，adapted: `case/attachments/issue-7186/source/repro_traptval.S`）× `selfcheck` → `good_trap`（退出码 `0`，未超时）
  - 运行目录：`run/runs/repro_traptval.bin-selfcheck/`
  - 命令（包内相对路径）：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f -i case/programs/bin/repro_traptval.bin --no-diff -C 30000 --dump-wave-full --wave-path=run/wave_full/repro_traptval.bin-selfcheck.vcd`
  - 指标：`instrCnt=2920`、`cycleCnt=25178`、`IPC=0.115974`、终态 PC `0x800003dc`、耗时 `157.564s`、超时上限 `1800s`
  - 主自检签名（`run/runs/repro_traptval.bin-selfcheck/emu.log:3`）：
    ```text
    RESULT:  c1=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c2=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c3=000000000000000C,DEADBEEF00001000,DEADBEEF00001000 irq_sepc=00000000800001B4 fail=3 BUG_REPRODUCED
    ```
  - EMU/提交证据：`run/runs/repro_traptval.bin-selfcheck/emu.log:35334` 为 `Core  0's Commit SHA is: 3c75c53c90, dirty: 0`；`artifacts/emulator/build.log:259-261` 记录 `--config DefaultConfig`、`--num-cores 1`、`--with-chiseldb`、`--enable-difftest`；`build.log:3140-3141` 记录 `SHA=3c75c53c90`、`dirty=0`；`build.log:5526-5527` 记录 `make complete` 与 `unshare/make rc=0`。EMU SHA256 为 `75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`，`config_match=true`、`commit_verified=true`。
  - 退出路径说明：打包 EMU 的 AM trap 退出码路径在 `a0=3` 时仍打印 `HIT GOOD TRAP at pc = 0x800003dc`（`emu.log:35337`），因此本次不以 `HIT BAD TRAP` 作为证据，而以 UART `RESULT` 行中的 `fail=3 BUG_REPRODUCED` 作为主自检签名。
  - 程序四件套：`case/programs/bin/repro_traptval.bin`、`case/programs/elf/repro_traptval.elf`、`case/programs/disasm/repro_traptval.disasm`、`case/programs/src/repro_traptval.s`。原始附件只有 `.S` 与 `link.ld`，没有预编译 BIN/ELF；包内 ELF 标记为 `elf_kind=reconstructed`。使用 `case/programs/src/build.sh` 在隔离目录重建，BIN/ELF/disasm 与保留文件逐字节一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 `0.98`）
- 是否为真实 RTL bug：`true`。程序在精确匹配的 `3c75c53c90` / `DefaultConfig` / 1-core RTL EMU 上运行，波形与 UART 自检复现了 `TrapTvalMod` 同槽位 `flushItself` 未清理 stale 目标、进而污染后续架构取指异常 `sepc/stval` 的运行时缺陷；维护者评论已确认将处理并引用 PR #7193。
- Issue 期望：Case 1/2 对照与 Case 3 架构取指页错误均应报告 `scause=12`、`sepc=stval=0xCAFEBABE00002000`；Case 3 的 STIP 应在 `spec_jalr=0x800001b4` 同槽位被接收，随后重定向到 `case3_arch_jalr` 标签 `0x800001b8`，并在 `0x800001c0` 执行架构 `jalr x0,0(x18)` 跳转到 `0xCAFEBABE00002000`。
- 实际观察：Case 1/2 均正确报告 `0xCAFEBABE00002000`；Case 3 报告 `scause=0xc`、`sepc=0xDEADBEEF00001000`、`stval=0xDEADBEEF00001000`，`irq_sepc=0x800001b4`，UART 输出 `fail=3 BUG_REPRODUCED`。错误值 `0xDEADBEEF00001000` 只在被同槽位 STIP 冲刷的推测 `spec_jalr` 中使用。
- 理由：Case 1/2 控制通过，排除了页表、Sv39、异常委托与程序自检逻辑错误；Case 3 的 `irq_sepc` 与波形共同证明 STIP 恰在 `spec_jalr` 同槽位发生，且 RTL 源码中 `TrapTvalMod.scala:39` 的严格 `isBeforeSlot` 漏清同槽位以及 `fetchMalTval` 写入 `sepc/stval` 的路径可以完整解释该签名。
- 替代解释：已排除程序错误（Case 1/2 对照）、参考模型不一致（原始 Spike 日志同样期望 `0xCAFEBABE00002000`）和 EMU 配置不匹配（commit/config/cores 均匹配且运行 marker 一致）。原始 `xstop_vs_spike.log` 中 Spike 的 `irq_sepc_obs` 为 `0x800001a0`，XiangShan 为 `0x800001b4`（STIP 恰在 `spec_jalr` 同槽位）；该时序差异不影响 Case 3 架构取指异常的 `sepc/stval` 判定。

## RTL 分析与最小复现

- 最小复现程序：`case/programs/src/repro_traptval.s` 由原始附件 `case/attachments/issue-7186/source/repro_traptval.S` 适配而来，保留 `_start`、`spec_jalr`（`0x800001b4`）、`case3_arch_jalr` 标签（`0x800001b8`，内容是 `auipc x19,0x0` + `addi x19,x19,12`，实际 `jalr x0,0(x18)` 在 `0x800001c0`）、`s_trap`（`0x80000248`）、`s_irq_handler`（`0x80000270`）及触发序列；适配仅在 pass/fail 出口使用等长跳转，并追加 `check_case3`、UART `RESULT` 输出和 AM trap 退出。
- 触发条件：Sv39 S-mode 下，Case 3 先令 `stimecmp=0` 使 STIP pending，再开启 `sstatus.SIE=1`；三个依附冷缓存 `ld` 使 `R0/R1` 不可安全接收中断，紧随其后的 `spec_jalr` 在 `JumpUnit` 中 OoO 计算 `0xDEADBEEF00001000`；一旦 `R0` 退休，`ROB` 在 `spec_jalr` 同槽位接收 STIP，发出 `robIdx=deqPtr` 的 `RedirectLevel.flush`（`flushItself`）且 `hasBackendFault=false`。
- RTL 证据（XiangShan commit `3c75c53c90d86bcff671db46bfe981d3d2845c6f`）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala:27-52`：L27 定义 `updateFromFlush`，L28 定义 `clearFromFlush`，L35-38 在故障冲刷时更新 `tval/robIdx`，**L39 的 `clearFromFlush` 仅检查严格 `flush.bits.robIdx.isBeforeSlot(robIdx)` 或 `io.clear`**，漏掉同槽位 `flushItself`；L52 为 `when(io.clear) assert(valid)`。
  - `src/main/scala/xiangshan/backend/rob/RobPtr.scala:44-49,87-90`：同槽位 `isBeforeSlot` 返回 false；`needFlush` 显式定义为 `redirect.valid && (flushItself && isSameSlot(robIdx) || isAfterSlot(robIdx))`，说明同槽位 `flushItself` 应视为需要冲刷。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:780-826`：待处理中断时 `out.flushOut.bits.robIdx = deqPtr`，`level` 取 `RedirectLevel.flush`（即 `flushItself`），且该非故障冲刷不会置位 `hasBackendFault`。
  - `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:121,214-217`：`csrMod.io.fetchMalTval := trapTvalMod.io.tval`；`trapTvalMod.io.clear := csrIn.exception.valid && csrIn.exception.bits.isFetchMalAddr`；并接入 flush/deqPtr。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:851-865`：将 `io.fetchMalTval`、`isFetchMalAddr` 传入 trap entry 事件。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala:140-147` 与 `TrapEntryMEvent.scala:135-142`：`isFetchMalAddr` 时 `sepc/mepc` 取 `fetchMalTval(63,1)`，`stval/mtval` 取 `fetchMalTval`；因此 stale `tval` 直接进入 `sepc` 与 `stval`。
  - `case/attachments/issue-7186/source/fix.diff`：增加 `fromTargetPc` 记录，对 jump/xret 条目改用 `robIdx.needFlush(io.fromCtrlBlock.flush)`，对 `targetPc` 条目保留 `isBeforeSlot` + `io.clear`，与上述根因吻合。
- 编译命令：`bash case/programs/src/build.sh <output-dir>`；脚本使用 `riscv64-unknown-elf-gcc -march=rv64gch_zicntr_zihpm_zicbom_zicboz_sstc -mabi=lp64d -nostdlib -nostartfiles -Wl,--no-relax -T case/programs/src/link.ld`。隔离重建验证 BIN/ELF/disasm 与保留文件逐字节一致。
- 运行验证：适配程序在匹配 EMU 上输出 Case 1/2 正确且 Case 3 错误签名的 UART `RESULT`，见 `run/runs/repro_traptval.bin-selfcheck/emu.log:3`；原始附件的 Spike 日志与 fix 后日志见 `case/attachments/issue-7186/source/xstop_vs_spike.log`。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `medium`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 手册依据：RISC-V 官方 `v20260120` 最新正式版（2026-12-20 经 `$riscv-manual` 核验）：Volume II §12.4.1（Sv39 非规范地址必须页错误）、§12.1.8（code 12 = Instruction page fault）、§3.1.8（S-mode 委托 trap 写入 sepc/stval）、§12.1.7/§12.1.9（sepc/stval 应为被中断/异常取指地址，且 WARL 对非法地址有转换自由度）、§2.3.3（WARL 返回值应确定性依赖非法写入值与架构状态）；Volume I §1.7（trap 精确性由 EEI 定义，建议尽可能精确）。
- 结论要点：`scause=12` 与 Sv39 非规范地址取指页错误一致；但 Case 3 把同槽位被冲刷推测 `spec_jalr` 的 `0xDEADBEEF00001000` 写入架构 `sepc/stval`，而实际架构取指目标为 `0xCAFEBABE00002000`。由于两者均非法，WARL 转换自由度限制了精确数值的规范性，置信度定为 `medium`；但该值来自未提交推测状态，不是对 faulting address 的实现定义转换，因此整体判定为 `violation`。

## 波形分析

- 工具：wavekit `0.8.3`；完整波形由 trace-enabled EMU 命令采集到 `run/wave_full/repro_traptval.bin-selfcheck.vcd`（`3,657,301,853` bytes，SHA256 `6f61892ec9a6d281d5e396d45a6ee7b08199eab9d4471a923a0e859129316193`，`complete=true`）。分析完成后按策略清理 `run/wave_full/**`，仅在运行/波形记录中保留原始路径、字节数、SHA256、`complete` 与清理元数据；完整波形不进入交付包。
- 派生窗口：`run/wave/repro_traptval.bin-selfcheck_window.vcd`（cycles `8673..10026`，64 个显式信号），事件文本 `run/wave/text/repro_traptval.bin-selfcheck_events.txt`，清单 `run/wave/wave_manifest.json`；窗口是选中信号的派生结果，不是完整 FST/VCD 的二进制截断。
- 一致性：`bug_consistency.verdict=consistent`（置信度 `high`），C1–C7 全部 `pass`；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 关键事件：cycle 8824 观察到目标 PC `0x800001b4` 在 decode；cycle 9105 Case 1/2 报告 `scause=0xc, sepc=stval=0xcafebabe00002000`；cycle 9529 观测 STIP `scause=0x8000000000000005, sepc=0x800001b4`；cycle 9623 handler 重定向后 `sepc=0x800001b8`（标签）；cycle 9669 观测 Case 3 `scause=0xc, sepc=stval=0xdeadbeef00001000`；cycle 25233 UART 输出与 `emu.log:3` 的 `RESULT` 行一致。

## 结论

- `verdict=reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`。
- 根因已定位为 `TrapTvalMod` 同槽位 `flushItself` 清理条件遗漏（`TrapTvalMod.scala:39`），并经波形、UART 自检、原始 Spike 对照与 `fix.diff` 交叉验证；维护者评论引用 PR #7193。
- 波形一致性门禁：`bug_consistency=consistent`（`high`）；规范判定：`violation`（`medium`）；收尾阶段将在 `/dev/shm` 包副本执行隔离复跑，结果记录于 `validation/reproduce.json`。

产物目录：`2026_issue_kmhv2/deliver/issue-7186` · [result.json](../run/result.json)
