# #6214 带程序复现 · reproduced

核心bug:LoadUnit/StoreUnit 将未经指针掩码归一化的原始带标签虚拟地址送入调试地址触发器比较，PMLEN16 下带标签 load 漏触发 M-mode breakpoint 异常。

原始 difftest 判定：`reproduced`（`selfcheck_assertion`）

RTL 提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig`
参考模型：selfcheck（`--no-diff`）

候选程序 2 个 · 实际运行 2 次
- `case/programs/bin/pm-load-trigger-len16.bin` 反汇编：`case/programs/disasm/pm-load-trigger-len16.disasm`
- `case/programs/bin/trigger-control-untagged.bin` 反汇编：`case/programs/disasm/trigger-control-untagged.disasm`

## 触发条件合取式

(EMU 为 RTL 提交 61c446f0be59c77e1954b8cef05ba2406f79b310 的 DefaultConfig 1 核 VCD trace 构建)
∧ (mstatus.MIE=1 且 mie=0)
∧ (PMP 允许全部访问（pmpaddr0=0x3fffffff、pmpcfg0=0x1f）)
∧ (mseccfg.PMM 置为 PMLEN16（mseccfg=0x300000000）)
∧ (tselect=0 且 tdata2=&cell=0x80001030)
∧ (tdata1=0x6000000000000041（mcontrol6 类型、M 模式、load=1、match=EQ、action=0）)
∧ (触发器回读匹配并完成 16 次循环稳定等待)
∧ (程序在 0x800000c8 执行 ld t0,0(a0))
∧ (a0=0x0003000080001030（带标签的 &cell，PMLEN16 掩码后有效地址为 0x80001030）)
∧ (实际访存使用指针掩码后的地址 0x80001030 并读回 0x1122334455667788)

完整规则：
(EMU 为 RTL 提交 61c446f0be59c77e1954b8cef05ba2406f79b310 的 DefaultConfig 1 核 VCD trace 构建) ∧ (mstatus.MIE=1 且 mie=0) ∧ (PMP 允许全部访问（pmpaddr0=0x3fffffff、pmpcfg0=0x1f）) ∧ (mseccfg.PMM 置为 PMLEN16（mseccfg=0x300000000）) ∧ (tselect=0 且 tdata2=&cell=0x80001030) ∧ (tdata1=0x6000000000000041（mcontrol6 类型、M 模式、load=1、match=EQ、action=0）) ∧ (触发器回读匹配并完成 16 次循环稳定等待) ∧ (程序在 0x800000c8 执行 ld t0,0(a0)) ∧ (a0=0x0003000080001030（带标签的 &cell，PMLEN16 掩码后有效地址为 0x80001030）) ∧ (实际访存使用指针掩码后的地址 0x80001030 并读回 0x1122334455667788) ⇒ 带标签 load 使用经 PMLEN16 掩码的有效地址 0x80001030 命中 slot 0 地址触发器并在 0x800000c8 产生 mcause=3 的 M-mode breakpoint 异常（mepc=0x800000c8）

## 运行结果

- `case/programs/bin/pm-load-trigger-len16.bin`（constructed main reproducer，M-mode PMLEN16 tagged load）× selfcheck → `good_trap`（退出码 0），`HIT GOOD TRAP at pc = 0x80000300`，`instrCnt=97, cycleCnt=8623`；程序确认 mseccfg/tdata2/tdata1 回读通过、load 读回 0x1122334455667788 且未触发期望的 breakpoint，因此到达 `bug_triggered` 标记 0x80000300。日志：`run/runs/pm-load-trigger-len16-selfcheck/emu.log`，结果：`run/runs/pm-load-trigger-len16-selfcheck/result.json`。
- `case/programs/bin/trigger-control-untagged.bin`（constructed control，PMM=0 untagged load）× selfcheck → `good_trap`（退出码 0），`HIT GOOD TRAP at pc = 0x80000100`，`instrCnt=83, cycleCnt=8547`；相同触发器配置在未加标签地址上正常命中并进入断点处理，trap handler 校验 `mcause=3` 与 `mepc=0x80000098` 通过后到达 `spec_passed` 0x80000100。日志：`run/runs/trigger-control-untagged-selfcheck/emu.log`，结果：`run/runs/trigger-control-untagged-selfcheck/result.json`。

两条运行均使用精确匹配的 trace-enabled EMU（commit `61c446f0be59c77e1954b8cef05ba2406f79b310`，DefaultConfig，1 核，16 线程，VCD trace），日志记录 `Core  0's Commit SHA is: 61c446f0be, dirty: 0`；完整波形在 `run/wave_full/` 采集并完成分析后清理。

## RTL 分析与最小复现

Issue 无可用原始 ELF/BIN 附件（`source/program-01.txt`、`source/program-02.txt` 仅为 RTL 片段），因此在 `case/programs/src/` 构造两个最小自检程序（`pm-load-trigger-len16.s`、`trigger-control-untagged.s`），并通过 `case/programs/src/build.sh` 生成同 stem 四件套：

- 编译命令：`riscv64-unknown-elf-as -march=rv64im_zicsr_zifencei -mabi=lp64`、`riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all -T case/programs/src/link.ld`、`riscv64-unknown-elf-objcopy -O binary`；工具链默认路径通过 `RISCV64_UNKNOWN_ELF_TOOLCHAIN` 环境变量覆盖。
- 可回编译验证：按 `case/programs/src/build.sh` 重建的 `.bin` 与 `.elf` 分别与 `case/programs/bin/*.bin`、`case/programs/elf/*.elf` 逐字节一致（`cmp -s` 与 SHA256 均一致，详见 `case/programs/programs.json` 的 `rebuild` 与 `report/run_report.md` 所在包内产物）。
- 主程序关键地址：入口 `0x80000000`；`0x80000038 csrw mseccfg,t0` 写入 `0x300000000`（PMM=PMLEN16）并在 `0x80000054` 校验回读；`0x80000058..0x80000074` 配置 slot 0 mcontrol6 `tdata1=0x6000000000000041`（type=6、M=1、load=1、match=EQ）、`tdata2=0x80001030`；`0x800000b4..0x800000c4` 构造带标签指针 `a0=0x0003000080001030`；目标 load `0x800000c8: 00053283 ld t0,0(a0)`；无 trap 时比较读值并跳转 `bug_triggered=0x80000300`，trap handler 在 `0x80000100` 校验 `mcause=3`/`mepc=0x800000c8` 后跳转 `spec_passed=0x80000200`。
- 对照程序：`0x80000030 csrw mseccfg,zero` 关闭 PMM；`0x80000098: 00053283 ld t0,0(a0)` 使用未加标签 `a0=0x80001030`；期望进入 trap handler 并在验证后到 `spec_passed=0x80000100`。

RTL 根因（基于提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 源码）：

- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:941-943` 由原始 `s1_in.vaddr` 构造 `s1_vaddr`（保留 tag bits 49:48）；`:1011` 的 `s1_out.fullva` 已使用 TLB 归一化地址 `io.tlb.resp.bits.fullva`；但 `:1137` 的 `loadTrigger.io.fromLoadStore.vaddr := s1_vaddr` 将原始地址送入触发器。
- `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:290-295` 的 `MemTrigger` 用 `TriggerCmp(vaddr, tdata2, matchType, enable)` 生成 `triggerHitVec`；`src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249` 比较 `data(VAddrBits-1, 0)` 与 `tdata(VAddrBits-1, 0)`（VAddrBits=50），因此 `0x0003000080001030[49:0]` 与 `tdata2=0x80001030` 不相等，触发器不命中。
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:305` 已计算 PMM 归一化的 `s1_fullva`，但 `:347` 的 `storeTrigger.io.fromLoadStore.vaddr := s1_in.vaddr` 存在对称缺陷（未在本次运行程序中执行 store 触发）。
- 上游修复 PR #6311 / commit `130149fc5f9547e735e8f1b647790d9409ff7e88`（message 注明 `This fixes #6214`）正好将 LoadUnit:1137 改为 `s1_out.fullva`、StoreUnit:347 改为 `s1_fullva`。

## 波形分析

完整波形在分析期间保存于 `run/wave_full/`，使用 trace-enabled EMU 采集并用 wavekit 0.8.3 分析，报告完成后已清理完整波形并保留路径/字节数/SHA256/`complete`/`purged` 元数据；交付关键窗口见 `run/wave/`，清单见 `run/wave/wave_manifest.json`，分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。`bug_consistency.verdict=consistent`（置信度 high）：

- 主运行目标 load 在 cycles 8573/8593/8613/8633/8653 进入 LoadUnit s1，`s1_in_r_vaddr=0x0003000080001030`、`io_tlb_resp_bits_fullva=0x80001030`，但 `loadTrigger.tdataVec_io_fromLoadStore_vaddr=0x0003000080001030`、`tdata2=0x80001030`，比较结果 `tiggerVaddrHit_0=0`、`breakPointExp=0`；load 正常返回 `0x1122334455667788`，目标指令 cycle 8657 提交，cycle 8675 到达 `bug_triggered 0x80000300`，全程无 trap。
- 对照组目标 load 在 cycles 8462/8546 进入 s1，比较地址 `0x80001030 == tdata2`，`tiggerVaddrHit_0=1`、`breakPointExp=1`，cycle 8557 产生断点异常（`mcause=0x3`、`mepc=0x80000098`、`mtval=0x80001030`）。

## RISC-V 规范分析

规范判定：`violation`（置信度 `high`）。依据 RISC-V Privileged Architecture v20260120（`latest_verified`）§18.2.6（手册第 200 页 / PDF 第 207 页）原文：“Pointer masking is also applied, when applicable, to the memory access address when matching address triggers in debug.” 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：主/对照程序在精确匹配 RTL 提交的 trace-enabled EMU 上产生相反结果；完整波形证明 `loadTrigger` 比较输入为未掩码原始地址，且上游修复 commit 明确修正该两处信号）
- Issue 期望：PMLEN16 启用时，带标签访存的调试地址触发器比较应使用指针掩码后的地址 `0x80001030`，在目标 load `0x800000c8` 命中并产生 breakpoint 异常。
- 实际观察：主运行 `triggerHitVec` 为 0、无异常，load 返回正确值后进入 `bug_triggered 0x80000300`；对照组（PMM=0，未加标签）正常命中并在 `0x80000098` 产生断点异常。
- 理由：缺陷机制与 issue 描述、RTL 源码及上游修复 diff 完全一致；复现不依赖推测，具备确定性程序自检、日志与波形因果证据。
- 替代解释：触发器未配置/未生效、M-mode 断点未使能、PMP 或地址翻译问题均已由程序回读、对照组成功触发和主运行正确读值排除。

## 结论

判定：`reproduced`；`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。该 issue 为可稳定复现的运行时 RTL bug：精确匹配 RTL EMU 上主程序到达缺陷标记，对照组验证触发器链路正常，波形与规范分析均支持根因判定。产物目录 `workplace/issue-6214`（交付为 `deliver/issue-6214`）· [result.json](../run/result.json)
