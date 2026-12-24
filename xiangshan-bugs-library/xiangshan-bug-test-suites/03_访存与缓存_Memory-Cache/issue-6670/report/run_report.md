# #6670 Leaf PTE with PPN bits above the physical address width: access fault reported where the permission check must raise a page fault · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `09453ff8f44e9d2b526e6149c60e1dc3f08c7192` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`（SHA256 `4b35e80c5c31b6be86dc2133a30cf8b7bd1e4c67ed9c9bed0a42a25ab0fb09d0`）
参考模型：`nemu`（bundled ready-to-run NEMU interpreter，commit `4cf9983`，源码 commit 未独立验证；记录 `user_supplied_unverified`）

候选程序 3 个 · 实际运行 3 次
- `xs_ppn_high_perm.bin` 反汇编：`case/programs/disasm/xs_ppn_high_perm.disasm`（目标 `0x800020ea: sd a4,8(a4)`，对应压缩编码 `e718`，展开 `00e73423`）
- `xs_ppn_high_perm_s4.bin` 反汇编：`case/programs/disasm/xs_ppn_high_perm_s4.disasm`（目标 `0x800020ea: ld t3,8(a4)`）
- `xs_ppn_high_perm_s5.bin` 反汇编：`case/programs/disasm/xs_ppn_high_perm_s5.disasm`（目标 `0x800020ea: jalr a4`，随后跳转至 `0x40003000`）

## 触发条件合取式

(XiangShan commit=09453ff8f44e9d2b526e6149c60e1dc3f08c7192)
∧ (CONFIG=DefaultConfig)
∧ (NUM_CORES=1)
∧ (当前特权级=S-mode)
∧ (satp.MODE=8（Sv39 地址翻译启用）)
∧ (sstatus.SUM=0)
∧ (访问前执行 sfence.vma)
∧ (Sv39 最后一级页表索引 1 的 4KiB 叶 PTE)
∧ (叶 PTE 权限为 D=1、A=1、R=1、W=0、X=0、U=0、V=1)
∧ (叶 PTE 完整 PPN=0x80000080006)
∧ (叶 PTE 的 PTE bit 53（PPN bit 43）置位)
∧ (叶 PTE 的 PPN 超出 DefaultConfig 41-bit 合法 PPN 范围)
∧ (叶 PTE 未触发 PTE 级 page fault（isPf=false）)
∧ (a4=0x40001000)
∧ (执行 sd a4,8(a4)（PC=0x800020ea）)
∧ (store 访问虚拟地址=0x40001008)
∧ (store 访问不被叶 PTE 权限允许（W=0）)
∧ (无更高优先级中断或异常)

完整规则：
(XiangShan commit=09453ff8f44e9d2b526e6149c60e1dc3f08c7192) ∧ (CONFIG=DefaultConfig) ∧ (NUM_CORES=1) ∧ (当前特权级=S-mode) ∧ (satp.MODE=8（Sv39 地址翻译启用）) ∧ (sstatus.SUM=0) ∧ (访问前执行 sfence.vma) ∧ (Sv39 最后一级页表索引 1 的 4KiB 叶 PTE) ∧ (叶 PTE 权限为 D=1、A=1、R=1、W=0、X=0、U=0、V=1) ∧ (叶 PTE 完整 PPN=0x80000080006) ∧ (叶 PTE 的 PTE bit 53（PPN bit 43）置位) ∧ (叶 PTE 的 PPN 超出 DefaultConfig 41-bit 合法 PPN 范围) ∧ (叶 PTE 未触发 PTE 级 page fault（isPf=false）) ∧ (a4=0x40001000) ∧ (执行 sd a4,8(a4)（PC=0x800020ea）) ∧ (store 访问虚拟地址=0x40001008) ∧ (store 访问不被叶 PTE 权限允许（W=0）) ∧ (无更高优先级中断或异常) ⇒ 异常 mcause=15（store/AMO page fault），mepc=0x800020ea，mtval=0x40001008

说明：本节合取式对应主程序 `xs_ppn_high_perm.bin` 的首个复现路径 s3。`xs_ppn_high_perm_s4.bin`（叶 PTE 权限 D A U X W R V，S-mode `SUM=0`，`ld` 至 `0x40002008`）与 `xs_ppn_high_perm_s5.bin`（叶 PTE 权限 D A W R V 无 X，`jalr` 至 `0x40003000`）为同一根因的另两条同源路径，分别期望 `mcause=13` / `12`，本包仅针对主路径书写唯一合取式。

## 运行环境与配置

- RTL：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`（2026-09-28 19:35:48 +0200，`feat(sim): integrate bosc IOMMU with DMAC and IOPMP (#6560)`）。issue 分支文本写 `kunminghu-v2`，但 Environment 明确给出的精确 commit 实际位于 `origin/kunminghu-v3` 等分支；本次以 Environment 的精确 commit 为准，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 仅作记录。
- CONFIG / NUM_CORES：issue 构建命令为 `make emu CONFIG=DefaultConfig OPT_FAST="-O3 -fno-tree-slp-vectorize"`，未显式给出 core 数，按 1 core 复现。`artifacts/emulator/build.log` 记录 `config=DefaultConfig`、`--num-cores 1`、`trace=1`、`difftest=1`、`make complete` 与 `unshare/make rc=0`；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 09453ff8f4, dirty: 0`；`artifacts/emulator/local_index.json` 记录 `status=verified`、`trace=vcd`。
- 参考模型：issue 使用 bundled ready-to-run NEMU interpreter（`4cf9983`）作为 difftest 参考，并报告 Spike 与 NEMU 行为一致。包内 `artifacts/references/ready-nemu-4cf9983.so` 的 SHA256 已核对（`9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`），但其源码 commit 无法仅由二进制独立证明，故记录 `commit_verified=false`、`commit_source=user_supplied_unverified`。
- 运行参数：`-i case/programs/bin/<program>.bin --diff artifacts/references/ready-nemu-4cf9983.so --ram-size=256MB -I 1500 -C 200000`；3 次运行均由 `tools/run_emu.py` 强制生成完整 VCD 波形到 workplace 的 `run/wave_full/`。

## 运行结果

1. `xs_ppn_high_perm.bin`（`raw`，`case/attachments/xs_ppn_high_perm.bin.zip:xs_ppn_high_perm.bin`）× `nemu` → `diff_mismatch`（退出码 1）
   - 日志：`run/runs/xs_ppn_high_perm-nemu/emu.log`
   - L61：`[31] exception pc 00000000800020ea inst 00e73423 cause 0000000000000007 <--`（RTL 实际 `mcause=7`，即 store/AMO access fault）
   - L87：REF 状态 `mcause: 0x000000000000000f`、`mepc: 0x00000000800020ea`、`mtval: 0x0000000040001008`
   - L185：`mcause different ... right = 0x000000000000000f, wrong = 0x0000000000000007`
   - L187：`instrCnt = 104, cycleCnt = 8,863`
2. `xs_ppn_high_perm_s4.bin`（`raw`，`case/attachments/xs_ppn.zip:xs_ppn_high_perm_s4.bin`）× `nemu` → `diff_mismatch`（退出码 1）
   - 日志：`run/runs/xs_ppn_high_perm_s4-nemu/emu.log`
   - L61：`[31] exception pc 00000000800020ea inst 00873e03 cause 0000000000000005 <--`（RTL 实际 `mcause=5`，即 load access fault）
   - L87：REF 状态 `mcause: 0x000000000000000d`、`mepc: 0x00000000800020ea`、`mtval: 0x0000000040002008`
   - L185：`mcause different ... right = 0x000000000000000d, wrong = 0x0000000000000005`
   - L187：`instrCnt = 104, cycleCnt = 8,857`
3. `xs_ppn_high_perm_s5.bin`（`raw`，`case/attachments/xs_ppn.zip:xs_ppn_high_perm_s5.bin`）× `nemu` → `diff_mismatch`（退出码 1）
   - 日志：`run/runs/xs_ppn_high_perm_s5-nemu/emu.log`
   - L60：`[30] commit pc 00000000800020ea inst 000700e7 ...`（`jalr a4` 提交）
   - L61：`[31] exception pc 0000000040003000 inst 00000000 cause 0000000000000001 <--`（RTL 实际 `mcause=1`，即 instruction access fault）
   - L87：REF 状态 `mcause: 0x000000000000000c`、`mepc: 0x0000000040003000`、`mtval: 0x0000000040003000`
   - L185：`mcause different ... right = 0x000000000000000c, wrong = 0x0000000000000001`
   - L187：`instrCnt = 105, cycleCnt = 8,871`

三例均与 issue 表格逐项一致：s3 期望 `15` / RTL `7`，s4 期望 `13` / RTL `5`，s5 期望 `12` / RTL `1`。s6 控制例和无 difftest 的 `res_8` 终态未在本包单独运行。

## AI 语义复核

- 结论：`matches_issue`（置信度 `0.95`）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：Sv39 下四个 4KiB 叶 PTE 的完整 PPN 均为 `0x80000080006`（PTE bit 53 = PPN bit 43，超过 DefaultConfig 的 41-bit PPN）。权限不被允许时，虚拟地址翻译算法必须先执行 §12.3.2 step 6 的 U/SUM/MXR 与 step 8 的 R/W/X 检查并以 page fault 结束：s3（`D A R V`，`sd`）期望 `15`，s4（`D A U X W R V`，S-mode `SUM=0`，`ld`）期望 `13`，s5（`D A W R V`，无 X，`jalr`）期望 `12`；只有权限允许的 s6（`D A X W R V`，`ld`）才因物理地址无效触发 `5`。
- 实际观察：在精确匹配 commit `09453ff8f44e`、DefaultConfig、1 core 的 EMU 上，主程序在 s3 的 `0x800020ea` 报 `mcause right=0xf / wrong=0x7`（`instrCnt=104, cycleCnt=8863`）；s4 变体在 `0x800020ea` 报 `right=0xd / wrong=0x5`（`104 / 8857`）；s5 变体先在 `0x800020ea` 提交 `jalr`，随后在 `0x40003000` 取指报 `right=0xc / wrong=0x1`（`105 / 8871`）。三例均以 `diff_mismatch` 退出。
- 理由：RTL 在页表遍历阶段以 `PteBundle.isAf()` 将有效且高位 PPN 非零的 PTE 标为 access fault，并通过 `PageTableWalker.ppn_af` / `L2TLB isAf` 传入 L1 TLB；但 `PteBundle.isPf()` 不包含 U/SUM/MXR 与访问类型 R/W/X 权限检查。L1 TLB 的 `modeCheck`、`ldPermFail`、`stPermFail`、`instrPermFail` 虽会计算权限 page fault，却用 `!af` 屏蔽，并直接输出 access fault，导致本应先报 `12/13/15` 的 s3/s4/s5 分别变成 `1/5/7`。只有权限允许的 s6 才应报 access fault `5`。
- 替代解释：已排除程序与配置问题：3 个 raw BIN 均直接来自 issue 原始附件，由二进制逐指令重建的 `case/programs/src/*.s` 重新汇编链接后与原始附件逐字节一致；EMU commit/config/cores 精确匹配且内嵌 marker 一致；NEMU 参考行为与 issue 描述、RISC-V 规范一致。包内 bundled NEMU `.so` 的源码 commit 无法仅由二进制独立验证；s6 控制例与 VS-mode G-stage 变体未在本包单独运行（后者未随附二进制），不影响对 s3/s4/s5 权限 page fault 被 access fault 覆盖的判定。

## RTL 分析与复现程序

- 触发路径：程序在 M-mode 建立 Sv39 四层页表，使 `l0[1..4]` 分别对应 `0x40001008`、`0x40002008`、`0x40003000`、`0x40004008` 的 4KiB 叶 PTE；四个叶 PTE 的完整 PPN 均为 `0x80000080006`（PTE bit 53 置位），而 DefaultConfig 只支持 41-bit PPN。权限依次为 s3 `D A R V`、s4 `D A U X W R V`、s5 `D A W R V`（无 X）、s6 `D A X W R V`（无 U）。`mret` 进入 S-mode 后，程序在每次访问前执行 `sfence.vma`，依次访问 s3 的 `sd`、s4 的 `ld`、s5 的 `jalr` 和 s6 的 `ld`。主程序 difftest 在首例 s3 停止，s4/s5 变体分别在各自首例停止。
- RTL 根因（commit `09453ff8f44e`，源码依据 + 行为推断）：
  - `src/main/scala/xiangshan/cache/mmu/MMUConst.scala:144-172`：DefaultConfig 下 `PAddrBits=53`、`ppnLen=41`、`ptePPNLen=44`、`gvpnLen=38`。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:805-818`：`PteBundle.isPf()` 只检查保留位、PBMT、非叶 U/A/D/N、`!V`、W-without-R、NAPOT、错位 superpage，不检查 U/SUM/MXR 与 R/W/X 访问权限。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:851-852`：`PteBundle.isAf() = !(ppn_high === 0.U) && perm.v`，对所有有效高 PPN PTE 无条件置位。
  - `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:184-193,260-266,1483-1487`：`ppn_af = pte.isAf()` 并在页表遍历响应阶段通过 `resp_af` 返回；优先级注释 `// accessFault > pageFault > ppn_af` 仅覆盖 PTE 级检查，无法处理后续 L1 TLB 权限 page fault。
  - `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:932-939`：`isPf = pte_in.isPf(...) || !pte_in.isLeaf()`，`isAf = pte_in.isAf() && ... && !isPf`，使权限不允许的叶 PTE 仍携带 `af` 进入 L1 TLB。
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:455-473,499-547`：L1 TLB 计算 `modeCheck`、`ldPermFail`、`stPermFail`、`instrPermFail`，但用 `!af` 屏蔽 `hasPf` 和各命令的 `pf`，在 `af` 置位时直接输出 access fault，使高 PPN 的 access fault 抢先抑制权限 page fault。
- 复现程序：issue 已提供 `xs_ppn_high_perm.bin`、`xs_ppn_high_perm_s4.bin`、`xs_ppn_high_perm_s5.bin` 三个原始 raw BIN；`case/programs/src/` 保留可回编译源 `startup.s`、三个 `.s`、`link.ld`、`build.sh`，可重建与原附件逐字节一致的 BIN（见 `case/programs/rebuild.log`）。
- 说明：RTL 因果链由源码、difftest 的 mcause/mepc/mtval 差异和波形中目标 PC/CSR 状态共同支撑；波形未直接读取页表遍历器/TLB 内部信号，精确修复方案需由 RTL owner 确认。

## RISC-V 规范依据

- 已进行规范分析，结论 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §12.3.2 step 6（手册第 134 页 / PDF 第 141 页）：叶 PTE 的 U/SUM/MXR 检查失败时必须停止并抛出与原始访问类型对应的 page fault。
- Volume II §12.3.2 step 8（手册第 134 页 / PDF 第 141 页）：R/W/X 检查失败时必须停止并抛出与原始访问类型对应的 page fault。
- Volume II §12.3.2 step 10 与 §12.4（手册第 134/136-137 页 / PDF 第 141/143-144 页）：只有步骤 1-9 全部成功后才形成物理地址，且 `pa.ppn[LEVELS-1:i] = pte.ppn[LEVELS-1:i]`；Sv39 使用相同算法（LEVELS=3、PTESIZE=8）并明确不允许忽略高位 PPN。
- Volume II §3.6（手册第 64 页 / PDF 第 71 页）与 §3.1 Table 16/17（手册第 50-51 页 / PDF 第 57-58 页）：精确捕获的 PMA 违规是 instruction/load/store access fault，与 virtual-memory page fault 相区分；翻译期间由地址翻译算法首先遇到的 page/access fault 决定异常类型与优先级。
- 本案例结论：s3/s4/s5 应先在 step 6/8 报 `15/13/12`；权限允许的 s6 才在 step 10 形成完整 PPN `0x80000080006` 后因物理地址无效报 load access fault `5`。手册未逐字规定“高 PPN 权限允许时应报哪个单独异常码”，该细节结合 step 10、§3.6、Table 16/17 与 NEMU/Spike 行为判定。

## 波形分析

- 使用 wavekit 0.8.3 对三个 run 的完整波形全部执行 `wave_analyze.py`，共同目标指令 PC 为 `0x800020ea`，并生成三个关键窗口：
  - `run/wave_full/xs_ppn_high_perm-nemu.vcd`（1,316,722,388 bytes，SHA256 `5dc50c8a2a4c8ddcdffed41c08328d10435191ebb6c08b68435a406da599c558`）→ `run/wave/xs_ppn_high_perm-nemu_window.vcd`（cycles `8320..8917`，91,130 bytes）
  - `run/wave_full/xs_ppn_high_perm_s4-nemu.vcd`（1,315,640,948 bytes，SHA256 `2ae237be52b1176e8951c0dcaaa37a4431a7dfb842849f7f5e3170063c1b0dc3`）→ `run/wave/xs_ppn_high_perm_s4-nemu_window.vcd`（cycles `8320..8911`，90,172 bytes）
  - `run/wave_full/xs_ppn_high_perm_s5-nemu.vcd`（1,316,975,937 bytes，SHA256 `1adf64001f91231db965059c96ca3bc57f363626f179a2ddf6f7fd3742d35d35`）→ `run/wave/xs_ppn_high_perm_s5-nemu_window.vcd`（cycles `8320..8925`，88,202 bytes）
- 同时生成 `run/wave/text/xs_ppn_high_perm*-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。s3 在 cycle `8913` 观测到 `mcause=0x7, mepc=0x800020ea, mtval=0x40001008`；s4 在 cycle `8907` 观测到 `mcause=0x5, mepc=0x800020ea, mtval=0x40002008`；s5 的 `jalr a4` 跳转至 `0x40003000` 后在 cycle `8921` 观测到取指异常 `mcause=0x1, mepc=0x40003000, mtval=0x40003000`，与 issue/日志记录的 RTL 实际状态及 REF `mcause=0xc` 差异一致。C7（UART RESULT）三个 run 均为 `unknown`，因为程序无自检 RESULT 行或 UART 信号不可用，不构成矛盾；s5 的 C5 已人工核对为 `pass`（异常 PC 是间接跳转目标而非 `jalr` 自身 PC）。
- `run/wave_full/` 中的三份完整波形在分析/报告完成后已按策略清理并保留路径、字节数、SHA256、`complete=true` 与清理元数据，不进入交付包；deliver 仅包含三个派生关键窗口、事件文本、`wave_manifest.json` 与波形分析报告。

## 程序重建验证

- 原始附件仅提供 raw BIN（无 ELF 和原始源码）；`case/programs/src/` 中的重建源使用与反汇编编码一致的 `.insn`/`.word` 指令保留全部原始字节。
- 重建命令：`./case/programs/src/build.sh /tmp/issue6670-rebuild-output`；工具链为 `riscv64-unknown-elf-gcc (xPack)` 与 `riscv64-linux-gnu-objcopy`。
- 三个重建 BIN 与原附件逐字节一致（`cmp -s` 与 SHA256 均匹配，见 `case/programs/rebuild.log`）：
  - `xs_ppn_high_perm.bin` SHA256：`bdf51f89b66f54a014a93c62b625ca1649b46d95a18b1ca81e3bc49ff87b323e`
  - `xs_ppn_high_perm_s4.bin` SHA256：`aa7a6d80bc08fe18ee1b5a631f1630afef275a20878f18aeb8f904cf87b5170b`
  - `xs_ppn_high_perm_s5.bin` SHA256：`2762acae697810beaced171f5e661fbbbf72339350323ab1a21118873e2eb7d8`
- 三个现有 ELF 均由上述重建 `.s` 与 `startup.s` 经 `case/programs/src/build.sh` 确定性生成（隔离重建 ELF 与保留 ELF `cmp -s` 一致），属重建产物；原始附件无 ELF，不声称与原缺失 ELF 一致：
  - `xs_ppn_high_perm.elf` SHA256：`a02e3670c0567c97d2f7c4b795790c33adc1f270233b3a2dc87f282ee743e15a`
  - `xs_ppn_high_perm_s4.elf` SHA256：`90d108a6d04b01222706c50edeb49ded13ae9b68aedd3d7e91ce9536efd4d88c`
  - `xs_ppn_high_perm_s5.elf` SHA256：`9d2db41319fa33c53fbdfe3179cecfeb657236785032464b38669aca77c0c7e6`

## 结论

在 RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`、DefaultConfig 1-core EMU 上，3 个原始附件程序稳定复现 issue #6670：高 PPN 且权限被 PTE 禁止的访问被错误报告为 access fault，而不是规范要求的 page fault——s3 `15→7`、s4 `13→5`、s5 `12→1`。difftest 差异与 issue 表格、RTL 权限屏蔽逻辑和波形 CSR 状态一致，波形一致性为 `consistent`，因此判定 `verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
