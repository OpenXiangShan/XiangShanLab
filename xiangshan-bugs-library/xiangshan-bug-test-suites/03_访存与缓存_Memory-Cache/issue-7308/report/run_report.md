# #7308 带程序复现 · reproduced

核心bug:跨页非缓存取指在 iTLB port 2 的 miss 请求被 `sinval.vma` 的延迟 `flush_mmu` 同拍重试时，PTWFilter 用陈旧的 `tlb_req(2).valid` 去重将其丢弃且 flush 不清理该 valid，导致 iTLB 永久保持 `miss_v=1`/`miss_req_v=0`、无 PTW 响应，IFU 卡在 `m_tlbResp` 并令核心永久死锁。

## 结论

- 复现判定：`verdict = reproduced`，`reproduced = true`，`program_reproduced = true`，`is_rtl_bug = true`，`deliver = true`。
- 语义复核：`semantic_verdict = matches_issue`，`issue_validity = valid`，`confidence = 0.99`。
- 确定性证据：`deterministic_verdict = reproduced`，`deterministic_evidence = nemu_stuck_abort_and_nodiff_cycle_limit`。
- 波形分析：`report/wave_analysis.json` 中 `status = pass`、`bug_consistency.verdict = consistent`、`confidence = high`，见 `report/wave_analysis_report.md`。

## 运行结果

| 运行 | 程序 | 参考模型 | 结果 | 关键日志 |
|---|---|---|---|---|
| `run/runs/sinval-port2-deadlock.bin-nemu/` | `case/programs/bin/sinval-port2-deadlock.bin` | NEMU | 复现（stuck + ABORT） | `emu.log` L9 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`；L187 `Core 0: ABORT at pc = 0x800000cc`；L188 `instrCnt = 5,146, cycleCnt = 21,592` |
| `run/runs/sinval-port2-deadlock.bin-nodiff/` | `case/programs/bin/sinval-port2-deadlock.bin` | 无（`--no-diff`） | 复现（cycle limit） | `emu.log` L27922 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`；L27923 `instrCnt = 5,146, cycleCnt = 30,000` |
| `run/runs/control-pma.bin-nemu/` | `case/programs/bin/control-pma.bin` | NEMU | 对照 PASS | `emu.log` L1 `PASS`；L27925 `Core 0: HIT GOOD TRAP at pc = 0x800003d8`；L27926 `instrCnt = 5,203, cycleCnt = 7,065` |
| `run/runs/control-delay50.bin-nemu/` | `case/programs/bin/control-delay50.bin` | NEMU | 对照 PASS | `emu.log` L1 `PASS`；L27925 `Core 0: HIT GOOD TRAP at pc = 0x800003d8`；L27926 `instrCnt = 5,203, cycleCnt = 7,133` |

四次运行均使用精确匹配 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`、`KunminghuV2Config`、1 core 的 trace-enabled EMU `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（sha256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`，内嵌/运行期 marker 均为 `SHA=f2145ad6dd, dirty: 0`），并采集完整波形（分析后清理，元数据见 `run/wave/wave_manifest.json` 与 `report/wave_analysis.json`）。参考模型为 `artifacts/references/ready-nemu.so`（sha256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`，provenance 已核验；其 NEMU commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5` 的 `commit_verified=false`，来自 ready-to-run 子模块 blob 关联）。EMU 构建选项与 issue 描述存在差异（本包 `EMU_THREADS=0`、VCD trace、`WITH_CONSTANTIN=0`；issue 为 `EMU_THREADS=8`、FST、`WITH_CONSTANTIN=1`），RTL commit/config/core 数匹配，记录为 warning。

### 期望与实际

- 期望：Sv39、`menvcfg.PBMTE=1`、Svinval 下，`sinval.vma t0, zero` 后跨页取指 `0x80020ffe`（跨入 `0x80021000`，`PTE.PBMT=NC`）完成第二页翻译并跳回 `train_done`，打印 `PASS`，在 `pc = 0x800003d8` 命中 `HIT GOOD TRAP`（instrCnt 5,203）；两个对照同样 PASS 并 good trap。
- 实际：主程序带 difftest 在 15,000 周期无提交后 `ABORT at pc = 0x800000cc`（instrCnt 5,146，cycleCnt 21,592）；`--no-diff` 在 `pc = 0x800000cc` 达到 cycle limit（instrCnt 5,146，cycleCnt 30,000）；两个对照均 PASS 并在 `pc = 0x800003d8` 命中 `HIT GOOD TRAP`（instrCnt 5,203，cycleCnt 7,065/7,133）。
- 日志中的 `0x800000cc` 不是死锁取指 PC：波形显示最后一次提交为 cycle 6640 的 `0x800003c0`（`jal x0, 0x80020ffe`），此后 ROB `commitValid` 全 0、`difftest_trap_hasTrap=0` 全程，`difftest_trap_pc=0x800000cc` 是 ROB lane 1 的陈旧 `debug_pc`（页表初始化循环 `addi t0,t0,8`）。

## RTL 分析

以下源码位置均对应 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（仓库相对路径）。

### 触发条件

1. 运行在 Sv39（`satp` 写入 Sv39 模式，`menvcfg` bit 62 `PBMTE=1`），页表项设置 `PBMT=NC`，并启用 Svinval。
2. 程序在 `0x80020ffe` 处执行 4 字节指令 `j 0x8000014c`，该地址跨入下一页 `0x80021000`；首 16 位 `0xf06f` 经 uncache 路径返回后，IFU 发现 `!isRVC && f3_paddrs(0)(2,1) === 3.U` 且无异常，进入 `m_sendTLB` 对第二页 `0x80021000` 发起 iTLB port 2 阻塞重翻译。
3. `sinval.vma t0, zero` 与 port 2 首次请求/重试存在精确周期对齐：首请求在 `flush_mmu` 前一拍进入 PTWFilter 并在下一拍登记 `tlb_req(2).valid=1`；延迟两拍的 `flush_mmu` 到达时 iTLB 重试该 miss 请求，而 `sinval.vma` 不 flush pipe（`mmu_flush_pipe=0`）。

### 缺陷机制与源码引用

- `src/main/scala/xiangshan/frontend/Frontend.scala:177-191`：iTLB 配置 `Seq.fill(PortNumber)(false) ++ Seq(true)`，最后一个 requestor（port 2）连接 `ifu.io.iTLBInter`（注释 `mmio may need re-tlb, blocked`）；`itlbRepeater1 = PTWFilter(itlbParams.fenceDelay, itlb_ptw, sfence, tlbCsr, l2tlbParams.ifilterSize)`。
- `src/main/scala/xiangshan/frontend/IFU.scala:660-668, 764-781, 873, 893`：`mmio_state` 状态机在 `needResend` 时进入 `m_sendTLB` 并发出 `io.iTLBInter.req`，在 `m_tlbResp` 等待 `io.iTLBInter.resp`；断言 `assert(!io.iTLBInter.resp.bits.miss, "blocked mode iTLB miss when resp.fire")`。
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:66-70, 84, 642-651, 692-693`：`val sfence = DelayN(io.sfence, q.fenceDelay)`；`flush_mmu = sfence.valid || ...`；`mmu_flush_pipe = sfence.valid && sfence.bits.flushPipe`；`miss_req_v = ValidHoldBypass(miss_wire || (miss_v && flush_mmu && !mmu_flush_pipe), io.ptw.req(idx).fire || resp(idx).fire, flush_pipe(idx))`；`resp(idx).valid := req_out_v(idx) && !(miss_v && portTranslateEnable(idx))`；`ptw_req.valid := miss_req_v`。当 `miss_v=1` 且 `flush_mmu=1`、`mmu_flush_pipe=0` 时，`miss_req_v` 被重新拉高，产生同 VPN 重试请求。
- `src/main/scala/xiangshan/cache/mmu/Repeater.scala:378, 469, 493-502, 548-550, 566-569, 592, 629-639`：
  - `flush = DelayN(io.sfence.valid || ..., FenceDelay)`；
  - `lastReqMatchVec_early = io.tlb.req.map(a => tlb_req.map{ b => b.valid && b.bits.vpn === a.bits.vpn && canEnqueue && b.bits.s2xlate === a.bits.s2xlate})`；
  - `tlb_req(i).valid := GatedValidRegNext(io.tlb.req(i).valid && !(ptwResp_valid && ptwResp_hit(...)) && !Cat(lastReqMatchVec_early(i)).orR, init = false.B)`；
  - `io.tlb.req.map(_.ready := canEnqueue_fake)`；
  - `when (flush) { v.map(_ := false.B); deqPtr := 0.U; enqPtr := 0.U; issPtr := 0.U; ptwResp_valid := false.B; mayFullDeq := false.B; mayFullIss := false.B; counter := 0.U; inflight_counter := 0.U }`，未清 `tlb_req(i).valid`。
  PTWFilter 在 flush 同拍把 iTLB 的重试请求与上一拍登记的 `tlb_req(2).valid=1`（vpn `0x80021`、s2xlate 0）判为重复，下一拍 `tlb_req(2).valid=0`；同时 flush 清空队列状态，首请求与重试均丢失。
- 结果：iTLB 保持 `miss_v=1`、`miss_req_v=0`、`io_ptw_req_2_valid=0`，PTW 不再收到 VPN `0x80021` 请求也无响应，IFU 停在 `m_tlbResp`，`f3_ready=0`、`io_toIbuffer_valid=0`，FTQ/IBuffer/ROB 全链路背压，核心永久死锁。
- 对照机制：`control-pma.bin` 将 PTE 改为 `PBMT=PMA`，不进入 IFU MMIO 重翻译路径（`f3_req_is_mmio=0`、port 2 无 miss）；`control-delay50.bin` 将 `DELAY` 改为 50，使 `sinval.vma` 的 `flush_mmu` 早于 port 2 miss 6 拍，重试不再与 flush 碰撞，PTW 正常返回并清除 `miss_v`，程序 PASS。

### 程序与回编译

三个程序均来自 issue 附件 `case/attachments/issue-7308/attachment/` 的 raw BIN 与共享汇编源；包内 `.s` 在共享源文件头追加对应宏，使用 `case/programs/src/build.sh`（`riscv64-unknown-elf-gcc 15.2.0`，`-march=rv64gc_zicsr_zifencei_svinval_svpbmt -mabi=lp64d -mcmodel=medany -mno-relax -nostdlib -nostartfiles -ffreestanding -fno-pic -no-pie -Wl,--build-id=none -Wl,--no-relax`）重建 ELF/disasm；三个重建 BIN 与原始附件 BIN 逐字节一致（`bin_byte_identical=true`）。因原始附件未提供 ELF，包内 ELF 标记为 `elf_kind=reconstructed`，并在 `case/programs/programs.json` 中记录来源与警告。

| 程序 | 宏差异 | 四件套 SHA256（bin / elf / disasm / src） |
|---|---|---|
| `sinval-port2-deadlock.bin` | `DELAY=59, MAX_DELAY=128`，`PTE.PBMT=NC` | bin `8e7843d68223751b4c9b97b5cd9ade0c1ed2d965ebbb4ed1e05fcb6d937981d0`；elf/disasm/src 见 `case/programs/programs.json` |
| `control-pma.bin` | 追加 `CONTROL_PMA=1`（`PTE.PBMT=PMA`） | bin `18ee57020f1b0ce8c3b74fdf5f09cc29066612d6705edf01f67b72005e94859b`；elf/disasm/src 见 `case/programs/programs.json` |
| `control-delay50.bin` | `DELAY=50, MAX_DELAY=128` | bin `011529ac9f7975d5a46aef6aabaedc4925cfe5801f72daf602ad26b0f05ffcdd`；elf/disasm/src 见 `case/programs/programs.json` |

完整 SHA256 见 `case/programs/programs.json` 与 `run/result.json:programs`。反汇编中关键地址：`80000148: j 80020ffe`；`800003bc: sinval.vma t0,zero`；`800003c0: j 80020ffe`；`800003d8: .insn 4, 0x0005006b`（good trap）；`800000cc: addi t0,t0,8`；`80020ffe: j 8000014c`。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 为内部微架构死锁（iTLB/PTWFilter 请求重试丢失），复现判定与 RTL 根因均基于 RTL 源码、EMU 运行日志和完整波形，不依赖规范条文。

## AI 语义复核

- 判定：`semantic_verdict = matches_issue`，`issue_validity = valid`，`confidence = 0.99`，`reproduced = true`，`is_rtl_bug = true`。
- 依据：四次运行与 issue 表格逐项一致（PC、instrCnt、cycleCnt、终端事件、对照 PASS）；两个对照分别只改 `PTE.PBMT` 或 `DELAY` 即恢复 PASS 与 good trap，排除程序错误、参考模型错误和环境问题；RTL 源码 `TLB.scala:645-648/691-693` 与 `Repeater.scala:493-502/548-550/629-639` 的机制与日志/波形现象完全吻合；波形进一步证实 `miss_v=1`、`miss_req_v=0` 永久保持且无 VPN `0x80021` 的 PTW 响应，`ABORT` PC 为陈旧 ROB lane 1 调试值而非实际执行 PC。
- 备择解释已排除：若为程序或 NEMU 问题，对照程序不会在同一 EMU 上稳定 PASS；若为 PTW 不响应，`control-delay50` 的同一 VPN `0x80021` 请求会正常返回（波形 6675/6678 filter 响应、6679 iTLB port 2 响应），说明主运行失败点是 flush 同拍重试被 PTWFilter 去重丢弃。

## 波形与规范产物

- 完整波形：`run/wave_full/` 下四个运行各一份 VCD（主 run 3,986,677,554 B、nodiff 5,392,589,990 B、control-pma 1,576,554,656 B、control-delay50 1,588,080,746 B），分析完成后由收尾流程清理，仅在 `report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/result.json` 中保留路径、字节数、SHA256、`complete` 与 `purged` 元数据；`run/wave_full/**` 不进入交付包。
- 派生窗口：`run/wave/` 下四份 `*_window.vcd` 与 `wave_manifest.json`。
- 波形分析报告：`report/wave_analysis_report.md`；结构化结果：`report/wave_analysis.json`（`status=pass`，`bug_consistency.verdict=consistent`，`confidence=high`，274 个信号、4 个时间窗口、44 项检查、17 条发现）。
- 规范产物：无（未进行 RISC-V 规范分析）。

## 结论

issue #7308 在匹配 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`、`KunminghuV2Config`、1 core 的 EMU 上可确定性复现：主程序死锁并分别以 NEMU difftest ABORT（`pc = 0x800000cc`，instrCnt 5,146，cycleCnt 21,592）与 `--no-diff` cycle limit（`pc = 0x800000cc`，instrCnt 5,146，cycleCnt 30,000）终止，两个对照均 PASS 并在 `pc = 0x800003d8` 命中 good trap。波形一致性判定为 `consistent`（高置信度），根因是 iTLB port 2 miss 的 `flush_mmu` 同拍重试被 PTWFilter 以陈旧 `tlb_req(2).valid` 去重丢弃且 flush 未清理该 valid，导致核心永久死锁。满足全部交付门禁，`deliver = true`。
