# #7252 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/mcontrol6_spurious_victim_ld-nemu/emu.log`（mcause=3、mepc=0x800000a4、mtval=0x80090000）、`run/runs/mcontrol6_spurious_victim_ld-nodiff/emu.log`（终止于 fail_victim_spurious 路径 0x800000f8）、`report/wave_analysis.json`（cycle 8585 观察到 mcause=3、mepc=0x800000a4、mtval=0x80090000）

## 规范依据

- 手册版本：RISC-V Debug Specification v1.0（`latest_verified`；官方入口 `https://docs.riscv.org/reference/debug/` 指向 v1.0，PDF：`https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`）
- 相关手册核验：RISC-V ISA Manual v20260120（通过 `/xs-riscv-manual` 的 `scripts/lookup.py --check-update` 校验：Official latest v20260120，Active edition v20260120，up to date，来源 `https://docs.riscv.org/reference/isa/`）。Sdtrig 定义在独立的 Debug Specification 中，不在 ISA Privileged 卷正文内。
- 卷/章节与页码（均为 Debug Specification v1.0）：
  - Chapter 5 §Sdtrig (ISA Extension)：手册第 59 页 / PDF 第 64 页
  - §5.2 Actions, Table 12 action encoding：手册第 60 页 / PDF 第 65 页
  - §5.3 Priority, Table 13：手册第 60-61 页 / PDF 第 65-66 页
  - §5.7.12 Match Control Type 6 (mcontrol6) — timing：手册第 74 页 / PDF 第 79 页
  - §5.7.12 mcontrol6 — tval 语义：手册第 78 页 / PDF 第 83 页
  - §5.7.12 mcontrol6 — action：手册第 81 页 / PDF 第 86 页
  - §5.7.12 mcontrol6 — match：手册第 83 页 / PDF 第 88 页
  - §5.7.12 mcontrol6 — load：手册第 84 页 / PDF 第 89 页

### 规范原文与要求

1. Chapter 5（手册第 59 页 / PDF 第 64 页）：

   > A trigger matches when the conditions that it specifies (e.g. a load from a specific address) are met. A trigger fires when a trigger that matches performs the action configured for that trigger.

   要求：只有满足指定条件的 trigger 才 match，只有 match 的 trigger 才执行配置的 action。

2. §5.7.12 mcontrol6 match（手册第 83 页 / PDF 第 88 页）：

   > 0 (equal): Matches when any compare value equals tdata2.

   要求：`match=0` 时，被访问虚拟地址必须等于 `tdata2` 才匹配。

3. §5.7.12 mcontrol6 load（手册第 84 页 / PDF 第 89 页）：

   > When set, the trigger fires on the virtual address or data of any load.

   要求：`load=1` 使 trigger 在 load 的虚拟地址或数据上触发；与 `match=0` 组合时，仅当地址比较等于 `tdata2` 的 load 才应触发。

4. §5.2 Actions Table 12（手册第 60 页 / PDF 第 65 页）与 §5.7.12 timing（手册第 74 页 / PDF 第 79 页）：

   > 0 Raise a breakpoint exception. ... xepc must contain the virtual address of the next instruction that must be executed to preserve the program flow.

   > timing 0 (before): ... xepc or dpc (depending on action) must be set to the virtual address of the instruction that matched.

   要求：`action=0` 产生 breakpoint exception，`xepc`（即 trap 保存的 `mepc`）应指向匹配 trigger 的指令地址，以保持程序流。

5. §5.7.12 mcontrol6 tval（手册第 78 页 / PDF 第 83 页）：

   > The faulting virtual address for an mcontrol6 trigger with action=0 is the address being accessed and which caused that trigger to fire.

   要求：`action=0` 的 mcontrol6 触发时，`tval`（即 `mtval`）应为被访问且导致 trigger 触发的虚拟地址。

## 行为对比

- 程序配置（`case/programs/src/mcontrol6_spurious_victim_ld.s`）：M-mode、`satp=0`、mcontrol6 slot0 `tdata1=0x6000000000000059`（`match=EQ`、`load=1`、`m/s/u=1`、`action=0`）、`tdata2=0x80091000`。
- 指令地址（`case/programs/disasm/mcontrol6_spurious_victim_ld.disasm`）：
  - `victim_ld` = `0x800000a4`：`ld t1,0(a5)`，`a5=0x80090000`；
  - `younger_ld` = `0x800000a8`：`ld t2,0(a6)`，`a6=0x80091000`。
- 架构期望：`victim_ld` 访问 0x80090000 != `tdata2` 0x80091000，不应匹配；只有 `younger_ld` 访问 0x80091000 时才应产生 Breakpoint，`mepc=0x800000a8`、`mtval=0x80091000`。
- 实际 RTL 行为：`run/runs/mcontrol6_spurious_victim_ld-nemu/emu.log` 显示 NEMU difftest 在 `victim_ld` 处报告 `mcause=3`、`mepc=0x800000a4`、`mtval=0x80090000`；`--no-diff` 运行进入程序自检的 `fail_victim_spurious` 路径（终止 pc=0x800000f8）。`report/wave_analysis.json` 在 cycle 8585 直接观察到 CSR 快照 `mcause=0x3, mepc=0x800000a4, mtval=0x80090000`。
- 控制程序（`case/programs/src/ctrl_no_trigger_match.s`，仅将 `a6` 改为 0x80092000）：NEMU 与 `--no-diff` 均 0 diff、0 trap，终止于 0x800000bc，说明当所有 load 都不等于 `tdata2` 时 RTL 不会误触发。

## 判定与推理

- 为什么构成规范违背：
  - 地址匹配违背：`victim_ld` 访问 0x80090000，不满足 mcontrol6 `match=0` 的 `compare value == tdata2`（0x80091000），却产生了 `action=0` 的 breakpoint exception（F1/F2/F3）。
  - `xepc` 违背：`action=0` 要求 `xepc` 指向匹配指令；实际 `mepc=0x800000a4` 指向未匹配的 `victim_ld`，而唯一应匹配的 `younger_ld` 位于 0x800000a8（F4）。
  - `tval` 违背：`mtval=0x80090000` 是 `victim_ld` 的访问地址，而该地址并未导致 trigger 匹配；若由 `younger_ld` 触发应为 0x80091000（F5）。
- RTL 机制证据（issue RTL commit f2145ad6dd8cd2568711123c28ea5859ef1a60f6）：
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:361-369`：fast replay 路径不发送新的 TLB 请求（`s0_tlb_valid` 排除 `fast_rep_idx`）。
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1160`：`loadTrigger.io.fromLoadStore.vaddr` 在非 misalign 路径无条件取 `io.tlb.resp.bits.triggerVa`。
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:263`：`triggerVa` 由 `RegEnable(EffectiveVa, req.valid)` 更新，保留最近一次 TLB 请求地址，与当前 S1 指令无绑定。
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1165-1169`：由 `s1_trigger_action`/`s1_trigger_breakpoint` 驱动 `exceptionVec(breakPoint)`。
  - 波形显示 `victim_ld` 因 S2 `s2_bank_conflict=1` 进入 fast replay，重入 S0 时 `s0_out_tlbNoQuery=1`、`s0_tlb_valid=0`，此时 TLB `triggerVa` 仍为更年轻 load 的 0x80091000，导致 S1 误判 `s1_trigger_breakpoint=1`。
- 是否属于实现定义/未规定/扩展：不是。Debug Specification v1.0 对 mcontrol6 的 match、load、action=0 的 `xepc` 和 `tval` 均有明确规范；实现可选择 trigger 触发 timing，但不得把不匹配的旧 load 报告为命中并把 `mepc`/`mtval` 指向它。
- 替代解释或反例：控制程序无 trap、NEMU 参考模型行为与程序期望一致，排除了程序错误、参考模型错误或环境配置导致的假象。

## 覆盖范围与未确认项

- 已核对章节：Chapter 5（Sdtrig 总则）、§5.2/Table 12、§5.3/Table 13、§5.7.12 mcontrol6 的 timing、action、match、load、tval 语义。
- 未核对 / 待确认：未逐一核对其他 mcontrol6 match 模式、size、chain、timing=after 组合；本结论仅覆盖 issue #7252 的 `match=EQ`、`load=1`、`action=0`、`timing=before` 路径。
- 手册版本状态：Debug Specification v1.0 为官方最新版；ISA Manual v20260120 经 `/xs-riscv-manual` 校验为最新正式版（Sdtrig 不在该卷中）。

## 参考

- RISC-V Debug Specification v1.0：<https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf>
- RISC-V ISA Manual v20260120：<https://docs.riscv.org/reference/isa/>
- 结构化分析：`report/spec_analysis.json`
- 运行证据：`run/result.json`、`run/runs/mcontrol6_spurious_victim_ld-nemu/emu.log`、`run/runs/mcontrol6_spurious_victim_ld-nodiff/emu.log`
- 波形分析：`report/wave_analysis.json`、`report/wave_analysis_report.md`
