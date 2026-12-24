# #6561 Incorrect `mstatus.VS` Dirty update for `vl=0` vector memory instructions · reproduced

## 触发条件合取式

(分支=kunminghu-v2)
∧ (RTL commit=b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b)
∧ (DefaultConfig)
∧ (1 core)
∧ (执行 csrwi vcsr,4)
∧ (执行 csrwi vstart,0)
∧ (执行 vsetivli zero,0,e64,m1,tu,ma)
∧ (执行 fmv.x.d s7,fa0，fa0 初值=0xffffffffbf361d42)
∧ (执行 csrrw t2,sstatus,s7)
∧ (sstatus 写入 VS=Clean(10) 且 SD=0，基线 mstatus=0x0000000a0004058a)
∧ (执行 vsseg4e32.v v13,(t6),v0.t)
∧ (目标指令 PC=0x80001034)
∧ (vl=0)
∧ (vstart=0)
∧ (vl=0 的向量访存指令不写任何向量寄存器或向量 CSR)
∧ (vsseg4e32.v 不在 Rename.scala:369-382 只读向量指令豁免列表中)
∧ (Rename 将该 uop 标记 dirtyVs=1)

完整规则：
(分支=kunminghu-v2) ∧ (RTL commit=b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b) ∧ (DefaultConfig) ∧ (1 core) ∧ (执行 csrwi vcsr,4) ∧ (执行 csrwi vstart,0) ∧ (执行 vsetivli zero,0,e64,m1,tu,ma) ∧ (执行 fmv.x.d s7,fa0，fa0 初值=0xffffffffbf361d42) ∧ (执行 csrrw t2,sstatus,s7) ∧ (sstatus 写入 VS=Clean(10) 且 SD=0，基线 mstatus=0x0000000a0004058a) ∧ (执行 vsseg4e32.v v13,(t6),v0.t) ∧ (目标指令 PC=0x80001034) ∧ (vl=0) ∧ (vstart=0) ∧ (vl=0 的向量访存指令不写任何向量寄存器或向量 CSR) ∧ (vsseg4e32.v 不在 Rename.scala:369-382 只读向量指令豁免列表中) ∧ (Rename 将该 uop 标记 dirtyVs=1) ⇒ mstatus.VS 保持 Clean(10) 且 SD=0（mstatus=0x0000000a0004058a、sstatus=0x0000000200040502），difftest 不报告 mstatus/sstatus 差异

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`（`kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式给出，按 verified EMU、构建日志与运行日志推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`）；EMU：`artifacts/emulator/emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`（SHA256 `aa293e90082dd273c98a6b69aaeb46da6bc6645322a8617191c7805b7e5f3725`）
- 结论摘要：在匹配 RTL `b36a1a2a57` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，`seeds_28_.elf` 在 `PC 0x80001034` 执行 `vl=0` 的 `vsseg4e32.v` 后，difftest 在 `pc=0x0080000154` 报告 `mstatus`/`sstatus` 差异（`right=0x0000000a0004058a` / `0x0000000200040502`，`wrong=0x8000000a0004078a` / `0x8000000200040702`），随后 `ABORT at pc=0x80000154`，`instrCnt=350`、`cycleCnt=9397`，与原始日志逐项一致。波形确认 `cycle=8896` 的 `csrrw sstatus` 写入 VS=Clean 后，`cycle=9450` 目标指令提交同拍把 `mstatus.VS` 置 Dirty 并置 SD=1。RTL 根因位于 `Rename.scala:369-382` 的 `dirtyVs` 逻辑；上游 PR #6570 修复 vector store 路径，vector load 残留由 #6602 跟踪。

## 运行结果

- RTL：`b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`；`case/issue.json:metadata.rtl_commit`、`case/attachments/issue-6561/description.md` Environment、原始日志 L4 `Core  0's Commit SHA is: b36a1a2a57, dirty: 0` 与本次运行日志 L5 marker 一致。
- CONFIG / NUM_CORES：issue 明确 `Config: DefaultConfig`；NUM_CORES 未显式给出，按 verified DefaultConfig/1-core EMU 索引行、`artifacts/emulator/build.log` 的 `--config DefaultConfig` / `--num-cores 1` 与单 `Core 0` 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 参考模型：`artifacts/references/ready-nemu.so`（567,384 字节，SHA256 `7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`）；NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67` 来自 RTL `b36a1a2a57` 的 ready-to-run 子模块 `5a63554d` 提交说明，库哈希已校验，但二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 程序：`case/programs/elf/seeds_28_.elf`（SHA256 `0b0d7e67aaf2ea08c6d101a61b88cf436e4215914c82268a1b26457e0c4563de`），来自 issue 附件 `source/seeds_28_.zip`；无损汇编 `case/programs/src/seeds_28_.s` 重建 BIN 与原 ELF `objcopy -O binary` 结果逐字节一致（SHA256 `07472f48a7683d8a3bffeda659061c3482b679c3c0a7292f92ebc0835db306c4`）。
- 运行命令（包内可移植形式见 `README.md`）：

  ```bash
  artifacts/emulator/emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b \
    -i case/programs/elf/seeds_28_.elf \
    --diff artifacts/references/ready-nemu.so \
    --ram-size=256MB -I 100000 -C 100000 \
    --dump-wave-full \
    --wave-path=run/wave_full/seeds_28_.elf-nemu.vcd
  ```

- 运行记录：`run/runs/seeds_28_.elf-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`duration_seconds=142.868`。
  - `emu.log:L189`：`mstatus different at pc = 0x0080000154, right = 0x0000000a0004058a, wrong = 0x8000000a0004078a`
  - `emu.log:L190`：`sstatus different at pc = 0x0080000154, right = 0x0000000200040502, wrong = 0x8000000200040702`
  - `emu.log:L191`：`Core 0: ABORT at pc = 0x80000154`
  - `emu.log:L192`：`Core-0 instrCnt = 350, cycleCnt = 9,397, IPC = 0.037246`
- 与原始日志对比：`case/original_logs/seeds_28_.log` 记录相同的 `mstatus`/`sstatus` 差异、ABORT PC、`instrCnt=350`、`cycleCnt=9,397`，本次运行逐项一致。`0x80000154` 是 difftest mismatch / ABORT PC，不是触发指令 PC。
- 触发链（反汇编 `case/programs/disasm/seeds_28_.disasm`）：
  - `0x80001020 csrrwi zero,vcsr,4`
  - `0x80001024 csrrwi zero,vstart,0`
  - `0x80001028 vsetivli zero,0,e64,m1,tu,ma`（设置 `vl=0`）
  - `0x80001030 csrrw t2,sstatus,s7`（写入 VS=Clean）
  - `0x80001034 vsseg4e32.v v13,(t6),v0.t`（真正触发指令，`target_pc=0x80001034`）

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：issue 为 `type: bug/confirmed` 且已由上游 PR #6570 修复；RTL `dirtyVs` 的逻辑错误导致确定性的 NEMU difftest 失配，属于 XiangShan 精确 VS 跟踪语义的真实运行时缺陷）
- Issue 期望：`vl=0` 的 `vsseg4e32.v` 不写向量寄存器、不改变向量 CSR 内容，按 issue 的精确跟踪口径 `mstatus.VS` 应保持 Clean（10）且 SD=0，期望 `mstatus=0x0000000a0004058a`、`sstatus=0x0000000200040502`。
- 实际观察：本次运行在 `PC 0x80001034` 执行 `vl=0` 的 `vsseg4e32.v` 后，`mstatus` 由 `0x0000000a0004058a`（Clean、SD=0）变为 `0x8000000a0004078a`（Dirty、SD=1），`sstatus` 变为 `0x8000000200040702`；difftest 报错与原始日志逐项一致。
- 理由：波形 `cycle=8896` 显示 `csrrw sstatus` 写入 VS=Clean，`cycle=9450` 显示 PC `0x80001034` 的最后 uop 提交同拍 `mstatus/sstatus` 变为 Dirty + SD=1，证明差异由该指令触发，而非初始化或随机状态。
- 替代解释与排除：
  - 程序/参考模型/RAM 大小原因：同一程序在 NEMU 下保持 VS=Clean；程序访问范围 `0x80000000-0x80102000` 远小于 256MB RAM；difftest right/wrong 值与原日志一致，排除程序错误与 RAM 配置影响。
  - ISA 规范违背：按 v20260120 手册，实现允许将 VS 从 Initial/Clean 随时改为 Dirty（精确跟踪是优化），因此这不是 ISA 违背；但它是 XiangShan 与 NEMU difftest 精确对齐上的真实 RTL 精度缺陷，issue 已确认并修复。

## RTL 分析

- `src/main/scala/xiangshan/backend/rename/Rename.scala:369-382 @ b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`：`uops(i).dirtyVs` 由 `compressMasksVec` 选中所有输入 uop，仅排除 `uopSplitType == SCA_SIM`、`AMOCAS` 以及 `vfmv.f.s`、`vcpop.m`、`vfirst.m`、`vmv.x.s` 四类只读向量指令；`vsseg4e32.v`（以及 `vl=0` 的向量 load/store）不在豁免列表，因此被置 `dirtyVs=1`。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:720-726,835 @ b36a1a2a57`：提交阶段汇总 `dirtyVs` 生成 `dirty_vs`，并通过 `io.csr.dirty_vs := GatedValidRegNext(dirty_vs)` 送 CSR；`Rob.scala:728` 的 `resetVstart = dirty_vs && !io.vstartIsZero` 也说明该信号同时承担 `vstart` 复位语义，而 `vl=0` 且 `vstart=0` 时实际上没有向量状态改变。
- `src/main/scala/xiangshan/backend/fu/CSR.scala:1059-1064 @ b36a1a2a57`：当 `csrw_dirty_vs_state || RegNext(csrio.vpu.dirty_vs)` 为真时，把 `mstatusNew.vs` 置为 `ContextStatus.dirty`、`mstatusNew.sd` 置 `true` 并写回 `mstatus`，同时影子到 `sstatus`。
- 上游修复：PR #6570 / commit `db2a9c26b424ba7733abe11a66db83835548a5a4`（`fix(rename): avoid dirtying vector state for vector store helper uops (#6570)`）在 `Rename.scala` 中增加 `isVStoreUop`/`isVStoreInst`/`isVStore` 与 `vStoreNeedVstartReset = isVStore && in.bits.vpu.vstart =/= 0.U`，使 vector store 在 `vstart=0` 时不再置 `dirtyVs`。该修复未覆盖 vector load 路径，残留问题由 issue #6602 跟踪。

## RISC-V 规范依据

- 已完成规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume I v20260120 §31.3.2（手册第 280 页 / PDF 第 299 页）：`When mstatus.VS is set to Initial or Clean, executing any instruction that changes vector state, including the vector CSRs, will change mstatus.VS to Dirty. Implementations may also change mstatus.VS from Initial or Clean to Dirty at any time, even when there is no change in vector state.` 同页 NOTE：`Accurate setting of mstatus.VS is an optimization.`
- Volume I §31.3.7（手册第 286 页 / PDF 第 305 页）：所有向量指令结束时将 `vstart` 复位为 0。
- Volume I §31.5.4（手册第 297 页 / PDF 第 316 页）：`vl=0` 时不会更新任何目标向量寄存器元素（含 tail/agnostic）。
- Volume II §3.1.6.7（手册第 39 页 / PDF 第 46 页；SD 定义第 40 页 / PDF 第 47 页）：实现可选择不精确地跟踪向量状态置脏；`SD=(FS==0b11 OR XS==0b11 OR VS==0b11)`。
- 结论：本次 RTL 的 VS Clean→Dirty 行为属于规范允许的实现定义/不精确跟踪，不构成 ISA 违背；`SD=1` 与 `VS=0b11` 一致。issue 引用的“When a vector register or vector CSR is written, VS obtains the value 3”未出现在 v20260120 手册中。

## 波形分析

- 使用 wavekit 0.8.3（`VcdReader`）对 difftest 运行的完整波形 `run/wave_full/seeds_28_.elf-nemu.vcd`（1,862,649,471 bytes，SHA256 `036e36b8ce2c3c96d5f489fa1f8fcf96de34791938768e8485bdc1202b9ec13a`）执行分析，按 `TOP.clock` 上升沿采样，生成 `run/wave/seeds_28_window.vcd`（cycles `8769..9451`，time `17538..18902`，40 个选定信号）、`run/wave/text/seeds_28_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4 全部 `pass`，C6 `pass`；C5 `trap_mepc_matches_target` 为 `unknown`（本 issue 为 difftest CSR 失配，无 trap 路径），C7 `uart_matches_run_result` 为 `unknown`（difftest 运行无 `RESULT:` 自检行），均不构成矛盾。
- 目标 PC：`0x80001034`，反汇编为 `600fe6a7 vsseg4e32.v v13,(t6),v0.t`；波形 cycles `8919..8926`（port 0）与 `9447..9451`（port 7）观察到该 PC 提交。
- 关键证据：`W5` `cycle=8896` `mstatus=0x0000000a0004058a`（VS=Clean、SD=0）；`W6` `cycle=9450` 目标指令最后 uop 提交同拍 `mstatus=0x8000000a0004078a`（VS=Dirty、SD=1）、`sstatus=0x8000000200040702`，差值 `0x8000000000000200`；`W7` 波形值与 difftest `wrong` 值逐位一致，`right` 值等于 `cycle=8896` 基线。
- 完整波形仅保留在 workplace 的 `run/wave_full/`，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/`、事件摘录、`run/wave/wave_manifest.json` 与两份分析报告。

## 结论

在 RTL commit `b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`、DefaultConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：`vl=0` 的 `vsseg4e32.v` 在 `PC 0x80001034` 提交后使 `mstatus.VS` 由 Clean 变为 Dirty、SD 置 1，difftest 报告 `mstatus different at pc = 0x0080000154, right=0x0000000a0004058a, wrong=0x8000000a0004078a` 与 `sstatus` 对应差异，`ABORT at pc=0x80000154`，`instrCnt=350`、`cycleCnt=9397`，与原始日志逐项一致。波形分析 `bug_consistency=consistent`（high）并定位到 `Rename.scala` 的 `dirtyVs` 逻辑；规范分析判定 `implementation_defined`（high，不构成 ISA 违背，但属于真实 RTL 精度/difftest 缺陷）；上游 PR #6570 修复 vector store 路径。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
