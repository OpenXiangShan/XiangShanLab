# #7030 带程序复现 · reproduced

核心bug:PtwCache 在 l0 与 sp 同时命中时混合 l0 的 ppn/perm 与 sp 的 n，经 L2TLB 下传 L1 TLB 后把普通 4 KiB 页解释成 64 KiB NAPOT 映射并输出错误物理地址（page 0/3 得到 0x80310000/0x80313000 而非 P/Q 合法翻译），默认配置下触发 `normal page and super page both hit` 断言。

原始 difftest 判定：`reproduced`（`selfcheck_assertion`；issue Environment 指定 `--no-diff`，以断言/退出 trap PC 自检）

RTL 提交 `9c53db086a3b5bfe7a95a57e18de0e9662d64a38` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1`（SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`）
参考模型：selfcheck（`--no-diff`，无外部 Spike/NEMU 参考库）

候选程序 3 个 · 实际运行 3 次
- `repro_st.bin` 反汇编：`case/programs/disasm/repro_st.disasm`
- `repro_ld.bin` 反汇编：`case/programs/disasm/repro_ld.disasm`
- `control.bin` 反汇编：`case/programs/disasm/control.disasm`

## 运行结果

- `repro_st.bin`（raw，attachment）× selfcheck → `assertion`（退出码 1）
  - `run/runs/repro_st.bin-selfcheck/emu.log` L8/L14：`Assertion failed at .../build/rtl/PtwCache.sv:6405.`；`[ERROR][time=6520] SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner.ptw.ptw.cache: normal page and super page both hit`
  - L10-11：`Core 0: ABORT at pc = 0x80000030`，`instrCnt = 6,351`，`cycleCnt = 6,516`；触发指令为 `0x8000029c` 的 `sd t0,0(s1)`（page-0 store）
- `repro_ld.bin`（raw，attachment）× selfcheck → `assertion`（退出码 1）
  - 同一断言/错误签名，ERROR time=6501；`ABORT at pc = 0x80000038`，`instrCnt = 6,349`，`cycleCnt = 6,497`；触发指令为 `0x80000264` 的 `ld a1,0(s1)`（page-0 load）
- `control.bin`（raw，attachment）× selfcheck → `bad_trap`（退出码 1）
  - 无 PtwCache 断言；`HIT BAD TRAP at pc = 0x80000394`，`instrCnt = 6,419`，`cycleCnt = 6,660`；符合 issue 对照签名（无 page-8 load 时不建立 sp NAPOT 项）

三次运行的 ERROR time、cycleCnt、trap PC 与 issue 默认 emu 签名表逐项一致；all runs 使用 trace-enabled EMU 并采集完整波形于 `run/wave_full/`。

## RTL 分析与最小复现

- 触发条件：Sv39 页表中 64 KiB 区域 page 0 为普通 4 KiB leaf（PPN=0x80315/PA P=0x80315000），pages 1-15 为 NAPOT leaf（N=1、PPN=0x80308/Q=0x80300000）。程序先 load page 0 把普通 leaf 放入 l0，再 load page 8 把匹配整个区域的 NAPOT leaf 放入 sp；随后访问 page 0 且未命中 store DTLB 时，PtwCache 同时命中 l0 与 sp。
- RTL 缺陷：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:808-835` 中响应 `ppn`/`ppn_low`/`perm` 按 `resp_res.l0.hit` 选择，`entry(i).n` 按 `resp_res.sp.hit` 选择，l0 与 sp 同时命中时产生混合字段响应；同处 `XSError(stageResp.valid && resp_res.l0.hit && resp_res.sp.hit, "normal page and super page both hit")` 在默认配置下断言停止仿真。
- 架构传播：`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:714-715,830-832` 在 bitmap checking 关闭时把请求 lane 的 `ppn` 与 `n` 下传；`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:227,371-373,397-399` 把带 `n=1` 的项当作 64 KiB NAPOT，tag 忽略 VPN[3:0] 并用 PPN 高位拼接 VPN[3:0]，使 page 0 得到 PPN 0x80310（PA 0x80310000）、page 3 得到 PPN 0x80313（PA 0x80313000）。
- 源程序：附件 `ptwcache-double-hit.zip` 提供共享 `repro.S`、三个 raw BIN、`build.sh`、`README.md`、`SHA256SUMS`，未提供 ELF。包内 `case/programs/src/repro_st.s` 为原 `repro.S` 原样复制；`repro_ld.s` 与 `control.s` 分别在文件头追加 `#define VAR_LD 1` 和 `#define CTL_NOSP 1`，正文一致。
- 编译/重建：`case/programs/src/build.sh <output-dir>`（clang-19 + riscv64-linux-gnu-ld + llvm-objcopy-19，`-march=rv64gc -mabi=lp64d`）；三个重建 BIN 均与附件原始 BIN 逐字节一致（SHA256 `e9a0ba8f...` / `f679be51...` / `1315a00f...`），ELF/disasm 标记为 `elf_kind=reconstructed`，因为附件未提供原始 ELF。
- 反汇编结果：`repro_st` 的 `0x8000029c` = `sd t0,0(s1)`；`repro_ld` 的 `0x80000264` = `ld a1,0(s1)`；`control` 的 `0x80000394` = `.insn 4, 0x0005006b`（退出 code 1 的 trap）。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit/config/1-core 的 RTL EMU 上 `repro_st` 与 `repro_ld` 均在 PtwCache l0+sp 双命中路径触发 `normal page and super page both hit` 断言，完整波形在 `repro_st` cycle 6569、`repro_ld` cycle 6550 直接观察到 `resp_res_l0_hit=1 && resp_res_sp_hit=1`，响应 lane0 同时具有来自 sp 的 `n=1` 与来自 l0 的 `ppn=0x10062/ppn_low=5`（PPN=0x80315）；对照 `control` 全窗口无同时命中且无断言）
- Issue 期望：page 0 应使用普通 leaf 的 P=0x80315000 或 NAPOT 的 Q=0x80300000（不一致重叠 PTE 时规范允许不可预测地二选一），page 3 应为 Q+0x3000=0x80303000；PtwCache 不应混合 l0 与 sp 字段，默认 emu 不应触发内部断言；`control` 无断言并以 code 1 退出。
- 实际观察：默认 emu 上 `repro_st`/`repro_ld` 在 ERROR time=6520/6501 触发 `normal page and super page both hit` 断言并 ABORT（cycleCnt 6516/6497）；`control` 无断言并 `HIT BAD TRAP at pc = 0x80000394`；`control` 日志/波形均与 issue 对照列一致。波形确认响应混合字段：`repro_st` cycle 6569、`repro_ld` cycle 6550 同时 l0+sp 命中，`resp_res_sp_n=1`、`resp_res_sp_ppn=0x80308` 与 lane0 `ppn=0x10062/ppn_low=5/perm_w=1` 混合成 PPN 0x80315。
- 理由：三条程序的行为与 issue 签名表逐项一致，且 RTL 的混合字段机制在完整波形中被直接捕获；`control` 去掉 page-8 load 后不再产生 sp 项，双命中消失且无断言，形成必要条件对照。issue 描述的 STOP_COND=0 结果（0x80310000/0x80313000）与本包波形中的混合响应及 RTL 推导一致，但该变体未在本包重建。
- 替代解释：已排除外部参考模型影响（`--no-diff` 自检）；`control` 在相同 emu 下正常以 trap PC 0x80000394 退出，排除了启动/页表配置失败；`repro_st`/`repro_ld` 分别通过 store/load 访问 page 0 触发同一断言，且波形双命中周期与断言时间窗对应。
- 证据：`run/runs/repro_st.bin-selfcheck/emu.log`、`run/runs/repro_ld.bin-selfcheck/emu.log`、`run/runs/control.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`case/attachments/issue-7030/description.md`、`case/programs/disasm/*.disasm`。

## RISC-V 规范分析

判定 `violation`（置信度 `high`），依据 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120` §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`（印刷页 139–140 / PDF 页 146–147，经 `/xs-riscv-manual` 核验为最新正式版）：

- F1：有效 N=1 PTE 的隐式读取/翻译缓存项必须把 `pte.ppn[i][napot_bits-1:0]` 替换为 `vpn[i][napot_bits-1:0]`；实际响应混合 l0 PPN 与 sp `n=1`，产生不对应任何单一 PTE 的映射，`violation`。
- F2：即使认为页表存在不一致重叠 PTE，规范也只允许在现有翻译 P/Q 中不可预测地任选其一；实际 page 0/3 得到 0x80310000/0x80313000 的第三种/第四种地址，`violation`。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`；STOP_COND=0 未重建作为未验证项明确记录。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（三个 run 各约 1.46–1.51 GB，均 `complete=true`），使用 wavekit 解析并按 `TOP.clock` 上升沿采样，完成关键窗口与人工 PtwCache 深度追踪后清理；原始路径、字节数和 SHA256 保留在元数据中，不进入 deliver。交付关键窗口在 `run/wave/`，清单见 `run/wave/wave_manifest.json`，分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`；`bug_consistency.verdict = consistent`（置信度 `high`）。

关键波形证据：`repro_st` cycle 6566 请求 VPN `0x80600`，cycle 6569 响应同时 `resp_res_l0_hit=1`/`resp_res_sp_hit=1`、`resp_res_sp_n=1`，lane0 `n=1`、`ppn=0x10062`、`ppn_low=5`（PPN=0x80315）；`repro_ld` cycle 6550 出现同一双命中与混合字段；`control` 在 cycles>=6000 全窗口无同时 l0+sp 命中。

## 结论

`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。issue #7030 在精确匹配的 RTL EMU 上复现，默认 emu 的断言/ERROR/ABORT 签名与 issue 一致，完整波形直接证明 PtwCache l0+sp 双命中时混用 ppn/perm 与 n 的缺陷；规范判定为 `violation`，波形一致性为 `consistent`。未重建 STOP_COND=0 变体及未在默认 emu 中直接观察写/读 PA 属于已知限制，不改变默认 emu 的运行时 RTL 缺陷结论。

产物目录 `deliver/issue-7030` · [result.json](../run/result.json)
