# #7016 带程序复现 · reproduced

核心bug:VMergeBuffer 在 FOF load 后到达 element 先异常并裁剪 vl 后，对 element 0 异常分支未恢复 originVl，导致架构 vl 被错误改写为 15。

原始 difftest 判定：`reproduced`（`selfcheck_bug_signature_plus_control_and_attachment_difftest`）

RTL 提交 `e520652de55eb6823bc0d419207f32391cb3d89b` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-e520652de55eb6823bc0d419207f32391cb3d89b`
参考模型：selfcheck（无包内 NEMU 参考库；使用 `--no-diff` + 自检断言，原始附件 NEMU difftest 日志作对照）

## 触发条件合取式

(RTL commit=e520652de55eb6823bc0d419207f32391cb3d89b)
∧ (DefaultConfig)
∧ (1 core)
∧ (S-mode 执行且 mstatus.SUM=0)
∧ (向量扩展已启用且 mstatus.VS=Dirty)
∧ (Sv39 分页启用且 satp.MODE=8)
∧ (PMP 允许 S-mode 访问目标地址且 pmpcfg0=0x1f)
∧ (vsetvli 配置 e8,m1 且 VLEN=128)
∧ (执行前 vl=16)
∧ (执行前 vstart=0)
∧ (执行 vle8ff.v v8,(a1))
∧ (a1=0x40000ff1)
∧ (element 0 地址 0x40000ff1 位于页 0 用户页且 PTE flags=0xd7)
∧ (element 15 地址 0x40001000 位于页 1 且 PTE flags=0x00)
∧ (16 字节 unit-stride 访问跨越页 0 与页 1)
∧ (element 0 发生 load page fault)
∧ (element 15 也发生 load page fault)
∧ (后到达的 element 15 异常先于 element 0 异常到达合并缓冲)

完整规则：
(RTL commit=e520652de55eb6823bc0d419207f32391cb3d89b) ∧ (DefaultConfig) ∧ (1 core) ∧ (S-mode 执行且 mstatus.SUM=0) ∧ (向量扩展已启用且 mstatus.VS=Dirty) ∧ (Sv39 分页启用且 satp.MODE=8) ∧ (PMP 允许 S-mode 访问目标地址且 pmpcfg0=0x1f) ∧ (vsetvli 配置 e8,m1 且 VLEN=128) ∧ (执行前 vl=16) ∧ (执行前 vstart=0) ∧ (执行 vle8ff.v v8,(a1)) ∧ (a1=0x40000ff1) ∧ (element 0 地址 0x40000ff1 位于页 0 用户页且 PTE flags=0xd7) ∧ (element 15 地址 0x40001000 位于页 1 且 PTE flags=0x00) ∧ (16 字节 unit-stride 访问跨越页 0 与页 1) ∧ (element 0 发生 load page fault) ∧ (element 15 也发生 load page fault) ∧ (后到达的 element 15 异常先于 element 0 异常到达合并缓冲) ⇒ 进入 load page fault trap，mcause=13，mtval=0x40000ff1，vstart=0，且 trap handler 与 mret 后读到的 vl 均保持为 16（H=S=0x10）

候选程序 9 个 · 实际运行 2 次
- `u_inv15.bin` 反汇编：`case/programs/disasm/u_inv15.disasm`
- `u_inv8.bin` 反汇编：`case/programs/disasm/u_inv8.disasm`
- `u_inv1.bin` 反汇编：`case/programs/disasm/u_inv1.disasm`
- `u_ptr15.bin` 反汇编：`case/programs/disasm/u_ptr15.disasm`
- `u_inv15_nr.bin` 反汇编：`case/programs/disasm/u_inv15_nr.disasm`
- `ctl_u_ok.bin` 反汇编：`case/programs/disasm/ctl_u_ok.disasm`
- `ctl_inv_inv.bin` 反汇编：`case/programs/disasm/ctl_inv_inv.disasm`
- `ctl_u_u.bin` 反汇编：`case/programs/disasm/ctl_u_u.disasm`
- `ctl_ok_inv.bin` 反汇编：`case/programs/disasm/ctl_ok_inv.disasm`

## 运行结果

- `u_inv15.bin`（raw，`case/attachments/vle8ff_vl_repro.zip:bin/u_inv15.bin`）× selfcheck → `good_trap`（退出码 0，26.83 s，instrCnt=794，cycleCnt=13,234）
  - 日志：`run/runs/u_inv15-selfcheck/emu.log`
  - 自检输出：`C=000000000000000d`、`T=0000000040000ff1`、`V=0000000000000000`、`H=000000000000000f`、`S=000000000000000f`
  - `Core  0's Commit SHA is: e520652de5, dirty: 0`
  - `Core 0: HIT GOOD TRAP at pc = 0x80000174`；`Core-0 instrCnt = 794, cycleCnt = 13,234, IPC = 0.059997`
- `ctl_u_ok.bin`（raw，`case/attachments/vle8ff_vl_repro.zip:bin/ctl_u_ok.bin`）× selfcheck → `good_trap`（退出码 0，29.089 s，instrCnt=792，cycleCnt=13,277）
  - 日志：`run/runs/ctl_u_ok-selfcheck/emu.log`
  - 自检输出：`C=000000000000000d`、`T=0000000040000ff1`、`V=0000000000000000`、`H=0000000000000010`、`S=0000000000000010`
  - `Core  0's Commit SHA is: e520652de5, dirty: 0`
  - `Core 0: HIT GOOD TRAP at pc = 0x80000174`；`Core-0 instrCnt = 792, cycleCnt = 13,277, IPC = 0.059652`

原始附件 `case/attachments/logs/kunminghu-v2/u_inv15.diff.log:184` 的 NEMU difftest 结果同样为 `vl different at pc = 0x2b60132e6430, right = 0x0000000000000010, wrong = 0x000000000000000f`，与本轮 RTL 自检输出 `H=S=0xf` 和对照 `ctl_u_ok` 的 `H=S=0x10` 一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 commit `e520652de5`、`DefaultConfig`、1 core 的 trace-enabled RTL EMU 上实际执行程序，`u_inv15` 的自检输出显示 `vl` 在 trap handler 与 `mret` 后被错误写成 15，而同配置 `ctl_u_ok` 对照为 16；RTL 源码、波形与原始附件 NEMU difftest 日志共同闭合因果链。）
- Issue 期望：`vle8ff.v` 的 element 0 发生 load page fault 时，应原样保持 `vl=16` 并进入 trap；trap handler 与 `mret` 后读到的 `vl` 都应为 `0x10`。
- 实际观察：`u_inv15.bin` 输出 `C=0xd`、`T=0x40000ff1`、`V=0`、`H=0xf`、`S=0xf` 并以 `HIT GOOD TRAP at pc = 0x80000174` 结束；同配置对照 `ctl_u_ok.bin` 输出 `H=S=0x10`。
- 理由：`u_inv15` 与 `ctl_u_ok` 在相同 EMU、相同软件流程和相同 PC `0x800000fe` 的 `vle8ff.v v8,(a1)` 上执行，仅第二页 PTE 不同。`u_inv15` 中后到达的 element 15 先触发异常并把 merge buffer 的 `vl` 裁剪为 15；随后 element 0 异常时 `VMergeBuffer` 未恢复 `originVl`，于是架构 `vl` 被错误写成 15。`ctl_u_ok` 的第二页为有效 supervisor PTE，不发生后到达 element 异常，element 0 异常时保持 `vl=16`。
- 替代解释：未发现。若问题源于测试程序、PMP 配置或自检断言错误，`u_inv15` 与 `ctl_u_ok` 应在相同检查点给出相同 `H/S` 值；实际只有第二页 PTE 不同就产生 `0xf` 与 `0x10` 的差异，且原始附件 NEMU difftest 与上游修复 #7020 均独立确认该行为是 RTL bug。
  - 证据：`run/runs/u_inv15-selfcheck/emu.log:3-7,29846,29849-29850`；`run/runs/ctl_u_ok-selfcheck/emu.log:3-7,29849-29850`
  - 证据：`case/attachments/logs/kunminghu-v2/u_inv15.diff.log:184`
  - 证据：`case/programs/disasm/u_inv15.disasm:81-82,100`（`0x800000fe: vle8ff.v v8,(a1)`、`0x80000102: csrr s3,vl`、`0x80000130: csrr s2,vl`）

## RTL 分析

- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:90-93`：enqueue 时保存 `originVl`（本次为 16）。
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:291-307`：对 FOF load 且 `vstart!=0` 的后到达 element 异常，仅执行 `entry.vl := min(entry.vl, vstart)`，把 `entry.vl` 从 16 裁剪为 15。
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:291-307`：随后 element 0 异常（`vstart==0`）时只记录 `vstart`、`exceptionVec` 等异常字段，未把 `entry.vl` 恢复为 `originVl`。
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:127` 与 `src/main/scala/xiangshan/mem/vector/VfofBuffer.scala:63,124-134`：裁剪后的 `vl` 通过 `toMergeBuffer` 传给 `mergeUopWriteback`，且 `wbHasException` 同样使 `wbUpdateValid` 有效，导致错误的 `vl=15` 写回架构状态。
- 上游提交 `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`（PR #7020，Fixes #7016）在 element 0 异常分支添加 `when(entry.fof) { entry.vl := entry.originVl }`，与本 case 根因完全对应。
- 本 case 直接使用 issue 附件中的 9 个程序，未额外构造最小复现；实际运行选取失败变体 `u_inv15.bin` 与通过对照 `ctl_u_ok.bin`。

## 程序重建验证

- 原始附件 `case/attachments/vle8ff_vl_repro.zip` 提供 9 个 raw BIN、宏参数化 `fof_repro.S`、`build.sh`、`link.ld`、`README.txt` 与日志，不包含 ELF。
- 包内 `case/programs/src/` 保存原始宏参数化源码 `fof_repro.orig.S`、按 `build.sh` 宏配置展开的 9 个独立 `.s`、`build.sh` 与 `link.ld`；`case/programs/elf/` 与 `case/programs/disasm/` 为重建产物。
- 在 `/dev/shm` 隔离目录按 `case/programs/src/build.sh` 重新构建 9 个 BIN，`cmp -s` 与 SHA256 均与 `case/attachments/bin/*.bin` 逐字节一致；9 个程序分别为 `u_inv15`、`u_inv8`、`u_inv1`、`u_ptr15`、`u_inv15_nr`、`ctl_u_ok`、`ctl_inv_inv`、`ctl_u_u`、`ctl_ok_inv`。详细哈希见 `case/programs/programs.json` 与 `run/result.json:programs`。

## RISC-V 规范分析

- 结论：`violation`（置信度 `high`）。
- 依据：RISC-V Unprivileged ISA Manual `v20260120 Official Release`，Volume I §31.7.7 Unit-stride Fault-Only-First Loads，印刷页 308 / PDF 页 327。规范要求 element 0 异常并 trap 时 `vl` 不得修改；实际 RTL 将 `vl` 从 16 改为 15。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/u_inv15-selfcheck.vcd`（2,691,465,465 bytes，SHA256 `b3c9d36cca87835df8914a113390f4aa3e4a08940179aead979f782924236512`）和 `run/wave_full/ctl_u_ok-selfcheck.vcd`（2,699,674,470 bytes，SHA256 `e1615180b0a1b56705ad59085d824494477d19d1fb4cb2ea6c6b86cbda26ca32`），使用 wavekit 0.8.3 解析；报告完成后已清理并保留原路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入 deliver。
- 交付关键窗口：`run/wave/u_inv15-selfcheck_window.vcd`（cycles `8574..9271`）、`run/wave/ctl_u_ok-selfcheck_window.vcd`（cycles `8574..9312`）；事件文本位于 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`。
- 波形一致性判定：`consistent`（置信度 `high`）。`TOP.clock` 上升沿采样，目标 PC `0x800000fe` 在反汇编中为 `vle8ff.v v8,(a1)`（`03058407`）。
- 关键波形证据：两个 run 均在 cycle 8724..8731 的 `rob_commit` 观察到目标 PC `0x800000fe`；`u_inv15` 在 cycle 8863 观察到 `mcause=0xd`、`mepc=0x800000fe`、`mtval=0x40000ff1` 的 trap CSR 快照，`ctl_u_ok` 在 cycle 8904 观察到同样的 `mcause=0xd`、`mepc=0x800000fe`、`mtval=0x40000ff1`。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 限制：交付窗口只包含有限的 PC/CSR/UART 信号，未包含 `vl` CSR 信号；`vl=15` 与 `vl=16` 的判定来自程序自检输出的 `H/S` 行和原始附件 NEMU difftest 日志，波形直接支持目标指令与 trap 序列。

## 结论

`reproduced`：在精确匹配 commit `e520652de5`、`DefaultConfig`、1 core 的 RTL EMU 上，`u_inv15.bin` 复现了 element 0 load page fault 时架构 `vl` 被错误改写为 15 的行为，同配置对照 `ctl_u_ok.bin` 保持 `vl=16`；RTL 源码、规范分析、波形证据与原始附件 NEMU difftest 日志一致指向 `VMergeBuffer` 在 element 0 异常分支未恢复 `originVl` 的运行时 RTL 缺陷，`is_rtl_bug=true`，满足交付门槛。

产物目录 `.` · [result.json](../run/result.json)
