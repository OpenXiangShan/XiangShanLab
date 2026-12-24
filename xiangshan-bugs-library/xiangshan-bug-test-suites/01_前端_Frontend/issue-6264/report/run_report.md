# #6264 Sequential fetch fall-through across Sv39 canonical boundary does not raise instruction page fault · reproduced

## 触发条件合取式

(RTL 提交 7be121c71ff0534982ee0521e0b7fe8f2605a67c)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (satp=0x8000000000082000)
∧ (satp.MODE=8（Sv39）)
∧ (取指时特权级为 S-mode)
∧ (pmpcfg0=0x1f)
∧ (pmpaddr0=0xffffffffffffffff)
∧ (root[255] 将 VA 0x3FFFFFF000..0x3FFFFFFFFF 映射到 PA 0x811FF000..0x811FFFFF)
∧ (root[256] 将 VA 0x4000000000 别名映射到 PA 0x81200000)
∧ (PA 0x811FFFC0..0x811FFFFF 填充为 NOP 0x00000013)
∧ (PA 0x81200000 存放别名指令 0x820102b7（lui t0,0x82010）)
∧ (进入 S-mode 并从 VA 0x0000003FFFFFFFC0 开始取指)
∧ (顺序取指到达 0x0000003FFFFFFFFFFF 后 fall-through 到 0x0000004000000000)
∧ (0x0000004000000000 在 Sv39 下为非 canonical（bit[38]=1 且 bit[63:39]=0）)
∧ (顺序取指路径的 ITLB 请求未携带 fullva/checkfullva)

完整规则：
(RTL 提交 7be121c71ff0534982ee0521e0b7fe8f2605a67c) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (satp=0x8000000000082000) ∧ (satp.MODE=8（Sv39）) ∧ (取指时特权级为 S-mode) ∧ (pmpcfg0=0x1f) ∧ (pmpaddr0=0xffffffffffffffff) ∧ (root[255] 将 VA 0x3FFFFFF000..0x3FFFFFFFFF 映射到 PA 0x811FF000..0x811FFFFF) ∧ (root[256] 将 VA 0x4000000000 别名映射到 PA 0x81200000) ∧ (PA 0x811FFFC0..0x811FFFFF 填充为 NOP 0x00000013) ∧ (PA 0x81200000 存放别名指令 0x820102b7（lui t0,0x82010）) ∧ (进入 S-mode 并从 VA 0x0000003FFFFFFFC0 开始取指) ∧ (顺序取指到达 0x0000003FFFFFFFFFFF 后 fall-through 到 0x0000004000000000) ∧ (0x0000004000000000 在 Sv39 下为非 canonical（bit[38]=1 且 bit[63:39]=0）) ∧ (顺序取指路径的 ITLB 请求未携带 fullva/checkfullva) ⇒ 取指 VA 0x4000000000 应触发 instruction page fault（mcause=12，mepc=0x4000000000，平台信息性写入 mtval=0x4000000000），不得执行 PA 0x81200000 的别名代码或写入 alias flag=0xfa

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`（推断，见下文）；NUM_CORES：`1`
- 参考模型：`nemu`（ready-to-run 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`）；EMU：`artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`（SHA256 `440c23b59a7057a29f1bb98c98ce29f29d73aabbaa4c267e8d0d88011e4d1b18`）
- 结论摘要：在 RTL 7be121c71f 的 DefaultConfig 1-core EMU 上，顺序取指从最后一个 Sv39 canonical 地址 `0x0000003FFFFFFFFFFF` 跨过边界落入非 canonical 地址 `0x0000004000000000` 时未触发 instruction page fault，而是经 ITLB 按 VPN 索引到 root[256] 别名 PTE 并执行 PA `0x81200000` 的代码（写入 `flag=0xfa`）；difftest 与无 diff 自检均与原始 issue 失败签名一致，属于真实 RTL bug。

## 运行环境与配置

- RTL：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`（2026-05-19T11:20:53+08:00 `submodule(CoupledL2): bump CoupledL2 (#5981)`），本地仓库确认位于 `origin/kunminghu-v2`，`ready-to-run` 子模块指向 `e79a6313ecb05b3beb85954baf555bcfe427eae9`。
- CONFIG / NUM_CORES：issue 未显式指定 CONFIG，仅给出 `XiangShan commit: 7be121c71f (kmh v2)`；本包选用同 commit verified EMU 中的 `DefaultConfig`（kmh2 默认配置）、`1` core，并在 `run/version.json` 标注该推断。构建日志 `artifacts/emulator/build.log` L7058/L7062/L7063 记录 `make config=DefaultConfig`、`--config DefaultConfig`、`--num-cores 1`、`--enable-difftest`，L9544/L9545 记录 `make complete` 与 `unshare/make rc=0`；EMU 运行时 marker 为 `Core  0's Commit SHA is: 7be121c71f, dirty: 0`。
- 参考模型：`artifacts/references/ready-nemu.so`（SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`，563312 字节），来自 RTL commit 的 `ready-to-run` 子模块；可验证 SHA256，但无法从独立 NEMU 仓库对象验证其内嵌 commit。
- 程序：`case/programs/bin/bug-canonical-fetch-fallthrough-riscv64-xs.bin`（raw RV64 image，7060 字节，加载基址 `0x80000000`，SHA256 `2abd2acf7eec70c761bc1e6299495126b6814813146ba3879c07b9cf4b8afa27`）。
- 运行命令（可移植形式见 `README.md`）：`-I 100000 -C 30000 --ram-size=8386560MB`，difftest 使用 `--diff artifacts/references/ready-nemu.so`，自检使用 `--no-diff -C 50000`。

## 候选程序与运行记录

- 候选程序：1 个（`bug-canonical-fetch-fallthrough-riscv64-xs.bin`，来源 issue 附件 `source/xs-fetch-fallthrough-noncanonical.zip`）。
- 实际运行次数：2 次（1 次 NEMU difftest、1 次无 diff 自检），严格串行执行。两次均通过 `tools/run_emu.py` 执行并采集完整波形。
- 运行 1（difftest）：`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`instrCnt=6836`，`cycleCnt=23464`，耗时 497.895s；`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu/emu.log` L187-L194 报告：
  - `t0 right=0x0000003fffffffc0 wrong=0xffffffff82010000`
  - `mode right=0x3 wrong=0x1`
  - `mstatus right=0x8000040a00006800 wrong=0x8000000a00006080`
  - `mepc right=0x0000004000000000 wrong=0x00000000800001cc`
  - `mtval right=0x0000004000000000 wrong=0x0000000000000000`
  - `mcause right=0x000000000000000c wrong=0x0000000000000000`
  - `Core 0: ABORT at pc = 0x80000ff4`，`instrCnt = 6836, cycleCnt = 23464`。
- 运行 2（自检）：`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck/`，`outcome=bad_trap`，`exit_code=1`，`instrCnt=13073`，`cycleCnt=44838`，耗时 949.931s；`emu.log` L10-L13 输出 `[test] back in M, ecall mcause = 9`、`[test] trap = 0, mcause = 0, mtval = 0x0, mepc = 0x0, alias flag = 0xfa`、`BUG REPRODUCED: fetch crossed canonical boundary without`、`fault and executed aliased code at PA 0x81200000`；L29835-L29836 记录 `HIT BAD TRAP at pc = 0x800004e4`、`instrCnt = 13073, cycleCnt = 44838`。自检断言 `BUG REPRODUCED`、`alias flag = 0xfa`、`outcome=bad_trap` 全部匹配（`matches_expected=true`）。

## 与原始日志的失败签名对比

- 原始 `case/original_logs/diff.log` L5/L63/L89/L145-L152：提交 `commit pc 0000004000000000 inst 820102b7 (lui t0,0x82010)` 后，REF 侧 `mcause=0xc mepc=0x4000000000 mtval=0x4000000000`，XiangShan 侧 `mcause=0 mepc=0x80000188...`（原文 `0x800001cc`）、`mtval=0`，在 mismatch pc `0x800003da` ABORT，`instrCnt=6836, cycleCnt=25724`。
- 本次 difftest 在 `emu.log` L63 得到相同的最后 commit `commit pc 0000004000000000 inst 820102b7`，L187-L194 的寄存器/CSR 差异与原始记录逐项一致（仅 difftest 报告 mismatch 的 PC 为 `0x80000ff4`、周期数 `23464`，属于 commit 比对时刻的差异；架构状态与错误根因完全相同，`instrCnt` 同为 6836）。
- 原始 `case/original_logs/kmhv2.log` L5/L9-L15：相同 commit 和程序，自检 `trap = 0, mcause = 0, mtval = 0x0, alias flag = 0xfa`、`BUG REPRODUCED`、`HIT BAD TRAP at pc = 0x800004e4`、`instrCnt=13073`；本次自检完全复现（`cycleCnt=44838` vs 原始 `48689`，同属相同指令数与终止点）。
- 原始 `case/original_logs/nemu.log` L4-L5：参考模型 `trap = 1, mcause = 12, mtval = 0x4000000000, mepc = 0x4000000000, alias flag = 0x0`、`CORRECT: fall-through to non-canonical VA raised IPF`；这也正是本次 difftest right 侧的值。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：Sv39 下顺序取指从 `0x3FFFFFFFFFFF` 落入 `0x4000000000` 必须触发 instruction page fault，`mcause=12`、`mepc=mtval=0x4000000000`，别名代码不执行（`alias flag=0x0`）。
- 实际观察：RTL 在 `0x4000000000` 执行了别名指令 `0x820102b7`（PA `0x81200000` 的 `lui t0,0x82010`），`mcause=0`、`mepc=0x800001cc`、`mtval=0`、`mode=1`（S-mode），未产生任何 page fault；无 diff 自检同样读到 `trap=0, alias flag=0xfa` 并打印 `BUG REPRODUCED`。
- 理由：RISC-V 特权架构 v20260120 §12.4.1 明确规定 Sv39 取指地址 `bit[63:39]` 必须全部等于 `bit[38]`，否则必须发生 page-fault 异常；`0x4000000000` 的 `bit[38]=1`、`bit[63:39]=0`，是非 canonical 地址。同一程序在 NEMU 参考模型下触发 `mcause=12`，排除了程序自身问题。issue labels 包含 `type: bug/confirmed`、`module: frontend`，状态 `closed`；上游提交 `104ef2eb1952d7ae7cfa1d79a12748c84024d6f4` 的提交信息明确写有 `Fixes #6264`，配套提交 `6a5925fb3d9938f093765867f05f8c3da8ce64a6` 修复 TLB 的指令预检查。
- 替代解释：不是“参考模型行为分歧”或“程序错误”：NEMU 与规范一致，RTL 违背规范；`mtval` 非零虽属平台选择，但 issue 本平台采用信息性 `mtval`，且核心错误是根本没有触发 page fault（`mcause` 与 `mepc` 均未更新）。

## RTL 分析与最小复现

- 触发路径（见 `case/programs/src/original/main.c`）：程序在 M-mode 建立 Sv39 页表（`root[2]` 1G 恒等映射；`root[255]` 映射 `0x3FFFFFF000..0x3FFFFFFFFF` 到 PA `0x811FF000..0x811FFFFF`；`root[256]` 指向 L1TAB2，`L1TAB2[0]` 将非 canonical 地址 `0x4000000000` 别名映射到 PA `0x81200000`），把边界页 `0x811FFFC0..0x811FFFFF` 填成 NOP sled，并在 PA `0x81200000` 写入别名 stub（`lui t0,0x82010; slli; srli; addi t1,0,0xfa; sw; ecall`）。随后设置 `satp` 启用 Sv39，`mret` 进入 S-mode 并从 `0x3FFFFFFFC0` 执行 NOP sled，顺序落入 `0x4000000000`。
- RTL 7be121c71f 根因：
  - `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:174-181` 发起 ITLB 请求时仅传递 `vaddr`/`debug.pc`，未驱动 `fullva`/`checkfullva`；frontend 只保存 `VAddrBits` 位 PC，超过 canonical 边界的高位在 `0x4000000000` 落入 `0x3FFFFFFFFF` 截断范围内后丢失。
  - `src/main/scala/xiangshan/frontend/IFU.scala:871-881` 的 MMIO 取指重查路径显式设置 `io.iTLBInter.req.bits.fullva := 0.U`、`checkfullva := false.B`。
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:205` 仅在 `req.bits.checkfullva` 为真时计算 `prepf`/`preaf`；且 `TLB.scala:464-478` 在 7be121c71f 将 `excp.pf.instr`、`excp.gpf.instr`、`excp.af.instr` 固定为 `false.B`。
  - `src/main/scala/xiangshan/frontend/NewFtq.scala:559-577` 的 `backendException/backendIPF` 仅覆盖 backend redirect（跳转/分支/CSR 目标）的 ITLB 预检查，sequential fall-through 不经过该路径；`src/main/scala/xiangshan/Bundle.scala:698-700` 的 `checkPageFault` 也只在 redirect 目标路径调用。
- 最小复现结论：issue 附件的原始 BIN 即为最小复现程序，原始 C 源码在 `case/programs/src/original/main.c`；在 DefaultConfig 1-core + NEMU 下，difftest 直接在 `0x4000000000` 提交后报告 page fault 缺失，独立自检给出 `alias flag=0xfa` 与 `BUG REPRODUCED`。
- 上游修复：`104ef2eb19`（`fix(Frontend): use (VAddrBits + 1) width pc for ITLB canonical check`，`Fixes #6264`）为 PC 增加 1 位并把 fullva/checkfullva 传递到 ITLB，`6a5925fb3d`（`fix(TLB): do pre{pf/gpf/af} check for instr`）把 `pf.instr/gpf.instr/af.instr` 接入 `RegNext(prepf/pregpf/preaf) && isInst`。

## RISC-V 规范依据

- 已进行规范分析，结论 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §12.4.1（手册第 136 页 / PDF 第 143 页）：Sv39 取指地址 `bit[63:39]` 必须全部等于 `bit[38]`，否则必须发生 page-fault 异常。
- Volume II §3.1.15 Table 16（手册第 50 页 / PDF 第 57 页）：exception code 12 = Instruction page fault。
- Volume II §3.1.14（手册第 49 页 / PDF 第 56 页）：trap 进入 M-mode 时 `mepc` 写入异常指令虚拟地址。
- Volume II §3.1.16（手册第 52 页 / PDF 第 59 页）：instruction fetch page fault 若写入非零 `mtval`，应为 faulting virtual address；该信息性写入属于平台选择，本平台 NEMU 期望 `0x4000000000`。

## 波形分析

- 使用 wavekit 0.8.3 对两次重跑的完整波形进行分析：`run/wave_full/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu.vcd`（4,885,858,299 bytes）与 `run/wave_full/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck.vcd`（9,305,089,180 bytes）。生成 `run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu_window.vcd`（cycles `23359..23518`）、`run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck_window.vcd`（cycles `23359..23922`）、对应 `run/wave/text/*_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`，人工复核修正自动脚本误报）。R1.C1/C2/C4/C6 pass，R1.C3/C5/C7 unknown；R2.C1/C2/C4/C7 pass，R2.C3/C5/C6 unknown，无矛盾项。
- 人工复核关键证据：两次 run 均在 cycle `23509..23522` 的 ROB commit 槽位观察到目标 PC `0x4000000000`；此前 cycle `23241` 已进入 S-mode（`privilegeMode=1`、`mstatus=0x8000000a00006080`、`satp=0x8000000000082000`），目标取指窗口内 `mcause=0`、`mtval=0`，未触发 instruction page fault。自检 run 的 UART 明确输出 `alias flag=0xfa` 与 `BUG REPRODUCED`；后续 cycle `23547` 的 `mcause=0x9` 来自别名 stub 执行后程序主动 `ecall` 返回 M-mode，不是目标取指异常，自动脚本最初将其判为 R2.C5/R2.C6 矛盾属于误报，已人工复核改为 unknown。
- 完整波形在分析/报告完成后已自动清理，并在 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中保留路径、字节数、SHA256、complete 与 `purged`/`purged_at`/`purge_reason` 元数据；`run/wave_full/` 不进入交付包，deliver 仅包含派生窗口与文本事件摘录。

## 程序重建验证

- 原始附件 `case/attachments/issue-6264/xs-fetch-fallthrough-noncanonical.zip`（SHA256 `1dc071c3681fae28f9f7dde7767f2b440dfdd1b0a5b730d8a487ea2e0e296a84`）包含 raw RV64 image、`diff.log`、`kmhv2.log`、`nemu.log`、`source/main.c` 与 `source/Makefile`；原始日志已保留在 `case/original_logs/`，原始源码已保留在 `case/programs/src/original/`。
- 从实际 BIN 使用 `riscv64-linux-gnu-objdump -D -b binary -m riscv:rv64 --adjust-vma=0x80000000` 生成 `case/programs/disasm/bug-canonical-fetch-fallthrough-riscv64-xs.disasm`（SHA256 `33eee6188d6e8f0ad2460018dc904bc76456c296a2dcf1e9de5f45e12e9bf9b5`）。
- 由实际二进制反汇编编码重建 `case/programs/src/bug-canonical-fetch-fallthrough-riscv64-xs.s`（以 `.half`/`.word`/`.zero` 精确保留指令位宽和零填充），配合 `link.ld` 与 `build.sh` 回编译；重建 BIN 与原 BIN 逐字节一致（`cmp -s` 通过，SHA256 均为 `2abd2acf7eec70c761bc1e6299495126b6814813146ba3879c07b9cf4b8afa27`）。原附件无 ELF；现有 `case/programs/elf/bug-canonical-fetch-fallthrough-riscv64-xs.elf` 由重建 `.s` 与 `build.sh` 确定性生成（SHA256 `651a2609dccc2333dbf40d45c7baa920eae4a2b44cad90624b84dc14f2a2358b`，隔离重建 ELF 与保留 ELF `cmp -s` 一致），不声称与原缺失 ELF 一致。

## 结论

在 RTL commit `7be121c71ff0534982ee0521e0b7fe8f2605a67c`、DefaultConfig 1-core EMU 和 NEMU ready-to-run 下，issue #6264 的顺序取指跨 Sv39 canonical 边界不触发 IPF、执行 root[256] 别名代码并写入 `flag=0xfa` 的现象在 difftest 与独立自检两条路径上均复现；RISC-V 规范 §12.4.1 明确要求 page fault，上游提交 `104ef2eb19` 也明确标记 `Fixes #6264`。因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
