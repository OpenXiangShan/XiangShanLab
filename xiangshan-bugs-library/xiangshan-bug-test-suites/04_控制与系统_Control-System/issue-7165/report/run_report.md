# #7165 带程序复现 · reproduced

核心bug:TrapEntryMEvent/TrapEntryHSEvent 在 satpFlushFirstFetchFault 为真时无条件把 trapPcGPA 送入 CSREvent.genTrapVA 按虚拟地址格式化；vsatp 仍为 Sv39 时对合法 41 位 Sv39x4 GPA 执行 SignExt(addr.take(40))，使 bit39=1 的 GPA 高位符号扩展后右移 2 位写入 mtval2/htval（实测 0x3fffffe000000400，应为 0 或 0x0000002000000400），破坏 guest-page fault 的架构 CSR 值。

原始 difftest 判定：`reproduced`（`hgpf_v4_m` 与 `hgpf_v4_hs` 在 instruction guest-page fault 处因 `mtval2`/`htval` 不一致 ABORT，DUT 错误值 `0x3fffffe000000400` 与 issue 报告值 `0x3FFF_FFE0_0000_0400` 完全一致）

RTL 提交 `120f25407b34454154b8ef8a5605784ceac908b0` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-120f25407b34454154b8ef8a5605784ceac908b0-DefaultConfig-c1-tvcd-th16-db1-ci0-d1`
参考模型：nemu（`artifacts/references/ready-nemu.so`，NEMU commit `513786c4c597dd628c6126144937372d6f7fc92e`，ready-to-run submodule provenance `4cf9983569432035d41956c65e6a58724b5954be`；`commit_verified=false`、`provenance_verified=true`）

候选程序 4 个 · 实际运行 4 次
- `hgpf_v4_m` 反汇编：`case/programs/disasm/hgpf_v4_m.disasm`
- `hgpf_v4_hs` 反汇编：`case/programs/disasm/hgpf_v4_hs.disasm`
- `hgpf_v5_m` 反汇编：`case/programs/disasm/hgpf_v5_m.disasm`
- `hgpf_v5_hs` 反汇编：`case/programs/disasm/hgpf_v5_hs.disasm`

## 运行结果

- `hgpf_v4_m`（raw，gist `hgpf.S -DVAR=4`）× nemu → `diff_mismatch`（退出码 1）
  - `mtval2 different at pc = 0xfffe1d5b5d953e43`：`right = 0x0000002000000004`，`wrong = 0x3fffffe000000400`
  - `mtinst different at pc = 0xfffe1d5b5d953e43`：`right = 0x0000000000003000`，`wrong = 0x0000000000000000`
  - `ABORT`，`instrCnt = 50`，`cycleCnt = 8971`；日志 `run/runs/hgpf_v4_m.bin-nemu/emu.log`
  - NEMU 快照 `mcause=0x14`、`mepc=0x80031000`、`mtval=0x80031000`、`mtval2=0x0000002000000004`、`mtinst=0x0000000000003000`（`emu.log:83-91`）
- `hgpf_v4_hs`（raw，gist `hgpf.S -DVAR=4 -DDELEG`）× nemu → `diff_mismatch`（退出码 1）
  - `htval different at pc = 0xfffffda3fd54bb63`：`right = 0x0000002000000004`，`wrong = 0x3fffffe000000400`
  - `htinst different at pc = 0xfffffda3fd54bb63`：`right = 0x0000000000003000`，`wrong = 0x0000000000000000`
  - `ABORT`，`instrCnt = 55`，`cycleCnt = 9012`；日志 `run/runs/hgpf_v4_hs.bin-nemu/emu.log`
  - NEMU 快照 `scause=0x14`、`sepc=0x80031000`、`stval=0x80031000`、`htval=0x0000002000000004`、`htinst=0x0000000000003000`（`emu.log:83-91`）
- `hgpf_v5_m`（raw，gist `hgpf.S -DVAR=5` 对照）× nemu → `limit`（退出码 0）
  - 无 difftest 差异；`EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000004`，`instrCnt = 500`、`cycleCnt = 9475`；日志 `run/runs/hgpf_v5_m.bin-nemu/emu.log`
  - 波形 `R3.W2` cycle 9021 显示在目标 PC `0x80031000` 触发 cause 20 并写入 `mtval2=0x0000002000000400`，随后进入 trap 处理循环直至指令限制
- `hgpf_v5_hs`（raw，gist `hgpf.S -DVAR=5 -DDELEG` 对照）× nemu → `limit`（退出码 0）
  - 无 difftest 差异；`EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000004`，`instrCnt = 500`、`cycleCnt = 9475`；日志 `run/runs/hgpf_v5_hs.bin-nemu/emu.log`
  - 波形 `R4.W2` cycle 9062 显示 `htval=0x0000002000000400`

故障 GPA 与参考值说明：

- 对 `hgpf_v4_m`/`hgpf_v4_hs`，DUT 的 `mtval2`/`htval = 0x3fffffe000000400` 等于 `SignExt(0x0000008000001000, 64) >> 2`：DUT 在 `csrw satp` 后首次取指使用旧 VS 映射 `VA 0x80031000 → GPA 0x0000008000001000`，在 G-stage 转换失败；该 GPA 的 bit39=1，被 `genTrapVA` 的 `isSv39` 分支符号扩展为 `0xffffff8000001000`。这正是 issue 报告的错误值 `0x3FFF_FFE0_0000_0400`；按其实际故障 GPA，规范允许值为 `0` 或 `0x0000002000000400`（issue 表期望值）。
- NEMU 的 `right = 0x0000002000000004` 等于 `0x0000008000000010 >> 2`：NEMU 选择新 `vsatp` 根页表项的隐含访问（GPA `0x0000008000000010`）并在 G-stage 失败。程序在 `csrw satp` 后没有 `sfence.vma`，按规范 §12.1.11/§12.2.1 硬件可使用任意自上次 `SFENCE.VMA` 以来有效的转换，因此 DUT 旧映射与新根页表项两个故障点均合法；difftest 的 right 值与 issue 表 expected 数值不同不代表 NEMU 或 issue 算错。
- `mtinst`/`htinst` 差异同源：NEMU 故障属于隐含 VS-stage 根页表项访问，`mtval2`/`htval` 非零时按 §15.6.3 与 Table 56 必须写 `0x3000`；DUT 故障是旧 VS 映射最终 GPA `0x0000008000001000` 的 G-stage 转换失败，不满足 §15.6.3 条件 (a)，写 0 合法。核心 RTL 违规是 DUT 的 `mtval2`/`htval` 带符号扩展高位。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（程序在匹配 RTL commit/config/cores 的 RTL EMU 上实际执行并触发 instruction guest-page fault，DUT 写出与 issue 报告值一致的非法 `mtval2`/`htval=0x3fffffe000000400`；同一 EMU 在无 `csrw satp` 的 VAR=5 对照路径写出正确 `0x0000002000000400`）
- Issue 期望：RISC-V Privileged Architecture（Hypervisor 扩展）要求 guest-page fault 的 `mtval2`/`htval` 为 0 或故障 GPA 右移 2 位且高位清零；issue 表中 DUT 旧映射故障 GPA `0x0000008000001000` 对应 `0x0000_0020_0000_0400`。
- 实际观察：VAR=4 M/HS 两用例 DUT 写入 `mtval2`/`htval=0x3fffffe000000400` 并触发 difftest ABORT；VAR=5 对照无差异且写入正确的 `0x0000002000000400`。完整过程见 `report/spec_analysis_report.md` 与 `report/wave_analysis_report.md`。
- 理由：`satpFlushFirstFetchFault` 路径无条件调用 `genTrapVA`，在 `vsatp.MODE === Sv39` 时对 41 位 GPA 做 40 位截取加符号扩展（`CSREvent.scala:102`），右移 2 位后高 24 位为符号扩展 1，违反 §15.4.4/§15.2.8/§15.5.2；数值与 issue 报告逐位一致。
- 替代解释：difftest right 值来自另一合法故障点 GPA，并非程序或参考模型配置错误；VAR=5 对照在同一 EMU/参考库下通过且写入正确值，排除了环境/配置错误。
  - 证据：`run/runs/hgpf_v4_m.bin-nemu/emu.log:83-91,184-186`、`run/runs/hgpf_v4_hs.bin-nemu/emu.log:83-91,184-186`、`run/runs/hgpf_v5_m.bin-nemu/emu.log:35037`、`report/wave_analysis.json:R1.W2,R2.W2,R3.W2,R4.W2`、`report/spec_analysis.json:F1-F5`

## RTL 分析与最小复现

- RTL 提交 `120f25407b34454154b8ef8a5605784ceac908b0`（`kunminghu-v3`；issue 同时列出的 `97cca814` 三个相关 RTL 文件与其 byte-identical，但精确匹配 `120f25407b` 的 verified EMU 用于全部实际运行）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala`
    - L50 `trapPCGPA = in.trapPcGPA`
    - L52-L58 `trapPCGPAFromSatpFlush = genTrapVA(iMode, oldSatp, oldVsatp, hgatp, in.trapPcGPA)`
    - L102-L114 `tval2` 与 `tval2FromSatpFlush`
    - L143-L145 `out.mtval2.bits.ALL := Mux(isDTExcp, precause, Mux(satpFlushFirstFetchFault, tval2FromSatpFlush >> 2, tval2 >> 2))`
    - L146 `mtinst` 仅在 `isFetchGuestExcp && in.trapIsForVSnonLeafPTE || isLSGuestExcp && in.memExceptionIsForVSnonLeafPTE` 时写 `0x3000`
  - `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala`
    - L52-L60 `trapPCGPAFromSatpFlush = genTrapVA(...)`
    - L104-L116 `tval2` 与 `tval2FromSatpFlush`
    - L148 `out.htval.bits.ALL := Mux(satpFlushFirstFetchFault, tval2FromSatpFlush >> 2, tval2 >> 2)`
    - L149 `htinst` 与 M 态同条件写 `0x3000`
  - `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala`
    - L76-L116 `genTrapVA`
    - L89-L91 `isSv39` 选中条件：`transMode.isVirtual && vsatp.MODE === SatpMode.Sv39`
    - L102 `sv39Addr = SignExt(addr.take(40), XLEN)`；L103 `sv39x4Addr = ZeroExt(addr.take(40 + 2), XLEN)`；L109-L110 选择 `isSv39 -> sv39Addr`。当 `vsatp` 仍为 Sv39、`hgatp` 为 Sv39x4（41 位 GPA）时，`in.trapPcGPA` 被当作 40 位有符号数扩展，bit39=1 的合法 GPA 高位全变 1。
- 触发条件（合取）：
  1. 处于虚拟化模式且 VS-stage 仍启用（`vsatp.MODE = Sv39`），G-stage 为 `Sv39x4`，导致 `trapPcGPA` 是 41 位 GPA 而 `genTrapVA` 选中 `isSv39` 而非 `isSv39x4`；
  2. 程序执行 `csrw satp`（写 `vsatp`）后，下一条取指发生 instruction guest-page fault 且 `satpFlushFirstFetchFault=true`；
  3. 故障 GPA 的 bit39=1（本程序旧 VS 映射给出 GPA `0x0000008000001000`）。
- 生成源与构建：从 issue 链接 gist 恢复 `case/attachments/issue-7165/gist/hgpf.S` 与 `link.ld`，保存为可回编译源码 `case/programs/src/hgpf_v4_m.s`、`hgpf_v4_hs.s`、`hgpf_v5_m.s`、`hgpf_v5_hs.s`（四份 `.s` 内容相同，注释记录变体；实际变体通过 `-DVAR/-DDELEG` 选择），并附 `case/programs/src/link.ld` 与 `case/programs/src/build.sh`。
  - 统一编译/链接命令模板（`riscv64-unknown-elf-gcc 16.1.0`）：
    `riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax -nostdlib -nostartfiles -static -x assembler-with-cpp <变体宏> -T case/programs/src/link.ld case/programs/src/<stem>.s -o <out>/<stem>.elf`
    `riscv64-unknown-elf-objcopy -O binary <out>/<stem>.elf <out>/<stem>.bin`
    `riscv64-unknown-elf-objdump -d -M no-aliases,numeric <out>/<stem>.elf > <out>/<stem>.disasm`
    也可直接执行 `bash case/programs/src/build.sh <output-dir>` 重建全部四个变体。
  - 各变体宏与四件套/重建一致性：
    - `hgpf_v4_m`：`-DVAR=4`；`case/programs/bin/hgpf_v4_m.bin`、`case/programs/elf/hgpf_v4_m.elf`、`case/programs/disasm/hgpf_v4_m.disasm`、`case/programs/src/hgpf_v4_m.s`；重建 BIN SHA256 `cad3ae3d60646e56e9c64b577a735c9e90d488d169f6609f45ca84722f453dac` 与保留 BIN 逐字节一致（`cmp -s` 通过）；重建 ELF 与保留 ELF 仅差 6 字节 GCC 临时 STT_FILE 符号名（offset 205372-205377），ELF 哈希不跨临时文件名确定，保留原始 ELF 与哈希。
    - `hgpf_v4_hs`：`-DVAR=4 -DDELEG`；`case/programs/{bin/hgpf_v4_hs.bin,elf/hgpf_v4_hs.elf,disasm/hgpf_v4_hs.disasm,src/hgpf_v4_hs.s}`；重建 BIN SHA256 `b53509bba945556ab2262a2fd271942fad5773ba46b4bad04621b81d20b688f1` 逐字节一致；ELF 同样仅差 6 字节 STT_FILE。
    - `hgpf_v5_m`：`-DVAR=5`；`case/programs/{bin/hgpf_v5_m.bin,elf/hgpf_v5_m.elf,disasm/hgpf_v5_m.disasm,src/hgpf_v5_m.s}`；重建 BIN 逐字节一致（详见 `case/programs/programs.json`）。
    - `hgpf_v5_hs`：`-DVAR=5 -DDELEG`；`case/programs/{bin/hgpf_v5_hs.bin,elf/hgpf_v5_hs.elf,disasm/hgpf_v5_hs.disasm,src/hgpf_v5_hs.s}`；重建 BIN 逐字节一致（详见 `case/programs/programs.json`）。
- 验证结果：`hgpf_v4_m`/`hgpf_v4_hs` 在 `PC 0x80031000`（`q1: addi x9,x9,1`）触发 instruction guest-page fault（cause 20），DUT 写入错误的 `mtval2`/`htval=0x3fffffe000000400` 并与 NEMU 在 `mtval2`/`htval`（及不同合法故障点带来的 `mtinst`/`htinst`）处 ABORT；`hgpf_v5_m`/`hgpf_v5_hs` 对照不写 `satp`，无 difftest 差异，波形确认 `0x80031000` 处 cause 20 写入正确值 `0x0000002000000400`。波形一致性判定 `consistent`（置信度 `high`）。

## 结论

`reproduced`：issue #7165 描述的真实运行时 RTL 缺陷已在 `120f25407b` / `DefaultConfig` / 1-core trace-enabled EMU 上通过执行 `hgpf.S` VAR=4 M/HS 程序复现，DUT `mtval2`/`htval=0x3fffffe000000400` 与 issue 报告值一致；`is_rtl_bug=true`，`deliver=true`。规范分析判定 `violation`（`report/spec_analysis_report.md`）。

产物目录 `deliver/issue-7165`（workplace：`2026_issue_kmhv2/workplace/issue-7165`） · [result.json](../run/result.json)

未确认/限制：VAR=5 对照运行在 500 指令限制处结束（无差异，属预期程序 trap handler 循环）；difftest 的 NEMU right 值与 issue 表 expected 数值差异源于无 `sfence.vma` 时合法故障点不同；未构建应用 `fix.diff` 的修复版 EMU，未重跑 standalone `tb_trap_gpa.sv`；参考模型 `commit_verified=false` 但 ready-to-run submodule provenance 已验证；四个程序均由 issue gist 源码重建，ELF 仅存在 6 字节临时 STT_FILE 符号名非确定性。
