# #7093 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样，时钟/采样沿为 `TOP.clock` / `posedge`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800001b0`（`case/issue.json:failing_pc`，程序终端自检 trap 指令 `.word 0x0005006b`）
- 触发缺陷指令：`0x80000174: 006732af amoadd.d t0,t1,(a4)`（`triggering_instruction_pc=0x80000174`；本包把 `0x800001b0` 规范化为统一目标 PC 并单独追踪 64 次动态 AMO 组）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/amo-control-selfcheck_window.vcd`（cycles `27757..27913`）
- 关键窗口波形：`run/wave/amo-refill-replay-selfcheck_window.vcd`（cycles `29722..29878`）
- 完整波形：`run/wave_full/amo-control-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/amo-refill-replay-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`0x800001b0: 0005006b .word 0x0005006b`；`0x80000174: 006732af amoadd.d t0,t1,(a4)`

## 覆盖范围

- 程序：`amo-control.bin`（对照）、`amo-refill-replay.bin`（复现）
- 代表性 AMO 窗口（control）：cycles `15258..15331`，time `30516..30662`
- 代表性 AMO 窗口（repro）：cycles `15308..15407`，time `30616..30814`
- 终端提交窗口：control cycles `27757..27913`，time `55514..55826`；repro cycles `29722..29878`，time `59444..59756`
- 全 run 聚合：对两个完整波形逐周期统计 64 个动态 AMO 组、ROB lane0 提交、MainPipe/AtomicsUnit 握手
- 已读取信号数：139（自动脚本 40 个 PC/CSR/UART 信号 + 手动补充的 MainPipe、AtomicsUnit、ROB lane0 提交信号）
- 信号读取来自 `run/wave_full/` 完整 VCD；`run/wave/` 是脚本派生的 40 信号关键窗口 VCD，不声称是完整文件的二进制截断

## 目标归一化与提交核对

- `case/issue.json:failing_pc=0x800001b0` 是程序末尾自检失败时 trap 的 PC；产生错误 AMO 返回值的指令是 `0x80000174: amoadd.d t0,t1,(a4)`。
- 反汇编核对：`case/programs/disasm/amo-control.disasm` 与 `case/programs/disasm/amo-refill-replay.disasm` 在 `80000174` 均为 `006732af amoadd.d t0,t1,(a4)`，在 `800001b0` 均为 `0005006b .word 0x0005006b`。
- 自动脚本报告的 7 个目标 PC 采样（control 27907..27913，repro 29872..29878）包含未按 `commit_v` 门控的 `io_commits_info_*_debug_pc` 调试位；Lane0 有效提交核对后：
  - control：全 run 仅 `cycle=27910` 以 `commit_v=1, debug_pc=0x800001b0, debug_instr=0x5006b, isXSTrap=1` 提交终端 trap；同一指令 `pc=0x80000174` 在 Lane0 共提交 64 次（首 14454/14781/15077，末 27377/27558/27765）。
  - repro：全 run 仅 `cycle=29875` 以 `commit_v=1, debug_pc=0x800001b0, debug_instr=0x5006b, isXSTrap=1` 提交终端 trap；`pc=0x80000174` 在 Lane0 共提交 64 次（首 14455/14769/15143，末 29322/29497/29734）。
- ROB 只加载了 lane0 的提交字段；其他 lane 的 `debug_pc` 与前端取指级未作为有效提交证据，相关限制见“未覆盖 / 未验证项”。

## 全 run 统计对比

| 指标 | control | repro |
| --- | --- | --- |
| 动态 AMO 分组数 | 64 | 64 |
| AU 输出旧值 `out` 分布 | `0`×64 | `0`×36，`1`×28 |
| MainPipe hit 响应（`s3` 完成） | 64（data0×64） | 92（data0×64，data1×28） |
| `atomic_replay_resp_valid` 周期数 | 9（正常 miss replay） | 45（含 BtoT grow-perm replay） |
| `io_atomic_resp_valid` 周期数 | 73 | 137 |
| `s2_grow_perm_fail` 总周期 / 其中 `s2_valid=1` | 0 / 0 | 342 / 34 |
| `io_data_write_valid` 周期（全部写，不限于 AMO） | 1049 | 1177 |
| 终端提交 | cycle 27910 `0x800001b0` `isXSTrap=1`（GOOD TRAP） | cycle 29875 `0x800001b0` `isXSTrap=1`（BAD TRAP） |

- repro 的 28 次 `out=1` 与缺陷路径被 64 个 set 中 28 个触发一致；control 全部 64 次为 `out=0`。
- `s2_grow_perm_fail` 在 RTL 中无 `s2_valid` 门控，repro 中 342 个置位周期仅 34 个为有效 s2 请求；其中代表窗口 `15315..15330` 的 16 个 gpf 周期仅 `15325/15326` 有 `s2_valid=1`。

## 关键因果链（repro 首个异常动态 AMO：AU 输入 cycle 15308..15407，共 100 周期）

### 阶段 1：初始 AMO miss 与 BtoT 重填入队

| cycle | 阶段 / 信号 | 观测值 |
| --- | --- | --- |
| 15308 | AU 输入 | `state=0, io_in_valid=1, io_in_ready=1, src0=0x808000c8, robIdx=2, pdest=152, lq=47, sq=32` |
| 15309..15311 | AU 状态 | `state=1`（tlb/flush）；随后 15311 `state=2`（pm） |
| 15312 | AU DREQ 握手 | `state=4, io_dcache_req_valid=1, ready=1, cmd=0x8(amoadd.d), vaddr/addr=0x808000c0, word_idx=1, amo_mask=0xff, amo_data=0x10000000000000001`；行地址+wid1 对应字节 `0x808000c8` |
| 15313 | MainPipe s1 | `s1_ready=1, s1_fire=1, cmd=0x8, vaddr=0x808000c0, miss=0, s1_isAMO=1, s1_isStore=0` |
| 15314 | MainPipe s2 | `s2_ready=1, s2_fire=1, s2_req.isAMO=1, s2_isAMO=1, s2_req.miss=0, can_go_to_mq=1, can_go_to_s3=0, s2_grow_perm=1, s2_grow_perm_fail=0, btot=3`；`io_miss_req_valid=1, ready=1, source=2, cancel=0, isBtoT=1`，初始 AMO miss 入 MissQueue |
| 15323 | 重填返回 | `io_refill_req_valid=1, ready=1, source=2, vaddr=0x808000c0`（第一次 source2 重填请求握手） |

### 阶段 2：grow-permission 失败同时 replay 与进入 s3

| cycle | 阶段 / 信号 | 观测值 |
| --- | --- | --- |
| 15324 | MainPipe s1（重填请求） | `s1_fire=1, cmd=0x8, vaddr=0x808000c0, s1_req_miss=1, s1_isAMO=0`（`s1_isAMO` 排除 miss，寄存器为 0） |
| 15325 | MainPipe s2 | `s2_valid=1, s2_ready=0, s2_fire=0, s2_fire_to_s3=0, vaddr=0x808000c0, wid=1, s2_req.miss=1, s2_isAMO=0, s2_isStore=0, can_go_to_mq=0, can_go_to_s3=0, s2_grow_perm=1, s2_grow_perm_fail=1, btot=7`；`atomic_replay_resp_valid=1`，`io_atomic_resp_bits_replay=1, miss=1, data=0, ack=0` |
| 15326 | MainPipe s2 | `s2_valid=1, s2_ready=1, s2_fire=1, s2_fire_to_s3=1, s2_can_go_to_s3=1, miss=1, s2_grow_perm_fail=1, btot=7`；仍 `atomic_replay_resp_valid=1, replay=1, miss=1, data=0` |
| 15326 | AtomicsUnit | AU 经 DCacheWrapper 的 1 周期 `RegNext` 在 `state=5` 收到 AU_DRESP `miss=1, replay=1, data=0`，消费 replay |
| 15327 | AtomicsUnit | `state=4`（cache_req）；第二次 replay（RegNext 后）在此状态被忽略；`io_dcache_req_valid=1, ready=0` 开始重试 DREQ |

- 根因对应 `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala`（RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`）：
  - 第 406 行 `s1_isAMO = !replace && !probe && !miss && isAMO && cmd =/= M_XSC`；第 412-413 行 `s2_isAMO = RegEnable(s1_isAMO, s1_fire)`，因此重填请求到 s2 时 `s2_isAMO=0`，但 `s2_req.isAMO` 仍是原始请求字段（为真）。
  - 第 466-467 行 `s2_grow_perm_fail = s2_has_more_then_3_ways_BtoT && s2_grow_perm`，没有 `s2_valid` 门控。
  - 第 478-485 行 `s2_can_go_to_s3` 对 miss 请求使用 `io.refill_info.valid && !s2_replace_block`，让同一重填请求在 15326 进入 s3。
  - 第 897 行 `atomic_replay_resp_valid = s2_valid && (s2_can_go_to_mq && replay || s2_grow_perm_fail) && s2_req.isAMO`。缺陷版使用唤醒后的 `s2_req.isAMO`，应为 `s2_isAMO`；因此重填请求既发出 atomic replay，又被送入 s3。
  - 对照：第 857-864 行 store 路径已注明只允许 Sbuffer 请求在 BtoT 失败时 replay，并使用 `s2_isStore`；AMO 路径未做同等排除。

### 阶段 3：同一请求在 s3 执行、AU 忽略第一次 hit 数据、重试后返回 1

| cycle | 阶段 / 信号 | 观测值 |
| --- | --- | --- |
| 15327..15381 | AU 重试等待 | AU 持续 `state=4`，`io_dcache_req_valid=1`；`15327..15380` 共 54 周期 `io_dcache_req_ready=0`，到 15381 才握手，期间未输出 |
| 15327..15380 | MainPipe refill/仲裁 | `io_refill_req_valid=1` 的 source3 预取请求 51 周期，其中 12 周期 `ready=1`、39 周期 `!ready`；与 AU DREQ 长期等待重叠，说明重试 DREQ 被非 AMO refill 流量阻塞（未断言唯一阻塞源） |
| 15328 | MainPipe s3 | `s3_valid=1, s3_ready=1, s3_fire=1, s3_can_go=1, cmd=0x8, vaddr=0x808000c0, wid=1, miss=1, s3_amo_can_go=0, s3_miss_can_go=1, s3_can_do_amo=1, io_data_write_valid=1` |
| 15328 | s3 写与响应 | `io_data_write_dup_0_valid=1, bits_addr=0x808000c0, way_en=0x4`；`io_atomic_resp_valid=1, replay=0, miss=0, data=0, ack=1`，这是第一次执行：将内存 0 写为 1，并向 AU 回复旧值 0 |
| 15329 | AtomicsUnit | `state=4`（cache_req），`io_dcache_resp_valid=1, miss=0, replay=0, data=0`；state4 不消费 hit 响应，第一次返回数据被忽略，AU 继续以同一 AMO 重试 |
| 15381 | AU DREQ 重试握手 | `state=4, io_dcache_req_valid=1, ready=1` |
| 15382 | MainPipe s1 | `s1_fire=1, miss=0, s1_isAMO=1` |
| 15383 | MainPipe s2 | `s2_ready=1, s2_fire=1, miss=0, s2_isAMO=1, can_go_to_mq=1, can_go_to_s3=0, s2_grow_perm=0, s2_grow_perm_fail=0, btot=3`；MissReq `ready=1, source=2, cancel=0, isBtoT=0`（第二次 MISSREQ，不再需要 BtoT 升级） |
| 15397 | 第二次重填返回 | `io_refill_req_valid=1, ready=1, source=2, vaddr=0x808000c0` |
| 15398 | MainPipe s1 | `s1_fire=1, miss=1, s1_isAMO=0` |
| 15399 | MainPipe s2 | `s2_valid=1, s2_ready=0, s2_fire=0, miss=1, s2_grow_perm_fail=0, btot=3`（gpf 未置位） |
| 15400 | MainPipe s2 | `s2_valid=1, s2_ready=1, s2_fire=1, s2_fire_to_s3=1, s2_can_go_to_s3=1` |
| 15401 | MainPipe s3 | `s3_valid=1, s3_ready=0, s3_fire=0` |
| 15402 | MainPipe s3 | `s3_valid=1, s3_ready=1, s3_fire=1, can_go=1, miss=1, s3_miss_can_go=1, s3_can_do_amo=1, io_data_write_valid=1`；`io_data_write_dup_0_valid=1, bits_addr=0x808000c0, way_en=0x1`；`io_atomic_resp_valid=1, replay=0, miss=0, data=1, ack=1` |
| 15403 | AtomicsUnit | `state=5`（cache_resp），AU_DRESP `miss=0, replay=0, data=1`，消费第二次执行返回的旧值 1 |
| 15404..15406 | AU 完成 | `state=6`（cache_resp_latch）→ `state=7`（finish）；15405 `io_out_valid=1, io_out_ready=1, rob=2, pdest=152, data=1` → `state=0` |
| 15407 | ROB 提交 | lane0 `commit_v=1, debug_pc=0x80000174, debug_instr=0x6732af`（amoadd.d），确认架构上接收 `t0=1` |

- 同一 AMO 请求在 15328 与 15402 两次执行 s3 并写同一 cache line（`0x808000c0`, word 1 对应 `0x808000c8`），两次写使能来自不同 way（`0x4`、`0x1`）。第一次写后内存从 0 变为 1，第二次执行以 1 为旧值返回，最终 AU 输出 `t0=1`。
- `issue` 报告的 difftest mismatch 为 `atomic instr mismatch goldenMem, mem: 0x0, t: 0x1, op: 0xf, addr: 0x808000c8`（cycle 15352）：本波形在 cycle 15352 处 AU 处于 `state=4` 重试等待，随后按上述路径输出 `t0=1`；地址、操作数类型与返回值均匹配。
- AU 状态机取值：`0=invalid, 1=tlb/flush, 2=pm, 3=wait_flush, 4=cache_req, 5=cache_resp, 6=cache_resp_latch, 7=finish, 8=finish2`。代表窗口内 AU 状态段：`[15308,15308,0] [15309,15310,1] [15311,15311,2] [15312,15312,4] [15313,15326,5] [15327,15381,4] [15382,15403,5] [15404,15404,6] [15405,15405,7] [15406,15407,0]`。
- 代表窗口（100 周期）握手计数：AU 输入 `v&r=1, !v&r=2, !v&!r=97`；AU 输出 `v&r=1, !v&r=99`；AU DREQ/MP atomic_req `v&!r=54, !v&r=30, !v&!r=14, v&r=2`；MP refill_req `v&!r=40, !v&r=32, !v&!r=14, v&r=14`；MainPipe s1 `v&r=18, !v&r=82`；s2 `v&r=18, !v&r=80, v&!r=2`；s3 `v&r=12, !v&r=86, v&!r=2`。

## 对照程序同一动态 AMO（control cycle 15258..15331，共 74 周期）

| cycle | 阶段 / 信号 | 观测值 |
| --- | --- | --- |
| 15258 | AU 输入 | `state=0, io_in_valid=1, ready=1, src0=0x808000c8, rob=2, pdest=152, lq=47, sq=32` |
| 15262..15273 | 首次 DREQ | `state=4, io_dcache_req_valid=1`；仅 15273 `ready=1` 握手（19 周期 `valid&!ready`），cmd=0x8, vaddr=0x808000c0, wid=1 |
| 15274 | MainPipe s1 | `ready=1, fire=1, miss=0, s1_isAMO=1, s1_isStore=0` |
| 15275 | MainPipe s2 | `ready=1, fire=1, miss=0, s2_isAMO=1, can_go_to_mq=1, can_go_to_s3=0, grow=0, gpf=0, btot=0`；`atomic_replay_resp_valid=1, replay=1, miss=1, data=0`；`io_miss_req_ready=1, source=2, cancel=0, isBtoT=0` |
| 15276 | AtomicsUnit | `state=5` 收到 AU_DRESP `replay=1, miss=1, data=0`，消费正常 replay → 15277 `state=4` 重试 |
| 15277..15285 | 第二次 DREQ | 仅 15285 ready=1（9 周期等待），15285 握手后 15286 s1 fire miss=0 isAMO=1，15287 s2 fire miss=0 isAMO=1 gpf=0 btot=0，MissReq 入队；15321 第二次 source2 refill_req 握手 |
| 15322..15326 | 重填进入 s3 | 15322 s1 fire miss=1 isAMO=0；15323 s2 valid miss=1 ready=0；15324 s2 fire to_s3=1；15326 s3 fire can_go=1 miss=1 s3_miss_can_go=1 s3_can_do_amo=1 `io_data_write_dup_0_valid=1, addr=0x808000c0, way_en=0x8`；`io_atomic_resp_valid=1, replay=0, miss=0, data=0, ack=1` |
| 15327..15329 | AU 完成 | 15327 state5 接收 data=0；15329 state7 `io_out valid=1, ready=1, rob=2, pdest=152, data=0` |
| 15331 | ROB 提交 | lane0 `pc=0x80000174, instr=0x6732af`，与 repro 相同指令但返回 0 |

- control 在 15321 前主线程有 19 周期 AU DREQ stall（15262..15284）；期间 refill_req 仅 5 周期 source3 valid、3 次接受，无 gpf；整个 run `s2_grow_perm_fail=0`，`atomic_replay_resp_valid` 仅 9 次正常 replay。
- 代表窗口（74 周期）握手计数：AU 输入 `v&r=1, !v&r=2, !v&!r=71`；AU 输出 `v&r=1, !v&r=73`；AU DREQ/atomic_req `v&!r=19, !v&r=22, !v&!r=31, v&r=2`；refill_req `v&!r=8, !v&r=24, !v&!r=33, v&r=9`；s1 `v&r=12, !v&r=62`；s2 `v&r=12, !v&r=57, v&!r=5`；s3 `v&r=10, !v&r=63, v&!r=1`。

## 控制流、冲刷与提交讨论

- 在所选代表 AMO 组（repro 15308..15407、control 15258..15331）内未观察到 `io_redirect_valid`/flushing 取消该 AMO；组完成后下一次循环分支的 redirect 发生在 AMO 已提交之后，不影响该次 AMO 的执行次数与返回值。
- 全 run 中 AU 每次输入分组均按同一个 `robIdx=2/pdest=152/lq=47/sq=32` 关联到同一 AMO 指令的重复迭代；64 个动态 AMO 均从 `pc=0x80000174` 提交，中间无异常/中断 CSR 变更。
- 窗口内存在大量正常管线气泡/仲裁停顿（见握手统计）；这些停顿与 `s2_grow_perm_fail + atomic_replay_resp + s2_fire_to_s3` 同周期出现共同构成缺陷路径，但停顿本身不是架构返回值错误的根因。

## 架构状态、CSR 与 difftest 限制

- CSR 扫描：`mcause/mepc/mtval/scause/sepc/stval` 在两个 run 复位后均保持 0；`mstatus` 在 cycle 1313 更新为 `0xa00000000`，`mtvec` 在 4270 更新为 `0x80000040`，`privilegeMode=3`，其余为程序初始化。终端 `0x800001b0` 的 `.word 0x0005006b` 触发仿真器 trap 输出，未观察到 `mepc`/`mcause` 写入。
- 因此 C5（trap CSR 与目标 PC 匹配）保持 `unknown`，不把仿真器日志的 trap PC 当作 CSR 证据。
- 程序没有 UART RESULT 输出，波形 UART 信号未提供可核对的自检结果行，C7 保持 `unknown`。架构结果通过 ROB Lane0 提交、AU 输出与 `commit_v/isXSTrap` 核对。
- 本包使用 `--no-diff` 自检程序，没有参考模型 difftest 重跑；issue 报告的 difftest mismatch 与波形中 `AU_OUT=1 @0x808000c8` 的因果链一致，但未在波形中直接观测 NEMU/Spike 状态。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无。

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800001b0 来源 case/issue.json:failing_pc，终端自检 trap；触发指令 0x80000174 |
| R1.C3 target_pc_in_disasm | `pass` | `amo-control.disasm`: 800001b0 `.word 0x0005006b`；80000174 `amoadd.d t0,t1,(a4)` |
| R1.C4 target_pc_in_waveform | `pass` | cycle 27910 ROB lane0 `commit_v=1, pc=0x800001b0, instr=0x5006b, isXSTrap=1` |
| R1.C5 trap_mepc_matches_target | `unknown` | 未读取到 trap CSR 更新；终端 trap 未写 mepc |
| R1.C6 reported_actual_matches_waveform | `pass` | 对照 64/64 动态 AMO 输出 t0=0；代表组 15329 AU_OUT data=0，与 issue 对照预期及 GOOD TRAP 一致 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R1.M1 normal_replay_single_execution | `pass` | control 15275 正常 replay，15326 单次 s3 hit data=0，15329 AU_OUT=0 |
| R1.M2 control_vs_repro_return_distribution | `pass` | control 64/64 out=0、gpf=0；repro 28/64 out=1、gpf 342 周期 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800001b0 来源 case/issue.json:failing_pc，终端自检 trap；触发指令 0x80000174 |
| R2.C3 target_pc_in_disasm | `pass` | `amo-refill-replay.disasm`: 800001b0 `.word 0x0005006b`；80000174 `amoadd.d t0,t1,(a4)` |
| R2.C4 target_pc_in_waveform | `pass` | cycle 29875 ROB lane0 `commit_v=1, pc=0x800001b0, instr=0x5006b, isXSTrap=1` |
| R2.C5 trap_mepc_matches_target | `unknown` | 未读取到 trap CSR 更新；终端 trap 未写 mepc |
| R2.C6 reported_actual_matches_waveform | `pass` | 首个异常 AMO AU_OUT `t0=1 @0x808000c8`，同 cache line 15328/15402 两次写，匹配 issue actual `t:0x1` |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.M1 grow_perm_fail_replay_and_s3_same_request | `pass` | 15325/15326 `s2_grow_perm_fail=1` 同时 `atomic_replay_resp_valid=1` 且 15326 `s2_fire_to_s3=1`；MainPipe.scala:897 `s2_req.isAMO` 应为 `s2_isAMO` |
| R2.M2 au_consumes_replay_then_ignores_hit | `pass` | 15326 AU state5 消费 replay，15327 state4；15329 首次 hit data0 被 state4 忽略 |
| R2.M3 retry_double_execution_return_1 | `pass` | 15381 DREQ 重试握手，15397 二次 refill，15402 s3 二次写并返回 data=1，15403 AU 接收，15405 AU_OUT=1 |
| R2.M4 issue_actual_matches_architectural_result | `pass` | 15308 AU src0=0x808000c8、15405 AU_OUT=1、15407 ROB 提交 pc=0x80000174，与 issue mismatch 一致 |
| R2.M5 grow_perm_fail_missing_valid_gate | `pass` | 342 个 gpf 周期仅 34 个 s2_valid=1；代表窗口 15315..15330 仅 15325/15326 valid |

### 未验证项

- control/repro 的 C5：`run/wave_full/` 中未观察到 `mcause/scause/mepc/sepc/mtval/stval` 等 trap CSR 更新；程序以 `.word 0x0005006b` 触发仿真器 trap 输出，不写 `mepc`，故不声称 CSR 匹配。
- control/repro 的 C7：无自检 RESULT 行或波形 UART 信号不可用，未做 UART 文本核对。
- 前端取指/IBuffer 仅有限 lane 可读，未在取指级直接观测 `pc=0x80000174`；通过 ROB lane0 提交、AU robIdx/pdest/lq/sq 与输入地址 0x808000c8 关联确认。
- 未运行修复版 RTL EMU 对照；修复点来自本地仓库 `git show f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 对 `MainPipe.scala:897` 的 `s2_req.isAMO`→`s2_isAMO` 改动。
- 自动脚本只读取有限的 PC/CSR/UART 信号；本报告深层因果结论来自按 07 文档对 `run/wave_full/` 完整波形的人工/脚本逐周期核对。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
- 完整波形原始元数据：`amo-control-selfcheck.vcd` 6,266,288,727 bytes，SHA256 `886ff2aec59a7d19fe6cda681b5196e249341c0d177f95722082897b2b475b2b`；`amo-refill-replay-selfcheck.vcd` 6,668,493,949 bytes，SHA256 `a0344731433e3db7edcacdd94c8f2167c769ce5a28f36d8015ebe308ba25c135`；两者 `complete=true`，`purged` 状态由收尾清理写入。

## 备注

- 根因与 RTL 引用均使用包内相对路径及 RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`，不依赖开发者本机绝对路径。
