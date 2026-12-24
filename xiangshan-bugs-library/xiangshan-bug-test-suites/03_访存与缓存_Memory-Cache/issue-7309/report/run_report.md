# #7309 带程序复现 · reproduced

核心bug:iTLB blocked port 2 在 HS→VS 模式切换后同一周期同时发生 io.ptw.req(2).fire 与旧请求 PTW 响应到达时，用仍为 0（noS2xlate）的陈旧 miss_req_s2xlate_reg 与新响应 s2xlate=3 比较，误判 hit=false 而清除 miss_req_v、保留 miss_v=1，且不再发出 PTW 请求，导致 IFU 永久停留在 m_tlbResp、前端死锁。

原始 difftest 判定：触发运行 `No instruction of core 0 commits for 15000 cycles, maybe get stuck` → `Core 0: ABORT at pc = 0x80001234`（instrCnt = 61,186，cycleCnt = 55,809，exit code 1）；对照运行 UART `OK` → `Core 0: HIT GOOD TRAP at pc = 0x800012e4`（instrCnt = 61,198，cycleCnt = 41,182，exit code 0）。

- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（kunminghu-v2，2026-12-10，`fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`）
- EMU 配置：`KunminghuV2Config`，1 core，trace-enabled（`artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd`，内嵌 marker `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`）
- 参考模型：`artifacts/references/ready-nemu.so`（NEMU commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，取自 ready-to-run@05f8ea688bfae924d1189edd8aaec05b5e2f5ab8 提交说明；共享库无内嵌 marker）
- 程序：`case/programs/bin/itlb-port2-deadlock.bin`（触发，FETCH_BUBBLE=1）与 `case/programs/bin/control-nobubble.bin`（对照，FETCH_BUBBLE=0），原始附件 raw BIN，重建 ELF/disasm 由宏展开 `.s` 生成且重建 BIN 与原始 BIN 逐字节一致
- 运行数：2（触发 + 对照，均为 NEMU difftest；`--no-diff` 两条命令未单独重跑）
- 反汇编：`case/programs/disasm/itlb-port2-deadlock.disasm`、`case/programs/disasm/control-nobubble.disasm`

## 运行结果

### 触发：`itlb-port2-deadlock.bin`（NEMU difftest）

- 命令：`artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd -i case/programs/bin/itlb-port2-deadlock.bin --diff artifacts/references/ready-nemu.so -C 200000 --dump-wave-full --wave-path=run/wave_full/itlb-port2-deadlock-nemu.vcd`
- 日志：`run/runs/itlb-port2-deadlock-nemu/emu.log`
- 结果：第 4 行 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`；第 8 行 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`；第 187 行 `Core 0: ABORT at pc = 0x80001234`；第 188 行 `Core-0 instrCnt = 61,186, cycleCnt = 55,809, IPC = 1.096346`
- 退出码：1；耗时 1667.376 s；无 difftest mismatch
- 完整波形：`run/wave_full/itlb-port2-deadlock-nemu.vcd`（13,719,979,263 字节，SHA256 `8cecd8f83f82b3acdb9574568e63cf1d2fe543dbb119c5ce37c56ec96832c574`，complete=true）

### 对照：`control-nobubble.bin`（NEMU difftest）

- 命令：`artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd -i case/programs/bin/control-nobubble.bin --diff artifacts/references/ready-nemu.so -C 200000 --dump-wave-full --wave-path=run/wave_full/control-nobubble-nemu.vcd`
- 日志：`run/runs/control-nobubble-nemu/emu.log`
- 结果：UART 输出 `OK`；`Core 0: HIT GOOD TRAP at pc = 0x800012e4`；`Core-0 instrCnt = 61,198, cycleCnt = 41,182, IPC = 1.486038`
- 退出码：0；耗时 1143.384 s；无 difftest mismatch
- 完整波形：`run/wave_full/control-nobubble-nemu.vcd`（11,252,348,095 字节，SHA256 `53271ab465df45ee312744861a5142202d742aa4876aa8df78b0d5b1208a6787`，complete=true）

## RTL 分析

issue 描述的机制与 RTL 源码（`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`）一致：

- `src/main/scala/xiangshan/frontend/Frontend.scala:177-180`：blocked port 2（`handle_block`）使用独立 iTLB 请求通道（`itlb.io.requestor.last <> ifu.io.iTLBInter`）；`IFU.scala:778-801`：8 字节跨行且不可缓存的非 RVC 指令会进入 `m_sendTLB → m_tlbResp`，等待 `iTLBInter.resp.fire`。
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:639-640,646-648,651-652`：`miss_req_s2xlate_reg = RegEnable(miss_req_s2xlate, io.ptw.req(idx).fire)`；响应 `hit` 判定比较 `miss_req_s2xlate_reg === io.ptw.resp.bits.s2xlate`；`miss_v = ValidHoldBypass(miss_wire, resp(idx).fire, flush_pipe(idx))`；`miss_req_v = ValidHoldBypass(..., io.ptw.req(idx).fire || resp(idx).fire, ...)`；`resp(idx).valid := req_out_v(idx) && !(miss_v && portTranslateEnable(idx))`。
- `TLB.scala:691-695`：`ptw_req.valid := miss_req_v`、`ptw_req.bits.s2xlate := miss_req_s2xlate`。

触发场景：HS 态旧 PTW 请求以 `s2xlate=0` 发出后切换到 VS 态，同一周期 port 2 发出新请求（`io.ptw.req(2).fire`，`resp_s2x=3`）且旧请求 PTW 响应返回。由于 `miss_req_s2xlate_reg` 仍锁存旧值 0，与新响应 `s2xlate=3` 比较不相等，`hit=false`：`miss_req_v` 被清除（不再重发 PTW 请求），但 `miss_v` 仍保持 1，`resp2_v` 恒为 0，IFU 卡在 `m_tlbResp`，前端无法继续取指，NEMU difftest 因 15000 周期无提交而 ABORT。对照镜像用等长 `addi t4,t4,1` 替代 `FETCH_BUBBLE` 的 `jal zero,1f`，使 PTW 响应晚一拍到达，避开同周期冲突，程序正常完成并打印 `OK`/`HIT GOOD TRAP`。

## AI 语义复核

- 判定：`verdict = reproduced`，`reproduced = true`，`is_rtl_bug = true`，`deliver = true`，`program_reproduced = true`，`deterministic_verdict = reproduced`。
- 预期与观测逐项一致：触发镜像命中 issue 给定的 no-commit 看门狗文本、`ABORT at pc = 0x80001234`、`instrCnt = 61,186`、`cycleCnt = 55,809`；对照镜像命中 UART `OK`、`HIT GOOD TRAP at pc = 0x800012e4`、`instrCnt = 61,198`、`cycleCnt = 41,182`。
- 排他性：两次运行使用同一 EMU（commit/config/cores 均验证匹配）、同一参考模型与同一启动配置，仅程序宏 `FETCH_BUBBLE` 不同；对照正常完成排除环境、参考模型和装载问题。触发运行无 difftest mismatch、无异常 trap，ABORT 由前端死锁导致的 15000 周期无提交看门狗触发，与 RTL 缺陷机制一致。
- 注意：`run_emu.py` 将触发运行 `base_outcome` 归类为 `unknown_exit`（其结果正则未覆盖 `ABORT` 文本），但原始日志与 issue 预期完全匹配；`--no-diff` 命令未单独重跑，其预期签名保留在 `case/issue.json`。

## 结论

在匹配的 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（KunminghuV2Config，1 core，trace-enabled EMU）上，issue 附件原始程序稳定复现 iTLB blocked port 2 同周期 PTW 响应与模式切换冲突导致的前端死锁，且对照程序正常通过；确认是运行时 RTL bug，满足交付条件。波形分析见 `report/wave_analysis_report.md`（`bug_consistency.verdict` 以该报告与 `run/result.json:wave` 为准）。
