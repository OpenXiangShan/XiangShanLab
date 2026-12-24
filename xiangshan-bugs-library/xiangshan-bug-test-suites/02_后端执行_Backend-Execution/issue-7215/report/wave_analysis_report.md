# #7215 波形分析报告

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC / 指令：`0x80000044` / `lh\tt6,-240(ra)`（指令位 `f1009f83`，反汇编 `case/programs/disasm/repro.disasm`）
- 时钟 / 采样沿：`TOP.clock` / `posedge`；wavekit `0.8.3`（`VcdReader`）
- 关键窗口波形（随包交付）：
  - `run/wave/repro.bin-nodiff_window.vcd`（cycles `8274..8481`，time `16548..16962`）
  - `run/wave/repro.bin-nemu_window.vcd`（cycles `8274..8481`，time `16548..16962`）
  - `run/wave/control_valid_ram.bin-nodiff_window.vcd`（cycles `7998..8498`，time `15996..16996`）
- 完整波形（仅在分析期间位于 `run/wave_full/`，报告完成后清理并保留路径、字节数、SHA256、`complete`、`purged` 元数据；不随 deliver 交付）：
  - `run/wave_full/repro.bin-nodiff.vcd`（`1656359169` bytes，SHA256 `a68b6f5da2c2fb6b09ddbd1b91d3111de0dc6294537dddb49900f071b2cfceaf`）
  - `run/wave_full/repro.bin-nemu.vcd`（`1656352356` bytes，SHA256 `59efceb96f6990b21ee89c17fef79636c8ae46187d3754c022c2725fdd71a6e0`）
  - `run/wave_full/control_valid_ram.bin-nodiff.vcd`（`1660618466` bytes，SHA256 `613b44a9d7d1af719b8fdf87ccd5c3a4aa5a7d12cbe0d5c114f6d477ab6fbb2f`）
- 判定依据：在 `repro.bin-nodiff` 与 `repro.bin-nemu` 两条运行中，完整波形均显示 `lh`（ROB 21，PC `0x80000044`）的 faulting 响应于 cycle 8478/T16956 返回（`rfWen=0`、`exceptionVec_5=1`），但 MEM 冷 `MemRegCache` 始终未被写入；cycle 8480/T16960 后续压缩指令 `subw`（ROB 22）以 `dataSources[0]=6`（`readRegCache`）、`rcIdx=27` 发射，wrapper 读使能 `ren=1 addr=27`，经 `RegCache.scala:64-66` 寄存后在 cycle 8481/T16962 到达 `MemRegCache readPorts 4` 的 `addr=11`，此时 `v_0..v_11` 全为 0，触发 `RegCacheDataModule.scala:64` 断言并中止。该逐拍因果链与 issue 所述断言文本、位置、端口号完全一致。

## 方法、范围与运行信息

本分析使用 wavekit `0.8.3` 直接解析并查询 `run/wave_full/` 下的完整 VCD 波形（并非只看交付窗口）；所有信号按 `TOP.clock` 上升沿采样。读取信号时先限定 core/backend/ROB/memBlock/regCache 子层次，再加载显式有限信号集，未使用 `TOP.**` 全量匹配。报告中的窗口 VCD 是从完整波形按选定信号派生的关键窗口，不是对完整 VCD 的二进制截断。

运行与环境：

- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（`kunminghu-v2`）
- 配置：`DefaultConfig`，`NUM_CORES=1`，trace-enabled（VCD），`EMU_THREADS=16`
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16`，SHA256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`
- `repro.bin-nodiff`：`run/runs/repro.bin-nodiff/emu.log`，`--no-diff`，exit 1，`assertion`
- `repro.bin-nemu`：`run/runs/repro.bin-nemu/emu.log`，`--diff artifacts/references/ready-nemu.so`（NEMU `de1cb67b1a1d1c946ac0e985b869e04470d1719e`，SHA256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`），exit 1，`assertion`
- `control_valid_ram.bin-nodiff`：`run/runs/control_valid_ram.bin-nodiff/emu.log`，`--no-diff`，exit 0，`good_trap`（`HIT GOOD TRAP at pc = 0x80000058`）

目标指令语义（对照 `case/programs/disasm/repro.disasm`）：

- `0x80000038: lui ra,0x2469`；`0x8000003c: addiw ra,ra,-1330` → `x1=0x2468ace`
- `0x80000044 (payload_start): f1009f83 lh t6,-240(ra)`：有效地址 `0x2468ace - 0xf0 = 0x24689de`，半字对齐（最低位 0），目标寄存器 `x31/t6`；该物理地址不可映射，期望触发 `loadAccessFault`（cause 5）并进入 `trap_handler`，不应写 `x31`
- 后续 `0x48: 020f8f33 mul t5,t6,zero`、`0x4c: 41ef8ebb subw t4,t6,t5` 是依赖 `x31` 的消费者；`0x50: .word 0x6b` 为机械字 GOODTRAP；`trap_handler` 位于 `0x80000058`

## 逐拍时间线与因果链（repro.bin-nodiff）

| cycle | time | 观测事件 | 关键信号值 |
|---|---|---|---|
| 8369..8398 | 16738..16796 | decode 阶段已见目标 PC，但 `io_in_2/out_2` 为 `valid=1, ready=0` | `decode.io_in_2_bits_pc=0x80000044` |
| 8399 | 16798 | decode 目标指令握手 `valid=1, ready=1` | `decode.io_in_2/out_2` fire |
| 8400..8419 | 16800..16838 | rename 阶段携带 PC `0x80000044`，持续 `valid=1, ready=0` | `rename.io_in_2/out_2_bits_pc=0x80000044` |
| 8420 | 16840 | rename 握手 `valid=1, ready=1`（lane 0..3 同时前移） | `rename.io_in_2/out_2` fire |
| 8422..8423 | 16844..16846 | ROB 21 出现：`valid=1, debug_pc=0x80000044, debug_instr=0xf1009f83`；ROB 22 出现：`debug_pc=0x80000048, debug_instr=0x20f8f33`（压缩的 `mul`/`subw` 共享 ROB 22） | `robEntries_21/22_*` |
| 8424 | 16848 | 目标 `lh` 经 MEM issue 队列以 `rob21, ft=32768, pd=14` 发射 | issue bundle |
| 8426 | 16852 | `LoadUnit_2` 接收 `lh`：`io_ldin_valid=1/ready=1`，`rob23?` 否，`rob=21, pc=0x80000044, src0=0x2468ace, lq=0` | `inner_LoadUnit_2.io_ldin_*` |
| 8428 | 16856 | 压缩后的 `mul`（ROB 22 首条，`ft=128 op=0 pd=15 rcIdx=16,16`）在 INT10 发射 `valid=1/ready=1 fire=1` | `io_fromIntIQ_1_0_*` |
| 8429 | 16858 | `ld2Cancel=1`（`io_ldCancel=001`）取消依赖未返回 load 的消费者；`LU2.io_ldout_valid=0`，仅存在残留载荷 `data=0x2aca/pa=0x24689de`，**不是有效 load 响应** | `io_ldCancel_2_ld2Cancel=1`, `io_ldout_valid=0` |
| 8477 | 16954 | `mul` 被 ld2 取消后重发：`fromIQFire_1_0=1, rob=22, ft=128, op=0, pd=15, rcIdx=18,16` | `io_fromIntIQ_1_0` |
| 8478 | 16956 | `LoadUnit_2` 返回 faulting load 的有效响应：`io_ldout_valid=1, rob=21, rfWen=0, pd=14, data=0x0, pa/va=0x24689de, exceptionVec_5=1` | `inner_LoadUnit_2.io_ldout_*` |
| 8479 | 16958 | ROB 写回端口 22 收到 `rob21, pd=14, exceptionVec_5=1, flushPipe=0, replay=0`；但 `io_exception_valid=0, io_redirect_valid=0, io_flushOut_valid=0` | `io_writeback_22_*`, `io_exception/redirect/flushOut` |
| 8480 | 16960 | `rob21 needFlush=1`；ROB 22 的 `subw`（`ft=64, op=18, pd=16, rcIdx=27,16`）在 INT10 发射，源 0 的 `dataSources=6`（= `DataSource.regcache`）；wrapper `regCache.io_readPorts_4_ren=1, addr=27`；同周期 `MemRegCache.io_readPorts_4_ren=0`（读请求尚在 wrapper 寄存器） | `io_fromIntIQ_1_0_*`, `robEntries_21_needFlush=1`, `regCache.io_readPorts_4_*` |
| 8481 | 16962 | 寄存后的读请求到达 `MemRegCache readPorts 4`：`ren=1, addr=11`（`27 & 15 = 11`，bit4=1 选择 MemRegCache），`v_0..v_11=000000000000`；触发 `RegCacheDataModule.scala:64` 断言，仿真中止（`RegCacheDataModule_1.sv:509 assert__assert_4`） | `MemRegCache.io_readPorts_4_ren=1/addr=11`, `MemRegCache.v_*` |

整次运行核对：`MemRegCache.io_writePorts_0..2_wen` 从未为 1（写事件数为 0）；`v_0..v_11` 从未有任一位为 1；唯一一次 `MemRegCache` 读事件是 cycle 8481/T16962 的 `readPorts 4, addr=11`。因此在 8481 该读请求访问的是从未写入的冷表项，与波形中 `v=0` 和断言文本一致。

### 8429 时点校正

自动/初步探针仅按数据字段曾看到 8429 出现 `rob21` 的残留 `data/pa`；进一步显式读取 `io_ldout_valid` 得到 8429 `valid=0`，同周期 `ld2Cancel=1`，说明 8429 并无有效 load 写回，只有被取消路径上的残留载荷。真实的 `loadAccessFault` 响应在 8478/T16956（`valid=1, rfWen=0, exceptionVec_5=1`）。后续报告与结论只采用这一经 `valid` 确认的时点。

### 对照程序 control_valid_ram 的对应路径

- 对照程序仅把 `lh` 基址改为有效 RAM（`x1=0x80010100`），并增加地址构造指令，故 `payload_start` 位于 `0x8000004c`（自动目标 `0x80000044` 在对照中是 `addi ra,ra,256`，不是 `lh`）。
- cycle 8428/T16856：`LoadUnit_2` 接收 `rob=21, pc=0x8000004c, src0=0x80010100, pd=16`；8431/T16862 `ld2Cancel=1` 且 `io_ldout_valid=0`，同样存在取消但无有效响应。
- cycle 8480/T16960：`mul` 重发（`rcIdx=24,16`）；8482/T16964 ROB 写回 `rob21 pd=16 exc5=0`，同周期 `MemRegCache.io_writePorts_0_wen=1, addr=0`（写 entry 0）；8483/T16966 commit `0x8000004c`；8484/T16968 `MemRegCache.io_readPorts_12_ren=1, addr=0`，`v=100000000000`（entry 0 已有效），未触发断言；8495/T16990 commit `0x80000058`，日志输出 `HIT GOOD TRAP at pc = 0x80000058`（`instrCnt=28, cycleCnt=8443`）。
- 该对照证明有效 RAM 路径会先写 `MemRegCache` 再由消费者读取，说明 repro 的断言只出现在“faulting load 无有效写回 + 冷表项却被读”路径。

### 因果的 RTL 源对应

以下均引用 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的仓库相对路径与行号：

- `src/main/scala/xiangshan/backend/datapath/DataSource.scala:12,33`：`readRegCache = (value === DataSource.regcache)`，`regcache = "b0110"`（十进制 6），与 8480 观测的 `dataSources[0]=6` 一致。
- `src/main/scala/xiangshan/backend/datapath/DataPath.scala:448-456`：`IssueBundle2RCReadPort` 令 `r.ren := issue.valid && issue.bits.common.dataSources(idx).readRegCache`，仅取决于 issue bundle 的 `valid` 与数据源类型，没有像 `DataPath.scala:622-626` 那样用 `s0.fire && !s1_flush && !s0_ldCancel` 门控 `s1_valid`；因此 8480 `subw` 发出 `readRegCache` 请求时，即使 ROB 21 的 `needFlush` 已置 1、flush/exception 尚未传播，wrapper 读使能仍为 1。
- `src/main/scala/xiangshan/backend/regcache/RegCache.scala:64-71`：wrapper 用 `RegEnable(r_in.addr, r_in.ren)` 寄存地址，`int_ren = GatedValidRegNext(r_in.ren & ~addr(MSB))`、`mem_ren = GatedValidRegNext(r_in.ren & addr(MSB))`，低 4 位作为表项地址；所以 8480 的 `ren=1, addr=27`（`0b11011`，bit4=1 → MemRegCache，低 4 位 11）在 8481 成为 `MemRegCache readPorts 4 ren=1 addr=11`。
- `src/main/scala/xiangshan/backend/regcache/RegCacheDataModule.scala:57,61-66,75-81`：表项有效位 `v` 由复位全 false，写端口命中时置 `v(i):=true.B`；读端口在 `when(r.ren)` 下断言 `assert(v(r.addr), s"$name readPorts $i read a invalid entry")`。8481 的 `v_0..v_11` 全 0，直接触发该断言。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1663,1831-1839`：异常响应仍可形成 `s3_out.valid/ldout.valid`，但 `io.ldout.bits.uop.rfWen := s3_rfWen && !io.ldout.bits.uop.exceptionVec.asUInt.orR` 在 `exceptionVec_5=1` 时把 `rfWen` 清 0；8478 波形观测 `valid=1, rfWen=0, exceptionVec_5=1` 与此一致。
- `src/main/scala/xiangshan/backend/regcache/RegCacheTagTable.scala:79-85`：RegCache 写使能为 `wakeup.valid && wakeup.bits.rfWen && !LoadShouldCancel(...) && ...`；faulting load 的 `rfWen=0`，且 8429 还出现 `ld2Cancel`，故不会产生 MemRegCache 写入，解释了整次运行写事件数为 0 与表项长期 cold。
- `src/main/scala/xiangshan/backend/rename/CompressUnit.scala:49-93`：连续可压缩且无异常的指令会共享 ROB 项（`needRobFlags/instrSizes/masks`），解释 ROB 21 的 `lh` 与 ROB 22（debug_pc `0x80000048`，指令 `0x20f8f33`）承载 `mul`/`subw` 两条消费者；8480 `subw` 的 issue 仍以 ROB 22 为标识。

## 流水线握手与气泡

对 `repro.bin-nodiff` 的完整波形统计关键接口在目标活动窗口 `8420..8481`（62 周期）内的 `valid/ready`：

| 接口 | fire (`v&r`) | 背压 (`v&!r`) | 上游气泡 (`!v&r`) | 空闲 (`!v&!r`) | 说明 |
|---|---|---|---|---|---|
| `inner_LoadUnit_2.io_ldin` | 1 | 0 | 61 | 0 | 仅 8426 接收 `lh`；其余周期 ready=1 但无新 load 输入 |
| `inner_LoadUnit_2.io_ldout` | 1 | 0 | 59 | 0 | 仅 8478 输出有效 fault 响应；8429 取消时 valid=0 |
| `io_fromIntIQ_1_0` | 3 | 0 | 59 | 0 | 8428 `mul`、8477 `mul` 重发、8480 `subw` |
| `io_toIntExu_1_0` | 3 | 0 | 59 | 0 | 与上列 3 次 issue 对应 fire |

在 `8426..8478`（目标 load 驻留的 53 周期）内，`LU2.ldin` 与 `LU2.ldout` 均 `fire=1, v&!r=0`；`IQ1_0/EXU1_0` `fire=2, v&!r=0`。期间 decode 阶段目标 PC 于 8369..8399 有 `v&!r` 背压、rename 阶段于 8400..8420 有 `v&!r` 背压，均早于 load 发射，是前端/重命名队列既有压力，不归因于该 load 异常。load 发射后到 8478 返回之间未观察到 `io_fromIntIQ_1_0` 或 `io_toIntExu_1_0` 对 ROB 22 消费者的 `valid&!ready` 背压；消费者等待/取消由 `ld2Cancel` 与 load 返回时序解释，不存在被命名的执行口 `valid&!ready` 阻塞信号。该统计用于说明目标路径没有因普通 ready 背压丢失响应，不用于性能结论。

## 前端预测与 redirect / flush 核对

- 前端/解码/重命名：`frontend.io_backend_cfVec_2_bits_pc=0x80000044` 于 cycle 8369/T16738 可见，随后 `decode.io_in_2/out_2_bits_pc=0x80000044` 在 8369..8399 期间保持 `valid=1`，8399/T16798 变为 `ready=1` 完成握手；`rename.io_in_2/out_2_bits_pc=0x80000044` 从 8400 保持到 8420，8420/T16840 `valid=1, ready=1` 完成握手；8423/T16846 ROB 21/22 可见，ROB 21 `debug_instr=0xf1009f83` 与反汇编一致。上述连续性证明目标 PC 从前端一路到达 ROB，且 ROB 21 即该 `lh`。
- redirect/flush：在导致断言的 8478..8481 窗口内，逐拍核对 `io_exception_valid=0`、`io_redirect_valid=0`、`io_flushOut_valid=0`（`io_flushOut_bits_robIdx_value` 与 `bits_level` 均为 0），`base.io_flush_valid=0`；直到 8480 `robEntries_21_needFlush` 才由 0 变为 1，但同一周期 `subw` 仍完成 issue 并在 8481 发出 MemRegCache 读。也就是说，断言发生在异常/刷新向 CSR 和前端传播之前，目标 load 没有产生已观察到的 redirect/flush 因果链。已检查的 inactive 信号即 `io_exception_valid/io_redirect_valid/io_flushOut_valid/io_flush*`；不声称存在未观察到的前端 redirect。
- 该结论仅说明本次 8481 中止时点尚无 redirect；issue 期望的 `loadAccessFault` trap 路径因断言提前中止而未到达，故不把未观察到的 trap redirect 当作已发生事实。

## 存储器扩展（LoadUnit / LSQ / RegCache）

- 地址与 LSQ：`lh` 于 8426 在 `LoadUnit_2.io_ldin` 握手，`src0=0x2468ace`、`lqIdx=0`；有效地址 `0x24689de`。8429 的 `ld2Cancel=1` 是 load 依赖取消（`LoadShouldCancel` 在 `Bundles.scala:1000-1005` 对 loadDependency 位与 ldCancel 做与或），此时 `ldout_valid=0`，没有有效数据写回。
- faulting 响应：8478 `LoadUnit_2.io_ldout_valid=1`，`pa/va=0x24689de`，`rfWen=0`，`exceptionVec_5=1`（loadAccessFault），`data=0x0`。8479 ROB 写回口 22 收到 `rob21 pd14 exc5=1 flushPipe=0 replay=0`。这证明 DCache/TileLink denied 响应最终以异常 load 返回，`rfWen` 被 `LoadUnit.scala:1836` 抑制。
- RegCache 写路径：`RegCacheTagTable.scala:81` 要求 wakeup `rfWen` 且未被 `LoadShouldCancel` 才写（`wProts` 写使能）。本运行 `MemRegCache` 写事件总数 0，`v` 始终全 0；这与 faulting load 无 `rfWen` 以及消费者被取消一致。
- RegCache 读路径：8480 `subw` 的 `rcIdx0=27`、`dataSources[0]=6` 使 wrapper `readPorts 4 ren=1 addr=27`；8481 wrapper 内部寄存为 `MemRegCache readPorts 4 ren=1 addr=11`。读数据同周期为 `0x209b4f0e7877db32`（无效表项内容，无架构意义），`v_0..v_11=000000000000`，断言触发。
- `BypassNetwork.scala:158,163-174` 将 `readRegCache` 作为源选择之一；`Backend.scala:546` 用 `source.bits.uop.rfWen && source.bits.isFromLoadUnit` 生成 load 的 intWen。由于 8478 `rfWen=0`，即使 load 写回异常响应，也不会产生 RegCache 写使能，进一步佐证 cold 表项不会在该路径被填充。

## 架构与 difftest / trap 状态

- 提交（commits）：`repro.bin-nodiff` 与 `repro.bin-nemu` 在 8426/T16852 commit `0x80000038`、8427/T16854 commit `0x8000003c`；此后 8428..8481 因 load 未返回/断言无新提交。断言发生在 `lh` 及 ROB 22 消费者被提交/陷入之前，因而未观察到 `lh` 的架构提交或 trap_handler 执行。
- `repro.bin-nemu` 运行日志显示 difftest 已启用（`The first instruction of core 0 has commited. Difftest enabled.`），但同样在 cycle 8481/T16962 断言中止；波形中同一时点 `subw readRegCache rcIdx=27` → `MemRegCache readPorts 4 addr=11` 且 `v=0`、整次运行无 MemRegCache 写，与 `--no-diff` 完全一致，排除“仅 difftest 参考模型导致断言”的解释。
- CSR/trap：搜索/读取了 `TOP.SimTop.endpoint.csr` 与 `endpoint.hcsr` 的 `mcause/mepc/mtval/mtvec/scause/sepc/stval/stvec` 等信号（见 `covered.signals`）；由于仿真在 8481 断言中止，未到达 trap CSR 写入与 `trap_handler` 入口，因此无法从波形核对 `mcause=5/mepc=0x80000044/mtval` 的架构结果，也不能据此声称 trap 成功或失败。该部分列为未验证。
- UART/自检：`repro` 两运行在断言处中止，没有 `HIT GOOD TRAP` 或自检输出可读；`control_valid_ram` 日志有 `HIT GOOD TRAP at pc = 0x80000058`（`instrCnt=28, cycleCnt=8443`），但波形中未读出对应自检 UART 信号值，故自检文本与波形 UART 的逐值比对仍记为 unknown。
- `control_valid_ram` 的提交：8483/T16966 commit `0x8000004c`，8495/T16990 commit `0x80000058`，与日志 GOOD TRAP PC 一致；其有效 RAM load 写了 MemRegCache entry0 并成功被读（8482 写、8484 读 `v` entry0=1），与 repro 形成直接对照。

## 模块状态信号（FSM/state）核对

针对相关层次有界搜索 `state/fsm/mainPipeState/missState`：

- `inner_LoadUnit_2`：导出的 state-like 名称主要是 uop 的 `srcState_*` 字段与 `io_feedback_slow_bits_flushState`，没有独立的 LoadUnit/DCache 顶层 FSM 状态导出；本次行为直接用 `io_ldin/io_ldout_valid/ready`、`io_ldCancel`、`exceptionVec` 及地址/数据信号解释。
- `rob`：可读到的状态字段包括 `robEntries_21/22_valid/needFlush`、`intrState_*`、`io_exception_*`、`io_flushOut_*` 等；8480 `robEntries_21_needFlush=1`、而 `io_exception_valid/io_redirect_valid/io_flushOut_valid=0` 是解释异常/刷新尚未传播的关键状态值。
- `regCache` / `MemRegCache`：无 FSM state 信号；有效状态即 `v_0..v_11` 有效位与读写端口握手。整次运行 `v` 全 0，8481 读 `addr=11` 时断言路径由此直接证明。

## 信号来源与 Chisel 对应

波形信号层次前缀（均来自实际 VCD）：

- ROB/控制：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.*`（`robEntries_21/22_*`, `io_writeback_22_*`, `io_commits_*`, `io_exception_valid`, `io_redirect_valid`, `io_flushOut_*`）
- DataPath/Issue/RegCache：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.*`（`io_fromIntIQ_1_0_*`, `io_toIntExu_1_0_*`, `io_ldCancel_*`, `regCache.io_readPorts_4_*`, `regCache.MemRegCache.io_readPorts_4_*`, `MemRegCache.io_writePorts_*`, `MemRegCache.v_*`）
- 访存执行：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_LoadUnit_2.*`（`io_ldin_*`, `io_ldout_*`）
- 前端/译码/重命名：`TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.io_backend_cfVec_*`, `...backend.inner_ctrlBlock.decode.io_{in,out}_*`, `...backend.inner_ctrlBlock.rename.io_{in,out}_*`

每个非显然信号的 Chisel 产生/消费关系见上文 RTL 源对应（`DataPath.scala:448-456,622-626`、`DataSource.scala:12,33`、`RegCache.scala:64-71`、`RegCacheDataModule.scala:57,61-66,75-81`、`LoadUnit.scala:1663,1831-1839`、`RegCacheTagTable.scala:79-85`、`CompressUnit.scala:49-93`、`Bundles.scala:1000-1005`、`BypassNetwork.scala:158,163-174`、`Backend.scala:546`）。如某生成信号未在源中找到同名定义，则以同层次 bundle 字段和相邻逻辑映射；本报告涉及的上述信号均已在对应 bundle/IO 中找到语义对应。

## 一致性检查与未验证项

- 自动检查 C1-C4（repro 两个运行）：`reproduced=true && is_rtl_bug=true`，目标 PC/diassembly 对应，ROB/commit 波形中观察到目标 PC（PASS）。本次人工深度追踪进一步把目标 PC 追溯到 decode 8369..8399、rename 8400..8420、ROB 21 8423 及 issue/LU2 8426。
- C6（repro 两个运行）：issue 报告的实际断言 `MemRegCache readPorts 4 read a invalid entry` 被完整波形 8481/T16962 `MemRegCache readPorts 4 addr=11 v=0` 及 8480 `subw dataSources=6 rcIdx=27` 直接证实，记为 PASS。额外人工检查 M1-M6（ROB 身份/指令位、load 地址与取消时序、fault 响应写回、subw readRegCache 请求与无效读、整次运行 cold 无写、RTL 源因果映射）均为 PASS。
- 未验证：`repro` 两个运行的 R1/R2.C5（trap CSR 更新）和 C7（UART/自检）在断言前中止，无法核对；`control_valid_ram` 的 R3.C4（自动目标 PC `0x80000044` 在对照中是 `addi` 而非 `lh`，其 `lh` 已确认在 `0x8000004c`）与 R3.C5/C6/C7（对照走有效 RAM 正常 GOOD TRAP，不回放故障断言、不进入 loadAccessFault trap、未读 UART 值）记为 unknown。未发现与 issue 陈述相矛盾的波形事实，`contradictions=[]`。
- 结论：波形证据与 issue 描述的缺陷机制、断言位置/端口、以及 RTL 源逻辑一致，`bug_consistency.verdict=consistent`、`confidence=high`。该一致性判定只基于实际观测到的断言因果链；不对未到达的 trap CSR/UART 架构值做推断。

## 交付波形说明

- `run/wave_full/`：完整 VCD 仅在分析期间保留；本报告与 `report/wave_analysis.json` 完成后由清理步骤删除，保留原相对路径、字节数、SHA256、`complete=true` 以及 `purged/purged_at/purge_reason` 元数据，永不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- `run/wave/`：随交付保留由完整波形派生的关键窗口 VCD 与 `run/wave/text/` 事件文本摘录，来源记录见 `run/wave/wave_manifest.json`；窗口是选定信号的派生波形，不是完整 VCD 的二进制截断。
- 本报告使用 wavekit `0.8.3` 对完整波形进行了查询和计数；`run/wave/` 只用于展示/复核事件，不作为完整因果链的唯一依据。
