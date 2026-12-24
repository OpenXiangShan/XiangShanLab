# #7310 带程序复现 · reproduced

核心bug:VMergeBuffer 对 fault-only-first 非零元素 fault 只截断 vl 而不产生异常/redirect，TLB 的 need_gpa/resp_gpa_refill/resp_gpa_gvpn 状态不随 sfence.vma(flush_mmu) 清理，后续 ld 复用旧页表映射的 GPA 0xC0003238 写入 mtval2=0x30000c8e 而非当前 faulting GPA 0x40005238>>2=0x1000148e。

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`
参考模型：nemu `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`artifacts/references/ready-nemu.so`，来自 ready-to-run@05f8ea688bfae924d1189edd8aaec05b5e2f5ab8，SHA256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`）

候选程序 2 个 · 实际运行 4 次
- `vleff-stale-mtval2.bin` 反汇编：`case/programs/disasm/vleff-stale-mtval2.disasm`（触发指令 `vle8ff.v` @ `0x8000013c`，失败指令 `ld s11,0(s7)` @ `0x8000014c`）
- `control-no-vleff.bin` 反汇编：`case/programs/disasm/control-no-vleff.disasm`（`vle8ff.v` 替换为 `nop` 的对照程序）

## 运行结果

- `vleff-stale-mtval2.bin`（raw，`case/attachments/issue-7310/attachment/vleff-stale-mtval2.bin`）× nemu → `diff_mismatch`（退出码 1）
  - `mtval2` different at pc=`0xffff941e8d3ffa31`：right=`0x000000001000148e`，wrong=`0x0000000030000c8e`
  - 证据：`run/runs/vleff-stale-mtval2.bin-nemu/emu.log` L4 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`；L60 `[31] exception pc 000000008000014c inst 000bbd83 cause 0000000000000015`；L90 REF `mtval2: 0x000000001000148e`；L184 `mtval2 different at pc = 0xffff941e8d3ffa31, right = 0x000000001000148e, wrong = 0x0000000030000c8e`；L185 `Core 0: ABORT at pc = 0xffff941e8d3ffa31`；L186 `Core-0 instrCnt = 74, cycleCnt = 5,296, IPC = 0.013973`
- `vleff-stale-mtval2.bin`（raw，同上）× selfcheck（`--no-diff`）→ `bad_trap`（退出码 1）
  - 证据：`run/runs/vleff-stale-mtval2.bin-nodiff/emu.log` L1 UART 输出 `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`；L27923 `Core 0: HIT BAD TRAP at pc = 0x800002d0`；L27924 `instrCnt = 801, cycleCnt = 10,331, IPC = 0.077534`（程序读到 `mtval2` 等于旧映射 GPA 的右移值 `OLDX=0xC0003238>>2`，按自检走 `x_old` 退出码 1）
- `control-no-vleff.bin`（raw，`case/attachments/issue-7310/attachment/control-no-vleff.bin`）× nemu → `good_trap`（退出码 0，`diffs=[]`）
  - 证据：`run/runs/control-no-vleff.bin-nemu/emu.log` L1 `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000020`；L27925 `Core 0: HIT GOOD TRAP at pc = 0x800002c4`；L27926 `instrCnt = 797, cycleCnt = 10,219`
- `control-no-vleff.bin`（raw，同上）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0）
  - 证据：`run/runs/control-no-vleff.bin-nodiff/emu.log` L1 `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000020`；L27923 `Core 0: HIT GOOD TRAP at pc = 0x800002c4`；L27924 `instrCnt = 797, cycleCnt = 10,219`

## RTL 分析

- 触发路径：VS 模式（`vsatp` Sv39 + `hgatp` Sv39x4）下，`vle8ff.v v8,(a1)` 从 VA `0x40000ff0` 加载 32 字节；元素 0..15 位于 `0x40000ff0..0x40000fff`，元素 16 起进入 VA `0x40001000`（旧 PTE `VSL0[1]` 指向 `OLDG=0xC0003000`，其 G-stage 翻译失败）。按规范 fault-only-first 仅截断 `vl=16`，不触发 trap。
- 缺陷 1（`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310` @ `f2145ad6dd`）：`when(!entry.fof || vstart === 0.U)` 才走正常异常/merge 路径，`otherwise`（fof 且非零元素）只执行 `entry.vl := Mux(entry.vl < vstart, entry.vl, vstart)`，不产生异常也不产生 redirect。因此该次 G-stage fault 在 TLB 中留下的 `need_gpa`/`resp_gpa_refill`/`resp_gpa_gvpn`（旧 gvpn=`0xC0003`）状态没有机会被异常消费清除。
- 缺陷 2（`src/main/scala/xiangshan/cache/mmu/TLB.scala:69,331-380`）：`flush_mmu = sfence.valid || csr.satp.changed || csr.vsatp.changed || csr.hgatp.changed || csr.priv.virt_changed` 只用于 `refill` 等路径；`need_gpa` 相关状态的清理条件不含 `flush_mmu`。程序随后 `sd` 改写 `VSL0[1]` 为 `PTE(NEWG=0x40005000)` 并执行 `sfence.vma`，这些 stale 状态仍存活。
- 缺陷 3（`src/main/scala/xiangshan/cache/mmu/TLB.scala:410`）：后续 `ld s11,0(s7)` 访问 VA `0x40001238`（新映射 GPA `0x40005238`）触发 Load Guest Page Fault 时，`gvpn(d) := Mux(p_hit, p_gvpn, resp_gpa_gvpn)` 取到未更新的 `resp_gpa_gvpn=0xC0003`，得到 `gpaddr=0xC0003238`，`mtval2=0xC0003238>>2=0x30000c8e`，而正确值应为 `0x40005238>>2=0x1000148e`。
- 对照验证：`control-no-vleff.bin` 将 `vle8ff.v` 替换为 `nop`，不产生 fof 非零元素 fault，同一 EMU 上 `mtval2=0x1000148e`、`L=0x20`、`HIT GOOD TRAP at pc=0x800002c4`，说明缺陷依赖 vleff 非零元素 fault 留下的 stale GPA 状态。
- 重建与回编译：原始附件仅含 raw BIN 与共享 `.S` 源；包内 `case/programs/src/vleff-stale-mtval2.s`、`case/programs/src/control-no-vleff.s`（仅文件头追加 `#define CONTROL_NO_VLEFF 1`，等价原 `-DCONTROL_NO_VLEFF`）配合 `case/programs/src/link.ld`、`case/programs/src/build.sh` 隔离重建的 BIN 与原始附件 BIN 逐字节一致（`vleff-stale-mtval2.bin` SHA256 `df8d5bfc995709ff63c7874c8c6e0e6328a87df8b07cf1187170211d838f3c0b`，`control-no-vleff.bin` SHA256 `aae8f3761809b22b64feb9ea6542c28b99101424007d820322b8b26f6f8be3e8`）；包内 `.elf`/`.disasm` 标为 `reconstructed`，不声称与不存在的原始 ELF 逐字节一致。

## RISC-V 规范分析

判定 `violation`（置信度 high），详见 `report/spec_analysis_report.md` / `report/spec_analysis.json`（手册 Privileged/Unprivileged Architecture v20260120）：
- F1 §15.5.2 Guest-Page Faults（手册第 176 页 / PDF 第 183 页）：非隐式 VS-stage 访存引起的 guest-page fault 若写非零 `mtval2`，必须对应 `mtval` 中精确虚拟地址的 faulting GPA —— DUT 写入旧映射 GPA `0xC0003238>>2`，`violation`。
- F2 §15.4.4 mtval2（第 173 页 / PDF 第 180 页）：M-mode guest-page fault 的 `mtval2` 应为 0 或实际 faulting GPA>>2 —— DUT 写入另一地址的值，`violation`。
- F3 §15.5.3 Memory-Management Fences（第 176 页 / PDF 第 183 页）与 §12.2.1（第 127 页 / PDF 第 134 页）：`sfence.vma` 后的 VS-stage 翻译必须观察新 PTE —— DUT 仍报告旧映射 GPA，`violation`。
- F4 Vol I §31.7.7 Fault-Only-First Loads（第 308 页 / PDF 第 327 页）：fof 非零元素 fault 截断 `vl` 且不 trap 本身合规；F5 §15.2 cause 21 合规。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：匹配 commit/config/cores 的 RTL EMU 上程序实际触发 difftest `mtval2` 差异并 ABORT，`--no-diff` 自检走 HIT BAD TRAP，对照程序正确，RTL 源码与规范分析均定位到 stale GPA 状态跨 `sfence.vma` 复用）
- Issue 期望：difftest 无 `mtval2` 差异；`--no-diff` 打印 `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000010` 并 `HIT GOOD TRAP at pc=0x800002c4`。
- 实际观察：difftest 报 `mtval2 different ... right = 0x000000001000148e, wrong = 0x0000000030000c8e`、`Core 0: ABORT`（instrCnt=74，cycleCnt=5,296）；`--no-diff` 打印 `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`、`HIT BAD TRAP at pc=0x800002d0`（instrCnt=801，cycleCnt=10,331）。与 issue 描述逐项一致。
- 理由：失败签名（right/wrong 值、ABORT 指令/周期计数、UART 输出行与 HIT BAD TRAP PC）与 issue 完全吻合；NEMU 参考期望值 `0x1000148e` 符合 RISC-V 规范；对照程序 `control-no-vleff.bin` 在同一 EMU 上输出正确 `mtval2=0x1000148e`、`L=0x20` 并 HIT GOOD TRAP，排除程序、页表、陷阱处理与参考模型错误；issue 标签 `type: bug/reported`、`module: memory`、`version: kunminghu-v2`。
- 替代解释：程序自身或参考模型错误、页表配置错误、缺少 FENCE.I 等均不成立；`0x30000c8e<<2=0xC0003238` 与旧 PTE `OLDG=0xC0003000` 加偏移 `0x238` 精确吻合，且 `VMergeBuffer.scala:296-310` / `TLB.scala:69,331-380,410` 源码直接解释 stale 状态来源。
  - 证据：`run/runs/vleff-stale-mtval2.bin-nemu/emu.log`、`run/runs/vleff-stale-mtval2.bin-nodiff/emu.log`、`run/runs/control-no-vleff.bin-nemu/emu.log`、`run/runs/control-no-vleff.bin-nodiff/emu.log`、`case/programs/disasm/vleff-stale-mtval2.disasm`

## 波形与规范产物

- 完整波形（分析期间位于 `run/wave_full/`，分析/报告后清理并保留元数据）、关键窗口与清单：`run/wave/wave_manifest.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`

## 结论

`reproduced`：issue #7310 在精确匹配 RTL `f2145ad6dd`、`KunminghuV2Config`、1 core 的 trace-enabled EMU 与 ready-to-run NEMU 参考模型上复现，属于真实运行时 RTL bug，满足交付门禁（`deliver=true`）。

产物目录 `2026_issue_kmhv2/deliver/issue-7310` · [result.json](../run/result.json) · [version.json](../run/version.json)
