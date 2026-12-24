# #6182 带程序复现 · reproduced

核心bug:InterruptFilter 将受 mstatus.MIE 门控的挂起中断向量锁存进 intrVecReg 并经 DelayN(5) 延迟输出，MIE 被清零后没有 flush/kill 清除延迟链中的请求，ROB 的 intrEnable 又直接信任延迟后的 intrBitSetReg 而不复查实时 mstatus.MIE，导致 M 模式在 MIE=0 全局关中断期间仍接收 supervisor timer interrupt。

- Issue: [#6182 Stale interrupt taken after `mstatus.MIE`/`sstatus.SIE`/`vsstatus.SIE` is cleared](https://github.com/OpenXiangShan/XiangShan/issues/6182)
- 结论: verdict=reproduced, reproduced=true, is_rtl_bug=true, deliver=true；精确匹配 RTL EMU 上 8/8 次在 `mstatus.MIE=0` 时接收 supervisor timer interrupt，trap 入口 `mstatus.MPIE=0` 且 `mepc=0x8000006c` 紧随清除 MIE 的 `csrci`。
- 复现程序: `case/programs/bin/repro_stale_intr_mie_clear.bin`（由 `case/programs/src/repro_stale_intr_mie_clear.s` 构造的最小自检程序）
- 关键产物: `run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`

## 触发条件合取式

(RTL 提交=2acbf327cf7fb514593acc00d4c41117ec499e08) ∧
(CONFIG=DefaultConfig) ∧
(NUM_CORES=1) ∧
(处理器处于 M-mode) ∧
(mideleg=0) ∧
(menvcfg.STCE=0（mip.STIP 可由软件写入）) ∧
(mie=0x20（STIE=1）) ∧
(mip=0x20（STIP=1）) ∧
(执行 csrsi mstatus,8 使 mstatus.MIE 从 0 变为 1) ∧
(随后执行 csrci mstatus,8 使 mstatus.MIE 从 1 变为 0) ∧
(InterruptFilter 在 MIE=1 窗口锁存的 intrVecReg 经 DelayN(5) 延迟后仍输出 interruptVec.valid) ∧
(ROB 的 intrEnable 未重新检查实时 mstatus.MIE) ∧
(csrci 后 16 条 interrupt-safe ALU 指令期间 ROB 队头满足中断接收条件)

完整规则：(RTL 提交=2acbf327cf7fb514593acc00d4c41117ec499e08) ∧ (CONFIG=DefaultConfig) ∧ (NUM_CORES=1) ∧ (处理器处于 M-mode) ∧ (mideleg=0) ∧ (menvcfg.STCE=0（mip.STIP 可由软件写入）) ∧ (mie=0x20（STIE=1）) ∧ (mip=0x20（STIP=1）) ∧ (执行 csrsi mstatus,8 使 mstatus.MIE 从 0 变为 1) ∧ (随后执行 csrci mstatus,8 使 mstatus.MIE 从 1 变为 0) ∧ (InterruptFilter 在 MIE=1 窗口锁存的 intrVecReg 经 DelayN(5) 延迟后仍输出 interruptVec.valid) ∧ (ROB 的 intrEnable 未重新检查实时 mstatus.MIE) ∧ (csrci 后 16 条 interrupt-safe ALU 指令期间 ROB 队头满足中断接收条件) ⇒ 在 mstatus.MIE=0 的全局关中断期间不得接收该 M 模式中断，不得进入 trap，程序应输出 TRAPS=0、STALE=0 与 RESULT: CLEAN_NO_STALE_INTERRUPT。

## 可直接运行产物

同 stem 四件套与可回编译源码均在包内，SHA256 记录于 `case/programs/programs.json` 和 `run/result.json:programs`：

| 类别 | 包内路径 | SHA256 |
|---|---|---|
| BIN | `case/programs/bin/repro_stale_intr_mie_clear.bin` | `f805d4473e40dd8c2aed47c3b261de3b61735f505222b9272c2c4c0318d171cf` |
| ELF | `case/programs/elf/repro_stale_intr_mie_clear.elf` | `38fbbdc322e541bc589835a4c0fc1dd34e57bb873c73285ae931685dafd4ed15` |
| DISASM | `case/programs/disasm/repro_stale_intr_mie_clear.disasm` | `c90153ef142e1cdb2df80f90170154d8eaa24f06c456dce25c14e668fdb80dda` |
| 汇编源码 | `case/programs/src/repro_stale_intr_mie_clear.s` | `ac33c918d8853ab1bef8027baa6d056125130852e1b3f20cedce80216b93438b` |
| 链接脚本 | `case/programs/src/link.ld` | `8def12709eb1ac7ef28cef8c8eb502fd1f6e53c2d978f9e7608fee658f731866` |
| 构建脚本 | `case/programs/src/build.sh` | `22cebde0bd468e87dd2ffbb6d09ce910c7522dde947ec16a59e494e6f96589d0` |

- 构造原因：issue #6182 的 `source_files` 与 `archive_files` 均为空，未提供可运行程序；依据 `description.md` 的静态分析描述构造最小自检程序。
- 程序逻辑：设置 `mtvec`、`mideleg=0`、`mie=0`、`mip=0`、`satp=0`，并执行 `csrw menvcfg,zero`；共 8 次尝试，每次设置 `mie=0x20`（STIE）、`mip=0x20`（STIP），随后 `csrsi mstatus,8` 置 MIE=1，紧接着 `csrci mstatus,8` 清 MIE=0，再执行 16 条 interrupt-safe `addi x0,x0,0`；trap handler 记录首次 `mcause/mstatus/mepc`，并统计“中断且 `mstatus.MPIE=0`”的 trap 次数到 STALE；结束前通过 UART 打印自检行并以 `li a0,0; .word 0x0005006b` 触发平台 good trap（`0x800001b4`）。
- 关键地址：`csrrsi mstatus,8` 位于 `0x80000064`，`csrrci mstatus,8` 位于 `0x80000068`，后继 `addi x0,x0,0` 位于 `0x8000006c`，`mtrap` 位于 `0x800001c0`。
- `menvcfg.STCE` 初始化说明：在支持 Sstc（EXT_SSTC）的配置下，`MachineLevel.scala` 的 `MEnvCfg` 将 `menvcfg.STCE` 复位为 1，`MipModule` 在 `STCE=1` 时令 `mip.STIP` 由平台中断输入只读，软件写 `mip.STIP` 会被忽略；因此程序先把 `menvcfg.STCE` 清零，再写 `mip=0x20` 使 STIP 挂起。
- 重新构建命令：`bash case/programs/src/build.sh <output-dir>`；工具链为 `riscv64-unknown-elf-gcc (xPack GNU RISC-V Embedded GCC x86_64) 15.2.0`。

## 程序重建验证

- 从 `case/programs/src/repro_stale_intr_mie_clear.s`、`link.ld`、`build.sh` 在独立目录重新编译，生成 BIN 与 ELF 均与包内文件逐字节一致（`bin_byte_identical=true`、`elf_byte_identical=true`）。
- 重建产物 SHA256：BIN `f805d4473e40dd8c2aed47c3b261de3b61735f505222b9272c2c4c0318d171cf`；ELF `38fbbdc322e541bc589835a4c0fc1dd34e57bb873c73285ae931685dafd4ed15`。
- 详细重建记录见 `case/programs/programs.json` 的 `rebuild` 字段与 `run/result.json:constructed.rebuild`。

## EMU 与参考模型

- 使用包内精确匹配 EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`，SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`，大小 284,704,056 字节。
- 匹配三元组：RTL commit `2acbf327cf7fb514593acc00d4c41117ec499e08`、`CONFIG=DefaultConfig`、`NUM_CORES=1`；trace 模式 `EMU_TRACE=1` / VCD，`EMU_THREADS=0`，difftest=1，chiseldb=1，status=matched，build_status=done。
- 版本核查：`artifacts/emulator/build.log` 记录 config=DefaultConfig、cores=1、threads=0、trace=1、difftest=1、chisel=1，`--config DefaultConfig --num-cores 1 --with-chiseldb --enable-difftest`，`[CommitIDModule] SHA=2acbf327cf, dirty=0`，`make complete` 且 `unshare/make rc=0`；运行日志亦打印 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`。
- commit 说明：issue 元数据 `rtl_commit` 为空；`2acbf327cf7fb514593acc00d4c41117ec499e08`（2026-06-24 14:24:27 +0800，`fix(MemBlock): vSegmentUnit needs to connect ready to IQ (#6123)`）由 issue 创建日期 2026-07-02、分支 `master (kunminghu-v2)`、静态分析行号位置（`InterruptFilter.scala` L463-564 与 `Rob.scala` L576-577）以及共享索引中该 commit 的精确匹配已验证 EMU 共同确定。
- 参考模型：采用 `selfcheck`（`--no-diff`），无需 NEMU/Spike 外部参考库；判定依据为程序自身 UART 自检输出和平台 good-trap 终止。
- 共享索引与构建目录仅只读查询；包内 `artifacts/emulator/local_index.json` 记录所选共享已验证 EMU 的拷贝来源。

## 运行结果

- 记录运行命令（包内相对路径）：

```text
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 \
  -i case/programs/bin/repro_stale_intr_mie_clear.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd
```

- 结果记录：`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/result.json`，`outcome=good_trap`，`exit_code=0`，`timed_out=false`，`duration_seconds=260.987`。
- 关键日志（`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log`）：

```text
ATTEMPTS=0000000000000008 TRAPS=0000000000000008 STALE=0000000000000008 MCAUSE=8000000000000005 MSTATUS=0000040A00001800 MEPC=000000008000006C
RESULT: STALE_INTERRUPT_TAKEN
Core 0: HIT GOOD TRAP at pc = 0x800001b4
Core-0 instrCnt = 2,360, cycleCnt = 17,837, IPC = 0.132309
```

- 判定解读：`mcause=0x8000000000000005` 最高位为 1 表示中断，异常码 5 为 supervisor timer interrupt；`mideleg=0` 使其路由至 M-mode。trap 入口 `mstatus=0x0000040A00001800` 的 MIE(bit 3)=0、MPIE(bit 7)=0、MPP(bits 12:11)=3（M-mode）；MPIE=0 证明进入 trap 前 MIE 已经为 0。`mepc=0x8000006c` 是 `0x80000068` 处 `csrci mstatus,8` 之后的第一条 `addi x0,x0,0`，进一步确认 trap 发生在清除 MIE 之后。自检程序把“中断且 MPIE=0”计为过期中断，8 次尝试全部命中（STALE=8），输出 `RESULT: STALE_INTERRUPT_TAKEN`。
- 期望行为：`mstatus.MIE=0` 时 M-mode 中断全局禁用，不应进入 trap；合规实现应得到 `TRAPS=0`、`STALE=0`、`RESULT: CLEAN_NO_STALE_INTERRUPT`，并正常到达 `HIT GOOD TRAP at pc=0x800001b4`。
- 本次运行自检期望与实际一致：`selfcheck.matches_expected=true`，`expected_mismatch=false`；运行在平台 good trap 正常结束。

## RTL 分析

静态分析与运行结果对应到以下 RTL 机制（源码位于 XiangShan 提交 `2acbf327cf7fb514593acc00d4c41117ec499e08`）：

1. **中断滤波与锁存**：`src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala` L463-467 用当前 `mstatusMIE` 门控生成 `mIRVecTmp`（L469-479 对 `hsIRVecTmp`/`vsIRVecTmp` 分别用 `sstatusSIE`/`vsstatusSIE` 门控）；L533-534 选择 `normalIntrVec`/`intrVec`；L544-550 将结果锁存到 `intrVecReg`。该寄存器在使能位从 1 变为 0 时没有清除（flush/kill）逻辑。
2. **固定延迟输出**：L556 使用 `DelayN(intrVecReg, 5)` 将锁存后的中断向量延迟 5 拍；L563-564 以 `delayedIntrVec.orR || delayedDebugIntr` 驱动 `io.out.interruptVec.valid`。因此当软件在 `csrsi mstatus,8` 之后很快执行 `csrci mstatus,8` 时，MIE=1 窗口内被锁存的请求仍沿延迟链继续向前传播。
3. **CSR 串行化与时间窗口**：NewCSR 的 CSR 操作通过状态机串行执行（每条 CSR 指令至少占用若干拍），`csrsi` 与随后紧邻的 `csrci` 完成时，延迟链中仍保留先前采样的请求；随后 16 条 interrupt-safe ALU 指令使 ROB 队头在请求到达时满足中断接收条件。
4. **ROB 未复核实时 MIE**：`src/main/scala/xiangshan/backend/rob/Rob.scala` L576-577 中 `intrBitSetReg = RegNext(io.csr.intrBitSet)`，`intrEnable = intrBitSetReg && !hasWaitForward && deqPtrEntry.interrupt_safe && !deqHasFlushed`；该逻辑只信任延迟后的 `intrBitSetReg`，未重新检查实时 `mstatus.MIE`（也未按当前特权级/虚拟化状态复核使能位），因此过期请求被当作合法中断送入 trap。
5. **与 issue 描述一致**：issue #6182 指出的静态缺陷正位于 `InterruptFilter.scala` L463-564 与 `Rob.scala` L576-577；修复方向应为在延迟输出端重新按实时使能位门控，或在使能位清零时冲刷延迟链/锁存寄存器，并在 ROB 接收中断前复查当前有效的中断使能条件。
6. **初始化与触发条件的关系**：`src/main/scala/xiangshan/.../MachineLevel.scala` 的 `MEnvCfg` 在 EXT_SSTC 下将 `menvcfg.STCE` 复位为 1，`MipModule` 在 `STCE=1` 时令 `mip.STIP` 由平台中断输入只读；程序显式执行 `csrw menvcfg,zero` 后 `csrw mip,0x20` 才能把 STIP 置位，从而构造出真实的 pending 条件。

## RISC-V 规范分析

依据经 `/xs-riscv-manual` 核验的最新正式版《The RISC-V Instruction Set Manual, Volume II: Privileged Architecture》**v20260120 Official Release**，总体判定 **violation**，置信度 high。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- **§3.1.6.1 Privilege and Global Interrupt-Enable Stack in mstatus register**（手册第 32 页 / PDF 第 39 页）：原文 “When a hart is executing in privilege mode x, interrupts are globally enabled when xIE=1 and globally disabled when xIE=0. ...”；要求 M-mode 在 `mstatus.MIE=0` 时全局禁用 M-mode 中断，不得接收任何 M-mode 中断。实测在 MIE=0 后仍进入 supervisor timer interrupt trap，违反该条。
- **§3.1.6.1**（手册第 32 页 / PDF 第 39 页）：原文 “When a trap is taken from privilege mode y into privilege mode x, xPIE is set to the value of xIE; xIE is set to 0; and xPP is set to y.”；trap 入口 `mstatus.MPIE=0` 证明 trap 前 MIE 已为 0，结合 `mepc=0x8000006c` 紧随 `csrci mstatus,8`，证明 trap 在全局关中断期间被接收。
- **§15.6.2 Trap Entry**（手册第 181 页 / PDF 第 188 页）：进入 M-mode trap 时硬件写入 `mstatus` 的 `MPIE`/`MIE` 及 `mepc`、`mcause` 等 CSR；handler 读到的 `mcause=0x8000000000000005`、`mstatus=0x0000040A00001800`、`mepc=0x8000006c` 为硬件 trap 入口值，确认 MPIE=0 是架构状态证据。
- 规范来源：https://docs.riscv.org/reference/isa/v20260120/ ，PDF https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf 。

## 波形分析

- 使用 `wavekit` 对完整波形执行 `scripts/wave_analyze.py` 分析，一致性判定 **bug_consistency=consistent**，置信度 **high**，状态 `pass`。
- 完整波形：`run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd`，VCD 格式，3,572,385,151 字节，SHA256 `5003fd804e21d2e1780829b239e43c44dc6894620ad946ff6cb2da47b6d76f63`，`complete=true`，`truncated=false`，`delivery_included=false`。
- 分析及报告完成后已按策略清理完整波形：`run/wave_full/**` 不存在于工作区与交付包，仅在 `run/result.json`、`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md` 中保留路径、字节数、SHA256、`complete=true`、`purged=true`、`purged_at=2026-12-24T04:53:35+08:00`、`purge_reason=analysis_and_report_complete`。
- 派生关键窗口：`run/wave/repro_stale_intr_mie_clear.bin-selfcheck_window.vcd`，167,959 字节，SHA256 `5d782578d3ddfb3a093574a8267856caa13c93df9452459d023be4e4ba884015`，覆盖 cycle 8325-10251（time 16650-20502），包含 ROB commit PC、CSR（mcause/mepc/mstatus 等）与 UART 输出等选定信号。
- 清单与文本事件：`run/wave/wave_manifest.json`、`run/wave/text/repro_stale_intr_mie_clear.bin-selfcheck_events.txt`；详细报告：`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 一致性检查 C1-C7 全部通过：C1 reproduced+is_rtl_bug 触发强制分析；C2 目标 PC `0x8000006c` 解析；C3 目标 PC 在反汇编中；C4 波形观察到目标 PC（rob_commit 事件）；C5 trap 快照 `mcause=0x8000000000000005`、`mepc=0x8000006c` 与目标一致；C6 波形 CSR 值与 issue/日志报告的实际行为一致（mcause=0x8000000000000005、mepc=0x8000006c、mstatus=0x40a00001800）；C7 波形 UART 输出匹配运行日志 `RESULT: STALE_INTERRUPT_TAKEN`。

## AI 语义复核

- `matches_issue=true`，置信度 high：运行现象与 issue 标题及静态分析描述一致——在清除 `mstatus.MIE` 后仍接收了过期中断。
- 期望 vs 实际：期望 MIE=0 时 `TRAPS=0`、`STALE=0`、`RESULT: CLEAN_NO_STALE_INTERRUPT`；实际 8/8 次进入 supervisor timer interrupt trap，trap 入口 `mstatus.MPIE=0`（MPP=M-mode），`mepc=0x8000006c` 位于 `csrci mstatus,8` 之后，输出 `RESULT: STALE_INTERRUPT_TAKEN`。
- `is_rtl_bug=true` 依据：程序在精确匹配 commit/config/cores 的 RTL EMU 上实际运行，触发了 InterruptFilter/DelayN 与 Rob.intrEnable 机制对应的运行时架构错误；非构建、elaboration、配置问题，也非工具/环境不匹配。
- 替代解释审查：无。运行采用 `--no-diff` selfcheck 模式，判定不依赖超出程序的参考模型；trap handler 直接读取 trap 入口的 `mcause/mstatus/mepc`，`MPIE=0` 与 `mepc` 紧随 `csrci` 共同排除“中断在 MIE=1 合法窗口被接收”的解释；波形 CSR 事件与 UART 输出进一步独立确认。
- 保留与交付决定：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；工作区与交付包均保留四件套、运行记录、波形分析报告和 RISC-V 规范分析报告。

## 结论

- verdict=`reproduced`，reproduced=true，is_rtl_bug=true，deliver=true，program_reproduced=true。
- 缺陷机制：InterruptFilter 在 MIE=1 窗口锁存的请求经 `DelayN(5)` 延迟后在 MIE=0 期间继续输出 `interruptVec.valid`，ROB `intrEnable` 未复查实时 MIE，导致过期 M-mode 中断被接收；架构影响是软件清除 MIE 后仍可能被异步 trap，破坏关中断临界区。
- 证据：`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log`、`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/result.json`、`run/result.json`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`。
- 隔离复跑由 `scripts/finalize_repro.py` 在 `/dev/shm` 包副本中执行，结果记录于 `validation/reproduce.json`。
- 已知限制：复现程序为构造的最小自检程序；RTL commit 与配置由元数据/行号/已验证 EMU 推断（issue 未给出）；仅覆盖 M-mode `mstatus.MIE` 场景；使用 `--no-diff` 自检模式无外部参考轨迹；完整波形已清理不进入交付包。

产物目录 `.` · [result.json](../run/result.json)
