# #5792 NewLoadUnit: matchInvalid/vp_match_fail path incorrectly preserves replay cause and creates a replay entry alongside rollback

核心bug:kmhv3 NewLoadUnit 在 s3 阶段 matchInvalid/vp_match_fail 回滚生效的同一周期仍置 lqWriteValid，未清除 lqWriteCause 就将优先级编码后的非零 replay cause 写入 LSQ/LRQ 并在同周期建立 replay 入队，使回滚 redirect 与 replay 两条终态路径并存并依赖后续 flush 掩盖，违背 load 回滚的单终态契约。

原始自检判定：`reproduced`（`selfcheck` / `good_trap`；架构结果按 issue 描述被后续 redirect flush 掩盖）

RTL 提交 `89261767d3f8d6d358c9b9411d833f0e09607496` · Config `DefaultConfig` · `NUM_CORES=1` · EMU `matched` · `artifacts/emulator/emu-89261767d3f8d6d358c9b9411d833f0e09607496`
参考模型：`selfcheck`（issue 未指定 Spike/NEMU；程序以 UART `RESULT:` 行和 trap CSR 自检，运行使用 `--no-diff`，未使用外部参考库）
EMU 来源：共享只读 `artifacts/legacy-build` 中精确匹配的 trace-enabled DefaultConfig/1-core 静态 ELF，只读复用并原样复制到包内 `artifacts/emulator/`；内嵌标记 `Core  0's Commit SHA is: 89261767d3, dirty: 0`；SHA256 `fc35b831c55bb3efbe5dbcf846c2d148bee170a31a8342a664b38942b408e23f`（详见 `artifacts/emulator/build_provenance.json`、`artifacts/emulator/local_index.json`）

候选程序 1 个（构造）· 实际运行 1 次
- `repro.bin` → `case/programs/src/repro.s` / `case/programs/elf/repro.elf` / `case/programs/disasm/repro.disasm`
  - SHA256：BIN `14a9c469bc7320d0da5b9d4d66d37c68f1fc90470eef8d31e4c09989ba4ad35f`；ELF `a77998c26f39543709dc878f9d0de0aad398f168157011bd1a521fed29313f5d`；disasm `d3d9ed2de1e5a3ae03427941e9101ecc4b35da79db78864ed13df955215b9863`；asm `8efc5b3cc40a80c67a22bdb0d98106e681ae672bab385918b023edd4473e7660`

## 触发条件合取式

(XiangShan kmhv3，DefaultConfig，NUM_CORES=1)
∧ (Sv39 分页启用，处理器在 S 模式执行测试程序)
∧ (执行存储指令 sd t2, 0(a1))
∧ (随后执行加载指令 ld s1, 0(a2)（PC=0x8000029c）)
∧ (a1=0x40000000)
∧ (a2=0x40400000)
∧ (Sv39 页表把 VA 0x40000000 与 VA 0x40400000 映射到同一物理地址 PA 0x88000000)
∧ (该 older store 与 load 物理地址相同而虚拟地址不同)
∧ (执行前 StoreQueue 中该 older store 的 STA 地址已有效且 STD 数据依赖于尚未返回的加载)
∧ (执行前 load 访问的 PA 0x88000000 对应缓存行不在 DCache 中)

完整规则：
(XiangShan kmhv3，DefaultConfig，NUM_CORES=1) ∧ (Sv39 分页启用，处理器在 S 模式执行测试程序) ∧ (执行存储指令 sd t2, 0(a1)) ∧ (随后执行加载指令 ld s1, 0(a2)（PC=0x8000029c）) ∧ (a1=0x40000000) ∧ (a2=0x40400000) ∧ (Sv39 页表把 VA 0x40000000 与 VA 0x40400000 映射到同一物理地址 PA 0x88000000) ∧ (该 older store 与 load 物理地址相同而虚拟地址不同) ∧ (执行前 StoreQueue 中该 older store 的 STA 地址已有效且 STD 数据依赖于尚未返回的加载) ∧ (执行前 load 访问的 PA 0x88000000 对应缓存行不在 DCache 中) ⇒ 允许的架构结果：程序正常完成且自检输出 RESULT: PASS，load 返回预期数据，matchInvalid 回滚路径不同时写入非零 replay cause 或建立 replay 条目（内部断言不触发）

## 运行结果

- `repro.bin`（`origin=constructed/issue-5792-matchinvalid-replay-cause`，`kind=built`）× selfcheck → `good_trap`（退出码 0，`outcome=good_trap`，`duration_seconds=22.046`，`timeout=3600`）
  - EMU 命令：`artifacts/emulator/emu-89261767d3f8d6d358c9b9411d833f0e09607496 -i case/programs/bin/repro.bin --no-diff --ram-size=256MB -I 10000 -C 20000 --dump-wave-full --wave-path=run/wave_full/repro-selfcheck.vcd`
  - 日志：`run/runs/repro-selfcheck/emu.log`（L5 commit 标记，L8 RESULT 行，L34544–L34545 GOOD TRAP 与计数）
  - 关键输出：`RESULT: PASS`，`Core 0: HIT GOOD TRAP at pc = 0x80000340`
  - 终止：`instrCnt=208`，`cycleCnt=9,612`，`IPC=0.021640`
  - 自检：expect `^RESULT: PASS$`，outcomes `good_trap`；`matches_expected=true`

程序机制：M-mode 清空中断委托并开放 PMP，设置 `satp=0x8000000000080008`（Sv39，root PA `0x80008000`），通过页表把 VA `0x40000000` 与 VA `0x40400000` 均映射到 PA `0x88000000`，`mret` 进入 S-mode VA `0x80000200`。S-mode 先执行 `li a1, 0x40000000; li a2, 0x40400000`，再用 `ld t0, 0x100(a1); ld t1, 0x100(a2)` 预热页表，随后 `ld t2, 0x200(a1)` 产生冷加载，`sd t2, 0(a1)` 让 store 的 STA 先就绪而 STD 依赖未返回的数据；32 条 `addi a2` 延迟后，在 PC `0x8000029c` 执行 `ld s1, 0(a2)`，该 load 与 older store 物理地址相同但虚拟地址不同，StoreQueue 产生 `matchInvalid=1`，同周期冷缓存行提供非零 replay cause（C_DM/C_BC）。程序按 issue 线以 `bnez s1, fail_path; li a0,0x1234; ecall` 自检并输出 `RESULT: PASS`；缺陷的真实运行时证据由完整波形给出（见下文）。

## AI 语义复核

- 结论：`matches_issue`（`ai_triage.verdict=matches_issue`，confidence `0.96`）
- issue 有效性：`valid`；目标 issue `type: bug/reported`、`module: memory`，state `closed`，作者 maxiaoran24 于 2026-04-09 报告并在 2026-04-10 更新说明；评论仅讨论附件 `test_MemBlock_replay.py` 的使用方式（Yan-Muzi 询问该 Python 文件用途，作者表示会补充场景说明），未否定 bug。
- 是否为真实 RTL bug：`true`（依据：程序在精确匹配 commit、DefaultConfig、1 核的 trace-enabled EMU 上实际运行；程序正常结束的结果与 issue 描述“后续 redirect flush 掩盖结果”一致，而完整波形在 cycle 8896 直接观测到 issue 所述 `matchInvalid` 回滚与 `lqWriteValid` 同周期并存、非零 replay cause 保留并触发 LoadQueueReplay 入队，修复分支 `0fc006cf` 的断言正是针对该条件。）
- Issue 期望：`matchInvalid/vp_match_fail` 是单终态回滚路径：应断言 rollback、清除所有 replay cause，且不向 LSQ/LRQ 建立 replay 条目，不得与其它 replay cause 路径同时成立。
- 实际观察：cycle 8896 `LoadUnit_0.s3.matchInvalid=1`、`rollbackValid_probe=1`、`lqWriteValid=1`、`lqWriteCause_6=1`（C_DM）、`lqWriteCause_8=1`（C_BC）、`lqWriteCauseOH_enc=0x40`、`io_lqWrite_bits_rep_info_cause_6=1`、`robIdx=68`、`vaddr=0x40400000`、`paddr=0x88000000`；同周期 `loadQueueReplay.io_enq_0_valid=1`、`needEnqueue_0=1`、`enqIndex=3`、`io_enq_0_bits_robIdx_value=68`、`io_enq_0_bits_rep_info_cause_6=1`；rollback redirect 直到 cycle 8899 才到达 LoadUnit/LoadQueueReplay。
- 理由：波形观测与 issue 描述及 RTL 源码机制（NewLoadUnit s3 rollback 与 lqWrite 同周期有效、lqWriteCause 未在 matchInvalid 时清零）逐项对应。
- 替代解释：已排除程序/环境误报：M-mode 清空 `mie/mideleg/medeleg`，PMP0 允许全部地址，`satp` 与页表映射覆盖代码页和别名页，trace-enabled EMU 内嵌 commit 与 dirty=0 标记匹配；程序正常完成是因为后续 redirect flush 清除了 replay 条目，并非缺陷不存在；cycle 8892 正常 replay 对照不置 `matchInvalid/rollback`，cycle 8956 仅 `matchInvalid` 且 cause 为 0 的对照不携带非零 cause，排除了“所有 replay 都如此”的误判。

## RTL 分析与最小复现

- 根因源码（commit `89261767d3f8d6d358c9b9411d833f0e09607496`）：
  - `src/main/scala/xiangshan/backend/fu/LoadUnit.scala`（NewLoadUnit）中：`s3` 阶段 `rollbackValid = pipeIn.valid && (rarViolation || matchInvalid) && endPipe`，当 `matchInvalid` 成立时进入回滚路径；同阶段 `lqWriteValid = pipeIn.valid && !doFastReplay && endPipe` 仍可为真，且 `lqWriteCause = Mux(s4HeadValid && s4HeadShouldReplay, s4HeadReplayCause, cause)` 在 `matchInvalid` 时保留其它 replay cause（如 dataInvalid/nuke/C_DM/C_BC 等），随后经 `PriorityEncoderOH(lqWriteCause)` 写入 `lqWrite.rep_info.cause`。
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala` 的 `cause` 枚举包含 `C_DM=6`、`C_WF=7`、`C_BC=8`、`C_NK=11` 等；本波形中 `lqWriteCause_6` 与 `lqWriteCause_8` 同周期为 1 时 `PriorityEncoderOH` 选中 bit 6，replay 条目携带 `rep_info.cause=C_DM` 入队。
  - issue 描述的 `vp_match_fail` 属于同一 `matchInvalid` 回滚语义；`lqWriteCause` 未清零使本应被回滚消除的 load 同时建立 LSQ/LRQ replay 条目，违背单终态契约。修复分支 `origin/fix-matchinvalid-replay` 提交 `0fc006cf395ca722eaf1012c1cb9a92a91dd7dc9`（`fix(LoadUnit): clear replay cause on matchInvalid writeback`，仅作修复线索，未用于运行）在 `matchInvalid` 时清除 `lqWriteCause` 并加入断言 `!(lqWriteValid && matchInvalid && lqWriteCause.asUInt.orR)`，直接对应本波形的同周期违例。
- 触发条件（合取式）已在上文 `## 触发条件合取式` 给出；核心是 Sv39 别名虚拟页让 older store 与 younger load 物理地址相同而虚拟地址不同，forward 掩码阻止转发，`StoreQueue` 返回 `matchInvalid`，同时冷缓存行提供非零 replay cause（C_DM/C_BC），二者在 LoadUnit s3 同周期相遇。
- 与 issue 附件场景的关系：issue 描述的场景名为 `sq_datainvalid_matchinvalid_nuke`（no TLB error、no DCache replay/miss/bank-conflict、SQ dataInvalid=1 且 matchInvalid=1、stld violation memoryViolation level=1 后 flush/nuke recovery），附件 `case/attachments/test_MemBlock_replay.py` 是作者说明该场景的 Python DUT 测试代码，不可直接作为 RISC-V 程序运行。本包构造的别名 VA 页程序在物理地址匹配 + vaddr 不匹配时同样驱动 `matchInvalid` 与非零 replay cause（C_DM/C_BC）同周期，复现的是同一 `NewLoadUnit` matchInvalid 保留 replay cause 并建立 replay 条目的根因；未逐信号重放附件中的 nuke/bank-conflict 组合。
- 最小复现构造：`case/programs/src/repro.s`（配 `case/programs/src/repro.ld`、`case/programs/src/build.sh`）在 M-mode 安装 Sv39 页表（root PA `0x80008000`；`root[1]→L1B`、`root[2]→L1A`；L1B[0]→L0D、L1B[2]→L0E；L0D[0] 与 L0E[0] 均指向 PA `0x88000000`，PTE 标志 `0xcf`；VA `0x80000000` 恒等映射供代码执行），PMP0 全放行后 `mret` 到 S-mode `0x80000200`，按上节指令序列触发 PC `0x8000029c` 的 load；trap handler 检查 `mcause=9 && a0=0x1234` 打印 `RESULT: PASS` 并跳到 `0x80000340` 的 GOOD TRAP（`.word 0x6b`），否则打印 `RESULT: FAIL mcause=.. mepc=.. mtval=..`。
- 编译/重建：`bash case/programs/src/build.sh <isolated-output-dir>`，使用 `riscv64-unknown-elf-gcc 16.1.0`、`objcopy`、`objdump`，`-march=rv64gc -mabi=lp64`。在隔离临时目录重复构建两次，BIN/ELF/disasm 均 `cmp -s` 逐字节一致（`programs.json:rebuild` 全部为 true）。本程序无原始 ELF/BIN（issue 无 RISC-V 可执行附件），四件套均由构造源码生成。
- 验证：`run/runs/repro-selfcheck/result.json` 记录 outcome `good_trap`、selfcheck `matches_expected=true`、退出码 0、完整波形 `complete=true`；`run/result.json` 中 `reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

## 波形分析与规范分析

- 使用 wavekit 0.8.3 对完整波形分析，采样时钟 `TOP.clock` posedge；自动检查 C1–C4/C7 pass、C5/C6 unknown，人工深层复核补充 W5–W8 后结论为 `status=pass`、`bug_consistency.verdict=consistent`（confidence `high`），详见 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`，`run/result.json:wave` 已同步该判定。
- 关键波形证据（均在同一完整波形内，位于关键窗口 cycles 8880..8980）：
  - cycle 8895 `inner_lsq.storeQueue.forwardModule`：`io_query_0_s2Resp_valid=1`、`io_query_0_s2Resp_bits_matchInvalid=1`、`s2CanForward=1`、`s2PaddrMatchVec=1`、`s2DataInValid=1`、`s2SafeForward=1`（物理地址匹配但转发数据无效/不安全，load 被标记 matchInvalid）。
  - cycle 8896 `inner_LoadUnit_0.s3`：`matchInvalid=1`、`rollbackValid_probe=1`、`io_rollback_valid=1`（level=1, robIdx=68）、`lqWriteValid=1`、`io_pipeIn_valid=1`、`io_pipeIn_bits_matchInvalid=1`、`lqWriteCause_6=1`、`lqWriteCause_8=1`、`lqWriteCauseOH_enc=0x40`、`io_lqWrite_bits_rep_info_cause_6=1`、`io_lqWrite_bits_isLoadReplay=1`、`io_lqWrite_bits_uop_robIdx_value=68`、`io_lqWrite_bits_vaddr=0x40400000`、`io_lqWrite_bits_paddr=0x88000000`；同周期 `loadQueueReplay.io_enq_0_valid=1`、`needEnqueue_0=1`、`enqIndex=3`、`io_enq_0_bits_uop_robIdx_value=68`、`io_enq_0_bits_vaddr=0x40400000`、`io_enq_0_bits_rep_info_cause_6=1`；此时 `io_redirect_valid=0`。
  - cycle 8897–8904：`matchInvalid` 保持为 1，`lqWriteValid=0`，rollback robIdx=68 保持，replay 入队已结束。
  - cycle 8899：`loadQueueReplay.io_redirect_valid=1`、`level=1`、`robIdx=68`；`LoadUnit_0.io_redirect_valid=1`、`level=1`、`robIdx=68`。rollback redirect 晚于 replay 入队 3 周期到达，期间回滚与 replay 条目并存。
  - 对照 cycle 8892（正常 replay，robIdx=33，vaddr=0x40000200，paddr=0x88000200）：`matchInvalid=0`、`rollbackValid_probe=0`、`lqWriteValid=1`、`lqWriteCause_6=1`、`lqWriteCause_8=1`、`causeOH=0x40`、`rep_info_cause_6=1`、`loadQueueReplay.io_enq_0_valid=1`、`needEnqueue_0=1`、`enqIndex=0`；对照 cycle 8956（`LoadUnit_2.s3` 仅 `matchInvalid=1`、`rollbackValid_probe=1`、`lqWriteValid=1`）：`lqWriteCause` 各位全 0、`lqWriteCauseOH_enc=0`，不产生携带非零 cause 的 replay 条目。支持“须 `matchInvalid` 与非零 replay cause 同周期”才触发。
  - 目标指令位置：反汇编 `case/programs/disasm/repro.disasm: 8000029c: 00063483 ld s1,0(a2)`；波形 PC 信号在 rename/dispatch/rob_commit 等 36 个事件命中 `0x8000029c`（C4 pass）。波形的 `uop_pc` 字段存在与反汇编不一致的异常取值，本报告不引用 `uop_pc`，以反汇编地址 + `robIdx=68` + `vaddr/paddr` + 信号时序交叉确认。
  - 周期编号说明：wavekit 周期为 `TOP.clock` 上升沿采样序号；日志 `cycleCnt=9612` 与波形终止周期约 9666 存在约 54 周期偏移，日志 L34544/L34545 的 `HIT GOOD TRAP at pc=0x80000340` 与波形末 UART `RESULT: PASS` 一致。
- 完整波形：`run/wave_full/repro-selfcheck.vcd`（bytes `1729793560`，SHA256 `43d948f61c2db5a121199d3d91aafe744f43a7c03ad688c71c18b955964441c4`，`complete=true`，`truncated=false`）；`run/wave_full/**` 不进入 `deliver/`、`manifest.json`、`SHA256SUMS`，分析/报告完成后已清理并保留路径、字节数、SHA256、complete 与 `purged=true`/`purged_at`/`purge_reason` 元数据。
- 交付派生窗口：`run/wave/repro_window.vcd`（cycles `8880..8980`，bytes `38353`，SHA256 `56e02c13759d72af4d12a9bf167d24afd7da485d5891e01d4bed59b27617773b`，105 个选定信号的派生窗口，非二进制截断），事件文本 `run/wave/text/repro_events.txt`，清单 `run/wave/wave_manifest.json`。
- RISC-V 规范分析：未进行。issue 描述明确标注这不是 RISC-V ISA 问题（内部流水线 replay/rollback 契约缺陷），因此未调用 `/xs-riscv-manual`，本包不生成 `report/spec_analysis.*`；程序架构行为符合正常完成路径，判定依据为 RTL 源码与完整波形证据。

## 结论

- `verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`。
- 精确匹配 RTL commit `89261767d3f8d6d358c9b9411d833f0e09607496` 的 trace-enabled DefaultConfig/1-core EMU 上，构造的最小程序按预期正常完成（`RESULT: PASS`，GOOD TRAP at pc=0x80000340）；完整波形 cycle 8896 直接证明 `LoadUnit_0.s3` 在 `matchInvalid` 回滚同周期仍 `lqWriteValid=1` 并保留非零 `lqWriteCause`（C_DM），同周期向 `LoadQueueReplay` 入队 replay 条目，rollback redirect 晚 3 周期于 cycle 8899 到达，形成回滚与 replay 两条终态路径并存，与 issue 描述及修复提交 `0fc006cf` 的断言一致。
- 完整波形已按策略清理，关键窗口与派生事件文本随交付包提供；`run/wave_full/**` 不在 deliver 与清单中。

产物目录 . · [result.json](../run/result.json)
