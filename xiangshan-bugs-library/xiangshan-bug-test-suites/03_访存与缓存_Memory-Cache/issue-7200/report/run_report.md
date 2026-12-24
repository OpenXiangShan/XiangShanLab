# #7200 Faulting V=1 PTE with G=1 retained as global in TLB/PageTableCache · reproduced

核心bug:PteBundle.getPerm() 用 `pm.g := perm.g && perm.v` 且 PageTableCache 的 `l0g`/`spg` 仅检查 `perm.g && perm.v`，未排除 faulting（`perm.pf=1`）PTE，导致 V=1 但触发 page fault 的 PTE 仍带 G=1 进入 L1 TLB/PageTableCache；配合 L1 按 `this.asid === asid || perm.g` 匹配与 ASID 定向 SFENCE.VMA 跳过 `g=1` 条目，该故障条目逃过 `SFENCE.VMA x0,asid1` 并跨 ASID 命中，造成修复页表或切换 ASID 后仍重复出现虚假 page fault。

原始 issue 判定：`reproduced`（issue 报告 6 个 G=1 场景第二次 load 仍 `mcause=13`、6 个 G=0 对照直接成功；同一 ELF 在 Spike 上所有后续 b/c load 均成功）

RTL 提交 `9a65d57ba2a7b3dab3152485bdfb28a62542f54b` · Config `DefaultConfig`/`DefaultConfig` · NUM_CORES `1` · EMU_THREADS `8` · EMU `matched` · `artifacts/emulator/emu-9a65d57ba2a7b3dab3152485bdfb28a62542f54b-DefaultConfig-c1-tvcd-th8`
参考模型：`selfcheck`（`--no-diff` 自检；无外部 NEMU/Spike 参考库。Spike 02b1dc182164bb73b19b050676dd89f0834f8b2e 仅作为原 probe 12 场景的独立架构对照）

候选程序 2 个 · 实际运行 1 次：
- `case/programs/bin/probe.bin`（issue 原始附件程序）反汇编：`case/programs/disasm/probe.disasm`；重编译汇编：`case/programs/src/probe.s`（与 BIN 逐字节一致的字节级重建；原始 `probe.elf` 原样保留）
- `case/programs/bin/probe-min.bin`（本次构造的最小三场景复现程序，实际运行对象）反汇编：`case/programs/disasm/probe-min.disasm`；源码：`case/programs/src/probe-min.c`；重编译汇编：`case/programs/src/probe-min.s`

## 运行结果

- `probe-min.bin`（constructed，reconstructed ELF）× selfcheck → `good_trap`（退出码 0）
  - 日志首行：`OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`；结尾 `Core 0: HIT GOOD TRAP at pc = 0x8000003c`，`Core-0 instrCnt = 21,905, cycleCnt = 24,783, IPC = 0.883872`，duration 134.248 s，日志 `run/runs/probe-min-selfcheck/emu.log`
  - 三个 trial 的含义与实测：`xas-a-g1`（G=1 故障 PTE，ASID1 首次 load 故障后直接切 satp 到 ASID2，无 SFENCE.VMA）和 `rev-a-g1`（G=1 故障 PTE，修复 ASID1 为合法 G=0 leaf 后执行 `SFENCE.VMA x0,ASID1`）的第二次 load 均仍触发 load page fault（`mcause=13`，`klass=2`），因此 `g1bug=2`；`xas-a-g0` G=0 对照的第二次 load 直接成功返回 `0xC0045AFE00000001`（`klass=1`），`g0ok=1`；三个 trial 随后执行完整 `SFENCE.VMA x0,x0` 后第三次 load 均成功，`c3ok=3`；所有前提/对照检查通过，`fails=0`。
  - 目标 faulting load 位于 `0x80001180: 00053503 ld a0,0(a0)`（`case/programs/disasm/probe-min.disasm`），首轮 ASID1 故障（cycle 14963）与切换 ASID2 后再次故障（cycle 15250）均在 `report/wave_analysis.json` 对应波形窗口中观察到，`mcause=0xd`、`mepc=0x80001180`、`mtval=0x100000000`、satp ASID 从 1 变为 2。
  - 运行命令（包内相对路径）：`artifacts/emulator/emu-9a65d57ba2a7b3dab3152485bdfb28a62542f54b-DefaultConfig-c1-tvcd-th8 -i case/programs/bin/probe-min.bin --no-diff --ram-size=128MB -C 400000 --dump-wave-full --wave-path=run/wave_full/probe-min-selfcheck.vcd`
  - 程序来源与重建：`probe-min.c` 复用原附件 `case/programs/src/original/common/` 框架（S-mode Sv39、零自定义 CSR），编译 ELF 后生成反汇编与字节级 `probe-min.s`；用 `probe-min.s` + `probe-min.ld` 重建的 BIN 与 `probe-min.bin` 逐字节一致（SHA256 `e2374b47b765f1e0cd2bde956a5491d96d6d128445b65633712cae8d66292ba4`，`cmp -s` 通过）；详细记录见 `case/programs/programs.json` 与 `case/programs/src/probe-min.s`。ELF 标记为 `reconstructed`（非 issue 原始 ELF）。
- 原始附件 `probe.bin`（raw，原始 ELF）：其 12 场景 OBS 记录见 `case/attachments/issue-7200/attachment/v3_repro/logs/parsed.json`：六个 G=1 场景在 b 步均为 `c2=13, t2=0x100000000, ok2=0, klass=2`，六个 G=0 对照在 b 步成功（`klass=1`），结尾 `OBS done setup_fails=0 custom_csr_accesses=0`。原程序的 trace-enabled 完整波形运行在本次审计期间未在包内产出最终日志与结果记录，故不计入本包实际运行次数；其四件套仍完整保留在 `case/programs/`。
- Spike 对照（原 `probe.elf`）：本地复跑 `case/logs/spike_probe.log` 解析得目标 load 执行 37 次，初始 load page fault 12 次，后续无异常完成 25 次（24 个 b/c load 加 identity 对照 load），与附件 `spike-summary.txt` 一致，见 `case/logs/spike_summary.log` 与 `run/version.json:reference.spike_comparison`。

本次运行使用精确匹配的 trace-enabled EMU：命令行日志均含 `Core  0's Commit SHA is: 9a65d57ba2, dirty: 0`（`run/runs/probe-min-selfcheck/emu.log:35334`），`run/version.json` 记录 commit/config/cores、build.log 证据与二进制 SHA256 `90ad10cc2cc08addd447bae91a820f1a8167590f28d0edf10a444fc82375bcf3`（大小 346,538,784 字节）。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 RTL commit/config/cores 的 trace-enabled EMU 上实际运行 `probe-min.bin`，输出 `g1bug=2 g0ok=1 c3ok=3 fails=0`，两个仅 G 位不同的 G=1 场景在 ASID 切换或 ASID 定向 SFENCE 后继续报 `mcause=13`，G=0 对照成功；完整波形同时观察到 ASID1 故障与切到 ASID2 后的再次故障，且 RTL 源码中 global 位传播和有条件失效路径与报告机制逐一对应。）
- Issue 期望：faulting V=1 PTE 只产生 page fault，不应作为 global mapping 缓存；ASID1 修复 PTE 后执行 `SFENCE.VMA x0,asid1`，或切到把同一 VA 映射为合法 G=0 leaf 的 ASID2 后，下一次 load 应成功返回数据。
- 实际观察：`probe-min.bin` 的 G=1 trial 第二次 load 仍 `mcause=13/klass=2`（`g1bug=2`），G=0 对照第二次 load 成功（`g0ok=1`），完整 `SFENCE.VMA x0,x0` 后三次均恢复（`c3ok=3`）；issue 附件原 12 场景报告同样为六个 G=1 `klass=2`、六个 G=0 `klass=1`。
- 理由：`MMUBundle.scala` 的 `PteBundle.getPerm()`、`PageTableCache.scala` 的 `l0g`/`spg` 未排除 `perm.pf`，使 faulting 响应的 `perm.g` 保留为 1；L1 匹配允许 `perm.g` 跨 ASID，而 `TLBStorage.scala` 的 ASID 定向 `SFENCE.VMA` 明确跳过 `g(i)==1` 条目。波形中 satp 从 ASID1 切到 ASID2 后同一 faulting load 再次触发 `mcause=0xd`，与上述机制一致。
- 替代解释：
  - 程序自身/页表构造错误：排除。三个 trial 均先检查 ASID1 首次 load fault 满足 `mcause=13, mtval=0x100000000, !completed`（`fails=0`），G=0 对照在同一流程下第二次 load 成功，且完整 fence 后均可成功。
  - EMU 配置/commit 不匹配：排除。EMU 由共享 verified 索引精确匹配 commit `9a65d57ba2a7b3dab3152485bdfb28a62542f54b`、`DefaultConfig`、1 core、trace vcd、`EMU_THREADS=8`，运行时 marker `dirty: 0`，二进制 SHA256 与记录一致。
  - 参考模型或自检误报：排除。判定基于程序自身对 `mcause`/返回值的分类计数与 `--no-diff` 输出；Spike 对原程序同一机制给出全部后续 load 成功的对照结果，规范依据见下节。
  - 仅为无效 PTE 缓存策略差异：排除。本 case 的 faulting PTE 均为 `V=1`，问题不是缓存 V=0 无效项，而是 faulting 响应被标成 `G=1` 后逃过 ASID 定向 fence 并跨 ASID 命中。

## RTL 分析与最小复现

- RTL 源码（commit `9a65d57ba2a7b3dab3152485bdfb28a62542f54b`）：
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:840-850`：`PteBundle.getPerm()` 中 `pm.g := perm.g && perm.v`；只检查 V，未排除 faulting PTE，故 V=1、G=1 的 faulting PTE 传播 `perm.g=1`。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1009,1048`：`l0g`/`spg` 同样使用 `pte.perm.g && pte.perm.v`，未检查 faulting 状态，故障结果以 global 属性进入 L2 PageTableCache。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:155-157`：L1 lookup 的 ASID 匹配条件为 `this.asid === asid || perm.g`，使带 `perm.g=1` 的 faulting 条目可被其他 ASID 命中。
  - `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:122-146`：ASID 定向 `SFENCE.VMA`（rs2 != x0）跳过 `g(i)==1` 条目，因此 `SFENCE.VMA x0,ASID1` 不移除该 faulting 条目；`kunminghu-v3` 没有 `kunminghu-v2` 的 `PF_REFRESH_ENABLE` 清除路径。
- 触发条件合取式：V=1 且触发 page fault 的 PTE 带 G=1 → 故障响应以 `perm.pf=1, perm.g=1` 进入 L1 TLB/PageTableCache → 之后同一 ASID 修复页表并执行 `SFENCE.VMA x0,asid1`（因 `g=1` 被跳过），或切到 ASID2（因 `perm.g` 按 global 匹配）→ 下一次访问同一 VA 命中该故障条目并再次报告 load page fault。
- 最小复现构造：从附件 `v3_repro/probe.c` 提取 A 类 faulting PTE（`V=1,R=0,W=1`）场景，构造 `case/programs/src/probe-min.c`（复用 `case/programs/src/original/common/` 的 S-mode Sv39 与 trap 框架，不读写任何自定义 CSR），三个 trial 依次为 `trial(0,1,1)`（跨 ASID G=1）、`trial(0,1,0)`（修复 ASID1 PTE + `SFENCE.VMA x0,ASID1` G=1）、`trial(0,0,1)`（G=0 对照），输出 `OBS done fails= g1bug= g0ok= c3ok=` 并以 `fails ? 3 : 0` 决定退出状态。
- 编译/重建命令（包内相对路径，工具链 `riscv64-unknown-elf-gcc 16.1.0`，`-march=rv64ima_zicsr -mabi=lp64`）：由 `probe-min.c` 生成 `case/programs/elf/probe-min.elf`、`case/programs/disasm/probe-min.disasm` 与 `case/programs/src/probe-min.s`；验证命令：`riscv64-unknown-elf-gcc -march=rv64ima -mabi=lp64 -mcmodel=medany -mno-relax -nostdlib -static -Wl,-T,case/programs/src/probe-min.ld -Wl,--gc-sections -o probe-min.elf case/programs/src/probe-min.s && riscv64-unknown-elf-objcopy -O binary probe-min.elf probe-min.bin`，结果 `cmp -s` 通过、BIN SHA256 一致（详见 `case/programs/programs.json`）。
- 验证结果：实际 EMU 运行退出码 0、`HIT GOOD TRAP at pc = 0x8000003c`，`OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`，与预期缺陷签名一致（见 `run/runs/probe-min-selfcheck/emu.log`、`run/runs/probe-min-selfcheck/result.json`）。
- 上表中 `probe-min.bin` 的四件套与重建差异说明见 `case/programs/programs.json`；原附件 `probe.bin` 为原始 raw BIN + 原始 ELF，其 `probe.s` 为字节级等价重建且重建 BIN 与原始 BIN 逐字节一致，但重建 ELF 与原始 ELF 在非加载元数据上不同（包内保留原始 ELF）。

## RISC-V 规范分析

已按 `/xs-riscv-manual` 核验 The RISC-V Instruction Set Manual, Volume II: Privileged Architecture `v20260120 Official Release`（`latest_verified`），判定 `overall_verdict=violation`（置信度 high），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：
- §12.2.1（手册第 128 页 / PDF 第 135 页）：`SFENCE.VMA rs1=x0, rs2!=x0` 必须使 rs2 指定 ASID 的地址翻译缓存条目失效，只允许真正的 global mapping 幸存；faulting PTE 不是合法 global mapping。
- §12.3.1（手册第 132 页 / PDF 第 139 页）：G 位只标记在所有地址空间都存在的合法 global mapping。
- §12.3.2（手册第 134 页 / PDF 第 141 页）：faulting PTE 按步骤 3/4/5 抛 page fault，不建立 translation。
- §12.3.2（手册第 135 页 / PDF 第 142 页）：缓存条目仅在 ASID 匹配或确属 global mapping 时满足后续翻译，页表写后须由 `SFENCE.VMA` 刷新相关缓存；§12.4.1（手册第 137 页 / PDF 第 144 页）指出 Sv39 使用同一翻译算法。

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。在精确匹配的 RTL EMU 上实际运行构造最小复现程序，验证了两个 G=1 faulting PTE 场景在 ASID 定向 fence 与跨 ASID 切换下仍重复 page fault、G=0 对照成功、完整 fence 后恢复；波形分析与 RTL 源码及 RISC-V v20260120 规范判定一致。

产物目录 `.` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis_report.md](wave_analysis_report.md) · [spec_analysis_report.md](spec_analysis_report.md)
