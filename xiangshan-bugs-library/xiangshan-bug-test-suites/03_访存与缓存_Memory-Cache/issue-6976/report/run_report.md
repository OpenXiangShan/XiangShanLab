# #6976 带程序复现 · reproduced

核心bug:在 StoreQueue.vecExceptionFlag 置位期间，needCancel 对 redirect 目标使用 isAfter 而漏掉 self-flush，使 decode 阶段已带异常的 fsd 留下的 waitStoreS2 SQ entry 永不取消，最终阻塞 fence 与架构进展。

原始 difftest 判定：`reproduced`（`selfcheck_limit_plus_control_good_trap`）

RTL 提交 `f7e05ec27c6b9df47cb4cec69ab5149f5fb10858` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-f7e05ec27c6b9df47cb4cec69ab5149f5fb10858-KunminghuV2Config`
参考模型：selfcheck（无外部参考模型；repro 以 60,000 周期上限验证永久等待，control 以 HIT GOOD TRAP 作对照）

候选程序 2 个 · 实际运行 2 次
- `repro.bin` 反汇编：`case/programs/disasm/repro.disasm`
- `control.bin` 反汇编：`case/programs/disasm/control.disasm`

## 触发条件合取式

(XiangShan kunminghu-v2 commit f7e05ec27c6b9df47cb4cec69ab5149f5fb10858)
∧ (KunminghuV2Config)
∧ (单核执行)
∧ (PMP0 将 [0x80300000,0x80301000) 设为 NAPOT 只读)
∧ (PMP1 将其余地址空间设为 NAPOT RWX)
∧ (medeleg 仅将 cause 7 委托给 S 模式)
∧ (进入 S 模式时 mstatus.FS=Off)
∧ (执行 vsetvli t0,a2,e32,m8,ta,ma 得 vl=32)
∧ (S 模式在 0x800000e8 执行 vsse32.v v8,(a0),t1)
∧ (基址 a0=0x802ffc00)
∧ (字节步长 t1=64)
∧ (元素 16 的访问地址 0x80300000 命中只读 PMP 区域并触发 store access fault)
∧ (S 模式陷入时 scause=7、sepc=0x800000e8、stval=0x80300000)
∧ (StoreQueue.vecExceptionFlag 仍为 valid)
∧ (S trap 处理程序入口 0x80000100 执行 fsd ft0,0(sp))
∧ (sp=0x80040000)
∧ (该 fsd 在 mstatus.FS=Off 下于 decode 阶段产生 illegal instruction)
∧ (该 fsd 的非法指令陷入 M 模式时 mcause=2、mepc=0x80000100、mtval=0x13027)
∧ (该 fsd 对应 uop 在 decode 阶段已分配 StoreQueue entry)
∧ (该 fsd 对应 uop 因 decode 异常永不 issue 且 waitStoreS2 保持为真)
∧ (该 fsd 自刷新时 brqRedirect.robIdx 等于该 uop 自身 robIdx)
∧ (vecExceptionFlag.valid 分支中 needCancel 仅取消 robIdx 严格年轻于 brqRedirect.robIdx 的 entry)
∧ (M trap 处理程序在 0x80000170 执行 fence rw,rw)

完整规则：
(XiangShan kunminghu-v2 commit f7e05ec27c6b9df47cb4cec69ab5149f5fb10858) ∧ (KunminghuV2Config) ∧ (单核执行) ∧ (PMP0 将 [0x80300000,0x80301000) 设为 NAPOT 只读) ∧ (PMP1 将其余地址空间设为 NAPOT RWX) ∧ (medeleg 仅将 cause 7 委托给 S 模式) ∧ (进入 S 模式时 mstatus.FS=Off) ∧ (执行 vsetvli t0,a2,e32,m8,ta,ma 得 vl=32) ∧ (S 模式在 0x800000e8 执行 vsse32.v v8,(a0),t1) ∧ (基址 a0=0x802ffc00) ∧ (字节步长 t1=64) ∧ (元素 16 的访问地址 0x80300000 命中只读 PMP 区域并触发 store access fault) ∧ (S 模式陷入时 scause=7、sepc=0x800000e8、stval=0x80300000) ∧ (StoreQueue.vecExceptionFlag 仍为 valid) ∧ (S trap 处理程序入口 0x80000100 执行 fsd ft0,0(sp)) ∧ (sp=0x80040000) ∧ (该 fsd 在 mstatus.FS=Off 下于 decode 阶段产生 illegal instruction) ∧ (该 fsd 的非法指令陷入 M 模式时 mcause=2、mepc=0x80000100、mtval=0x13027) ∧ (该 fsd 对应 uop 在 decode 阶段已分配 StoreQueue entry) ∧ (该 fsd 对应 uop 因 decode 异常永不 issue 且 waitStoreS2 保持为真) ∧ (该 fsd 自刷新时 brqRedirect.robIdx 等于该 uop 自身 robIdx) ∧ (vecExceptionFlag.valid 分支中 needCancel 仅取消 robIdx 严格年轻于 brqRedirect.robIdx 的 entry) ∧ (M trap 处理程序在 0x80000170 执行 fence rw,rw) ⇒ 该 fsd 自刷新取消自身 SQ entry，0x80000170 的 fence rw,rw 完成，程序校验 scause=7、stval=0x80300000、sepc=0x800000e8 及元素 0..15 写入后以 a0=0 触发 HIT GOOD TRAP

## 运行结果

- `repro.bin`（raw，`source/sq-vecexc-selfflush-repro.zip:sq-vecexc-selfflush-repro/repro.bin`）× selfcheck → `limit`（退出码 0，114.07 s，instrCnt=72，cycleCnt=60,000）
  - 日志：`run/runs/repro-selfcheck/emu.log`
  - `Core  0's Commit SHA is: f7e05ec27c, dirty: 0`
  - `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x1b5305276b242`
  - `Core-0 instrCnt = 72, cycleCnt = 60,000, IPC = 0.001200`
- `control.bin`（raw，`source/sq-vecexc-selfflush-repro.zip:sq-vecexc-selfflush-repro/control.bin`）× selfcheck → `good_trap`（退出码 0，12.887 s，instrCnt=184，cycleCnt=4,882）
  - 日志：`run/runs/control-selfcheck/emu.log`
  - `Core  0's Commit SHA is: f7e05ec27c, dirty: 0`
  - `Core 0: HIT GOOD TRAP at pc = 0x800001c0`
  - `Core-0 instrCnt = 184, cycleCnt = 4,882, IPC = 0.037689`

两次运行使用同一 commit、同一 `KunminghuV2Config`、1 core EMU 和同一程序族；唯一关键差异是 `mstatus.FS`。`repro.bin` 在进入 S-mode 前将 `FS` 置为 Off，而 `control.bin` 保持 `FS=Initial`。

## RTL 分析

- `src/main/scala/xiangshan/backend/dispatch/NewDispatch.scala:449-450`：带 decode 异常的 uop 不会正常进入后续执行路径，但 `NewDispatch.scala:690-700` 的 store-class 分配逻辑仍可为该 uop 分配 SQ entry。
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:413`：enqueue 时 `waitStoreS2(i) := true.B`；`StoreQueue.scala:579` 仅在自身 store-address writeback 时清零。因此，若该 store 永不 issue，其 `waitStoreS2` 永远为真。
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1496-1500`：当 `vecExceptionFlag.valid` 时，`needCancel` 使用 `isAfter(uop(i).robIdx, io.brqRedirect.bits.robIdx)`，只取消严格年轻的 entry；redirect 目标等于该 uop 自身时的 self-flush 被漏掉。
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1152-1156`：commit 条件要求 `!needCancel(ptr)` 且 `!waitStoreS2(ptr) || isVec(ptr)`；未被取消且永不 issue 的 `fsd` entry 会卡住 SQ commit 指针。
- `src/main/scala/xiangshan/backend/fu/Fence.scala:82` 与 `src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala:612`：`fence rw,rw` 需要等待 SQ/SBuffer 清空，因此后续 fence 永久阻塞。
- 本 case 的触发链为：S-mode `0x800000e8` 的 `vsse32.v` 在 element 16 触发 store access fault（`scause=7`、`sepc=0x800000e8`、`stval=0x80300000`）并置位 `vecExceptionFlag`；S trap handler 的 `0x80000100` 为 `fsd ft0,0(sp)`，在 `FS=Off` 下 decode 为 illegal instruction，随后在 `vecExceptionFlag` 仍置位时 self-flush，但其 SQ entry 未被取消；M trap handler 的 `0x80000170` `fence rw,rw` 因此永不完成。
- `control.bin` 在 `FS=Initial` 下让同一 `fsd` 正常执行，随后完成 S-mode 检查并最终在 `exit_ok`（`0x800001c0`）触发 HIT GOOD TRAP，排除了程序逻辑、PMP 配置或执行环境本身导致挂死的解释。

## 程序重建验证

- 原始附件 `case/attachments/sq-vecexc-selfflush-repro.zip` 提供 raw `repro.bin`、raw `control.bin`、`repro.S`、`build.sh`、`README.md` 与 `SHA256SUMS`，没有 ELF 或单独运行日志；issue 描述给出了附件运行结果表。
- `repro.s` 为从原始 `repro.orig.S` 整理出的可回编译版本，`control.s` 按附件说明由 `-DCTL_FSON` 配置恢复；两者均由 `case/programs/src/build.sh` 与 `case/programs/src/link.ld` 重建。
- 重建后的 `repro.bin` 与原始附件 `repro.bin` 逐字节一致（SHA256 `69ce466ab15cfa62442351bec9fa6c481a55762ed0c1efca8557c7e90bc6c93c`）；重建后的 `control.bin` 与原始附件 `control.bin` 逐字节一致（SHA256 `af4cea3b0217f7f83700af99266fdffea012cf312c6650d8d766792332ed70ac`）。
- 包内 `repro.elf`/`control.elf` 均为 reconstructed ELF，不声称与不存在的原始 ELF 逐字节一致；详见 `case/programs/programs.json` 与 `run/result.json:programs`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit `f7e05ec27c`、`KunminghuV2Config`、1 core 的 RTL EMU 上实际执行程序，`repro.bin` 在 60,000 周期上限内永久等待而 `control.bin` 在 4,882 周期内 HIT GOOD TRAP；波形、反汇编与 RTL 代码共同闭合 self-flush 漏取消导致 `fence` 阻塞的因果链。）
- Issue 期望：向量 store 异常期间，`fsd` self-flush 必须取消自身 SQ entry，后续 `fence rw,rw` 完成，程序以 HIT GOOD TRAP 结束。
- 实际观察：`repro.bin` 在 72 条指令后达到 60,000 周期上限并输出 `EXCEEDING CYCLE/INSTR LIMIT`；`control.bin` 在同一 EMU 上输出 `HIT GOOD TRAP at pc = 0x800001c0`（instrCnt=184，cycleCnt=4,882）。
- 理由：`StoreQueue.scala:1496-1500` 在 `vecExceptionFlag.valid` 分支使用 `isAfter` 而不是覆盖 self-flush 的 cancel 条件，直接解释了 `fsd` entry 为何在自身 flush 后仍保留；`waitStoreS2` 仅由自身 STA writeback 清除，而该 uop 永不 issue，故 `StoreQueue.scala:1152-1156` 的 commit 指针停滞并阻塞 `fence`。
- 替代解释：未发现。`repro` 与 `control` 使用同一 attachment、同一程序流程和同一 EMU，仅 FS 状态不同；control 的正常结束排除了时间上限设置过小或非 RTL 环境错误的解释。
  - 证据：`run/runs/repro-selfcheck/emu.log` L27866/L27869/L27870；`run/runs/control-selfcheck/emu.log` L27866/L27869/L27870
  - 证据：`case/programs/disasm/repro.disasm` 的 `0x800000e8: vsse32.v`、`0x80000100: fsd ft0,0(sp)`、`0x80000170: fence rw,rw`
  - 证据：f7e05ec27c `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:413,579,1152-1156,1496-1500`

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/repro-selfcheck.vcd`（10,353,681,599 bytes，SHA256 `985746e70fcb17ac9f8f9e4eec8171bb7dd4364c9810b54952214c08739e294e`）与 `run/wave_full/control-selfcheck.vcd`（981,565,661 bytes，SHA256 `5257efca037283b81f063296cbc28b40c6ae935aa03d4e8dcc8a6a2d067b70a2`）。两条完整波形均使用 wavekit 0.8.3 解析/检查，报告完成后已清理并保留原路径、字节数、SHA256、`complete` 与清理元数据；不进入 deliver。
- 交付关键窗口：`run/wave/repro-selfcheck_window.vcd`（cycles `4232..5078`），事件文本：`run/wave/text/repro-selfcheck_events.txt`，清单：`run/wave/wave_manifest.json`。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 波形一致性判定：`consistent`（置信度 `high`）。`TOP.clock` 上升沿采样，目标 PC `0x80000100` 在反汇编中为 `fsd ft0,0(sp)`（0x13027）。
- 关键波形证据：cycle 4382 在 `rob_commit` 观察到 `0x80000100`（对应 FS 开启的 M-mode 预热路径）；cycle 4757 观察到 S-mode store access fault（`scause=0x7`、`sepc=0x800000e8`、`stval=0x80300000`、`stvec=0x80000100`）；cycle 4778 观察到 M-mode illegal instruction trap（`mcause=0x2`、`mepc=0x80000100`、`mtval=0x13027`），与 `fsd` 在 `FS=Off` 下 decode 异常并 self-flush 的序列一致。
- 限制：交付窗口只包含有限 PC/CSR/UART 信号，未直接观测 `vecExceptionFlag`、`waitStoreS2` 或 SQ commit 指针；这些内部状态的因果解释由 RTL 源码与 `repro`/`control` 对照运行支持，未被波形直接采样。

## 结论

`reproduced`：在精确匹配 commit `f7e05ec27c`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`repro.bin` 以 60,000 周期上限复现永久等待，`control.bin` 在相同配置下正常 HIT GOOD TRAP。RTL、程序和波形证据一致指向 `StoreQueue.needCancel` 在 `vecExceptionFlag.valid` 时漏掉 self-flush 的运行时 RTL 缺陷，`is_rtl_bug=true`，满足交付门槛。

产物目录 `.` · [result.json](../run/result.json)
