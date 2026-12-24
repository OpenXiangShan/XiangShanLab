# #7309 波形分析报告

## 结论

- 分析状态：`pass`
- 一致性判定（`bug_consistency`）：`consistent`
- 置信度：`high`
- 一致性结论：两个实际运行的 NEMU difftest run（触发 `itlb-port2-deadlock-nemu`、对照 `control-nobubble-nemu`）波形证据与 issue 描述、日志结果及 RTL 代码机制一致；未发现矛盾。
- 核心根因：iTLB blocked port 2 在 VS 态 `allStage=3` 请求上使用上一笔请求遗留的 `miss_req_s2xlate_reg`（0）与同周期到达的 `io.ptw.resp.bits.s2xlate`（3）比较，导致 `hit=false`、合法 PTW 响应被丢弃，`miss_req_v` 清零但 `miss_v` 保持 1，IFU 永久停在 `m_tlbResp`，前端死锁。

## 工具、输入与时间窗口

- 工具：wavekit 0.8.3（`XSREPRO_WAVEKIT_PYTHON` 指向 wavekit venv），时钟 `TOP.clock`，上升沿采样。
- 完整波形（分析前）：
  - `run/wave_full/itlb-port2-deadlock-nemu.vcd`，13,719,979,263 字节，SHA256 `8cecd8f83f82b3acdb9574568e63cf1d2fe543dbb119c5ce37c56ec96832c574`，`complete=true`。
  - `run/wave_full/control-nobubble-nemu.vcd`，11,252,348,095 字节，SHA256 `53271ab465df45ee312744861a5142202d742aa4876aa8df78b0d5b1208a6787`，`complete=true`。
- 关键窗口（交付派生文件，位于 `run/wave/`）：
  - 触发：`run/wave/itlb-port2-deadlock-nemu_window.vcd`，cycles 40830..40930（time 81660..81860），12,881 字节，SHA256 `139028c0efa2bd6985d7b1221e1254ce66dcbc8052a26deeba0b343447dbb89f`；事件文本 `run/wave/text/itlb-port2-deadlock-nemu_events.txt`，6,467 字节，SHA256 `7b86c027dd677782eb05e1744bfd039d4ef9336c6dc780c76f952e550f44ef60`。
  - 对照：`run/wave/control-nobubble-nemu_window.vcd`，cycles 40760..40860（time 81520..81720），9,932 字节，SHA256 `29140817ff2cda86ea1ab8d7b025ef2a5150189a008f247617c2032e890945e6`；事件文本 `run/wave/text/control-nobubble-nemu_events.txt`，2,941 字节，SHA256 `3f99cd69b84691e51fd1c746a89cf1c8e1a31a30e22fc5a684303e747cc14ea7`。
- 关键窗口是选定信号的派生 VCD，不是对完整文件的二进制裁剪；完整波形在分析/报告完成后由 `purge_full_waves.py` 清理，路径、字节数、SHA256、`complete` 及清理元数据保留在 `run/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与各 run 结果中。

## 触发 run：`itlb-port2-deadlock-nemu`

### 关键周期（波形周期）

| 周期 | IFU `mmio_state` | port2 / PTW 事件 | 关键信号值 | 解释 |
|---|---|---|---|---|
| 40905 | 4 (`m_sendTLB`) | port2 请求 fire | `io_requestor_2_req_valid=1`、`req_ready=1`；`io_iTLBInter_req_valid=1`、`ready=1`；`f3_pc_0=0x100010006`、`f3_paddrs_0=0x80007006`、`f3_req_is_mmio=1`、`f3_itlb_pbmt=2` | 8 字节跨界取指在 IO 页触发 iTLB blocking 请求 |
| 40906 | 5 (`m_tlbResp`) | PTW 请求 fire 且 PTW 响应同周期有效 | `io_ptw_req_2_valid/ready=1/1`、`s2xlate=3`；`io_ptw_resp_valid=1`、`s2xlate=3`；`miss_req_v=1`、`miss_v=1`、`req_out_v_2=1`、`req_out_s2xlate_2=3`；`miss_req_s2xlate_reg=0`；`io_requestor_2_resp_valid=0`；IFU `io_iTLBInter_resp_ready=1`、`resp_valid=0` | `miss_req_s2xlate_reg` 仍为上一笔请求遗留的 0，与响应 `s2xlate=3` 不相等，按 `TLB.scala:640` 的 `hit` 表达式为 false，PTW 响应被拒绝 |
| 40907 | 5 (`m_tlbResp`) | 请求状态清掉但 miss 保持 | `miss_req_v=0`、`miss_v=1`、`miss_req_s2xlate_reg=3`、`req_out_v_2=1`、`io_requestor_2_resp_valid=0`、`io_iTLBInter_resp_valid=0`、`io_iTLBInter_resp_ready=1`；`f3_valid=1`、`f3_ready=0` | `miss_req_s2xlate_reg` 此时才更新为 3；合法响应已被丢弃，没有新的 PTW 请求，`miss_v` 与 `req_out_v_2` 无法清除 |
| 40907..55863 | 5 (`m_tlbResp`) | 无响应 | `mmio_state` 保持 5 到波形结束；`io_iTLBInter_resp_valid=0`、`resp_ready=1`；`req_out_v_2=1`、`miss_v=1` | IFU 永久等待 iTLB 响应，前端死锁 |

### 提交、控制与中断

- 最后一个有 `commit_v` 的周期是 40858（lane 3..7 提交 `0x10000f1c0`、`0x10000f1c4`、`0x10000f1c8`、`0x10000f1d0`、`0x10000fffc`）；从 40900 到波形结束 55863 没有任何 `commit_v` 为 1 的周期。
- cycle 40800 之后 `io_redirect_valid`、`flushVec_0..3`、`io_ftqInter_fromFtq_redirect_valid`、`mmio_redirect`、`mmioF3Flush`、`flushPipe_0..2`、`io_sfence_valid`、`io_exception_valid`、`exceptionHappen` 均无有效跳变，排除异常、flush 或重定向导致停住。
- 目标 PC `0x80001234` 在 cycle 32230..32233 由 lane 7 真实提交（`commit_v=1`）；自动分析初版在 cycle 32218..32225 的 `debug_pc` lane 5 看到的 `0x80001234` 并无 `commit_v` 门控，属于历史/未提交槽位，不作为提交证据。
- 日志 `ABORT at pc = 0x80001234` 来自 ROB difftest trap event 的 PC 选择（`Rob.scala:1650-1660` 的 `PriorityMux(wpc.zip(trapVec))`，当 trapVec 全 false 时取默认/末槽位值），并非实际停住的取指 PC；波形中实际等待响应的取指 PC 为 `0x100010006`（PA `0x80007006`）。
- 触发 run 波形 UART `uart_out_valid` 恒为 0，与日志无 `OK` 输出一致。
- 周期偏移：issue 表格的 40851/40852/40853 分别对应波形 40905/40906/40907（固定偏移 +54）；日志 `cycleCnt=55809` 与波形最后周期 55863 的差值也是 54。

## 对照 run：`control-nobubble-nemu`

### 关键周期（波形周期）

| 周期 | IFU `mmio_state` | port2 / PTW 事件 | 关键信号值 | 解释 |
|---|---|---|---|---|
| 40787 | 4 (`m_sendTLB`) | port2 请求 fire | `io_requestor_2_req_valid/ready=1/1`；`io_iTLBInter_req_valid/ready=1/1` | 请求发出 |
| 40788 | 5 (`m_tlbResp`) | PTW 请求 fire，响应尚未到达 | `io_ptw_req_2_valid/ready=1/1`、`s2xlate=3`；`io_ptw_resp_valid=0`；`miss_req_v=1`、`miss_v=1`、`miss_req_s2xlate_reg=0` | 本周期无同周期响应，`miss_req_s2xlate_reg` 保持 0 |
| 40789 | 5 (`m_tlbResp`) | PTW 响应到达，hit 成功 | `io_ptw_resp_valid=1`、`s2xlate=3`；`miss_req_s2xlate_reg=3`；`miss_req_v=0`、`miss_v=1`、`req_out_v_2=1`；`io_requestor_2_resp_valid=1`、`resp_ready=1`；`io_iTLBInter_resp_valid=1`、`resp_ready=1`；响应 paddr `0x80007008` | `miss_req_s2xlate_reg` 已在本拍前更新为 3，与响应 `s2xlate=3` 相等，`hit=true`，响应成功返回 IFU |
| 40790 | 6 (`m_sendPMP`) | 响应完成 | `io_ptw_resp_valid=0`、`miss_v=0`、`req_out_v_2=0` | FSM 继续前进 |
| 40791 | 7 (`m_pmpResp`) | — | — | PMP 检查响应状态 |
| 40792 | 8 (`m_resendReq`) | — | — | 重新发出 MMIO 请求 |
| 40793 | 9 (`m_waitResendResp`) | — | — | 等待重发请求响应 |
| 40834..40844 | 10 (`m_waitCommit`) | — | `mmio_redirect` 在 40834 置 1、40835 清 0；40845 进入 11 (`m_commited`)，40846 回到 0 (`m_idle`) | 本次 MMIO 取指完成并重定向 |
| 40961..41237 | 0 (`m_idle`) | — | — | 最终空闲到波形结束 |

### 提交、UART 与结束状态

- 事件后提交恢复：cycle 40840..40844 提交 `0x100010006`，40896..40900 提交 `0x10001000a`，40952..40959 提交 `0x10001000c`，40968 提交 `0x800012c0`；最终 cycle 41231..41235 提交 `0x800012e4`，与日志 `HIT GOOD TRAP at pc = 0x800012e4` 一致。
- UART：`uart_out_valid` 在 cycle 41069 输出 `0x4f`（`O`）、41134 输出 `0x4b`（`K`）、41199 输出 `0x0a`（`\n`），共 3 个字符 `OK\n`，与日志一致。
- `io_exception_valid`、`exceptionHappen` 全波形无有效跳变；仅有预期的 MMIO 重定向，无异常进入。
- 日志 `cycleCnt=41182` 与波形最后周期 41237 的差值为 55（固定偏移）。

## RTL 机制与源码对照（commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`）

- `src/main/scala/xiangshan/cache/mmu/TLB.scala:639`：`miss_req_s2xlate_reg = RegEnable(miss_req_s2xlate, io.ptw.req(idx).fire)`，只在 PTW 请求 fire 时锁存；`TLB.scala:640`：`hit` 使用 `miss_req_s2xlate_reg === io.ptw.resp.bits.s2xlate` 与 `io.ptw.resp.valid` 共同判定。
- 触发 run 中 port 2 的 PTW 请求与 PTW 响应在 cycle 40906 同周期发生：`RegEnable` 在该周期仍输出旧值 0，而 `io.ptw.resp.bits.s2xlate=3`，因此 `hit=false`；`TLB.scala:651-687` 的响应 refill/清 `miss_v` 条件不满足，而 `miss_req_v` 由 `ValidHoldBypass` 路径在请求完成后清零，留下 `miss_v=1` 且无新请求。
- 对照 run 中响应晚一拍到 cycle 40789，此时 `miss_req_s2xlate_reg` 已更新为 3，`hit=true`，`TLB.scala:652-687` 正常回填并向 IFU 返回响应，`IFU.scala:778-801` 的 `m_tlbResp` 状态得以退出。
- `src/main/scala/xiangshan/frontend/IFU.scala:660-662` 状态编码：0=`m_idle`、1=`m_waitLastCmt`、2=`m_sendReq`、3=`m_waitResp`、4=`m_sendTLB`、5=`m_tlbResp`、6=`m_sendPMP`、7=`m_pmpResp`、8=`m_resendReq`、9=`m_waitResendResp`、10=`m_waitCommit`、11=`m_commited`。
- `src/main/scala/xiangshan/frontend/Frontend.scala:177-180`：IFU 的 `io.iTLBInter` 连接到 iTLB requestor last（blocked port，注释说明 mmio 可能需要 re-tlb）。

## 一致性检查（C1–C7）

| 检查 | 触发 run (`itlb-port2-deadlock-nemu`) | 对照 run (`control-nobubble-nemu`) |
|---|---|---|
| C1 reproduced & RTL bug | pass：reproduced=true，is_rtl_bug=true | pass：reproduced=true，is_rtl_bug=true |
| C2 target PC 解析 | pass：日志 PC 0x80001234；波形实际停住取指 PC 0x100010006 / PA 0x80007006 | pass：目标 PC 0x800012e4 已解析 |
| C3 target PC 在反汇编 | pass：`case/programs/disasm/itlb-port2-deadlock.disasm` 中 `80001234: ld t3,0(t0)` | pass：`case/programs/disasm/control-nobubble.disasm` 中 `800012e4: .word 0x0000006b` |
| C4 target PC 在波形 | pass：cycle 32230..32233 lane 7 `commit_v=1` 提交 0x80001234 | pass：cycle 41231..41235 `commit_v=1` 提交 0x800012e4 |
| C5 trap/结束语义 | pass：无异常进入（`io_exception_valid`/`exceptionHappen` 为 0），死锁不是 trap | pass：无异常进入，最终提交 0x800012e4 与 HIT GOOD TRAP 一致 |
| C6 报告现象与波形机制 | pass：40906 `miss_req_s2xlate_reg=0` vs `ptw_resp.s2xlate=3` 导致 hit 失败，`miss_v=1`、`req_out_v_2=1`、IFU 停在 `m_tlbResp`，40858 后无提交 | pass：40789 响应到达时 reg=3 匹配 s2xlate=3，resp2 有效，FSM 5→6→7→8→9→10→11 恢复，提交恢复并最终 good trap |
| C7 UART | pass：`uart_out_valid` 恒 0，无 OK，与日志一致 | pass：41069/41134/41199 输出 `O`/`K`/`\n` 即 `OK\n`，与日志一致 |

矛盾项：无（`contradictions: []`）。未验证项：未单独重跑 `--no-diff` 模式；实际 EMU 配置为 1-core `KunminghuV2Config` / `EMU_THREADS=0` / `WITH_CONSTANTIN=0`，与 issue 描述的 `EMU_THREADS=8` / `WITH_CONSTANTIN=1` 不同；自动脚本初版目标 PC anchor 命中未提交的历史 lane，本报告已按 `commit_v` 门控与 07 文档人工复核修正。

## 限制

- 关键窗口 VCD 是选定信号的派生文件，只保留事件附近周期；完整波形已按策略清理，保留路径、大小、SHA256 和清理元数据。
- 波形周期与日志 `cycleCnt` 存在固定偏移（触发 +54、对照 +55）；issue 表格周期与波形周期偏移触发为 +54。
- `--no-diff` 模式的预期签名（触发 `EXCEEDING CYCLE/INSTR LIMIT`、对照 `HIT GOOD TRAP`）未在本次重跑，报告中仅作为 issue 记录引用。
