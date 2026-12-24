# #7305 带程序复现 · reproduced

核心bug:LoadUnit 在 s1 用 !s1_prf 屏蔽 PBMT=NC，使软件预取绕过 s2_kill 进入 DCache 分配 L1D 缓存行，导致通过可缓存别名读到陈旧数据或对 MMIO 发出 AcquireBlock 触发 PmemRanges 断言。

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`
参考模型：NEMU `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`commit_verified=false`，`provenance_verified=true`，来源为 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`；包内 `artifacts/references/ready-nemu.so`）

候选程序 4 个 · 实际运行 5 次
- `case/programs/bin/prefetch-nc-dram.bin` 反汇编：`case/programs/disasm/prefetch-nc-dram.disasm`
- `case/programs/bin/prefetch-nc-mmio.bin` 反汇编：`case/programs/disasm/prefetch-nc-mmio.disasm`
- `case/programs/bin/control-io-dram.bin` 反汇编：`case/programs/disasm/control-io-dram.disasm`
- `case/programs/bin/control-io-mmio.bin` 反汇编：`case/programs/disasm/control-io-mmio.disasm`

## 运行结果

- `prefetch-nc-dram.bin`（raw BIN，`case/attachments/issue-7305/attachment/prefetch-nc-dram.bin`）× NEMU difftest → `diff_mismatch`（退出码 1）
  - `t1` different at pc=`0x0080000d04`：right=`0xdeadbeefcafebabe`，wrong=`0x1111222233334444`
  - `run/runs/prefetch-nc-dram.bin-nemu/emu.log` L63 记录陈旧加载提交 `pc 0x80000bf8 ... data 1111222233334444`；L187 difftest 报告上述分叉；L188 `ABORT at pc=0x80000d04`；L189 `instrCnt=1,706, cycleCnt=10,121`。
- `prefetch-nc-dram.bin`（raw BIN，`case/attachments/issue-7305/attachment/prefetch-nc-dram.bin`）× `--no-diff` → `bad_trap`（退出码 1）
  - `run/runs/prefetch-nc-dram.bin-nodiff/emu.log` L1–L6：`PRE0=000000000000000d POST0=000000000000000d NC_VAL=deadbeefcafebabe ALIAS_VAL=1111222233334444 ALIAS_LAT=000000000000000d TRAPS=0000000000000000`
  - L4867 `miss_req_prefetch_allocate, 1`；L5336/5406/5476 `s2_prefetch_accept` 0/0/1；L27928 `HIT BAD TRAP at pc=0x80000cac`；L27929 `instrCnt=2,749, cycleCnt=15,286`。
- `prefetch-nc-mmio.bin`（raw BIN，`case/attachments/issue-7305/attachment/prefetch-nc-mmio.bin`）× `--no-diff` → `assertion`（退出码 1）
  - `run/runs/prefetch-nc-mmio.bin-nodiff/emu.log` L1 `BEFORE_PREFETCH`；L8 `Assertion failed at DCache.sv:2031`（issue 表格记为 `DCache.sv:2032`，对应同一 Chisel 断言 `DCacheWrapper.scala:1718`）；L9 `The simulation stopped.`；L10 `ABORT at pc=0x800005c0`；L11 `instrCnt=540, cycleCnt=6,054`；L14/L15 `Assertion failed` / `at DCacheWrapper.scala:1718 assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ || _))`。
- `control-io-dram.bin`（raw BIN，`case/attachments/issue-7305/attachment/control-io-dram.bin`）× NEMU difftest → `good_trap`（退出码 0）
  - `run/runs/control-io-dram.bin-nemu/emu.log` L1–L6：`PRE0=000000000000000d POST0=000000000000000d NC_VAL=deadbeefcafebabe ALIAS_VAL=deadbeefcafebabe ALIAS_LAT=000000000000003f TRAPS=0000000000000000`
  - L4867 `miss_req_prefetch_allocate, 0`；L5336/5406/5476 `s2_prefetch_accept` 均 0；L27930 `HIT GOOD TRAP at pc=0x80000cac`；L27931 `instrCnt=2,765, cycleCnt=15,378`。
- `control-io-mmio.bin`（raw BIN，`case/attachments/issue-7305/attachment/control-io-mmio.bin`）× NEMU difftest → `good_trap`（退出码 0）
  - `run/runs/control-io-mmio.bin-nemu/emu.log` L1 `BEFORE_PREFETCH`；L2 `TRAPS=0000000000000000`；L4863 `miss_req_prefetch_allocate, 0`；L5332/5402/5472 `s2_prefetch_accept` 均 0；L27926 `HIT GOOD TRAP at pc=0x80000dcc`；L27927 `instrCnt=1,370, cycleCnt=7,829`。

## RTL 分析与最小复现

### 根因与触发条件

缺陷位于 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`（RTL commit `f2145ad6dd`）：

- `LoadUnit.scala:941-945`：s1 从 TLB 响应取得 `s1_pbmt`（PBMT=NC 为 1、PBMT=IO 为 2），并得到 `s1_prf`、`s1_sw_prf`。
- `LoadUnit.scala:1037`：`s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf`。对于软件预取（`s1_prf=true`），即使页表项 `PBMT=NC`，该式也会把 `nc` 清零。
- `LoadUnit.scala:1038`：`s1_out.mmio := Pbmt.isIO(s1_pbmt)` 没有 `!s1_prf` 屏蔽，因此 PBMT=IO 的预取仍保留 `mmio=1`。
- `LoadUnit.scala:1197,1237-1242`：s2 中 `s2_pbmt` 保持 NC/IO，但 `s2_actually_uncache` 依赖 `s2_in.nc || s2_in.mmio`。PBMT=NC 预取的 `s2_in.nc=0`、`s2_in.mmio=0`，故 `s2_actually_uncache=0`；`s2_uncache` 又因 `!s2_prf` 为 false。PBMT=IO 预取则因 `s2_in.mmio=1` 得到 `s2_actually_uncache=1`。
- `LoadUnit.scala:1555`：`io.dcache.s2_kill := s2_pmp.ld || s2_pmp.st || s2_actually_uncache || s2_kill`。PBMT=NC 预取未被 kill，请求以 `DCACHE_PREFETCH_SOURCE=3`（`DCacheWrapper.scala:103`）进入 DCache 并分配 L1D 缓存行；PBMT=IO 预取被 kill 且 `io.lsu.s2_mq_nack=1`。
- `DCacheWrapper.scala:1717-1719`：DCacheWrapper 在总线 A 通道 `bus.a.fire` 时断言地址落在 `PmemRanges` 内。PBMT=NC 预取未被 kill 后，对映射到 MMIO 的物理地址发出 TileLink `AcquireBlock`（opcode=6），触发该断言。

触发条件：一条软件预取指令（`prefetch.w`，`.word 0x00356013`）访问 `PTE.PBMT=NC` 页；同一物理页另有一个 `PBMT=PMA` 可缓存别名用于后续 load（DRAM 场景），或该物理页位于 MMIO（MMIO 场景）。PBMT=IO 对照不触发，因为 `s1_out.mmio` 未被 `!s1_prf` 清除。

### 程序与重建验证

issue 附件仅提供 raw BIN、`.S` 源和 `link.ld`，未提供原始 ELF。包内使用 `case/programs/src/build.sh <output-dir>`（`riscv64-unknown-elf-gcc 15.2.0 (xPack) + objcopy`，`-march=rv64gc_zifencei_zicsr -mabi=lp64d`）从 `case/programs/src/*.s` 重建 ELF/BIN；四个程序重建后的 BIN 与原始附件 BIN 逐字节一致（`cmp -s` 为真，SHA256 相同），包内 `.elf/.disasm` 标记为 reconstructed。对应源文件：

- `case/programs/src/prefetch-nc-dram.s` → `case/programs/bin/prefetch-nc-dram.bin`（SHA256 `f3cf791fe3d11d4e3abb8d764d502616efac166e2d9170dc8fba62ae05847ef8`）
- `case/programs/src/prefetch-nc-mmio.s` → `case/programs/bin/prefetch-nc-mmio.bin`（SHA256 `2286b4e8d5295ddee62400b8c016a9c9001898ba4349cd14f5c980245b2bd7d2`）
- `case/programs/src/control-io-dram.s` → `case/programs/bin/control-io-dram.bin`（SHA256 `21bd86d22d8d0fedb4668711d77dc7bc69f8714e7524c3c51b42a6d95c79fa76`）
- `case/programs/src/control-io-mmio.s` → `case/programs/bin/control-io-mmio.bin`（SHA256 见 `case/programs/programs.json`）

### 微架构运行链路（波形证据）

- `prefetch-nc-dram.bin-nodiff`：c6739 s1 `s1_pbmt=1`、`s1_sw_prf=1`；c6740 s2 `s2_in_r_nc=0`、`s2_actually_uncache=0`、`io_dcache_s2_kill=0`、`io_dcache_resp_bits_miss=1`、`s2_paddr=0x80030100`；c6741 missQueue `io_mem_acquire_bits_opcode=6`、`address=0x80030100`，A 通道 `opcode=6`、`user_reqSource=6`；c6792 `mainPipe.io_prefetch_flag_write_valid=1`、`idx=4`、`way_en=8`。随后 c10167 可缓存别名 load 在 s2 `io_dcache_resp_bits_miss=0`、`s2_hit_access=1`、`s2_tag_match=1`、`data=0x1111222233334444`。
- `prefetch-nc-mmio.bin-nodiff`：c6105 s1 `s1_pbmt=1`；c6106 s2 `s2_in_r_nc=0`、`s2_actually_uncache=0`、`io_dcache_s2_kill=0`、`s2_paddr=0x38000100`；c6107 missQueue/A 通道 `opcode=6`、`address=0x38000100`，随后 `DCacheWrapper.scala:1718` 断言终止。
- `control-io-dram.bin-nemu`：c6748 s1 `s1_pbmt=2`；c6749 s2 `s2_in_r_mmio=1`、`s2_actually_uncache=1`、`io_dcache_s2_kill=1`、`io_lsu_s2_mq_nack=1`；c6750 无 `miss_req_pipe_reg_alloc`、无 `io_mem_acquire_valid`；`miss_req_prefetch_allocate=0`，随后别名 load 正常 miss/refill 并读回 `0xdeadbeefcafebabe`。

完整逐周期表与代码摘录见 `report/wave_analysis_report.md`。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`），依据 RISC-V Instruction Set Manual v20260120 Official Release：
  - Privileged §12.8 "Svpbmt" Extension for Page-Based Memory Types：手册第 141 页 / PDF 第 148 页（Table 43：PBMT=NC 为 Non-cacheable, idempotent, weakly-ordered，覆盖 PMA）、第 142 页 / PDF 第 149 页（不同 cacheability 属性的别名可导致一致性丢失）。
  - Unprivileged §20.4.2.2：手册第 102 页 / PDF 第 121 页；§20.6.3：第 107 页 / PDF 第 126 页至第 108 页 / PDF 第 127 页；§20.7.7 prefetch.w：第 111 页 / PDF 第 130 页（预取为 HINT，不得在无权限时访问缓存/内存，可选缓存行为仍须遵守有效内存属性）。
- 规范结论：`PBMT=NC` 页上的 `prefetch.w` 被 RTL 清除 NC 属性并在 L1D 分配可缓存行，导致可缓存别名读到陈旧数据；对 MMIO 地址还发出非法 `AcquireBlock` 并触发内部断言，属于违反 Svpbmt 页级内存属性与 Zicbop 预取语义的运行时 RTL 缺陷。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 RTL commit `f2145ad6dd`、`KunminghuV2Config`、1 core 的 EMU 上，4 个程序 5 次运行的结果与 issue 期望/实际表完全一致；PBMT=IO 对照正确通过，排除程序或参考模型错误）
- Issue 期望：`PBMT=NC` 页上的软件预取应被 kill，不为 DRAM 分配 L1D 行，也不向 MMIO 发出 cache line `AcquireBlock`；PBMT=IO 对照应读到新值并 `HIT GOOD TRAP`。
- 实际观察：`prefetch-nc-dram.bin` 带 difftest 报 `t1` 应为 `0xdeadbeefcafebabe` 实为 `0x1111222233334444` 并 `ABORT`，`--no-diff` 打印 `ALIAS_VAL=1111222233334444`、`HIT BAD TRAP`；`prefetch-nc-mmio.bin` 触发 `DCacheWrapper.scala:1718` `PmemRanges` 断言；两个 PBMT=IO 对照均 `HIT GOOD TRAP` 且无预取分配。
- 理由：波形与日志直接证明 `s1_out.nc` 的 `!s1_prf` 屏蔽使 `s2_actually_uncache` 为 false、`io.dcache.s2_kill` 为 false，预取 miss 进入 missQueue/A 通道并写 L1D；后续别名 load 命中陈旧行。PBMT=IO 对照中 `s1_out.mmio` 未被屏蔽，`s2_kill` 与 `mq_nack` 均为真，未分配、未发 `AcquireBlock`。
- 替代解释：程序错误、参考模型差异或测试环境问题——已由 PBMT=IO 对照（仅修改 PTE.PBMT）、NEMU difftest 与 `--no-diff` 自检一致、以及重建 BIN 与原始 BIN 逐字节一致排除。
  - 证据：`run/runs/prefetch-nc-dram.bin-nemu/emu.log`、`run/runs/prefetch-nc-dram.bin-nodiff/emu.log`、`run/runs/prefetch-nc-mmio.bin-nodiff/emu.log`、`run/runs/control-io-dram.bin-nemu/emu.log`、`run/runs/control-io-mmio.bin-nemu/emu.log`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`。

## 波形与规范产物

- 波形分析：5 个 run 均在 trace-enabled EMU 上生成完整波形（`run/wave_full/`，分析/报告完成后清理并保留路径、字节数、SHA256、`complete` 与清理元数据）；使用 wavekit 0.8.3 `VcdReader`、`TOP.clock` 上升沿采样完成自动 C1–C7 检查与 3 个关键 run 的逐周期深度追踪；bug 一致性判定 `consistent`（置信度 `high`），无已证实矛盾。
- 交付关键窗口：`run/wave/*_window.vcd`、`run/wave/text/*_events.txt`、`run/wave/wave_manifest.json`。
- 报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`。
- 本报告、`run/result.json`、`run/version.json` 与 README 对 RTL commit `f2145ad6dd`、EMU matched、NEMU 参考模型及 `reproduced=true` / `is_rtl_bug=true` / `deliver=true` 的结论一致。

## 结论

`reproduced`（`reproduced=true`，`is_rtl_bug=true`，`deliver=true`）。Issue #7305 在精确匹配的 RTL EMU 上复现了软件预取清除 `PBMT=NC` 属性导致的运行时 RTL 缺陷：DRAM 场景出现架构可见的陈旧读，MMIO 场景触发 `PmemRanges` 断言；PBMT=IO 对照全部通过。交付门禁满足，保留交付副本。

产物目录 `2026_issue_kmhv2/deliver/issue-7305` · [result.json](../run/result.json) · [version.json](../run/version.json)
