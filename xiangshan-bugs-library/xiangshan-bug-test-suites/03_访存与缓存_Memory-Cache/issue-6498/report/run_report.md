# #6498 带程序复现 · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`：目标 PC `0x800003de` 处 `Mismatch for store commits`）

RTL 提交 `2e148b41d52307bb90d0e7812462dacd90bc8b33` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`
参考模型：NEMU `artifacts/references/ready-nemu.so`（SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`；ready-to-run 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`，`commit_verified=false`）
配置说明：issue 未显式指定 CONFIG/NUM_CORES；按 kmh2 默认配置使用同 commit 的 `DefaultConfig` 1-core verified EMU（构建日志与运行时嵌入 marker 一致）。

候选程序 1 个 · 实际运行 1 次
- `misalign-canon-min-riscv64-xs.bin` 反汇编：`case/programs/disasm/misalign-canon-min-riscv64-xs.disasm`

## 触发条件合取式

(MinimalConfig)
∧ (RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33)
∧ (配置=DefaultConfig)
∧ (核数=1)
∧ (satp.MODE=Sv39)
∧ (VA 0x0000003ffffff000 映射到物理页 P_LOW)
∧ (VA 0xffffffc000000000 映射到物理页 P_HI)
∧ (执行 PC 0x800003de 处的 sd 0x8877665544332211,0(0x0000003ffffffffc))
∧ (store 访问宽度为 8 字节)
∧ (vaddr[2:0]=b100)
∧ (低半有效地址=0x0000003ffffffffc)
∧ (高半有效地址=0x0000004000000000)
∧ (高半地址 bits 63–39 不全等于 bit 38，为非 canonical)
∧ (StoreMisalignBuffer 将 SD 拆分为两笔 4 字节 SW)
∧ (高半地址在 50-bit VAddrBits 中按 req.vaddr+4 计算)
∧ (拆分后的高半以 misalign-buffer 流 s0_use_flow_ma=true 重发至 StoreUnit)
∧ (s0_use_flow_ma 时 checkfullva=false)
∧ (TLB 仅在 checkfullva=true 时计算 prepf)
∧ (高半的 TLB 响应中 pf.st 未置位)
∧ (PTW 以 9-bit VPN 索引将高半翻译到 P_HI 所在物理页)

完整规则：
(MinimalConfig) ∧ (RTL commit=2e148b41d52307bb90d0e7812462dacd90bc8b33) ∧ (配置=DefaultConfig) ∧ (核数=1) ∧ (satp.MODE=Sv39) ∧ (VA 0x0000003ffffff000 映射到物理页 P_LOW) ∧ (VA 0xffffffc000000000 映射到物理页 P_HI) ∧ (执行 PC 0x800003de 处的 sd 0x8877665544332211,0(0x0000003ffffffffc)) ∧ (store 访问宽度为 8 字节) ∧ (vaddr[2:0]=b100) ∧ (低半有效地址=0x0000003ffffffffc) ∧ (高半有效地址=0x0000004000000000) ∧ (高半地址 bits 63–39 不全等于 bit 38，为非 canonical) ∧ (StoreMisalignBuffer 将 SD 拆分为两笔 4 字节 SW) ∧ (高半地址在 50-bit VAddrBits 中按 req.vaddr+4 计算) ∧ (拆分后的高半以 misalign-buffer 流 s0_use_flow_ma=true 重发至 StoreUnit) ∧ (s0_use_flow_ma 时 checkfullva=false) ∧ (TLB 仅在 checkfullva=true 时计算 prepf) ∧ (高半的 TLB 响应中 pf.st 未置位) ∧ (PTW 以 9-bit VPN 索引将高半翻译到 P_HI 所在物理页) ⇒ 触发 Store/AMO page fault（cause=15，stval=0x0000004000000000），该 store 不提交且低半页与 P_HI 别名页均不被写入

## 运行结果

- `misalign-canon-min-riscv64-xs.bin`（raw，constructed minimal reproducer）× `nemu` → `unknown_exit`（退出码 1；原始逐次记录保留，未篡改）
  - L12–L16：`Store Commit Event` / `Mismatch for store commits`
    - `REF commits addr 0x0000000080008ff8, data 0x4433221100000000, mask 0x00f0, pc 0x00000000800003a8`（REF 打印的是上一笔成功匹配的初始化 store，不是目标指令）
    - `DUT commits addr 0x0000000080008ff8, data 0x4433221100000000, mask 0x00f0, pc 0x00000000800003de, robidx 0x1a`
  - L17–L18：`Core 0: ABORT at pc = 0x80001f72`；`Core-0 instrCnt = 7973, cycleCnt = 18872, IPC = 0.422478`
  - `run_emu.py` 的日志解析器未识别 `Store Commit Event` / `Mismatch for store commits` 字符串，因此原始记录保留 `outcome=unknown_exit`；`run/result.json` 的语义判定为 `reproduced`，`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`
- Issue 期望：Sv39 开启时，位于 VA `0x0000003ffffffffc` 的 `sd` 跨入非 canonical 区域；其第二半部有效地址 `0x0000004000000000` 的 bits 63–39 不全等于 bit 38，必须触发 Store/AMO page fault（cause 15），不得提交该 store，也不得写入低半页或映射到上半天空间的别名页。
- 实际观察：匹配 RTL `2e148b41d5` 的 `DefaultConfig` 1-core EMU 执行到 PC `0x800003de`（`sd a5,0(a4)`，`a4=0x0000003ffffffffc`）时，difftest 报告 `Mismatch for store commits`：DUT 提交 `addr=0x0000000080008ff8, data=0x4433221100000000, mask=0x00f0, pc=0x00000000800003de, robidx=0x1a`，而 NEMU 未提交该 store。随后 Core 0 `ABORT at pc = 0x80001f72`。
- 理由：RTL 的 `StoreMisalignBuffer` 将 offset=`b100` 的 SD 拆成两笔 SW：低半 `0x3ffffffffc/mask=0xf000` 和高半 `0x4000000000/mask=0xf`。高半地址由 50-bit `VAddrBits` 中的 `req.vaddr + 4.U` 生成，经过 64-bit `fullva` 时高位补 0，成为非 canonical 的 `0x0000004000000000`；但 misalign-buffer 流进入 `StoreUnit` 时 `checkfullva` 被置 0，`TLB` 因而跳过 `prepf` 计算，`pf.st` 不置位。高半最终按 9-bit VPN 索引翻译为物理地址 `0x80009000`（与 `0xffffffc000000000` 映射的 P_HI 页相同），导致无异常提交和错误别名写入。完整波形与 Chisel 溯源见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 替代解释：已排除程序、参考模型与配置问题。
  - 原始附件 `case/attachments/misalign-canon-poc-results/run_nodiff.log` 中，同一页表布局下 T1 `sd @0x4000000000`（非 canonical 起始）正确触发 `traps=1 cause=15 tval=4000000000`，说明首次发射的 canonical 检查有效；T3 `sd @0x3ffffffffc` 则为 `traps=0 cause=0 tval=0`，且 `P_HI[0..7] = 55 66 77 88 22 22 22 22`，直接显示高半写入别名页。
  - 原始附件 `case/attachments/misalign-canon-poc-results/run_diff_nemu.log` 显示 `NEMU does not commit any store instruction`，与规范期望一致；NEMU 对 T3 触发 page fault 而不提交，DUT 提交该 store，说明是 RTL 行为偏差而非参考模型误报。
  - 证据：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log` L5、L12–L18；`case/attachments/misalign-canon-poc-results/run_nodiff.log`；`case/attachments/misalign-canon-poc-results/run_diff_nemu.log`；`artifacts/emulator/build.log`（`--config DefaultConfig --num-cores 1`、`rc=0`）。

## RTL 分析与最小复现

### RTL 根因与 Chisel 溯源

以下引用均来自 RTL commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`，路径为 XiangShan 仓库相对路径。

1. misalign-buffer 流关闭 canonical 检查：
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:113-117`：`s0_isFirstIssue` 在 `s0_use_flow_ma` 时恒为 `false`。
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:189-197`：`s0_fullva` 对 `s0_use_flow_ma` 分支取 50-bit 的 `s0_vaddr`（零扩展），不保留 64-bit 高符号位。
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:214-229`：`io.tlb.req.bits.checkfullva := s0_use_flow_rs || s0_use_flow_vec`，因此在 `s0_use_flow_ma` 时为 `false`；同时 `frm_mabuf := s0_use_flow_ma`。
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:306`：`s1_fullva := Mux(s1_frm_mabuf, s1_out.vaddr, io.tlb.resp.bits.fullva)`，同样保持 50-bit 零扩展形式。
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:396-398`：`storePageFault` 由 `io.tlb.resp.bits.excp(0).pf.st` 等产生；若 TLB 不置 `pf.st`，该路径不会产生异常。
2. 拆分地址在 50-bit 中产生：
   - `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:349-364`：用 `req.vaddr(12,0)` 与访问宽度检测 `cross4KBPageBoundary`。
   - `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:452-504`：SD 的 `req.vaddr(2,0) == b100` 分支将低半设为 `SW`（`req.vaddr`、`mask=0xf << vaddr(3,0)`），高半设为 `SW`（`req.vaddr + 4.U`）。由于 `req.vaddr` 为 50-bit，`0x3ffffffffc + 4` 变为 `0x4000000000`，高位不保留为 `0xffffffffc000000000`。
   - `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:227-230,329-339`：跨页状态控制 `crossPageWithHit` / `crossPageCanDeq`，`s_block` 收到 `doDeq` 后清空状态；`globalException` 在本路径保持 0。
3. TLB prefault 检查只在 `checkfullva` 为真时执行：
   - `src/main/scala/xiangshan/cache/mmu/TLB.scala:145-150`：`prepf` 初始化为全 0。
   - `src/main/scala/xiangshan/cache/mmu/TLB.scala:200-225`：`pf39 := SignExt(EffectiveVa(i)(38,0), XLEN) =/= EffectiveVa(i)`，仅当 `req(i).valid && req(i).bits.checkfullva` 时计算 `prepf`。
   - `src/main/scala/xiangshan/cache/mmu/TLB.scala:464-478`：`resp(idx).bits.excp(nDups).pf.st := RegNext(prepf) && isSt`；`prepf` 为 0 时不会产生 store page fault，且未置 `miss` 时继续完成普通翻译。

### 最小复现程序

- 源码与构建：
  - `case/programs/src/minimal/main.c`：构造 7 页 Sv39 页表；将 `0x0000003ffffff000` 映射到 `P_LOW`、`0xffffffc000000000` 映射到 `P_HI`，并为代码/RAM 建立 identity gigapage；写入 `P_HI=0x2222222222222222`、`P_LOW+0xff8=0x1111111111111111`；设置 `satp = (8<<60) | (P_ROOT>>12)` 进入 Sv39；执行 `sd 0x8877665544332211, 0(0x0000003ffffffffc)`（PC `0x800003de`）。
  - `case/programs/src/misalign-canon-min-riscv64-xs.s`：从保留 BIN 重建的逐字节可回编译汇编源码。
  - `case/programs/src/link.ld`、`case/programs/src/build.sh`：构建脚本使用 `riscv64-linux-gnu-gcc -march=rv64gcv_zicsr_zifencei -mabi=lp64d` 与 `riscv64-linux-gnu-objcopy -O binary`。
- 重建验证：
  - 构建命令：`case/programs/src/build.sh /tmp/issue6498-build`。
  - `case/programs/bin/misalign-canon-min-riscv64-xs.bin` 大小 41,296 字节，SHA256 `0913bb2aeb4f60355444aa32dca1eccb63337e2638f3d75da76d9bcbb98c33b8`。
  - 重建 BIN 与原 BIN 逐字节一致（`cmp -s` 通过），重建 SHA256 相同。
  - `case/programs/elf/misalign-canon-min-riscv64-xs.elf` 由上述重建 `.s` 经 `build.sh` 确定性生成（SHA256 `fde543a4aff26725fbb6ca2504087fb246cda984725d1cbdeae549f8813e1c0e`，隔离重建 ELF 与保留 ELF `cmp -s` 一致）；附件未提供原始 ELF，不声称与原缺失 ELF 一致。
- 运行命令与结果（见 `run/result.json` 的 `runs[0]`）：
```bash
artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
  -i case/programs/bin/misalign-canon-min-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 -C 100000 \
  --dump-wave-full \
  --wave-path=run/wave_full/misalign-canon-min-riscv64-xs.bin-nemu.vcd
```
  - 运行结果：`outcome=unknown_exit`（原始记录）、`exit_code=1`；日志签名 `Mismatch for store commits`；`ABORT at pc = 0x80001f72`；`instrCnt=7973, cycleCnt=18872`。
- 说明：原始附件 harness（`case/attachments/misalign-canon-poc-results/poc/main.c`、`case/programs/src/original/poc/`）同时包含 T1 的预期 trap，会干扰波形目标 PC 锚定，因此本次构造只执行目标 T3 store 的最小程序；原始 harness 保留但未重新构建或运行。

## 规范与波形分析链接

- RISC-V 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`（结论 `violation`，置信度 `high`；依据 Volume II v20260120 §12.4.1、§12.1.8、§12.1.9）。
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`（`bug_consistency=consistent`，置信度 `high`；工具 `wavekit` 0.8.3，时钟 `TOP.clock`，`posedge` 采样）。
- 原始完整波形仅保留在 workplace 的 `run/wave_full/`；交付关键窗口在 `run/wave/`，清单为 `run/wave/wave_manifest.json`。

## 结论

`reproduced`：在匹配 RTL `2e148b41d52307bb90d0e7812462dacd90bc8b33` 的 `DefaultConfig` 1-core EMU 上，最小程序在目标 store（PC `0x800003de`，VA `0x0000003ffffffffc`）处触发 difftest `Mismatch for store commits`，并在 `0x80001f72` ABORT；完整波形证明高半 `0x0000004000000000` 因 misalign-buffer 流 `checkfullva=0` 未产生 `prepf`/`pf.st`，最终别名翻译为 `0x80009000` 并提交。该行为违反 Sv39 canonical 地址规范，属于真实运行时 RTL bug，`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json)
