# #6500 带程序复现 · reproduced

原始判定：`reproduced`（`selfcheck_bad_trap`；issue 使用 `--no-diff`，由 `RESULT` 行与预期 `HIT BAD TRAP` 判定）

RTL 提交 `2e148b41d52307bb90d0e7812462dacd90bc8b33` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`
参考模型：`selfcheck`（`--no-diff`；未使用 NEMU/Spike 参考库；difftest 不比较中断 take-point）

候选程序 2 个 · 实际运行 1 次
- `csr-misc-poc-riscv64-xs.bin` 反汇编：`case/programs/disasm/csr-misc-poc-riscv64-xs.disasm`（原始附件程序，保留但未重跑）
- `wfi-ld-min.bin` 反汇编：`case/programs/disasm/wfi-ld-min.disasm`（本次实际运行的最小自检程序）

## 触发条件合取式

(RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33)
∧ (Config=DefaultConfig)
∧ (核数=1)
∧ (M 模式执行)
∧ (mtvec=0x80000124)
∧ (mstatus.MIE=1)
∧ (mie.MTIE=1)
∧ (mtimecmp=mtime+4)
∧ (WFI 停顿期间 Machine timer interrupt pending)
∧ (执行前 flag(0x80000240)=0)
∧ (PC=0x8000004c 执行 wfi)
∧ (WFI 后继指令为 PC=0x80000050 的 2 字节压缩 c.ld a0,0(s0))
∧ (c.ld 访存地址=0x80000240)

完整规则：
(RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33) ∧ (Config=DefaultConfig) ∧ (核数=1) ∧ (M 模式执行) ∧ (mtvec=0x80000124) ∧ (mstatus.MIE=1) ∧ (mie.MTIE=1) ∧ (mtimecmp=mtime+4) ∧ (WFI 停顿期间 Machine timer interrupt pending) ∧ (执行前 flag(0x80000240)=0) ∧ (PC=0x8000004c 执行 wfi) ∧ (WFI 后继指令为 PC=0x80000050 的 2 字节压缩 c.ld a0,0(s0)) ∧ (c.ld 访存地址=0x80000240) ⇒ mcause=0x8000000000000007，mepc=0x80000050（wfi+4），trap handler 先置 flag=1，随后 c.ld 读到 ld_flag=1

## 运行结果

- `wfi-ld-min.bin`（raw，`constructed:case/programs/src/wfi-ld-min.s`）× selfcheck → `bad_trap`（退出码 1，`instrCnt=800`，`cycleCnt=12079`，耗时 219.328 s）
  - 命令：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 -i case/programs/bin/wfi-ld-min.bin --no-diff --ram-size=8386560MB -I 5000 -C 20000 --dump-wave-full --wave-path=run/wave_full/wfi-ld-min-selfcheck.vcd`
  - L5：`Core  0's Commit SHA is: 2e148b41d5, dirty: 0`
  - L8：`RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`
  - L29830：`Core 0: HIT BAD TRAP at pc = 0x8000011c`
  - L29831：`Core-0 instrCnt = 800, cycleCnt = 12079, IPC = 0.066231`
  - 运行日志：`run/runs/wfi-ld-min-selfcheck/emu.log`；完整波形：`run/wave_full/wfi-ld-min-selfcheck.vcd`（2,403,902,046 bytes，SHA256 `5a06ebb3d0b98f4697e462038056584dff3ee16137942dd5ff822cb3a50870d1`）。
- 原始附件程序 `csr-misc-poc-riscv64-xs.bin` 保留在 `case/programs/bin/`；原始日志 `case/original_logs/emu_nodiff_trimmed.log` 作为附件来源证据保留（L4 marker `2acbf327cf`；L27-31 `wfi;ld` 报告 `mepc-wfi=+6` 且读到旧 `flag=0`；L47-51 `wfi;ld x3` 为 `+10`；L52 汇总 `[C] WFI mepc != wfi+4: YES (bug)`；L53 为 `182,769 instr / 531,111 cycles`）。本次未重跑该完整原始程序。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 RTL `2e148b4` / `DefaultConfig` / 1 core 的 verified trace-enabled EMU 上，最小程序在 `wfi` 后出现规范禁止的后继 `c.ld` 抢跑与 `mepc = wfi+6`，直接对应 issue 描述的运行时缺陷）
- Issue 期望：使能中断在 WFI 停顿期间 pending 时，trap 必须在 WFI 的下一条指令上接收，`mepc = wfi + 4`。对 `0x8000004c: wfi`、`0x80000050: c.ld a0,0(s0)`（`0x80000052: nop`），期望 `mepc=0x80000050`，handler 先置 `flag=1`，随后 `c.ld` 读到 `ld_flag=1`。
- 实际观察：`c.ld` 在 trap 前提交并读到旧 `flag=0`；trap 落在 `0x80000052` 的 `nop` 上，`mcause=0x8000000000000007`、`mepc=0x80000052`（`wfi+6`）；程序输出 `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`，随后在 `0x8000011c` 触发程序预期的 bad trap（`instrCnt=800`、`cycleCnt=12079`）。
- 理由：issue 描述的三个关键现象——WFI 后继 load 抢跑、`mepc = wfi+6`、load 读到旧值 `ld_flag=0`——均在匹配 EMU 上复现；RTL `Rob.scala` 的 `hasWFI` 清除与 `intrEnable`/`interrupt_safe` 门控结构解释了该行为；RISC-V Privileged ISA §3.3.3 明确要求 `mepc = pc + 4`。因此判定为有效 issue 且为真实运行时 RTL bug。
- 替代解释：已排除程序自身逻辑错误、中断未使能或中断类型错误：程序启动了 `mtimecmp = mtime + 4` 并使能 `mie.MTIE`/`mstatus.MIE`，`mcause=0x8000000000000007` 证实是 Machine timer interrupt；无 load 的对照路径（`wfi;nop`，见原始附件日志 L25-26）为 `mepc-wfi=+4` 正常，说明差异来自 WFI 后继指令类别与 RTL `interrupt_safe` 门控，而非测试环境。
  - 证据：`run/runs/wfi-ld-min-selfcheck/emu.log` L5（`Core  0's Commit SHA is: 2e148b41d5, dirty: 0`）、L8（`RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`）、L29830（`HIT BAD TRAP at pc = 0x8000011c`）、L29831（`instrCnt=800, cycleCnt=12079`）
  - 证据：`case/programs/disasm/wfi-ld-min.disasm` L27-L29（`8000004c: 10500073 wfi`、`80000050: 6008 ld a0,0(s0)`、`80000052: 0001 nop`）
  - 证据：`case/original_logs/emu_nodiff_trimmed.log` L4、L25-L27、L47、L52-L53

## RTL 分析与最小复现

- RTL 根因（commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`）：
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:404-423`：`hasWFI` 在 WFI 位于 ROB 头时保持有效；L410 `io.cpu_halt := hasWFI && wfiSafe` 确实使 hart 停顿；L421-423 在 `RegNext(RegNext(io.csr.wfiEvent))`、flush 或 `wfi_timeout` 时仅清除 `hasWFI`，未把唤醒与中断 trap 入口绑定。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:576`：`val intrEnable = intrBitSetReg && !hasWaitForward && deqPtrEntry.interrupt_safe && !deqHasFlushed`，中断入口要求 ROB 头指令为 `interrupt_safe`。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:1137-1151`：`allow_interrupts` 将 load/store、fence、CSR、vset 与 AMO 判为 `interrupt_safe=false`。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1141-1142`：`io.status.wfiEvent := debugIntr || (mie.rdata.asUInt & mip.rdata.asUInt).orR || nmip.asUInt.orR`，pending enabled interrupt 可产生 `wfiEvent` 并唤醒 WFI，但不会强制在同一条 WFI 后继指令上接收 trap。
  - 结果：`wfi` 后继的 2 字节 `c.ld` 不是 interrupt-safe，ROB 先提交该 load（读取 handler 尚未写入的旧 `flag=0`），中断被推迟到随后的 `nop`（`interrupt_safe=true`），于是得到 `mepc=0x80000052=wfi+6` 而非规范要求的 `0x80000050=wfi+4`。
- 最小复现触发条件与源码：
  - 源码：`case/programs/src/wfi-ld-min.s`；链接脚本：`case/programs/src/link.ld`；构建脚本：`case/programs/src/build.sh`。
  - 关键地址：`0x8000004c: 10500073 wfi`、`0x80000050: 6008 ld a0,0(s0)`（2 字节压缩 `c.ld`）、`0x80000052: 0001 nop`；M-mode trap handler 位于 `0x80000124`，把 `flag=1` 写到 `0x80000240`，`flag` 初值为 0；程序末尾在 `0x8000011c` 执行故意 bad trap（`.word 0x0005006b`）作为预期终止事件。
  - 触发序列：M-mode 设置 `mtvec`；将 `mtimecmp` 设为 `mtime+4`；使能 `mstatus.MIE` 与 `mie.MTIE`；执行 `wfi ; c.ld a0,0(s0) ; nop`。若 `c.ld` 在 trap 前提交，则读到 `ld_flag=0` 且 `mepc=0x80000052`，程序打印 `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED` 并触发预期 bad trap。
  - 构建命令：`case/programs/src/build.sh <output-dir>`；内部使用 `riscv64-unknown-elf-gcc -march=rv64imafdc_zicsr_zifencei -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none` 编译并链接，`objcopy -O binary` 导出 BIN，`objdump -D -b binary -m riscv:rv64 --adjust-vma=0x80000000` 生成反汇编。
  - 构建验证：生成的 `case/programs/bin/wfi-ld-min.bin`（608 bytes，SHA256 `5fafa8792b4f979fbb3de64f4a0563b921a264e6f25b1cd0754d35b162295358`）与本次运行所用 BIN 完全一致；两个隔离目录重建的 BIN、ELF、disasm 均 `cmp -s` 通过且 SHA256 一致。

## RISC-V 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release。
- §3.3.3 Wait for Interrupt（手册第 62 页 / PDF 第 69 页）：`If an enabled interrupt is present or later becomes present while the hart is stalled, the interrupt trap will be taken on the following instruction, i.e., execution resumes in the trap handler and mepc = pc + 4.` 本实现确实通过 `hasWFI`/`io.cpu_halt` 停顿 WFI，且唤醒源是已使能的 Machine timer interrupt，因此同页 NOTE 中“将 WFI 视为 NOP / 任意原因恢复”的允许条款不适用。
- §3.1.14 Machine Exception Program Counter (mepc)（手册第 49 页 / PDF 第 56 页）：M-mode trap 进入时 `mepc` 写入被中断指令的虚拟地址；结合 §3.3.3，WFI 被中断唤醒时应为 `wfi+4=0x80000050`。
- §3.1.15 Machine Cause (mcause) / Table 16（手册第 50 页 / PDF 第 57 页）：Interrupt=1、Exception Code=7 表示 Machine timer interrupt，RV64 下为 `0x8000000000000007`。
- 详细映射见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（规范判定 `violation`，置信度 `high`）。

## 波形分析

- 使用 wavekit 0.8.3 解析完整波形 `run/wave_full/wfi-ld-min-selfcheck.vcd`（仅保存在 workplace，不进入 deliver），按 `TOP.clock` 上升沿采样。
- 派生关键窗口 `run/wave/wfi-ld-min_window.vcd`：cycles `8612..9214`（time `17224..18428`），含 40 个选定信号；事件文本 `run/wave/text/wfi-ld-min_events.txt`；来源与哈希记录于 `run/wave/wave_manifest.json`。
- 波形观察：`0x80000052` 在 37 个 `rob_commit` PC 事件中被观察到（首次 cycle 8762）；cycle 8773 观察到 `mcause=0x8000000000000007`、`mepc=0x80000052`；cycle 12133 的 UART 输出与运行日志 `RESULT` 行一致。
- 目标 PC 说明：`0x80000052` 是实际观察到的 trap `mepc`（`nop`），而架构期望的 trap PC 是 `0x80000050`（`c.ld`）；两者相差 2 字节正是 `c.ld` 抢跑、trap 滑到 `nop` 的缺陷证据，与 issue 一致而非矛盾。
- `bug_consistency.verdict = consistent`（置信度 `high`，C1-C7 全部 `pass`）；详细分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 程序重建验证

- 原始附件程序 `csr-misc-poc-riscv64-xs.bin`（SHA256 `68dfe4d0ddde65eaefb3135dbb5e3df40fecb291af829b50d894a3ed83cd4eed`）保留在 `case/programs/bin/`；原始 C 源码 `case/programs/src/csr-misc-poc-original-main.c`（SHA256 `0cd18072816269e6f783ac3e4bc4f80b928f1be038d0b01147b7ed04abfcc8fe`）与 `case/programs/src/csr-misc-poc-original-Makefile` 保留。
- 由原始附件反汇编生成可回编译汇编 `case/programs/src/csr-misc-poc-riscv64-xs.s`（SHA256 `c893486c639cba5d967e9badb3d9177dbcb78e06b8e7e2c6743d94bd23c3ad88`）与重建脚本 `case/programs/src/rebuild-original.sh`；重建命令 `case/programs/src/rebuild-original.sh <output-dir>`，重建 BIN 与原 BIN 逐字节一致（`cmp -s` 通过，SHA256 同为 `68dfe4d0ddde65eaefb3135dbb5e3df40fecb291af829b50d894a3ed83cd4eed`）。`case/programs/elf/csr-misc-poc-riscv64-xs.elf` 由该脚本从重建 `.s` 确定性生成（SHA256 `7c12c7fd44706e2e92e779e3375a7513d3d8682f36260c59db9061d12dca00b9`，隔离重建 ELF 与保留 ELF `cmp -s` 一致）；原附件无 ELF，不声称与原缺失 ELF 一致。
- 最小程序 `wfi-ld-min` 保留文件与重建结果：
  - `case/programs/src/wfi-ld-min.s` SHA256 `6dd794b13e38f051a570913f3efda72c1c02ba86ec41e21566e3a04d3829eeb6`
  - `case/programs/bin/wfi-ld-min.bin` SHA256 `5fafa8792b4f979fbb3de64f4a0563b921a264e6f25b1cd0754d35b162295358`
  - `case/programs/elf/wfi-ld-min.elf` SHA256 `5644aa913b32d8920fdfa762fe86b05911e2e35736ef140bda89802b175a3aab`
  - `case/programs/disasm/wfi-ld-min.disasm` SHA256 `4d08df793078fab912967b2c8e20f204f66e2b3f00eb06253c1681ce626cf529`
  - 重建命令 `case/programs/src/build.sh <output-dir>`；在隔离目录重复两次重建，BIN/ELF/disasm 均 `cmp -s` 通过且 SHA256 一致；该 BIN 即本次运行所用 BIN，重建后未再次运行 EMU。`wfi-ld-min.elf` 为构造程序的确定性构建产物，并非缺失原 ELF 的重建。
- 工具链：`riscv64-unknown-elf-gcc 16.1.0`、`GNU Binutils 2.47.20260726`（记录于 `run/version.json`）。完整重建记录见 `case/programs/programs.json`。

## 结论

`reproduced`：在匹配 RTL `2e148b41d52307bb90d0e7812462dacd90bc8b33`、`DefaultConfig`、1 core 的验证后 trace-enabled EMU 上运行最小自检程序 `wfi-ld-min.bin`，复现了 `wfi` 被 enabled MTI 唤醒后后继 2 字节 `c.ld` 在 trap 前提交、`mepc=0x80000052 (wfi+6)`、`ld_flag=0` 的运行时缺陷；与 issue 描述、原始附件日志、RISC-V §3.3.3 及波形一致性结论（`consistent`）一致。判定 `verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`。原始附件程序完整保留但未重跑；独立环境复验尚未执行（`validation/reproduce.json` 为 `not_run`）。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis_report.md](wave_analysis_report.md) · [spec_analysis_report.md](spec_analysis_report.md)
