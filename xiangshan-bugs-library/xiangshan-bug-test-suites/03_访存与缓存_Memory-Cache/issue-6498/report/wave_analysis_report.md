# #6498 波形分析 · CONSISTENT

本分析使用 `wavekit` 0.8.3（`VcdReader`）解析完整波形，时钟为 `TOP.clock`，按 `posedge` 采样。波形周期与仿真时间的关系为 `time = 2 * cycle`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800003de`；目标指令：`sd a5,0(a4)`（压缩编码 `0xe31c`，ROB 展开编码 `0x00f73023`）
- 运行/程序：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log`；`misalign-canon-min-riscv64-xs.bin`
- EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`），DefaultConfig，1 core
- 完整波形：`run/wave_full/misalign-canon-min-riscv64-xs.bin-nemu.vcd`（4,205,720,786 bytes，SHA256 `40d5558204a5716e5831e6ea669527e24b75f814c234e3970012bf3d4455d282`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 交付窗口：`run/wave/misalign-canon-min-riscv64-xs_window.vcd`（cycles `18594..18925`；`run/wave/` 中同时包含事件文本与 `wave_manifest.json`）
- 核心结论：Sv39 开启且处于 S-mode 时，misalign-buffer 拆分产生的高半地址 `0x4000000000` 本应触发 Store/AMO page fault；波形显示 `StoreUnit` 的 ma flow 将 `checkfullva` 置 0，DTLB `prepf_0` 与 `pf_st` 始终为 0，高半最终翻译为 `0x80009000`（P_HI 别名）并由 SBuffer 提交；ROB 在 cycle 18921 提交目标 PC，期间无任何 trap CSR 更新。该因果链与 issue 描述完全一致。

## 方法与覆盖范围

- 完整波形：`run/wave_full/misalign-canon-min-riscv64-xs.bin-nemu.vcd`，4,205,720,786 bytes，SHA256 `40d5558204a5716e5831e6ea669527e24b75f814c234e3970012bf3d4455d282`，`complete=true`，`delivery_included=false`。
- 交付窗口：`run/wave/misalign-canon-min-riscv64-xs_window.vcd`，14,012 bytes，SHA256 `961f0d4a6935373382cd95a22923383965b8d71e93b06d056ce3e5b0a123dfc6`；cycles `18594..18925`，time `37188..37850`；包含 40 个 PC/CSR/UART 选定信号，是由完整波形派生的选定信号窗口，不是完整波形的二进制截断。
- 深挖查询：在完整波形上对 cycles `18680..18925`（time `37360..37850`）进行有界、显式信号查询，共读取 146 个信号（见 `report/wave_analysis.json:covered.signals`），覆盖：
  - ROB 提交/PC/指令/robIdx、redirect/flush/exception；
  - StoreMisalignBuffer 的状态、拆分地址/mask/op/robIdx、splitStoreReq/writeBack/doDeq/sqPtr/crossPage 控制；
  - StoreUnit_0（misalign-buffer split 流）与 StoreUnit_1（初始发射流）的 misalign_stin 与 TLB 请求/响应；
  - DTLB requestor 0/1 的请求/响应、`checkfullva`、`prepf_0/1`、`pf_st`、`paddr`；
  - SBuffer 的 difftestCommon_store / pmaStore 0/1 地址、数据、mask、PC、robIdx；
  - 机器/监督/虚拟化 CSR（`satp`、`privilegeMode`、`scause/stval`、`mcause/mtval`、`vscause/vstval/htval`、`sepc/mepc` 等）与 UART。
- 未使用 `TOP.**` 全量匹配；所有信号均从明确的 hierarchy 与有限名称列表加载。

## 关键时间线

| Cycle | Time | 阶段/事件 | 关键信号与观测值 |
| --- | --- | --- | --- |
| 18692 | 37384 | 初始发射 TLB 请求 | `inner_StoreUnit_1.io_tlb_req_valid=1`，`vaddr=0x3ffffffffc`，`checkfullva=1`，`frm_mabuf=0`，`robIdx=0x1a`；至 18800 共 19 次（每 6 周期一次）；`req_out_1` 在 18693..18801 对应 19 次响应，18801 `paddr=0x80008ffc`，`pf_st=0` |
| 18803 | 37606 | SMB 检测跨页并进入拆分 | `inner_storeMisalignBuffer.cross4KBPageBoundary=1`，`bufferState=1`（`s_split`），`isCrossPage=1`，`lowAddrStore_vaddr=0x3ffffffffc`，`highAddrStore_vaddr=0x4000000000`，`crossPageWithHit=1`，`crossPageCanDeq=0`，`globalException=0` |
| 18804 | 37608 | SMB 产生拆分请求 | `bufferState=2`（`s_req`），`unSentStores=3`；`splitStoreReqs_0_vaddr=0x3ffffffffc, mask=0xf000, fuOpType=0x2(SW), robIdx=0x1a`；`splitStoreReqs_1_vaddr=0x4000000000, mask=0xf, fuOpType=0x2(SW), robIdx=0x1a`；`io_splitStoreReq_valid=1`（与 StoreUnit `ready=1` fire） |
| 18804 | 37608 | StoreUnit_0 接收低半 ma 请求 | `io_misalign_stin_valid=1, ready=1`，`vaddr=0x3ffffffffc, mask=0xf000`；`io_tlb_req_bits_checkfullva=0`，`frm_mabuf=1`，`fullva=0x3ffffffffc` |
| 18805 | 37610 | DTLB 低半响应 | `inner_dtlb_st_tlb_st.req_out_v_0=1`，`req_out_0_vaddr/fullva=0x3ffffffffc`，`io_requestor_0_resp_bits_paddr_0=0x80008ffc`，`prepf_0=0`，`pf_st=0`；SMB `bufferState=3`（`s_resp`） |
| 18807 | 37614 | 高半请求开始重发 | `bufferState=2`（`s_req`），`curPtr=1`，`unSentStores=2`；StoreUnit_0 `vaddr=0x4000000000, mask=0xf`，`checkfullva=0`，`frm_mabuf=1`，`fullva=0x4000000000` |
| 18808–18913 | 37616–37826 | 高半 TLB 周期 | DTLB `req_out_v_0=1` 每 3 周期一次（18808,18811,...,18913），`req_out_0_vaddr/fullva=0x4000000000`；`checkfullva=0`，`prepf_0=0`，`pf_st=0`；`paddr=0x0`（TLB 查表/等待期间） |
| 18807–18915 | 37614–37830 | 高半连续重发 | SMB `io_splitStoreReq_valid=1` 与 StoreUnit_0 `io_misalign_stin_valid=1` 每 3 周期一次，共 37 次高半 fire（连同 18804 低半共 38 次）；18807 时 `paddr` 仍为低半保持值 `0x80008ffc`，18808 起为 0；`s1_misalignNeedReplay=0` |
| 18916 | 37832 | 高半 TLB 返回别名物理地址 | DTLB `req_out_v_0=1`，`req_out_0_vaddr/fullva=0x4000000000`，`io_requestor_0_resp_bits_paddr_0=0x80009000`，`pf_st=0`；SMB `bufferState=3` |
| 18918 | 37836 | 拆分请求计数清空 | `unSentStores=0`，`curPtr=0`，`bufferState=3`；`s1_misalignNeedReplay=0` |
| 18919 | 37838 | SMB 写回 | `bufferState=4`（`s_wb`），`io_writeBack_valid=1`，`io_writeBack_ready=1`（fire），`io_writeBack_bits_debug_vaddr=0x3ffffffffc`（`debug_paddr=0`，该标量路径未填充） |
| 18920 | 37840 | SBuffer 产生两笔拆分 store 且 SMB 进入 block | `difftestCommon_store_valid=1`：`addr=0x80008ff8, data=0x4433221100000000, mask=0x00f0, pc=0x800003de, robidx=0x1a`；`difftestCommon_store_1_valid=1`：`addr=0x80009000, data=0x0000000088776655, mask=0x000f, pc=0x800003de, robidx=0x1a`；`pmaStore_0/1_valid=1`；SMB `bufferState=5`（`s_block`），`doDeq=1`，`sqPtr=0x3`，`crossPageCanDeq=1` |
| 18921 | 37842 | 目标 store 提交，无 trap | ROB `io_commits_commitValid_0=1`，`io_commits_info_0_debug_pc=0x800003de`，`io_commits_robIdx_0_value=0x1a`，`io_commits_info_0_commit_v=1`，`debug_instr=0x00f73023`；SMB `bufferState=0`（`s_idle`），`sqPtr=0x4`，`isCrossPage=0`；所有 trap CSR 保持 0/旧值 |
| 18922 | 37844 | 下一提交槽 | ROB `commitValid_0=0`，`debug_pc=0x80001f70`，`robIdx=0x1b`，`debug_instr=0xe7b023` |

## 因果链分析

### 1. 初始发射路径：canonical 检查确实存在且对起始地址通过

- 18692–18800 期间 `inner_StoreUnit_1.io_tlb_req_valid=1` 共 19 次（每 6 周期一次），每次 `io_tlb_req_bits_vaddr=0x3ffffffffc`、`io_tlb_req_bits_checkfullva=1`、`io_tlb_req_bits_frm_mabuf=0`、`robIdx=0x1a`；`smb.io_enq_1_req_valid` 在 18693–18801 同步 19 次，且 `ready=1`。
- DTLB `req_out_v_1` 在 18693–18801 有 19 次响应，18801 返回 `paddr=0x80008ffc`，`prepf_1=0`、`io_requestor_1_resp_bits_excp_0_pf_st=0`。起始地址 `0x3ffffffffc` 的 bits 63–39 全为 0、bit 38 为 0，是合法 canonical 地址，因此初始发射不产生 page fault 符合规范。
- 该路径说明：`checkfullva=1` 时 canonical/prefault 检查链路是工作的；问题出在后续 misalign-buffer split 的高半路径把 `checkfullva` 置 0。

### 2. StoreMisalignBuffer：跨页拆分与 50-bit 高位截断

- `StoreMisalignBuffer.scala:349-364` 使用 `req.vaddr(12,0)` 判断跨页；波形在 18803 观察到 `cross4KBPageBoundary=1`、`bufferState=1`（`s_split`）、`isCrossPage=1`，随后 18804 进入 `s_req`。
- `StoreMisalignBuffer.scala:494-504` 的 `SD -> b100` 分支：
  - 低半 `SW`：`vaddr = req.vaddr = 0x3ffffffffc`，`mask = 0xf << (vaddr & 0xfff) = 0xf000`；
  - 高半 `SW`：`vaddr = req.vaddr + 4.U = 0x4000000000`，`mask = 0xf << 0 = 0x000f`。
- `req.vaddr` 与 `highAddrStore.vaddr` 的宽度为 `VAddrBits = 50`；在 50-bit 范围内 `0x3ffffffffc + 4` 正好等于 `0x4000000000`，最高位（bit 38）为 1、bits 49–39 为 0。进入 64-bit `fullva` 后高位补 0，得到 `0x0000004000000000`，无法表示规范的 64-bit canonical 条件（bits 63–39 应全等于 bit 38，即应为 `0xffffffc000000000` 形式）。
- 18804 波形确认 `splitStoreReqs_0_*` 与 `splitStoreReqs_1_*` 的地址、mask、`fuOpType=0x2(SW)`、`robIdx=0x1a` 与 Chisel 分支一致；`globalException` 在 18680–18925 全程为 0。

### 3. StoreUnit ma flow：`checkfullva=0` 与 50-bit `fullva`

- `StoreUnit.scala:113-117` 在 `s0_use_flow_ma` 时设置 `s0_isFirstIssue=false`。
- `StoreUnit.scala:189-197` 对 ma 流设置 `s0_fullva := s0_vaddr`（50-bit 赋值到 64-bit 后高位补 0）；`StoreUnit.scala:306` 的 `s1_fullva := Mux(s1_frm_mabuf, s1_out.vaddr, ...)` 延续这一表示。
- `StoreUnit.scala:214-229` 驱动 `io.tlb.req.bits.checkfullva := s0_use_flow_rs || s0_use_flow_vec`，因此 ma 流（`s0_use_flow_ma`）为 `false`，同时 `frm_mabuf := s0_use_flow_ma` 为 `true`。
- 波形在 18804–18915 观察到 `inner_StoreUnit_0.io_misalign_stin_valid=1` 且 `ready=1` 共 38 次（18804 低半 1 次 + 18807..18915 高半 37 次，间隔 3 周期）；`io_tlb_req_bits_checkfullva` 在 18680–18925 全程为 0，`io_tlb_req_bits_frm_mabuf` 在 38 次 fire 上均为 1。
- 对应请求：18804 低半 `vaddr=0x3ffffffffc, mask=0xf000`；18807..18915 高半 `vaddr=0x4000000000, mask=0x000f`，`fullva=0x0000004000000000`。`io_tlb_resp_bits_excp_0_pf_st` 全程为 0，`s1_misalignNeedReplay` 全程为 0。

### 4. DTLB：跳过 `prepf`，最终把高半翻译为 P_HI 别名物理地址

- `TLB.scala:145-150` 将 `prepf` 初始化为 0；`TLB.scala:200-225` 仅在 `req(i).valid && req(i).bits.checkfullva` 时计算 `pf39/pf48`；`TLB.scala:464-478` 仅在 `RegNext(prepf)` 为真时产生 `resp.bits.excp(0).pf.st`。
- 波形：
  - requestor 0 的 `io_requestor_0_req_bits_checkfullva` 在 18680–18925 全程为 0；`prepf_0`、`prepf_1` 全程为 0；`io_requestor_0_resp_bits_excp_0_pf_st` 全程为 0。
  - `req_out_v_0` 共 38 次：18805（低半 `0x3ffffffffc`）返回 `paddr=0x80008ffc`；18808..18916（高半 `0x4000000000`，每 3 周期一次）在 18808–18913 期间 `paddr=0x0`（TLB 查表/流水等待期间），18916 返回 `paddr=0x80009000`。
  - `0x80009000` 正是最小程序页表中 `0xffffffc000000000`（`P_HI`）的物理页；DTLB 将非 canonical 的 `0x4000000000` 按 9-bit VPN 切片索引到与 `0xffffffc000000000` 相同的 PTE 路径。
- 因为 `prepf=0`，TLB 未将高半非 canonical 地址判定为 prefault，`pf.st=0`；随后 `StoreUnit.scala:396-398` 的 `storePageFault` 也不会置位。

### 5. SBuffer / difftest：两笔拆分 store 与高半别名写入

- 18920 波形同时置位：
  - `inner_sbuffer.difftestCommon_store_valid=1`: `addr=0x80008ff8`, `data=0x4433221100000000`, `mask=0x00f0`, `pc=0x800003de`, `robidx=0x1a`；
  - `difftestCommon_store_1_valid=1`: `addr=0x80009000`, `data=0x0000000088776655`, `mask=0x000f`, `pc=0x800003de`, `robidx=0x1a`；
  - `io_diffStore_pmaStore_0_valid=1`: `addr=0x80008ff8`, `data=0x44332211000000000000000000000000`, `mask=0xf000`；
  - `io_diffStore_pmaStore_1_valid=1`: `addr=0x80009000`, `data=0x887766554433221188776655`, `mask=0x000f`。
- 这两笔数据对应原 `sd` 的数据字 `0x8877665544332211`：低 4 字节 `0x44332211` 落在 `0x80008ffc..0x80008fff`（对齐到 `0x80008ff8`、mask `0x00f0`/`0xf000`），高 4 字节 `0x88776655` 落在 `0x80009000..0x80009003`（mask `0x000f`）。
- `emu.log` 的 difftest 在第一个失配 store 上报错：DUT 提交 `addr=0x80008ff8, data=0x4433221100000000, mask=0x00f0, pc=0x800003de, robidx=0x1a`，而 NEMU 因规范要求的 page fault 不提交该指令；日志中 REF 打印的 `pc=0x800003a8` 是上一笔成功匹配的初始化 store，不是目标指令。
- SMB 完成控制：18918 前保持 `unSentStores=2, curPtr=1`；18918 清为 `unSentStores=0, curPtr=0`；18919 `bufferState=4`（`s_wb`）且 `io_writeBack_valid=1`、`io_writeBack_ready=1`；18920 `bufferState=5`（`s_block`）且 `doDeq=1`、`sqPtr=0x3`、`crossPageCanDeq=1`；18921 回 `s_idle`、`sqPtr=0x4`、`isCrossPage=0`。

### 6. ROB 提交与 CSR/trap 状态

- 18921 `rob.io_commits_commitValid_0=1`、`io_commits_info_0_debug_pc=0x800003de`、`io_commits_robIdx_0_value=0x1a`、`io_commits_info_0_commit_v=1`；`io_commits_info_0_debug_instr=0x00f73023`，与压缩指令 `0xe31c`（`c.sd a5,0(a4)`）展开后的 32-bit `sd a5,0(a4)` 编码一致。
- 注意：18696–18920 期间 `io_commits_info_0_debug_pc` 也长期显示 `0x800003de`，但 `io_commits_commitValid_0=0`；只有 18921 才是实际提交。18922 `commitValid_0=0`，下一提交槽 PC 变为 `0x80001f70`、robIdx `0x1b`。
- 18921 前后 `rob.io_redirect_valid=0`、`rob.io_flushOut_valid=0`、`rob.io_exception_valid=0`，SMB `io_redirect_valid=0`，无重定向/冲刷/异常事件。
- CSR（18680–18925）：`satp=0x8000000000080003`（Sv39，root PPN `0x80003`），`privilegeMode=1`（S-mode）；`scause=0`, `stval=0`, `mcause=0`, `mtval=0`, `vscause=0`, `vstval=0`, `htval=0` 全程无变化；`sepc=0x80000740`（旧值），`mepc=0`。目标 store 未触发任何 trap，直接提交。

## FSM / 重定向 / 气泡检查

- SMB FSM（`StoreMisalignBuffer.scala:138-146,233-345` 枚举）：`s_idle=0, s_split=1, s_req=2, s_resp=3, s_wb=4, s_block=5`。
  - 观测路径：`18803:1(s_split) -> 18804:2(s_req) -> 18805:3(s_resp) -> 18807:2(s_req) -> ...(s_req/s_resp 交替，重发高半) -> 18916:3(s_resp) -> 18919:4(s_wb) -> 18920:5(s_block) -> 18921:0(s_idle)`。
  - `s_split -> s_req` 与 `s_req -> s_resp` 的转换有 `io_splitStoreReq_valid && ready` 支撑（共 38 次）；`s_resp -> s_req` 的反复转换对应 high half 尚未完成翻译时的重发；`s_wb -> s_block` 由 `io_writeBack_valid && ready`（18919）触发；`s_block -> s_idle` 由 `doDeq=1`（18920）触发。
- 重定向/异常：ROB 的 `io_redirect_valid`、`io_flushOut_valid`、`io_exception_valid` 与 SMB 的 `io_redirect_valid` 在整个 18680–18925 窗口均为 0；未观察到误冲刷或异常重定向。
- 气泡/等待量化：
  - 初始 StoreUnit_1 请求从 18692 开始，共 19 次（间隔 6 周期）直到 18801 返回 paddr；
  - SMB split 从 18804 开始，共 38 次 fire：18804 低半 1 次 + 18807–18915 高半 37 次（间隔 3 周期）；
  - 高半 TLB 翻译从 18808 到 18916 共 37 次 `req_out_v_0`/`resp_valid`，期间 18808–18913 的 `paddr=0x0`，直到 18916 才返回 `0x80009000`；
  - 目标从首次 TLB 请求 18692 到 ROB 提交 18921 共 229 个周期。该停留可由 split/TLB 查表等待直接观测支撑，但本报告未把每一拍的空闲都归因于单一资源（例如未逐拍分析 StoreUnit/DTLB 的所有内部队列与缓存阻塞）。

## Bug 一致性检查（C1–C7）

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 `reproduced_and_rtl_bug` | `pass` | `reproduced=true` 且 `is_rtl_bug=true`；目标运行在 PC `0x800003de` 出现 `Mismatch for store commits`，语义判定为真实 RTL bug，触发强制波形分析 |
| C2 `target_pc_resolved` | `pass` | 目标 PC `0x800003de` 可由 `run/runs/.../emu.log` L15 的 DUT commits、`case/programs/disasm/misalign-canon-min-riscv64-xs.disasm` 与程序源码追溯；`0x800003a8` 是 REF 上一笔匹配 store，`0x80001f72` 是 ABORT 位置，均非目标 |
| C3 `target_pc_in_disasm` | `pass` | 反汇编 `800003de: e31c sd a5,0(a4)`；ROB `debug_instr=0x00f73023` 与该压缩指令的 32-bit 展开编码一致 |
| C4 `target_pc_in_waveform` | `pass` | 目标 PC 在 ROB 提交槽出现：18921 `io_commits_commitValid_0=1`、`debug_pc=0x800003de`、`robIdx=0x1a`；此前/此后非 valid 槽中的 PC 显示不作为提交证据 |
| C5 `trap_mepc_matches_target` | `unknown` | 本问题预期无 trap；波形确认目标未触发 trap，且 `scause/stval/mcause/mtval/vscause/vstval/htval` 全 0、`sepc=0x80000740` 旧值、`mepc=0`；C5 的 trap-mepc 匹配语义不适用于预期无 trap 的目标 |
| C6 `reported_actual_matches_waveform` | `pass` | issue/日志报告的 RTL 实际值与波形一致：DUT commits 第一笔 `addr=0x80008ff8, data=0x4433221100000000, mask=0x00f0, pc=0x800003de, robidx=0x1a` 与 18920 SBuffer `difftestCommon_store_*` 完全匹配；高半 18916 DTLB `paddr=0x80009000` 与 18920 `difftestCommon_store_1_addr`/`pmaStore_1_bits_addr` 匹配；`pf_st=0` 与无 trap 状态匹配 |
| C7 `uart_matches_run_result` | `unknown` | 本最小复现日志无 `RESULT:` 行；UART 仅含启动消息，终止签名为 difftest `Mismatch for store commits` + ABORT，与 UART 自检无关 |

## 架构状态与 difftest 边界

- DUT store 事件（18920）：两笔拆分 store 均带 `pc=0x800003de, robidx=0x1a`；第一笔为 `addr=0x80008ff8, mask=0x00f0, data=0x4433221100000000`，第二笔为 `addr=0x80009000, mask=0x000f, data=0x0000000088776655`。
- 参考模型：NEMU 不提交该 T3 store（原始附件 `run_diff_nemu.log` 打印 `NEMU does not commit any store instruction`），与规范要求的 page fault 一致；运行日志中 REF 打印的 `0x800003a8` 是上一笔匹配 store 的上下文。
- 提交/异常：ROB 18921 提交目标 PC；无 trap CSR 更新；无重定向/冲刷/异常信号。
- 未读取的架构/微架构状态：物理内存阵列 `P_LOW`/`P_HI` 的最终字节未直接读取（以 SBuffer/difftest 的数据与地址为证据）；未读取完整前端取指/重命名/发射队列字段与 DCache/L2 内部阵列。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- ROB 说明：目标提交为 18921，目标 PC `0x800003de`；ROB `debug_instr=0x00f73023` 为压缩 `0xe31c` 的 32-bit 展开编码。
- 时间映射为 `time=2*cycle`；所有周期均为 `TOP.clock` posedge 采样。
- 波形与运行日志、Chisel 源码（RTL commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`）三者一致，故 `bug_consistency.verdict=consistent`。
