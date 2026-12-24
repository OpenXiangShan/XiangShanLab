# #7305 波形分析 · PASS

本报告使用 **wavekit 0.8.3** 的 `VcdReader` 解析并查询完整波形（不是仅查看文本摘录）。时钟为 `TOP.clock`，按上升沿（`posedge`）采样；仿真时间与周期关系为 `time = 2 × cycle`。完整波形在分析期间位于 `run/wave_full/`，报告完成后清理并保留路径、字节数、SHA256、`complete` 与清理元数据；随交付保留的派生关键窗口位于 `run/wave/`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC（自动窗口）：`0x80000bf8`（`prefetch-nc-dram.bin-nemu`）；其余 run 使用各自目标 PC，见 `run_targets`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 自动分析信号数：40；深度追踪额外加载 227 个信号（10 个信号未在波形中找到）
- 深度追踪 run：`prefetch-nc-dram.bin-nodiff`、`prefetch-nc-mmio.bin-nodiff`、`control-io-dram.bin-nemu`
- 关键窗口波形：`run/wave/prefetch-nc-dram.bin-nemu_window.vcd`（cycles `10014..10175`）
- 关键窗口波形：`run/wave/prefetch-nc-dram.bin-nodiff_window.vcd`（cycles `15133..15341`）
- 关键窗口波形：`run/wave/prefetch-nc-mmio.bin-nodiff_window.vcd`（cycles `5952..6108`）
- 关键窗口波形：`run/wave/control-io-dram.bin-nemu_window.vcd`（cycles `15225..15433`）
- 关键窗口波形：`run/wave/control-io-mmio.bin-nemu_window.vcd`（cycles `7676..7884`）
- 完整波形：`run/wave_full/prefetch-nc-dram.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/prefetch-nc-dram.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/prefetch-nc-mmio.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-io-dram.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-io-mmio.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 目标反汇编指令（R1）：`ld	t1,0(a1)`（`0x80000bf8`，指令位 `0005b303`）

## 方法、范围与信号来源

- 工具与读取方式：wavekit 0.8.3，`wavekit.VcdReader(vcd)`；显式加载信号，未使用 `TOP.**` 全量匹配；使用 `sample_on_posedge=True` 与 `TOP.clock`。
- 自动分析：`scripts/wave_analyze.py` 读取 40 个 PC/ROB commit/CSR/UART/时钟信号，生成 C1–C7 确定性检查与 `run/wave/` 关键窗口。
- 深度追踪：在完整波形仍保留时，按需加载 LoadUnit、`ldu_2`、`missQueue`、`mainPipe`、DCache 包装层共 227 个信号（`covered.signals` 记录完整信号名列表），在 `prefetch-nc-dram.bin-nodiff`、`prefetch-nc-mmio.bin-nodiff`、`control-io-dram.bin-nemu` 上逐周期读取 `valid`/`ready`/`fire`、PBMT/NC/MMIO、kill/nack、miss/refill、A 通道 address/opcode/source 与数据。
- 未找到的 10 个信号：`ldu_2.io_prefetch_flag_write_bits_source`、`mainPipe.io_miss_req_bits_pf_source`、`mainPipe.io_meta_resp_0..3_prefetch`、`dcache.auto_uncache_in_a_{valid,ready,bits_address,bits_opcode}`。相关结论改用已观测的 `ldu_2`/`missQueue`/`mainPipe`/DCacheWrapper A 通道信号证明。
- 信号作用域前缀（包内相对名，不含开发者路径）：
  - `core = TOP.SimTop.cpu.l_soc.core_with_l2.core`
  - `LoadUnit = core.memBlock.inner_LoadUnit_2`
  - `ldu_2 = core.memBlock.inner_dcache.dcache.ldu_2`
  - `missQueue = core.memBlock.inner_dcache.dcache.missQueue`
  - `mainPipe = core.memBlock.inner_dcache.dcache.mainPipe`
  - `dcache = core.memBlock.inner_dcache.dcache`
  - `rob = core.backend.inner_ctrlBlock.rob`
- 程序/窗口：`prefetch-nc-dram.bin`、`prefetch-nc-mmio.bin`、`control-io-dram.bin`、`control-io-mmio.bin`；5 个 run 的自动窗口见 `covered.time_windows`。
- 说明：自动关键窗口是围绕各 run 目标 PC 派生的选定信号 VCD；深度追踪的 prefetch/stale-load 周期（例如 c6738..c6792、c10165..c10202）位于完整波形中，可能不在交付的 ecall 目标窗口内。本报告在清理前直接查询了 `run/wave_full/` 完整波形。

## 覆盖范围

- 程序：prefetch-nc-dram.bin, prefetch-nc-mmio.bin, control-io-dram.bin, control-io-mmio.bin
- 自动时间窗口：cycles `10014..10175`，time `20028..20350`
- 自动时间窗口：cycles `15133..15341`，time `30266..30682`
- 自动时间窗口：cycles `5952..6108`，time `11904..12216`
- 自动时间窗口：cycles `15225..15433`，time `30450..30866`
- 自动时间窗口：cycles `7676..7884`，time `15352..15768`
- 深度追踪驻留窗口：
  - `prefetch-nc-dram.bin-nodiff`：prefetch PC `0x8000066c`，s0..s3 cycles `6738..6741`；refill 写入 cycles `6788..6792`；stale alias load PC `0x80000bf8`，s0..s3 cycles `10165..10168`。
  - `prefetch-nc-mmio.bin-nodiff`：prefetch PC `0x80000584`，s0..s3 cycles `6104..6107`，波形最后周期 `6108`。
  - `control-io-dram.bin-nemu`：PBMT=IO prefetch PC `0x8000066c`，s0..s3 cycles `6747..6750`；别名 load PC `0x80000bf8`，s0..s3 cycles `10199..10202`。
- 已读取信号数：自动 40 + 深度追踪 227（去重后 `covered.signals` 共 267 项）。

## 自动关键事件

- R1.W1/W4（`prefetch-nc-dram.bin-nemu`）：目标 PC `0x80000bf8` 在 `rob.io_commits_info_*_debug_pc[49:0]` 的 cycles `10164..10175` 被观察到；反汇编 `case/programs/disasm/prefetch-nc-dram.disasm` 为 `80000bf8: 0005b303 ld t1,0(a1)`。
- R2.W1/W2/W4（`prefetch-nc-dram.bin-nodiff`）：目标 PC `0x80000c84` 在 cycles `15283..15290` 提交；cycle `15294` 观察到 `mcause=0x9, mepc=0x80000c84`；反汇编为 `00000073 ecall`。
- R3.W1/W4（`prefetch-nc-mmio.bin-nodiff`）：目标 PC `0x80000584` 在 cycles `6102..6108` 提交；反汇编为 `.word 0x00356013`（prefetch.w）。
- R4.W1/W2/W4（`control-io-dram.bin-nemu`）：目标 PC `0x80000c84` 在 cycles `15375..15382` 提交；cycle `15386` 观察到 `mcause=0x9, mepc=0x80000c84`；反汇编为 `00000073 ecall`。
- R5.W1/W2/W4（`control-io-mmio.bin-nemu`）：目标 PC `0x80000da4` 在 cycles `7826..7833` 提交；cycle `7837` 观察到 `mcause=0x9, mepc=0x80000da4`；反汇编为 `00000073 ecall`。

## 深度追踪：逐阶段因果链

### 1. `prefetch-nc-dram.bin-nodiff`：PBMT=NC 软件预取绕过 kill 并在 L1D 分配缓存行

目标 prefetch PC `0x8000066c`，反汇编指令 `.word 0x00356013`（prefetch.w）；虚拟地址 `0x100000100`（`s1_req_vaddr`），TLB 命中后 PBMT=NC（`s1_pbmt=1`、`io_tlb_resp_bits_pbmt_0=1`），物理地址 `0x80030100`。

| 周期 | 阶段 | 观测信号与值 | 说明 |
| --- | --- | --- | --- |
| c6738 | s0 | `s0_valid=1`, `io_dcache_req_valid=1`, `io_dcache_req_ready=1`, `io_dcache_req_bits_cmd=3`, `io_dcache_req_bits_vaddr=0x100000100` | prefetch 请求在 s0 被 DCache 接受（cmd=3，`M_PFW`/prefetch 源） |
| c6739 | s1 | `s1_valid=1`, `s1_fire_probe=1`, `s1_in_r_uop_pc=0x8000066c`, `s1_in_r_isPrefetch=1`, `s1_sw_prf=1`, `s1_tlb_hit=1`, `s1_pbmt=1`, `io_s1_prefetch_spec=1`, `s1_will_send_miss_req=1` | TLB 命中，PBMT=NC 被识别；s1 推进到 s2 |
| c6740 | s2 | `s2_valid=1`, `s2_fire_probe=1`, `s2_in_r_uop_pc=0x8000066c`, `s2_in_r_isPrefetch=1`, `s2_pbmt=1`, `s2_in_r_nc=0`, `s2_in_r_mmio=0`, `s2_actually_uncache=0`, `s2_uncache=0`, `s2_mmio=0`, `io_dcache_s2_kill=0`, `io_lsu_s2_kill=0`, `io_lsu_s2_mq_nack=0`, `io_dcache_resp_valid=1`, `io_dcache_resp_bits_miss=1`, `s2_paddr=0x80030100` | **核心缺陷**：s1 的 `s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf` 清除了 NC，故 `s2_in_r_nc=0`、`s2_actually_uncache=0`、`io.dcache.s2_kill=0`；预取 miss 不被 kill |
| c6740 | s2 → missQueue | `ldu_2.io_miss_req_valid=1`, `ready=1`, `addr=0x80030100`, `vaddr=0x100000100`, `cmd=2`, `source=3`；`missQueue.io_req_valid=1`, `ready=1`, `addr=0x80030100`, `vaddr=0x100000100`, `cmd=2`, `source=3` | 预取 miss 请求以 `DCACHE_PREFETCH_SOURCE=3` 进入 missQueue，`valid&ready` 成立 |
| c6741 | s3 / missQueue / A 通道 | `s3_valid=1`, `io_ldout_valid=1`；`missQueue.io_mem_acquire_valid=1`, `ready=1`, `address=0x80030100`, `opcode=6`, `source=2`, `user_reqSource=6`, `miss_req_pipe_reg_alloc=1`, `mshr_id=2`；`dcache.auto_client_out_a_valid=1`, `ready=1`, `address=0x80030100`, `opcode=6`, `size=6`, `user_reqSource=6`；`io_prefetch_train_valid=1`, `miss=1`, `paddr=0x80030100` | DCache 对 NC 页的预取发出 TileLink `AcquireBlock`（opcode=6）到物理地址 `0x80030100`，分配 MSHR 2 |
| c6788 | refill 请求 | `mainPipe.io_refill_req_valid=1`, `addr=0x80030100`, `source=3` | 预取 line 的 refill 请求 |
| c6789 | grant / readline | `missQueue.io_mem_grant_valid=1`, `opcode=5`, `source=2`；`mainPipe.io_data_readline_valid=1`, `addr=0x100000100` | 总线返回 grant 并开始读 line |
| c6792 | L1D 写入 | `mainPipe.io_prefetch_flag_write_valid=1`, `idx=4`, `way_en=8`；`mainPipe.io_data_write_valid=1`；`mainPipe.io_meta_write_valid=1`, `idx=4`, `way_en=8`；`mainPipe.io_mainpipe_info_s3_refill_resp=1` | **L1D 为 NC 页预取安装缓存行并写 prefetch flag/meta/data**（set 4，way 8） |

### 2. `prefetch-nc-dram.bin-nodiff`：可缓存别名 load 命中陈旧 L1D 行

目标 stale load PC `0x80000bf8`，指令 `ld t1,0(a1)`；虚拟地址 `0x100004100`（PBMT=PMA，`s1_pbmt=0`），物理地址同为 `0x80030100`。

| 周期 | 阶段 | 观测信号与值 | 说明 |
| --- | --- | --- | --- |
| c10165 | s0 | `s0_valid=1`, `io_dcache_req_valid=1`, `io_dcache_req_ready=1`, `io_dcache_req_bits_vaddr=0x100004100` | 别名 load 请求在 s0 被接受 |
| c10166 | s1 | `s1_valid=1`, `s1_fire_probe=1`, `s1_in_r_uop_pc=0x80000bf8`, `s1_pbmt=0`, `s1_tlb_hit=1`, `s1_req_vaddr=0x100004100` | TLB 命中，PBMT=PMA（cacheable） |
| c10167 | s2 | `s2_valid=1`, `s2_fire_probe=1`, `s2_in_r_uop_pc=0x80000bf8`, `s2_paddr=0x80030100`, `io_dcache_resp_valid=1`, `io_dcache_resp_bits_miss=0`, `io_dcache_resp_bits_data=0x11112222333344441111222233334444`, `s2_hit_access=1`, `s2_tag_match=1` | **命中**由 NC prefetch 分配的 L1D 行，返回陈旧数据 `0x1111222233334444` |
| c10168 | s3 | `s3_valid=1`, `io_ldout_valid=1` | 结果写回/提交 |

架构/difftest 证据：`run/runs/prefetch-nc-dram.bin-nodiff/emu.log` L1–L6 打印 `PRE0=0xd POST0=0xd NC_VAL=deadbeefcafebabe ALIAS_VAL=1111222233334444 ALIAS_LAT=0xd TRAPS=0`；L4867 `miss_req_prefetch_allocate, 1`；L5336/5406/5476 `s2_prefetch_accept 0/0/1`；L27928 `HIT BAD TRAP`；L27929 `instrCnt 2749 cycleCnt 15286`。对应 JSON finding `R2.M1`、`R2.M2`。

### 3. `prefetch-nc-dram.bin-nemu`：difftest 分叉与目标 PC

- 自动窗口在 cycles `10164..10175` 观察到 ROB commit PC `0x80000bf8`（`ld t1,0(a1)`）。
- `run/runs/prefetch-nc-dram.bin-nemu/emu.log` L63：`commit pc 0x80000bf8 ... data 1111222233334444`；L187：`t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`；L188 `ABORT`。
- 注意：difftest 报告的 mismatch PC 为 `0x80000d04`（后续 `puthex64` 使用 `t1` 的比较分支），而实际产生陈旧值的 load 提交 PC 为 `0x80000bf8`（emu.log L63）。本 run 的波形目标 PC 取 `0x80000bf8` 以直接定位陈旧 load；`0x80000d04` 仍保留在 `target_candidates` 与 warnings 中。对应 JSON finding/check `R1.M1`。
- 本 run 未单独做流水线深度追踪；相同程序的 `prefetch-nc-dram.bin-nodiff` 深度追踪覆盖因果链（R2.M1/M2）。

### 4. `prefetch-nc-mmio.bin-nodiff`：PBMT=NC 预取到 MMIO 发出 AcquireBlock 并触发断言

目标 prefetch PC `0x80000584`，`.word 0x00356013`；VA `0x100003100`（PBMT=NC，`s1_pbmt=1`），PA `0x38000100`（CLINT MMIO）。

| 周期 | 阶段 | 观测信号与值 | 说明 |
| --- | --- | --- | --- |
| c6104 | s0 | `s0_valid=1`, `io_dcache_req_valid=1`, `io_dcache_req_ready=1`, `io_dcache_req_bits_cmd=3`, `io_dcache_req_bits_vaddr=0x100003100` | prefetch 请求被 DCache 接受 |
| c6105 | s1 | `s1_valid=1`, `s1_fire_probe=1`, `s1_in_r_uop_pc=0x80000584`, `s1_in_r_isPrefetch=1`, `s1_sw_prf=1`, `s1_tlb_hit=1`, `s1_pbmt=1`, `io_tlb_resp_bits_pbmt_0=1`, `io_s1_prefetch_spec=1`, `s1_req_vaddr=0x100003100` | TLB 命中，PBMT=NC |
| c6106 | s2 | `s2_valid=1`, `s2_fire_probe=1`, `s2_in_r_uop_pc=0x80000584`, `s2_in_r_isPrefetch=1`, `s2_pbmt=1`, `s2_in_r_nc=0`, `s2_in_r_mmio=0`, `s2_actually_uncache=0`, `s2_uncache=0`, `s2_mmio=0`, `io_dcache_s2_kill=0`, `io_lsu_s2_kill=0`, `io_lsu_s2_mq_nack=0`, `io_dcache_resp_valid=1`, `io_dcache_resp_bits_miss=1`, `s2_paddr=0x38000100` | NC 被屏蔽，预取 miss 未被 kill；`ldu_2.io_miss_req_valid=1`, `addr=0x38000100`, `vaddr=0x100003100`, `cmd=2`, `source=3`；`missQueue.io_req_valid=1`, `ready=1` |
| c6107 | s3 / missQueue / A 通道 | `s3_valid=1`, `io_ldout_valid=1`；`missQueue.io_mem_acquire_valid=1`, `ready=1`, `address=0x38000100`, `opcode=6`, `source=2`, `user_reqSource=6`, `miss_req_pipe_reg_alloc=1`, `mshr_id=2`；`dcache.auto_client_out_a_valid=1`, `ready=1`, `address=0x38000100`, `opcode=6`, `size=6`, `user_reqSource=6` | **DCache 向 MMIO 物理地址 `0x38000100` 发出 TileLink AcquireBlock**；随后触发 `DCacheWrapper.scala:1718` 的 `PmemRanges` 断言 |
| c6108 | 终止 | 波形最后周期；`run/runs/prefetch-nc-mmio.bin-nodiff/emu.log` L8 `Assertion failed at DCache.sv:2031`（issue 表格记为 `DCache.sv:2032`，对应同一 Chisel 断言 `DCacheWrapper.scala:1718`）；L9 `The simulation stopped.`；L10 `ABORT pc 0x800005c0`；L11 `instrCnt 540 cycleCnt 6054` | 断言终止；L14/L15 打印 `Assertion failed` 与 `DCacheWrapper.scala:1718` |

对应 JSON finding/check `R3.M1`。

### 5. `control-io-dram.bin-nemu`：PBMT=IO 对照预取被 kill，无 AcquireBlock

目标 prefetch PC `0x8000066c`，VA `0x100000100`（PBMT=IO，`s1_pbmt=2`），PA `0x80030100`。

| 周期 | 阶段 | 观测信号与值 | 说明 |
| --- | --- | --- | --- |
| c6747 | s0 | `s0_valid=1`, `io_dcache_req_valid=1`, `io_dcache_req_ready=1`, `io_dcache_req_bits_cmd=3`, `io_dcache_req_bits_vaddr=0x100000100` | prefetch 请求在 s0 被接受 |
| c6748 | s1 | `s1_valid=1`, `s1_fire_probe=1`, `s1_in_r_uop_pc=0x8000066c`, `s1_in_r_isPrefetch=1`, `s1_sw_prf=1`, `s1_tlb_hit=1`, `s1_pbmt=2`, `io_tlb_resp_bits_pbmt_0=2`, `io_s1_prefetch_spec=1`, `s1_req_vaddr=0x100000100` | TLB 命中，PBMT=IO |
| c6749 | s2 | `s2_valid=1`, `s2_fire_probe=1`, `s2_in_r_uop_pc=0x8000066c`, `s2_in_r_isPrefetch=1`, `s2_pbmt=2`, `s2_in_r_mmio=1`, `s2_in_r_nc=0`, `s2_actually_uncache=1`, `s2_uncache=0`, `s2_mmio=0`, `io_dcache_s2_kill=1`, `io_lsu_s2_kill=1`, `io_lsu_s2_mq_nack=1`, `io_dcache_resp_valid=1`, `io_dcache_resp_bits_miss=1`, `s2_paddr=0x80030100`；`ldu_2.io_miss_req_valid=1`, `addr=0x80030100`, `vaddr=0x100000100`, `cmd=2`, `source=3`；`missQueue.io_req_valid=1`, `ready=1` | 因为 `s1_out.mmio := Pbmt.isIO(s1_pbmt)` 未受 `!s1_prf` 屏蔽，`s2_in_r_mmio=1`、`s2_actually_uncache=1`，`io.dcache.s2_kill=1` 且 `io.lsu.s2_mq_nack=1`，预取被 kill/忽略 |
| c6750 | s3 | `s3_valid=1`, `io_ldout_valid=1`；`missQueue.miss_req_pipe_reg_req_addr=0x80030100`，但 `miss_req_pipe_reg_alloc=0` 且 `io_mem_acquire_valid=0` | 未分配 MSHR、未发出 AcquireBlock；`emu.log` L4867 `miss_req_prefetch_allocate, 0`；L5336/5406/5476 `s2_prefetch 1/1/1`, `s2_prefetch_ignored 1/1/1`, `s2_prefetch_miss 1/1/1`, `s2_prefetch_accept 0/0/0` |

别名 load 对照（PC `0x80000bf8`）：c10200 s1 fire（`s1_pbmt=0`, `s1_tlb_hit=1`）；c10201 s2 `io_dcache_resp_bits_miss=1`, `s2_hit_access=0`, `s2_tag_match=0`，miss 请求 `addr=0x80030100`, `vaddr=0x100004100`, `cmd=0`, `source=0`；c10202 `missQueue.io_mem_acquire_valid=1`, `ready=1`, `address=0x80030100`, `opcode=6`, `user_reqSource=2`, `miss_req_pipe_reg_alloc=1`；DC A 通道 `address=0x80030100`, `opcode=6`, `size=6`, `user_reqSource=2`。随后自检打印 `ALIAS_VAL=deadbeefcafebabe TRAPS=0` 并 `HIT GOOD TRAP`（emu.log L1–L6、L27930–27931，`instrCnt 2765 cycleCnt 15378`）。对应 JSON finding/check `R4.M1`、`R4.M2`。

### 6. `control-io-mmio.bin-nemu`

本 run 未做流水线级深度追踪；自动窗口验证目标 ecall PC `0x80000da4` 在 cycles `7826..7833` 提交，cycle `7837` 观察到 `mcause=0x9, mepc=0x80000da4`；`run/runs/control-io-mmio.bin-nemu/emu.log` L1 `BEFORE_PREFETCH`、L2 `TRAPS=0`、L4863 `miss_req_prefetch_allocate 0`、L5332/5402/5472 `s2_prefetch_accept` 均为 0、L27926 `HIT GOOD TRAP`、L27927 `instrCnt 1370 cycleCnt 7829`。

## 前端预测、重定向与 flush 证明

- 在 `prefetch-nc-dram.bin-nodiff` 的目标驻留周期，检查了 `LoadUnit.io_redirect_valid`、`io_rollback_valid`、`io_replay_valid`：
  - prefetch s1/s2 驻留（c6739、c6740）：三者均为 `0`。
  - stale load s1/s2 驻留（c10166、c10167）：三者均为 `0`。
  - 在 c6816 观察到 `io_redirect_valid=1`（年轻控制流），但与 prefetch 驻留窗口无重叠，不改变预取请求进入 DCache 的结果。
- 在 `prefetch-nc-mmio.bin-nodiff` 的 prefetch 驻留 c6105/c6106 检查 `io_redirect_valid`、`io_rollback_valid`、`io_replay_valid` 均为 `0`；请求在 c6107 发出 AcquireBlock 后断言终止。
- 在 `control-io-dram.bin-nemu` 的 prefetch 驻留 c6748/c6749 检查 `io_redirect_valid`、`io_rollback_valid`、`io_replay_valid` 均为 `0`；别名 load c10200/c10201 同样为 `0`。
- 结论：目标指令没有被 redirect/flush/rollback/replay 错误重放；R2 的陈旧读和 R3 的非法 AcquireBlock 均来自预取未被 NC kill 的正常执行路径。

## 流水线气泡与性能影响

- `prefetch-nc-dram.bin-nodiff`：
  - prefetch：s0 c6738 `io_dcache_req_valid=1 & ready=1`；s1 c6739 `s1_fire_probe=1`；s2 c6740 `s2_fire_probe=1`；s3 c6741 `io_ldout_valid=1`。目标指令在每级首个有效周期即完成握手，未见 `valid && !ready` 气泡。miss 后从 c6741 到 c6792 约 51 周期用于 L1 refill 和 prefetch flag/meta/data 写入，由 `io_mem_acquire`/`io_refill_req`/`io_mem_grant`/`io_data_readline` 握手证明，属缓存 miss 延迟，不是额外流水线阻塞。
  - stale alias load：s0 c10165 `io_dcache_req_valid=1 & ready=1`；s1 c10166 `s1_fire_probe=1`；s2 c10167 `s2_fire_probe=1`；s3 c10168 `io_ldout_valid=1`。命中路径无目标归因气泡。
- `control-io-dram.bin-nemu`：
  - PBMT=IO prefetch：s0 c6747 valid&ready；s1 c6748 fire；s2 c6749 fire（被 kill/nack）；s3 c6750 valid/ldout。无目标归因 `valid && !ready` 气泡；预取被忽略后没有 MSHR/AcquireBlock。
  - 别名 load：c10200 s1 fire、c10201 s2 miss、c10202 MQ AcquireBlock；后续正常 refill 后读回 `deadbeefcafebabe`。
- `prefetch-nc-mmio.bin-nodiff`：c6104 s0 valid&ready；c6105 s1 fire；c6106 s2 fire；c6107 s3/ldout 与 MQ/A 通道 AcquireBlock；无目标归因气泡，随后断言终止。
- 自动窗口（R1/R5）未进行逐级 valid/ready 统计；R5 仅确认 ecall/trap 与运行结果一致。

## 架构与 difftest 状态

- R1 `prefetch-nc-dram.bin-nemu`：
  - ROB commit PC `0x80000bf8` 在 cycles `10164..10175` 可见。
  - `run/runs/prefetch-nc-dram.bin-nemu/emu.log` L63 记录 commit `pc 0x80000bf8 ... data 1111222233334444`；L187 difftest `t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`；L188 `ABORT`；L189 `instrCnt 1706 cycleCnt 10121`。
- R2 `prefetch-nc-dram.bin-nodiff`：
  - UART 自检 L1–L6：`PRE0=0xd POST0=0xd NC_VAL=deadbeefcafebabe ALIAS_VAL=1111222233334444 ALIAS_LAT=0xd TRAPS=0`；L27928 `HIT BAD TRAP`；L27929 `instrCnt 2749 cycleCnt 15286`。
  - 波形 s2 response data 为 `0x11112222333344441111222233334444`（高低 64 位均为 `0x1111222233334444`），与 emu.log 的陈旧值一致。
  - CSR/trap：自动窗口 cycle `15294` 观察到 `mcause=0x9, mepc=0x80000c84, mstatus=0x40a00000800, mtvec=0x80000c88, privilegeMode=0x3`。
- R3 `prefetch-nc-mmio.bin-nodiff`：
  - `run/runs/prefetch-nc-mmio.bin-nodiff/emu.log` L1 `BEFORE_PREFETCH`；L8 `Assertion failed at DCache.sv:2031`；L9 `The simulation stopped.`；L10 `ABORT pc 0x800005c0`；L11 `instrCnt 540 cycleCnt 6054`；L14/L15 `Assertion failed` / `DCacheWrapper.scala:1718`。
  - 无 trap CSR 更新（断言在总线事务处中止）。
- R4 `control-io-dram.bin-nemu`：
  - UART 自检 L1–L6：`PRE0=0xd POST0=0xd NC_VAL=deadbeefcafebabe ALIAS_VAL=deadbeefcafebabe ALIAS_LAT=0x3f TRAPS=0`；L27930 `HIT GOOD TRAP`；L27931 `instrCnt 2765 cycleCnt 15378`。
  - 自动窗口 cycle `15386` 观察到 `mcause=0x9, mepc=0x80000c84, mstatus=0x40a00000800, mtvec=0x80000c88, privilegeMode=0x3`。
- R5 `control-io-mmio.bin-nemu`：
  - UART/运行结果 L1 `BEFORE_PREFETCH`、L2 `TRAPS=0`、L27926 `HIT GOOD TRAP`、L27927 `instrCnt 1370 cycleCnt 7829`。
  - 自动窗口 cycle `7837` 观察到 `mcause=0x9, mepc=0x80000da4, mtvec=0x80000da8, privilegeMode=0x3`。
- 未导出 GPR/FPR/vector 架构寄存器波形和 difftest load/store event 信号；架构结果依据 ROB commit PC 信号、emu.log commit/difftest 行和 UART 自检输出交叉确认。CSR 数据来自 `endpoint.csr`/`endpoint.hcsr` 自动窗口。

## 信号来源与 Chisel 代码依据

RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`。以下路径均为仓库相对路径。

| 波形信号（作用域） | 产生/消费逻辑 | Chisel 依据 |
| --- | --- | --- |
| `s1_pbmt`, `s1_prf`, `s1_sw_prf` | TLB 响应 PBMT 与预取类型判定 | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:941-945` |
| `io.dcache.req.bits.cmd=3`, `instrtype=DCACHE_PREFETCH_SOURCE` | s0 向 DCache 发预取请求 | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:406-416`；`src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:95-110` |
| `s1_out.nc`, `s1_out.mmio` | **NC 被 `!s1_prf` 屏蔽，IO 不被屏蔽** | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1037-1038` |
| `s2_pbmt`, `s2_kill`, `s2_actually_uncache`, `s2_uncache`, `s2_mmio` | s2 重新计算是否 uncache/MMIO 及重定向 kill | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1189-1242` |
| `io.dcache.s2_kill` | 将 `s2_actually_uncache` 送给 DCache 作为 kill | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1555` |
| `s2_prefetch*` 性能计数 | 记录 `s2_prefetch`/`ignored`/`miss`/`hit`/`accept` | `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:2002-2006` |
| `missQueue.io_mem_acquire_bits_opcode=6`, `address` | missQueue 发出 TileLink AcquireBlock | `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala` 的 missQueue/A 通道连接；`opcode=6` 为 AcquireBlock |
| `auto_client_out_a_bits_address=0x38000100` 触发 `PmemRanges` 断言 | DCacheWrapper 对总线 A 通道地址做 PMA 范围断言 | `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:1717-1719` |

关键代码摘录：

```scala
// LoadUnit.scala:941-945
val s1_pbmt             = Mux(s1_tlb_hit, io.tlb.resp.bits.pbmt.head, 0.U(Pbmt.width.W))
val s1_nc               = s1_in.nc
val s1_prf              = s1_in.isPrefetch
val s1_hw_prf           = s1_in.isHWPrefetch
val s1_sw_prf           = s1_prf && !s1_hw_prf
```

```scala
// LoadUnit.scala:1037-1038
s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf
s1_out.mmio := Pbmt.isIO(s1_pbmt)
```

```scala
// LoadUnit.scala:1197, 1237-1242
val s2_pbmt = RegEnable(s1_pbmt, s1_fire)
...
val s2_actually_uncache = !s2_in.tlbMiss && !s2_un_access_exception && Pbmt.isPMA(s2_pbmt) && (s2_pmp.mmio && !s2_pmp.ld) || s2_in.nc || s2_in.mmio
val s2_actually_mmio = !s2_in.tlbMiss && !s2_un_access_exception && Pbmt.isPMA(s2_pbmt) && !s2_pmp.st && s2_pmp.mmio
val s2_actually_all_mmio = !s2_in.tlbMiss && !s2_un_access_exception && (Pbmt.isPMA(s2_pbmt) && !s2_pmp.st && s2_pmp.mmio || s2_in.mmio)
val s2_actually_pbmt_nc = !s2_in.tlbMiss && !s2_un_access_exception && s2_in.nc
val s2_actually_pbmt_mmio = !s2_in.tlbMiss && !s2_un_access_exception && s2_in.mmio
val s2_uncache = !s2_prf && s2_actually_uncache
```

```scala
// LoadUnit.scala:1555
io.dcache.s2_kill := s2_pmp.ld || s2_pmp.st || s2_actually_uncache || s2_kill
```

```scala
// LoadUnit.scala:2002-2006
XSPerfAccumulate("s2_prefetch",                  s2_fire && s2_prf)
XSPerfAccumulate("s2_prefetch_ignored",          s2_fire && s2_prf && io.dcache.s2_mq_nack)
XSPerfAccumulate("s2_prefetch_miss",             s2_fire && s2_prf && io.dcache.resp.bits.miss)
XSPerfAccumulate("s2_prefetch_hit",              s2_fire && s2_prf && !io.dcache.resp.bits.miss)
XSPerfAccumulate("s2_prefetch_accept",           s2_fire && s2_prf && io.dcache.resp.bits.miss && !io.dcache.s2_mq_nack)
```

```scala
// DCacheWrapper.scala:1717-1719
when (bus.a.fire) {
  assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ || _))
}
```

## 模块 FSM / 状态信号说明

本次深度追踪读取的信号清单（`covered.signals`）未包含显式 FSM 枚举/状态寄存器（如 `state`、`stateReg`、`fsmState`、`mainPipeState`、`missState`、`replayState`）；在已读取的作用域中未找到可映射的 FSM 状态信号。因此本报告不对 FSM 数值做枚举解释，而以 `s2_valid`、`s2_fire_probe`、`s2_actually_uncache`、`io_dcache_s2_kill`、`io_lsu_s2_mq_nack`、`miss_req_pipe_reg_alloc`、`io_prefetch_flag_write_valid`、`io_mem_acquire_valid/ready` 等握手和状态控制信号证明状态转移与请求行为。该限制已记录在未验证项中。

## 矛盾与未确认项

- 已证实的波形矛盾：无（`contradictions: []`）。
- 已确认的关键因果链：
  - R2：PBMT=NC prefetch 在 s1 被 `!s1_prf` 清除 NC → s2 `s2_actually_uncache=0`/`io_dcache_s2_kill=0` → missQueue 发 AcquireBlock → refill 写 L1D → 可缓存别名 load 命中返回 `0x1111222233334444`。
  - R3：同样的 NC 屏蔽使 prefetch 到 MMIO PA `0x38000100` 发 AcquireBlock → `PmemRanges` 断言。
  - R4：PBMT=IO prefetch 的 `s2_in_r_mmio=1`/`s2_actually_uncache=1`/`io_dcache_s2_kill=1`/`mq_nack=1` 形成对照，未分配、未发 AcquireBlock，随后别名 load 正常 miss/refill 读回 `0xdeadbeefcafebabe`。
- 未确认项：
  - 10 个未找到的深度信号（见上）；其对应判断改由已观测信号完成，但 `ldu_2.io_prefetch_flag_write_bits_source` 等具体字段来源未直接观测。
  - `control-io-mmio.bin-nemu` 未做流水线级深度追踪，仅自动窗口覆盖 ecall/trap 与运行结果。
  - `prefetch-nc-dram.bin-nemu` 未做独立深度追踪；其因果链由同程序 `prefetch-nc-dram.bin-nodiff` 深度追踪支持。
  - 未导出 GPR/FPR/vector 架构寄存器与 difftest load/store event 信号；R1 的 difftest mismatch PC `0x80000d04` 与实际 stale load 提交 PC `0x80000bf8` 的差异已如实记录，未把两者混为同一指令。
  - C6/C7 自动检查仍为 `unknown`（非 CSR/非 UART 自动映射限制），但微架构实际行为已由 `R1.M1`、`R2.M1`–`R2.M4`、`R3.M1`、`R4.M1`–`R4.M2` 覆盖。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

### 自动检查（C1–C7）

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000bf8 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/prefetch-nc-dram.disasm: 80000bf8: 0005b303 ld t1,0(a1) |
| R1.C4 target_pc_in_waveform | `pass` | 在 12 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000c84 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/prefetch-nc-dram.disasm: 80000c84: 00000073 ecall |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 15294 观察到 mcause=0x9, mepc=0x80000c84 |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000584 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/prefetch-nc-mmio.disasm: 80000584: 00356013 .word 0x00356013 |
| R3.C4 target_pc_in_waveform | `pass` | 在 7 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80000c84 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-io-dram.disasm: 80000c84: 00000073 ecall |
| R4.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 15386 观察到 mcause=0x9, mepc=0x80000c84 |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R5.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R5.C2 target_pc_resolved | `pass` | 目标 PC 0x80000da4 来源：cli:--target-pc |
| R5.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-io-mmio.disasm: 80000da4: 00000073 ecall |
| R5.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R5.C5 trap_mepc_matches_target | `pass` | 在 cycle 7837 观察到 mcause=0x9, mepc=0x80000da4 |
| R5.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R5.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 深度追踪补充检查（M 系列）

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.M1 stale_load_commit_and_difftest_mismatch | `pass` | ROB commit c10164..10175 PC=0x80000bf8；emu.log L63 t1=0x1111222233334444，L187 difftest mismatch at pc=0x0080000d04 |
| R2.M1 prefetch_nc_not_killed_and_l1_alloc | `pass` | c6739 s1 PBMT=NC；c6740 s2 nc=0/actually_uncache=0/s2_kill=0/miss=1/paddr=0x80030100；c6741 AcquireBlock opcode=6；c6792 prefetch flag/meta/data 写入 |
| R2.M2 stale_alias_hit_returns_old_value | `pass` | c10166 s1 PBMT=PMA；c10167 s2 miss=0/hit_access=1/tag_match=1/data=0x1111222233334444；emu.log ALIAS_VAL=1111222233334444、HIT BAD TRAP |
| R2.M3 no_redirect_rollback_replay_in_residence | `pass` | c6739/6740/10166/10167 redirect/rollback/replay 均为 0；c6816 窗口外 redirect |
| R2.M4 no_target_attributable_bubble | `pass` | prefetch c6738 s0 valid&ready、c6739 s1 fire、c6740 s2 fire、c6741 ldout；stale load c10165 s0 valid&ready、c10166 s1 fire、c10167 s2 fire、c10168 ldout |
| R3.M1 prefetch_nc_mmio_acquire_assertion | `pass` | c6105 s1 PBMT=NC；c6106 s2 s2_kill=0/paddr=0x38000100；c6107 MQ/DC A 通道 opcode=6 address=0x38000100；DCacheWrapper.scala:1718 断言，ABORT |
| R4.M1 prefetch_io_control_killed_no_acquire | `pass` | c6748 s1 PBMT=IO；c6749 s2 mmio=1/actually_uncache=1/s2_kill=1/mq_nack=1；c6750 无 alloc/acquire；miss_req_prefetch_allocate=0 |
| R4.M2 alias_load_miss_and_refill_control | `pass` | c10200 s1 PBMT=PMA；c10201 s2 miss=1/hit_access=0/tag_match=0；c10202 AcquireBlock opcode=6 address=0x80030100；ALIAS_VAL=deadbeefcafebabe、HIT GOOD TRAP |

### 未验证项

- prefetch-nc-dram.bin-nemu R1.C5 trap_mepc_matches_target：波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- prefetch-nc-dram.bin-nemu R1.C6 reported_actual_matches_waveform：issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- prefetch-nc-dram.bin-nemu R1.C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- prefetch-nc-dram.bin-nodiff R2.C6 reported_actual_matches_waveform：issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- prefetch-nc-dram.bin-nodiff R2.C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- prefetch-nc-mmio.bin-nodiff R3.C5 trap_mepc_matches_target：波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- prefetch-nc-mmio.bin-nodiff R3.C6 reported_actual_matches_waveform：issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- prefetch-nc-mmio.bin-nodiff R3.C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- control-io-dram.bin-nemu R4.C6 reported_actual_matches_waveform：issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-io-dram.bin-nemu R4.C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- control-io-mmio.bin-nemu R5.C6 reported_actual_matches_waveform：issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-io-mmio.bin-nemu R5.C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- 深度追踪有 10 个信号未在波形中找到（ldu_2.io_prefetch_flag_write_bits_source、mainPipe.io_miss_req_bits_pf_source、mainPipe.io_meta_resp_0..3_prefetch、dcache.auto_uncache_in_a_{valid,ready,bits_address,bits_opcode}），相关因果链改由已观测的 missQueue/ldu_2/DCacheWrapper A 通道信号证明
- control-io-mmio.bin-nemu 未进行流水线级深度追踪，仅自动窗口覆盖 ecall/trap；其控制作用由 control-io-dram.bin-nemu 的 IO 对照深度追踪补强
- 未导出 GPR/FPR/vector 架构寄存器与 difftest load/store event 波形；stale load 数据值由 emu.log commit/difftest 行与波形 s2 response data 交叉确认
- 未找到/未导出显式 FSM 状态枚举信号；状态行为通过 valid/ready/fire、kill/nack、MSHR alloc、prefetch flag write 与 AcquireBlock 握手解释

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
