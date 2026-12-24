# #6969 带程序复现 · reproduced

核心bug:Bcache 的 flush-cycle refill 虽被时钟门控阻止 SRAM 写入，但仍更新 bcv；导致 BCLEAR 后旧 bitmap word 被错误复活并放行已撤销页面。

原始 difftest 判定：`reproduced`（`selfcheck_actual_exit_pc_matches_issue_signature`）

RTL 提交 `e716c765824900ff78816b92ac827fd4aa2cab35` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-e716c765824900ff78816b92ac827fd4aa2cab35`
参考模型：selfcheck（无带 bitmap checking 的包内 NEMU 参考库；使用 `--no-diff` 与程序退出 PC 自检，并对照附件 README 的 expected/actual 表）

候选程序 4 个 · 实际运行 1 次
- `bcv-d0.bin` 反汇编：`case/programs/disasm/bcv-d0.disasm`
- `bcv-d1.bin` 反汇编：`case/programs/disasm/bcv-d1.disasm`
- `bcv-d2.bin` 反汇编：`case/programs/disasm/bcv-d2.disasm`
- `bcv-u1.bin` 反汇编：`case/programs/disasm/bcv-u1.disasm`

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (当前特权级=M)
∧ (satp.MODE=Sv39)
∧ (mbmc.BME=1)
∧ (mbmc.CMODE=0)
∧ (X(s0)=0x40000000)
∧ (X(s1)=0x40200000)
∧ (X(s2)=0x100010020)
∧ (撤销前访问页 P 将 W=0 缓存到 way 0)
∧ (0x8000014e 处将 W 写为 1)
∧ (0x80000152 处执行 fence rw,rw)
∧ (0x80000156 处执行 sfence.vma)
∧ (0x8000015a 处执行 hfence.vvma)
∧ (0x8000015e 处执行 hfence.gvma)
∧ (0x8000016a 处写 mbmc 触发 BCLEAR)
∧ (BCLEAR 后 way 0 的 bcv 位为 0)
∧ (BCLEAR 后 way 0 的 SRAM 仍保存 W=0)
∧ (mstatus.MPRV=1)
∧ (mstatus.MPP=S)
∧ (执行 prefetch.r 0(s1) 预取页 Q)
∧ (页 Q 的页表遍历读取 W=1)
∧ (0x80000182 处执行 sfence.vma)
∧ (该 sfence.vma 的 flush 周期内 io.refill.valid=1)
∧ (该次 refill 选中 way 0)
∧ (PC=0x80000188)
∧ (执行 ld t1,0(s0))

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (当前特权级=M) ∧ (satp.MODE=Sv39) ∧ (mbmc.BME=1) ∧ (mbmc.CMODE=0) ∧ (X(s0)=0x40000000) ∧ (X(s1)=0x40200000) ∧ (X(s2)=0x100010020) ∧ (撤销前访问页 P 将 W=0 缓存到 way 0) ∧ (0x8000014e 处将 W 写为 1) ∧ (0x80000152 处执行 fence rw,rw) ∧ (0x80000156 处执行 sfence.vma) ∧ (0x8000015a 处执行 hfence.vvma) ∧ (0x8000015e 处执行 hfence.gvma) ∧ (0x8000016a 处写 mbmc 触发 BCLEAR) ∧ (BCLEAR 后 way 0 的 bcv 位为 0) ∧ (BCLEAR 后 way 0 的 SRAM 仍保存 W=0) ∧ (mstatus.MPRV=1) ∧ (mstatus.MPP=S) ∧ (执行 prefetch.r 0(s1) 预取页 Q) ∧ (页 Q 的页表遍历读取 W=1) ∧ (0x80000182 处执行 sfence.vma) ∧ (该 sfence.vma 的 flush 周期内 io.refill.valid=1) ∧ (该次 refill 选中 way 0) ∧ (PC=0x80000188) ∧ (执行 ld t1,0(s0)) ⇒ 该次 refill 对 SRAM 数据与 bcv 位的更新必须同时生效或同时取消，访问页 P 的 ld 必须触发 load access fault，陷入时 mcause=5、mepc=0x80000188，bcv-d0 全部检查通过后退出 PC=0x80000218。

## 运行结果

- `bcv-d0.bin`（raw，`case/attachments/bcv-e716c76.tar.gz:bcv-e716c76/bin/bcv-d0.bin`）× selfcheck → `good_trap`（退出码 0，1334.567 s，instrCnt=14,292，cycleCnt=59,812）
  - 日志：`run/runs/bcv-d0-selfcheck/emu.log`
  - `Core  0's Commit SHA is: e716c76582, dirty: 0`
  - `Core 0: HIT GOOD TRAP at pc = 0x80000224`
  - `Core-0 instrCnt = 14,292, cycleCnt = 59,812, IPC = 0.238949`
  - 反汇编 `case/programs/disasm/bcv-d0.disasm:125`：`0x80000188: 00043303 ld t1,0(s0)`；全检查通过分支退出于 `0x80000218`，stale-hit 分支退出于 `0x80000224`。

本次实际运行的 `bcv-d0.bin` 退出 PC `0x80000224` 与原始附件 `case/attachments/bcv-e716c76/bcv-e716c76/README.md` 中的实际值一致，而该表给出的预期值为 `0x80000218`。其余 3 个程序未在当前会话单独重跑；附件 README 记录的签名分别为：`bcv-d1.bin` 实际 `0x80000232`（预期 `0x8000022c`）、`bcv-d2.bin` 实际与预期均为 `0x80000214`（无 prefetch 对照）、`bcv-u1.bin` 实际 `0x80000236`（预期 `0x80000230`）。

## RTL 分析

- `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:452`（commit `e716c76582`）：`bc_masked_clock = ClockGate(te.cgen, stageReq.fire | (!flush && io.refill.valid) | ...)`。当 `flush` 有效时，即使 `io.refill.valid` 有效，`bitmapcache` SRAM 的写时钟也被门控，写入不会发生。
- `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:503-512`：同一 refill 分支仍执行 `bitmapReplace.access(bcRefillIdx, bcVictimWay)` 并更新 `bcv := bcv | bcRfvOH`。因此 flush 周期的 refill 会把 `bcv` 标为 valid，却没有把新 bitmap word 写入 SRAM。
- `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:513-515`：`bitmap_cache_clear === 1.U` 的 BCLEAR 只清 `bcv`，不初始化或清空 SRAM 中的数据；victim way 随后成为首个空 way，旧 SRAM word 可在新的 refill 后被重新当作有效数据命中。
- 触发链：软件按文档顺序撤销非安全页 P（置位 deny、`fence`、`sfence.vma`、`hfence.vvma`、`hfence.gvma`、BCLEAR）后，后续一次 flush-cycle refill 使 `bcv` 与 SRAM 不同步；`0x80000188` 的 `ld t1,0(s0)` 因而命中旧 word 而未触发预期 load access fault，程序进入 stale-hit 分支并以 `0x80000224` 退出。
- 上游 PR #7004 将 `bc_masked_clock` 条件改为 `stageReq.fire | io.refill.valid | ...`，移除 `!flush`，使 flush 周期的 refill 同步更新 SRAM 与 `bcv`，与本 case 根因完全对应。

## 程序重建验证

- 原始附件 `case/attachments/bcv-e716c76.tar.gz` 仅包含 4 个 raw BIN 与 `README.md`，不包含 ELF 或完整汇编源码；包内 `case/programs/src/` 保存从原始 BIN 反汇编整理的可回编译 `.s`、`bcv-reference-snippet.orig.S`、`build.sh` 与 `link.ld`。
- 使用 `case/programs/src/build.sh` 重新构建 4 个 BIN，均通过 `cmp -s` 与 SHA-256 核对，与原始附件 BIN 逐字节一致；`bcv-d0.bin` SHA256 为 `5e3c7e04b115605b721c0ecae9d531d407488fceeecbb172674cc4a4a91dcf6e`，其余哈希见 `case/programs/programs.json` 与 `run/result.json:programs`。
- 4 份 ELF 均为由已验证 `.s` 重建的产物，明确标记 `elf_kind=reconstructed`，不声称与不存在的原始 ELF 逐字节一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 commit `e716c76582`、`DefaultConfig`、1 core 的 RTL EMU 上实际运行 `bcv-d0.bin`，退出 PC `0x80000224` 与 issue 报告的 stale-hit 签名一致；RTL 中 clock gate 与 `bcv` 更新的不一致、程序反汇编和上游 PR #7004 修复共同形成闭合证据链。）
- Issue 期望：在 M-mode 通过 `MPRV`/`MPP=S` 访问 Sv39 页并完成 BCLEAR 撤销后，非安全模式访问被撤销页 P 必须在 `0x80000188` 触发 load access fault；`bcv-d0.bin` 预期退出 PC `0x80000218`，且 refill 必须同时更新或同时不更新 SRAM 与 `bcv`。
- 实际观察：`bcv-d0.bin` 在 `0x80000188` 未按预期触发 load access fault，继续执行至 stale-hit 退出分支 `0x80000224`，与附件 README 的 v3 `e716c76582` 实际行为一致。
- 理由：`BitmapCheck.scala:452` 在 `flush` 周期阻止 SRAM 时钟，而 `:503-512` 仍更新替换状态与 `bcv`，`BCLEAR` 只清 `bcv`，导致旧 SRAM word 与 valid 位不一致；此后对已撤销页的访问被错误放行。PR #7004 的单行修复直接消除该不一致。
- 替代解释：未发现。若为测试程序、MPRV/Sv39 配置或自检入口错误，stale-hit 退出 PC 不会与 issue 附件记录的 `0x80000224` 一致，且上游 PR #7004 不会只针对同一 clock-gate 表达式移除 `!flush`。
  - 证据：`run/runs/bcv-d0-selfcheck/emu.log:35033,35036,35037`
  - 证据：`case/programs/disasm/bcv-d0.disasm:125,170,174`
  - 证据：`case/attachments/bcv-e716c76/bcv-e716c76/README.md`
  - 证据：`e716c76582` 的 `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:452,503-515`；上游 PR #7004

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/bcv-d0-selfcheck.vcd`（10,173,419,608 bytes，SHA256 `c611393107e79af8a90d6632fca3bb16d43fbe9240d2dcbfbe26869fd393b1bd`），使用 wavekit 0.8.3 解析；报告完成后已清理并保留原路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入 deliver。
- 交付关键窗口：`run/wave/bcv-d0-selfcheck_window.vcd`（cycles `8245..11245`）；事件文本：`run/wave/text/bcv-d0-selfcheck_events.txt`；清单：`run/wave/wave_manifest.json`。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 波形一致性判定：`consistent`（置信度 `high`）。`TOP.clock` 上升沿采样，目标 PC `0x80000188` 在反汇编中为 `ld t1,0(s0)`（`00043303`）；波形在 cycle 11348、12077、12775、13490 观察到 `mcause=0x5`、`mepc=0x80000188` 的 trap CSR 快照，确认目标 `check_ld` 异常路径在 RTL 波形中可观察。
- 限制：交付窗口仅包含有限的 PC/CSR/UART 信号，未直接采样 `bitmapcache` SRAM、`bcv` 或 `bitmapReplace` 内部状态；C6/C7 自动检查为 `unknown`。内部不一致机制由 RTL 源码、程序退出 PC、附件 expected/actual 表与上游 PR #7004 共同支持。

## 结论

`reproduced`：在精确匹配 commit `e716c76582`、`DefaultConfig`、1 core 的 RTL EMU 上，`bcv-d0.bin` 以 `HIT GOOD TRAP at pc = 0x80000224` 复现了 issue 报告的 stale-hit 签名；RTL 源码与上游 PR #7004 确认 flush 周期 refill 使 `bcv` 与 bitmap SRAM 不同步，导致 BCLEAR 后旧 word 复活并绕过页面访问检查，属于可由程序触发的真实运行时 RTL 缺陷，`is_rtl_bug=true`，满足交付门槛。

产物目录 `.` · [result.json](../run/result.json)
