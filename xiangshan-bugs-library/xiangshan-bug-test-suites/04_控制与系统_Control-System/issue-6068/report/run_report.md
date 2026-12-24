# #6068 带程序复现 · reproduced

原始自检判定：`reproduced`（`selfcheck_mismatch`）

RTL 提交 `ad21e8099ed6a16daa4858c29e300435abd56606` · EMU `matched` · `artifacts/emulator/emu-ad21e8099ed6a16daa4858c29e300435abd56606-KunminghuV2Config`
参考模型：selfcheck（`--no-diff`；issue 附件同时提供独立 Spike 运行摘要，Case A/B 均为 2 cycles）
配置说明：issue 要求 `KunminghuV2Config`、1 core、no-diff。共享索引缺少可用的精确 commit+config EMU，因此在隔离干净 worktree 中从同一 commit 重建 `KunminghuV2Config`/1 core EMU；未修改 `build/` 或 `artifacts/emu/`。

候选程序 1 个 · 实际运行 1 次
- `aia-wfi-vstopi-poc.bin` 反汇编：`case/programs/disasm/aia-wfi-vstopi-poc.disasm`

## 触发条件合取式

(配置=KunminghuV2Config)
∧ (核数=1)
∧ (RTL 提交=ad21e8099ed6a16daa4858c29e300435abd56606)
∧ (特权级=M)
∧ (mstatus.MIE=0)
∧ (执行 csrw hvictl,0x40100102)
∧ (hvictl.VTI=1)
∧ (hvictl.IID=16)
∧ (hvictl.IPRIOM=1)
∧ (hvictl.IPRIO=2)
∧ (mie=0)
∧ (mip=0)
∧ (nmip=0)
∧ (vstopi=0x00100002)
∧ (在 PC=0x80000254 执行 wfi)

完整规则：
(配置=KunminghuV2Config) ∧ (核数=1) ∧ (RTL 提交=ad21e8099ed6a16daa4858c29e300435abd56606) ∧ (特权级=M) ∧ (mstatus.MIE=0) ∧ (执行 csrw hvictl,0x40100102) ∧ (hvictl.VTI=1) ∧ (hvictl.IID=16) ∧ (hvictl.IPRIOM=1) ∧ (hvictl.IPRIO=2) ∧ (mie=0) ∧ (mip=0) ∧ (nmip=0) ∧ (vstopi=0x00100002) ∧ (在 PC=0x80000254 执行 wfi) ⇒ WFI 立即恢复执行，不停顿至 wfi_timeout 的 2^20 cycles 硬件超时

## 运行结果

- `aia-wfi-vstopi-poc.bin`（built，`source/wfi.gz.tar.gz:aia-wfi-vstopi-poc`）× selfcheck → `selfcheck_mismatch`（退出码 0，带完整波形耗时约 6073 s）
  - `Core  0's Commit SHA is: ad21e8099e, dirty: 0`（L5）
  - `[A] mip path: WFI resumed in 20 cycles`（L8）
  - `[B] hvictl.VTI path: WFI resumed in 1048591 cycles (vstopi=0x00100002)`（L9）
  - `BUG: vstopi pending but WFI stalled 1048591 cycles to hardware timeout`（L10）
  - `HIT GOOD TRAP at pc = 0x800002b4`（L27658）
  - `Core-0 instrCnt = 5434, cycleCnt = 1077678, IPC = 0.005042`（L27659）
  - `Host time spent: 6073187ms`（L27661）

运行日志：`run/runs/aia-wfi-vstopi-poc-selfcheck/emu.log`

## 配置与构建验证

- Issue 要求的配置：XiangShan `ad21e8099ed6a16daa4858c29e300435abd56606`、`KunminghuV2Config`、1 core、no-diff（附件 log marker 为 `ad21e8099e, dirty: 1`）。
- 共享 `artifacts/emu/index.tsv` 中同 commit 只有 `DefaultConfig` 为 `verified`（配置不匹配，未使用）；`ad21e8099e + KunminghuV2Config` 条目为 `in_progress` 且 binary missing。因此按 xs-repro 边界在隔离干净 worktree 重建，未写入固定 `build/` 或 `artifacts/emu/`。
- 隔离构建命令：`make CONFIG=KunminghuV2Config emu NOOP_HOME=<isolated-worktree> NUM_CORES=1 EMU_TRACE=0 EMU_THREADS=16 WITH_CHISELDB=0 WITH_CONSTANTIN=0 -j48`。
- 构建日志 `artifacts/emulator/build.log`（exit 0）：记录 `--config KunminghuV2Config`、`--num-cores 1`、`FPGASoC cores: 1`、`-DNUM_CORES=1` 与 `[CommitIDModule] SHA=ad21e8099e, dirty=0`。
- 配置文件 `artifacts/emulator/difftest_profile.json`：`cpu=XiangShan`、`numCores=1`，`cmdConfigs` 含 `--config KunminghuV2Config` 与 `--num-cores 1`。
- 包内 EMU：`artifacts/emulator/emu-ad21e8099ed6a16daa4858c29e300435abd56606-KunminghuV2Config`，SHA256 `a85ec9ecd73cd9c0dcef4874c75827fb71632d63a328b3cfbe31e8c0d43d35d3`，内嵌 marker 为 `Core  0's Commit SHA is: ad21e8099e, dirty: 0`。
- 本次运行命令：`artifacts/emulator/emu-ad21e8099ed6a16daa4858c29e300435abd56606-KunminghuV2Config -i case/programs/bin/aia-wfi-vstopi-poc.bin --no-diff -I 200000 -C 2000000`（日志中的 RAM 为默认模拟值 8386560MB，与 issue 一致）。

## RTL 分析与最小复现

- 基线 RTL `ad21e8099e` 的缺陷代码位于 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1144`：
  `io.status.wfiEvent := debugIntr || (mie.rdata.asUInt & mip.rdata.asUInt).orR || nmip.asUInt.orR`
  该表达式未检查 hvictl.VTI 直接注入产生的 `vstopi`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala:288` 的 Candidate5 为 `hvictl.VTI === 1 && hvictl.IID =/= 9`，并在 L434-L446 输出 `vstopi.IID`/`vstopi.IPRIO`；该路径可令 `vstopi` 非零而不修改 `mip`/`mie`。
- 因此当 `(mie & mip) == 0` 且 `nmip == 0`、但 `vstopi != 0` 时，`wfiEvent` 恒为 0。`src/main/scala/xiangshan/backend/rob/Rob.scala:412-424` 的 WFI 计时器在 2^20 cycles 后通过 `wfi_timeout` 强制退出 WFI，恰好对应 Case B 的 1,048,591 cycles 停顿。
- PoC 触发序列：`main.c`/`entry.S` 构造的 `aia-wfi-vstopi-poc` 先运行 Case A（设置 `hvip/hie/mie` 的 VSSI，作为 mip/mie 路径对照），再运行 Case B：写 `hvictl=0x40100102`（`VTI=1, IID=16, IPRIOM=1, IPRIO=2`），在 `0x80000248` 读取 `vstopi=0x00100002`，并在 `0x80000254` 执行 `wfi`。`vstopi=0x00100002` 对应 IID=16、IPRIO=2。
- 独立语义参照：附件 `case/logs/spike_summary.log` 记录 Spike 在 Case A/B 均于 2 cycles 唤醒 WFI，且 Case B 的 `vstopi=0x00100002`；说明问题在 RTL 的 WFI 唤醒条件，而非指令集或 PoC 触发错误。
- 修复对照：维护者评论确认并指向 PR #6067；修复提交 `1acdfae775df0d9a610e84445545697a2d383e5a` 将 `wfiEvent` 改为检查 `(mtopi.IID =/= 0) || (stopi.IID =/= 0) || (vstopi.IID =/= 0)`，直接印证上述根因。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实运行时 RTL bug：`true`（依据：在精确匹配 commit `ad21e8099e`、`KunminghuV2Config`、1 core 的 RTL EMU 上实际执行 PoC；Case A 短唤醒，Case B 在 vstopi 非零时停顿至 2^20 WFI 硬件超时；RTL 代码路径与维护者修复 PR #6067 直接对应）
- Issue 期望：`hvictl.VTI=1` 直接注入且 `vstopi != 0` 时，WFI 应像 Spike 一样立即恢复；PoC 应输出 `OK: both paths woke promptly`。
- 实际观察：PoC 输出 `[A] ... 20 cycles`、`[B] ... 1048591 cycles (vstopi=0x00100002)` 与 `BUG: vstopi pending but WFI stalled 1048591 cycles to hardware timeout`，随后 `HIT GOOD TRAP`。缺陷签名与 issue 日志逐项一致。
- 理由：`InterruptFilter.scala:288,434-446` 的 VTI 注入仅更新 vstopi，不置位 mip；`NewCSR.scala:1144` 的 wfiEvent 未观察 vstopi，导致 `Rob.scala:412-424` 的 2^20 超时成为唯一唤醒路径。PR #6067 的修复正好补上 `vstopi.IID != 0` 条件。
- 替代解释：本次为 `--no-diff` 直接运行 DUT 自检，不存在参考模型/内存配置差异；本机工具链生成的辅助 printf/_halt 布局与 issue 日志相差 8 字节，导致 `instrCnt/cycleCnt` 从 issue 的 `6132/1078022` 变为 `5434/1077678`，但关键触发指令序列与 Case A/B 周期签名完全一致，不影响判定。重建 EMU 为 clean `dirty: 0` 而 issue 原 log 为 `dirty: 1`，二者均对应提交 `ad21e8099e`，缺陷代码和运行签名均已确认。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- AIA §5.5（手册第 66 页 / PDF 第 67 页）规定：执行 WFI 时，只要任意特权级存在 pending interrupt，就必须恢复执行；实现 H 扩展时 `vstopi != 0` 即表示 VS 级存在 pending interrupt。
- AIA §6.3.2 与 §6.3.4（手册第 72-74 页 / PDF 第 73-75 页）进一步说明：`hvictl` 不改变 `mip/sip/hip/vsip`，只影响 `vstopi` 和指令 trap；`vstopi` 非零与 VS 级 interrupt pending 等价。本案例 `vstopi=0x00100002` 非零而 WFI 仍停顿至超时，构成明确规范违背。

## 波形分析

- 分析工具：wavekit 0.8.3；正常完整波形 `run/wave_full/aia-wfi-vstopi-poc-selfcheck.vcd`（181,353,190,707 bytes，SHA256 `ddbecbfe87d21ba42fa69842a80b7191aef0fdc1af77df032e345fc5ce627673`，`complete=true`）分析后已清理，墓碑元数据保留在运行记录、manifest 与波形分析报告中。
- 关键窗口：`run/wave/aia-wfi-vstopi-poc-selfcheck_window.vcd`、`run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（置信度 `high`）。在运行期间的 30,000-cycle 诊断完整波形中：cycle 10243 ROB commit lane 0 提交 PC `0x80000254`（`wfi`）；cycle 10140/10141 `hvictl.VTI=1, IID=0x10` 产生 `vstopi.IID=0x10, IPRIO=0x2`；cycle 10243..30000 期间 `hasWFI=1`、`io_status_wfiEvent=0`、`mip.rdata=0`、`mie.rdata=0`、`vstopi.IID=0x10`，`wfi_cycles` 增至 19757；这与正常运行 Case B 停顿 1,048,591 cycles 至 2^20 超时的日志一致。

## 程序重建验证

- 原始附件 `wfi.gz.tar.gz` 仅含 `aia-wfi-vstopi-poc/src/main.c`、`src/entry.S`、`Makefile` 和日志，无预编译 `.bin/.elf`。已保留原始 C/汇编源码于 `case/programs/src/{main.c,entry.S,Makefile}`，并在隔离目录使用外部 nexus-am 与 riscv64 工具链编译 PoC。
- 可回编译源：`case/programs/src/aia-wfi-vstopi-poc.s`；链接脚本 `case/programs/src/link.ld`；构建脚本 `case/programs/src/build.sh`。`aia-wfi-vstopi-poc.s` 逐指令保留镜像的 `.half/.word` 编码与数据，不使用 `.incbin`。
- 重建一致性：临时目录重建的 BIN 与保留 `case/programs/bin/aia-wfi-vstopi-poc.bin` 逐字节一致（`cmp -s` 通过），SHA256 均为 `285fd7a49fb042afd90468c31e8ce218bdb803d9a265575aa8b70ae91fd0c0fc`；重建 ELF 在两次隔离构建中逐字节一致，SHA256 为 `bd0f479a5c34aa5bb93dbc443e1a05761030bee3c3c5f23391e410c50a69a78d`；反汇编 SHA256 为 `4917a1ce1a019b5f0905d2ac91db11d767e713f60668766b824a96effec1cc4a`。

## 结论

`reproduced`：在精确匹配提交 `ad21e8099ed6a16daa4858c29e300435abd56606`、配置 `KunminghuV2Config`（1 core）的 RTL EMU 上实际运行 PoC，稳定复现 issue #6068：Case A（mip 路径）20 cycles 唤醒；Case B 在 `hvictl.VTI=1` 注入且 `vstopi=0x00100002` 非零时，WFI 仍停顿 1,048,591 cycles 直到 2^20 硬件超时，并输出 issue 的 `BUG` 签名。RTL 源码、维护者评论、PR #6067 修复、波形证据与 RISC-V AIA 规范均确认这是真实运行时 RTL bug。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis_report.md](spec_analysis_report.md) · [wave_analysis_report.md](wave_analysis_report.md)
