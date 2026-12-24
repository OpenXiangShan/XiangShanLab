# #7308 波形分析 · PASS（consistent / high）

## 结论

- 波形一致性判定：`bug_consistency.verdict = consistent`，`confidence = high`，`status = pass`，`contradictions = []`。
- 分析工具：`wavekit 0.8.3`，时钟 `TOP.clock`，posedge 采样，所有周期号为 `TOP.clock` 上升沿采样周期。
- 核心结论：主运行 `sinval-port2-deadlock.bin-nemu` 的完整波形精确复现 issue 描述的微架构死锁链——iTLB port 2（IFU MMIO 重翻译口）在 cycle 6633 发生 miss，cycle 6634 与 `sinval.vma` 的延迟 `flush_mmu` 同拍重试；`PTWFilter` 用陈旧的 `tlb_req(2).valid` 去重丢弃该重试，且 flush 只清队列状态不清 `tlb_req.valid`；cycle 6635 起 `miss_v=1`、`miss_req_v=0`、无 PTW 请求/响应，IFU 停在 `m_tlbResp`，核心永久死锁。
- 日志中的 `ABORT at pc = 0x800000cc` / `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc` 不是死锁时的取指或异常 PC；波形显示 cycle 6640 最后提交为 `0x800003c0`（`jal x0, 0x80020ffe`），cycle 6641 起 ROB `commitValid` 全 0，`difftest_trap_hasTrap=0` 全程，`difftest_trap_pc` 逐周期等于 ROB lane 1 的陈旧 `debug_pc = 0x800000cc`（页表初始化循环中的 `addi t0,t0,8`）。
- 两个对照运行与 issue 预期完全一致：`control-pma.bin-nemu` 不进入 MMIO 重翻译路径，`control-delay50.bin-nemu` 的 `flush_mmu` 早于 port 2 miss 6 拍使 PTW 正常返回；两者均输出 `PASS` 并在 `pc = 0x800003d8` 命中 good trap。

## 分析对象与环境

| 项目 | 值 |
|---|---|
| Issue | XiangShan kmhv2 #7308 |
| RTL commit | `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（内嵌/运行期 marker `f2145ad6dd, dirty: 0`） |
| EMU | `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`，sha256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346` |
| 配置 | `KunminghuV2Config`，1 core，trace=VCD，difftest=1（主 run 与对照带 NEMU；另有无 difftest 运行） |
| 参考模型 | NEMU `ready-nemu.so`，sha256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20` |
| 程序 | `sinval-port2-deadlock.bin`（主）、`control-pma.bin`、`control-delay50.bin` |

四个运行的完整波形均保存在 `run/wave_full/`，分析完成后按政策清理并在 `report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/result.json` 中保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason`。交付包不包含 `run/wave_full/**`。

| Run | 完整波形（分析时位于 `run/wave_full/`） | 分析周期窗口 | 终点 | 日志结论 |
|---|---|---|---|---|
| `sinval-port2-deadlock.bin-nemu` | `sinval-port2-deadlock.bin-nemu.vcd`（3,986,677,554 B，sha256 `d88c9559…d517d24e6`） | 6000..21646 | ABORT | `Core 0: ABORT at pc = 0x800000cc`，instrCnt 5,146，cycleCnt 21,592 |
| `sinval-port2-deadlock.bin-nodiff` | `sinval-port2-deadlock.bin-nodiff.vcd`（5,392,589,990 B，sha256 `a4ecf63a…6069b873`） | 6000..30055 | cycle limit | `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`，instrCnt 5,146，cycleCnt 30,000 |
| `control-pma.bin-nemu` | `control-pma.bin-nemu.vcd`（1,576,554,656 B，sha256 `b8b81e23…6614f98b`） | 5500..7120 | good trap | `HIT GOOD TRAP at pc = 0x800003d8`，instrCnt 5,203，cycleCnt 7,065 |
| `control-delay50.bin-nemu` | `control-delay50.bin-nemu.vcd`（1,588,080,746 B，sha256 `9ddb0792…be78c86`） | 5500..7188 | good trap | `HIT GOOD TRAP at pc = 0x800003d8`，instrCnt 5,203，cycleCnt 7,133 |

## 覆盖范围

- 自动脚本窗口：4 个 run 的 `run/wave/*_window.vcd` 覆盖 cycles 5790..6430（关键提交与目标 PC 追踪）。
- 手工深度追踪：使用 `wavekit` 直接从 `run/wave_full/` 的完整 VCD 读取周期级信号，覆盖 iTLB、PTWFilter（`inner_itlbRepeater1`）及其 `flush_delay`、IFU、FTQ、IBuffer、ROB、CSR、HCSR、UART 与 difftest trap/commit 总线，共 274 个信号声明；主 run 追踪 6000..21646，nodiff 追踪 6000..30055，两个 control 追踪 5500..7120 / 5500..7188。
- `run/wave/*_window.vcd` 是 wavekit 生成的选定信号派生 VCD，不是完整波形的二进制截断；完整波形在 `run/wave_full/` 中仅用于分析。

## 主运行关键时间线（`sinval-port2-deadlock.bin-nemu`）

| Cycle | 事件与观测值 |
|---|---|
| 6589 | FTQ 向 IFU 送出跨页取指 `0x80020ffe`；`f3_valid=1`、`f3_ready=0`、`f3_req_is_mmio=1`、`f3_itlb_pbmt=1`（PBMT=NC）、`f3_pc_0=0x80020ffe`、`f3_pc_1=0x80021000`、`f3_resend_vaddr=0x80021000` |
| 6590 | IFU `mmio_state=m_sendReq(2)`，`io_uncacheInter_toUncache_valid=1`，地址 `0x80020ffe` |
| 6591..6631 | `mmio_state=m_waitResp(3)`，等待 uncache 返回 |
| 6631 | `io_uncacheInter_fromUncache_valid=1`，`data=0xf06f`（跨页指令首 16 位）；`needResend=1` |
| 6632 | `mmio_state=m_sendTLB(4)`、`mmio_has_resend=1`；`io_iTLBInter_req_valid=1`、`vaddr=0x80021000`；iTLB port 2 `io_requestor_2_req_valid=1`、`ready=1`、`vaddr=0x80021000`；同拍 ROB lane 0 提交 `0x800003bc`/`0x16028073`（`sinval.vma t0, zero`）；iTLB `io_sfence_valid=1`，`io_sfence_bits_flushPipe=0`、`io_flushPipe_2=0` |
| 6633 | `mmio_state=m_tlbResp(5)`；iTLB `miss_wire=1`、`miss_v=1`、`miss_req_v=1`、`io_ptw_req_2_valid=1`、`vpn=0x80021`、`s2xlate=0`；PTWFilter `io_tlb_req_2_valid=1`、`ready=1`；`flush_delay.REG=1` |
| 6634 | `flush_delay.io_out=1`（filter flush=1）；iTLB `flush_mmu=1`；`miss_req_v=1` 被 `miss_v && flush_mmu && !mmu_flush_pipe` 再武装，`io_ptw_req_2_valid=1`（重试）；filter `io_tlb_req_2_valid=1`（重试），但 `tlb_req_2_valid_last_REG=1`（cycle 6633 首请求已登记，vpn `0x80021`、s2xlate 0）、`canEnqueue=1`，`lastReqMatchVec_early(2)=1`；同拍 `do_enq=1`、`reqs_2_valid=1`、`counter=1` |
| 6635 | `miss_req_v=0`、`io_ptw_req_2_valid=0`；filter `tlb_req_2_valid_last_REG=0`、`reqs_2_valid=0`、`counter=0`、`enqPtr=0`、`issPtr=0`（flush 清空队列；重试被去重丢弃）；`miss_v=1` 保持 |
| 6635..21646 | `miss_v=1`、`miss_req_v=0`、`io_ptw_req_2_valid=0`、`io_requestor_2_resp_valid=0`、`io_requestor_2_resp_bits_miss=1`；iTLB `io_ptw_resp_valid=0`（无 VPN `0x80021` 响应）；IFU `mmio_state=5`、`f3_valid=1`、`f3_ready=0`；FTQ `io_toIfu_req_valid=1`、`ready=0`、`startAddr=0x80000174`；IBuffer `io_in_valid=0` |
| 6640 | 最后一次提交：ROB lane 0 PC `0x800003c0`、instr `0x43f2006f`（`jal x0, 0x80020ffe`） |
| 6641..21646 | ROB 所有 lane `commitValid=0`；`difftest_commit_valid=0`；`difftest_trap_hasTrap=0`；`difftest_trap_pc=0x800000cc`（等于 ROB lane 1 陈旧 `debug_pc`）；无 trap、无 UART |

### PTWFilter 关键信号（主运行）

| Cycle | `io_tlb_req_2_valid` | `tlb_req_2_valid_last_REG` | `reqs_2_valid` | `do_enq` | `counter` | `flush_delay.io_out` | iTLB `miss_v` | iTLB `miss_req_v` |
|---|---|---|---|---|---|---|---|---|
| 6632 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 |
| 6633 | 1 | 0 | 0 | 0 | 1 | 0 | 1 | 1 |
| 6634 | 1（重试） | 1（首请求陈旧 valid） | 1 | 1 | 1 | 1（flush） | 1 | 1（重试） |
| 6635 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 |
| 6636..21646 | 0 | 0 | 0 | 0（6636 仅 port 0/1 的 `0x80000` 活动） | 0→1（6637-6683，port 0/1） | 0 | 1 | 0 |

注：cycle 6636 的 `do_enq=1`、6637 的 `issue_valid/issue_fire_fake=1`、6637..6683 的 `counter=1` 与 6683 的 `do_deq=1` 对应 iTLB port 0/1 对 VPN `0x80000` 的取指流，与 port 2 的 `0x80021` 无关；PTW 对 `0x80021` 的请求/响应全程为 0。

## 因果链与 RTL 源码对应（commit `f2145ad6dd`）

1. **iTLB port 2 是 IFU 的 MMIO 阻塞重翻译口。**
   `src/main/scala/xiangshan/frontend/Frontend.scala:177-191`：`itlb` 端口配置为 `Seq.fill(PortNumber)(false) ++ Seq(true)`，最后一个 requestor（port 2）连接 `ifu.io.iTLBInter`（注释 `mmio may need re-tlb, blocked`）；`itlbRepeater1 = PTWFilter(itlbParams.fenceDelay, itlb_ptw, sfence, tlbCsr, l2tlbParams.ifilterSize)`。
2. **跨页非缓存取指触发 IFU MMIO 重翻译。**
   `src/main/scala/xiangshan/frontend/IFU.scala:660-668, 764-781, 873, 893`：`mmio_state` 状态机在 uncache 返回后计算 `needResend = !isRVC && f3_paddrs(0)(2,1) === 3.U && !ExceptionType.hasException(exception)`，进入 `m_sendTLB` 并在 `io.iTLBInter.req.valid := (mmio_state === m_sendTLB) && f3_req_is_mmio` 时向 iTLB 发 `0x80021000` 请求；随后在 `m_tlbResp` 等待 `io.iTLBInter.resp`，并有 `assert(!io.iTLBInter.resp.bits.miss, "blocked mode iTLB miss when resp.fire")`。波形 cycle 6632 的 `mmio_state=4`/`io_iTLBInter_req_valid=1`、cycle 6633 起 `mmio_state=5` 与源码一致。
3. **iTLB 延迟 `flush_mmu` 与 `miss_req_v` 重试。**
   `src/main/scala/xiangshan/cache/mmu/TLB.scala:66-70, 84, 642-651, 692-693`：`val sfence = DelayN(io.sfence, q.fenceDelay)`；`flush_mmu = sfence.valid || ...`；`mmu_flush_pipe = sfence.valid && sfence.bits.flushPipe`（Svinval 的 `sinval.vma` 不 flush pipe）；`miss_req_v = ValidHoldBypass(miss_wire || (miss_v && flush_mmu && !mmu_flush_pipe), io.ptw.req(idx).fire || resp(idx).fire, flush_pipe(idx))`；`resp(idx).valid := req_out_v(idx) && !(miss_v && portTranslateEnable(idx))`；`ptw_req.valid := miss_req_v`。波形中 iTLB `fenceDelay=2`：`io_sfence_valid=1@6632` → `flush_delay.REG=1@6633` → `flush_delay.io_out=1`/`flush_mmu=1@6634`；`io_sfence_bits_flushPipe=0` 且 `io_flushPipe_2=0`，故 `mmu_flush_pipe=0`，`miss_req_v` 在 6634 被再武装并产生一次重试。
4. **PTWFilter 的 flush 不清理 `tlb_req.valid`，去重逻辑丢弃重试。**
   `src/main/scala/xiangshan/cache/mmu/Repeater.scala:378, 469, 493-502, 548-550, 566-569, 592, 629-639`：
   - `flush = DelayN(io.sfence.valid || ..., FenceDelay)`；
   - `lastReqMatchVec_early = io.tlb.req.map(a => tlb_req.map{ b => b.valid && b.bits.vpn === a.bits.vpn && canEnqueue && b.bits.s2xlate === a.bits.s2xlate})`；
   - `tlb_req(i).valid := GatedValidRegNext(io.tlb.req(i).valid && !(ptwResp_valid && ptwResp_hit(...)) && !Cat(lastReqMatchVec_early(i)).orR, init = false.B)`；
   - `io.tlb.req.map(_.ready := canEnqueue_fake)`；
   - `when (flush) { v.map(_ := false.B); deqPtr := 0.U; enqPtr := 0.U; issPtr := 0.U; ptwResp_valid := false.B; mayFullDeq := false.B; mayFullIss := false.B; counter := 0.U; inflight_counter := 0.U }`——不包含 `tlb_req(i).valid`。
   波形 cycle 6633 首请求使 filter 在 6634 持有 `tlb_req(2).valid=1`（vpn `0x80021`、s2xlate 0）；cycle 6634 `flush=1` 且 iTLB 重试 `io_tlb_req_2_valid=1`，`lastReqMatchVec_early(2)` 因陈旧 `tlb_req(2).valid` 为 1 而命中，导致 6635 `tlb_req(2).valid=0`；同拍 flush 清空队列 `counter/enqPtr/issPtr=0`，首请求也被丢弃。此后 iTLB `miss_v=1` 但 `miss_req_v=0`，不再向 PTW 发请求，PTW 也无 `0x80021` 响应，死锁成立。
5. **架构与 difftest 观测。**
   `src/main/scala/xiangshan/backend/rob/Rob.scala:1644-1661`：`trapVec = commitValid && info.basicDebug.isXSTrap`，`hitTrap = trapVec.reduce(_ || _)`，`trapPC = PriorityMux(wpc.zip(trapVec))`。主运行全程 `isXSTrap=0`、`hasTrap=0`，`trap_pc` 只是跟随 ROB lane 1 的陈旧 `debug_pc`；`mcause/scause/vscause=0`、`mepc=0x800001ac`（6392 起不变）、`mtval=0`、`mstatus=0xa00000080`、`privilegeMode=1`、`satp=0x8000000000080005`、`virtMode=0`、`hgatp/vsatp=0`。

## 前端/后端背压与阻塞信号（主运行）

| 观察点 | 值/区间 | 说明 |
|---|---|---|
| IFU `f3_valid` / `f3_ready` | 1 / 0，6589..21646 | 跨页取指卡在 f3 |
| IFU `mmio_state` | 0→2@6590→3@6591→4@6632→5@6633..21646 | 停在 `m_tlbResp(5)` |
| IFU `io_toIbuffer_valid` | 0，6538..21646 | 无法向 IBuffer 送指令 |
| IFU `io_iTLBInter_resp_valid` / `resp_bits_miss` | 0 / 1，6633..21646 | iTLB 无响应且 miss 位为 1 |
| FTQ `io_toIfu_req_valid` / `ready` / `startAddr` | 1 / 0 / `0x80000174`，6589..21646 | FTQ 请求被反压 |
| IBuffer `io_in_valid` / `io_in_ready` | 0 / 1，6538..21646 | IBuffer 无新输入 |
| ROB `commitValid_0..7` | 全 0，6641..21646 | 最后提交 6640 lane 0 `0x800003c0` |
| ROB `io_redirect_valid` | 最后为 1@6401，之后全 0 | 无新重定向 |
| FTQ `io_flushOut_valid` | 最后为 1@6322，之后全 0 | 无新 flushOut |
| UART `difftest_uart_out_valid` | 全程 0 | 未打印 PASS |

## ABORT/limit PC `0x800000cc` 的解释

- `0x800000cc` 在 `case/programs/disasm/sinval-port2-deadlock.disasm` 中是页表初始化循环的 `addi t0,t0,8`，早期已提交；不是死锁时的取指 PC。
- 主运行 cycle 6640 最后提交为 `0x800003c0`（`jal x0, 0x80020ffe`），cycle 6641 起所有 commitValid 为 0；`difftest_commit_pc` 在 6641 起为 `0x800000c8`（等于 ROB lane 0 `debug_pc`），`difftest_trap_pc` 在 6641 起恒为 `0x800000cc`（等于 ROB lane 1 `debug_pc`），`difftest_trap_hasTrap=0` 全程，`difftest_trap_code` 为陈旧值 `0x800070c0`。
- 因此 `ABORT at pc = 0x800000cc` 与 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc` 是 difftest trap 总线在无 trap 时输出的陈旧 ROB 调试值；实际卡死点是 `jal` 之后对 `0x80020ffe`/`0x80021000` 的跨页取指与 iTLB port 2 重翻译。

## 对照实验对比

| 观测项 | `sinval-port2-deadlock.bin-nemu`（主） | `control-pma.bin-nemu` | `control-delay50.bin-nemu` |
|---|---|---|---|
| PTE 属性/路径 | PBMT=NC，进入 IFU MMIO 重翻译 | PBMT=PMA，`f3_req_is_mmio=0`、`mmio_state=0` | PBMT=NC，进入 MMIO 重翻译 |
| `sinval.vma` 提交/`io_sfence_valid` | 6632 | 6599、6632 | 6625 |
| `flush_mmu`（延迟 2 拍） | 6634 | 6601、6634 | 6627 |
| port 2 请求 `io_requestor_2_req_valid` | 6632 | 无（全程 0） | 6632 |
| port 2 miss `miss_wire`/`miss_v` 起始 | 6633（`miss_v` 持续到 21646） | 无（全程 0） | 6633（`miss_v` 至 6679） |
| `flush_mmu` 与 miss/重试的相对时序 | 6634 与重试同拍 | 无 port 2 miss | 6627 早于 miss 6 拍 |
| 首次 PTW 请求 / 重试 | 6633 请求；6634 重试被 PTWFilter 去重丢弃 | 无 port 2 PTW 请求 | 6633 请求；6634 入队成功（`tlb_req_2_valid_last_REG=1`、`do_enq=1`） |
| VPN `0x80021` PTW 响应 | 无 | 无 | filter 6675/6678；iTLB 6676/6679；6679 `io_requestor_2_resp_valid=1`、`miss=0` |
| `miss_v` 清除 | 从不清除（6635..21646=1） | — | 6680 清零 |
| IFU 后续状态 | 6633..21646 `mmio_state=5`，`f3_ready=0` | 正常取指 | 6680→6→7→8→9→10→11→0（6726-6732），恢复取指 |
| UART | 无事件 | `PASS\n` @6817/6883/6949/7015/7081 | `PASS\n` @6885/6951/7017/7083/7149 |
| Trap | 无（`hasTrap=0`） | `hasTrap=1`@7117，`trap_pc=0x800003d8`，`trap_code=0x800070e0` | `hasTrap=1`@7185，`trap_pc=0x800003d8`，`trap_code=0x800070e0` |
| 日志终点 | ABORT @`0x800000cc`，instrCnt 5,146，cycleCnt 21,592 | HIT GOOD TRAP @`0x800003d8`，instrCnt 5,203，cycleCnt 7,065 | HIT GOOD TRAP @`0x800003d8`，instrCnt 5,203，cycleCnt 7,133 |

`control-delay50` 的 `oldMatchVec_last_REG_2` 在 6636..6679 为 1、filter `io_ptw_resp_valid` 于 6675/6678 响应、`do_deq` 于 6676/6679，说明 PTW 请求被正常受理并返回；这反证主运行中重试在 6634 被丢弃是死锁的直接原因，而非 PTW 本身不响应。

## 一致性检查

自动脚本生成的 C1-C7 检查保留在 `report/wave_analysis.json`：
- C1-C4：`pass`（reproduced+is_rtl_bug 触发强制分析；目标 PC 解析；目标 PC 在反汇编；目标 PC 在波形中观察到）。
- C5-C7：`unknown`（自动脚本未解析 trap CSR/UART/RESULT；本 issue 为死锁，无 trap、无 UART，非矛盾）。手工检查已覆盖：
  - R1.C13/R1.C14：无 trap、无 UART，`ABORT` PC 为陈旧 ROB lane 1 调试值；
  - R2.C9：nodiff 同链，limit PC 同为陈旧 ROB lane 1 值；
  - R3.C9/R3.C10、R4.C10：两个对照的 UART `PASS` 与 good trap 均已验证。

手工新增检查全部 `pass`：
- 主运行：R1.C8（IFU MMIO 重翻译请求 port 2）、R1.C9（port 2 miss 与 filter 首请求登记）、R1.C10（`sinval` flush 时序与 `flush_pipe=0`）、R1.C11（flush 同拍重试被 filter 去重丢弃）、R1.C12（永久 `miss_v=1`/`miss_req_v=0` 且无 PTW 响应）、R1.C13（IFU/FTQ/IBuffer/ROB 全链路背压）、R1.C14（陈旧 ABORT PC 与无 trap/无 UART）、R1.C15（Chisel 源码机制逐项对应）。
- nodiff：R2.C8（相同死锁链）、R2.C9（陈旧 limit PC）。
- control-pma：R3.C8（无 port 2 路径）、R3.C9（PASS 与 good trap 波形）、R3.C10（与 issue 对照预期一致）。
- control-delay50：R4.C8（`flush_mmu` 早于 miss 6 拍）、R4.C9（PTW 响应清除 `miss_v` 并恢复 IFU）、R4.C10（PASS 与 good trap 波形）。

未验证项：C5/C6/C7 自动脚本项（如上，非阻塞）；`Rob.scala:1657-1658` 中 `PriorityMux` 在 `hasTrap=0` 时选择 lane 1 的内部优先级未用波形以外手段证明（波形实测 `difftest_trap_pc` 逐周期等于 ROB lane 1 `debug_pc` 且 `hasTrap=0`）。矛盾项：无。

## 未覆盖与限制

- 手工深度追踪读取关键控制/数据信号，未读取全部网表信号；control 运行未做逐指令全量追踪。
- 完整波形在 `run/wave_full/` 中分析后清理，元数据保留；交付包仅包含 `run/wave/` 派生关键窗口与报告。
- 本 issue 为内部微架构死锁，未进行 RISC-V 规范分析；判定不依赖规范条文。

## 完整波形清理说明

收尾阶段由 `scripts/finalize_repro.py` 调用 `scripts/purge_full_waves.py` 清理 `run/wave_full/**`，并在 `report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/result.json` 与各 run 的 `run/runs/*/result.json` 中写入 `purged=true`、`purged_at`、`purge_reason` 及原路径/字节数/SHA256/`complete`；`run/wave_full/**` 不会进入交付包、`manifest.json` 或 `SHA256SUMS`。
