# #7304 带程序复现 · reproduced

核心bug:DCache MissQueue 将同 set 各 BtoT entry 的 occupy_way 按位 OR 归并为 btot_ways_for_set，重复 way 位折叠使 4-way set 容纳 4 个 BtoT entry 后该向量变成 4'hf；随后非 BtoT store miss 在 MainPipe s2 遇到替换冲突触发 evict_BtoT_way，MissQueue 以 `PriorityEncoderOH(~btot_ways_for_set)` 得到 4'h0 并锁存为该 store 的 occupy_way，s1_repl_way_en/way_en 随之为 4'h0，s3 的 data/meta/tag 写全部 no-op 却仍通过 store_hit_resp 完成，已提交的 `sd t0,0(s8)`（0x85014800←0x5a5a5a5a5a5a5a5a）被静默丢弃，后续 `ld s4,0(s8)` 读到旧值 0x1111222233334444 并触发 XSTrap 0x80000570。

原始 difftest 判定：`reproduced`（`assertion`）

RTL 提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8`
参考模型：nemu `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`artifacts/references/ready-nemu.so`，来自 ready-to-run@05f8ea688bfae924d1189edd8aaec05b5e2f5ab8，SHA256 `94e67b5c827774213be16b45963aa7d90015b3807d088af9986ba663031f5501`，commit_verified=false，provenance_verified=true）

候选程序 2 个 · 实际运行 4 次
- `btot-lost-store.bin` 反汇编：`case/programs/disasm/btot-lost-store.disasm`（触发指令 `sd t0,0(s8)` @ `0x8000047c`，s8=0x85014800；失败指令 `ld s4,0(s8)` @ `0x800004c0` 读回旧值后走 `bne` @ `0x800004e4` → `lost_store_trap`，XSTrap @ `0x80000570`）
- `control-noprobe.bin` 反汇编：`case/programs/disasm/control-noprobe.disasm`（去掉 Core 1 对 0x8500c800 的 `amoswap.d` 探针，其余同步与 store/load 检查相同）

## 运行结果

- `btot-lost-store.bin`（raw，`case/attachments/issue-7304/attachment/btot-lost-store.bin`）× nemu → `assertion`（退出码 1，205.077s）
  - 断言：`run/runs/btot-lost-store.bin-nemu/emu.log` L94-L96 `Assertion failed`；`at LogUtils.scala:133 assert(false.B) //assert at current module for better error location`；`[ERROR][time= 9027] SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner.dcache.dcache.missQueue.entries_1: BtoT request will never evict a way`
  - difftest refill 失配：L55833 `cacheid=1,mask=ff,realpaddr=0x85014820: Refill test failed!`；L55834 `addr: 85014800`；L55835 `Gold: 5a5a5a5a5a5a5a5a0000000000000000...`；L55836 `Core: 11112222333344440000000000000000...`
  - 结束：L55837 `Core 0: HIT BAD TRAP at pc = 0x80000570`；L55838 `Core-0 instrCnt = 9,292, cycleCnt = 9,268, IPC = 1.002590`；L55839 `Core 1: HIT BAD TRAP at pc = 0x80048144`；L55840 `Core-1 instrCnt = 6,340, cycleCnt = 9,268, IPC = 0.684074`
  - 提交校验：L5 `Core  1's Commit SHA is: f2145ad6dd, dirty: 0`；L55 `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`
- `btot-lost-store.bin`（raw，同上）× selfcheck（`--no-diff`）→ `assertion`（退出码 1，180.716s）
  - 断言：`run/runs/btot-lost-store.bin-selfcheck/emu.log` L94-L96 相同 `Assertion failed`、`LogUtils.scala:133` 与 `missQueue.entries_1: BtoT request will never evict a way`（time=9027）
  - 结束：L55829 `Core 0: HIT BAD TRAP at pc = 0x80000570`；L55830 `Core-0 instrCnt = 9,292, cycleCnt = 9,268, IPC = 1.002590`；L55831 `Core 1: HIT BAD TRAP at pc = 0x80048144`；L55832 `Core-1 instrCnt = 6,340, cycleCnt = 9,268, IPC = 0.684074`
- `control-noprobe.bin`（raw，`case/attachments/issue-7304/attachment/control-noprobe.bin`）× nemu → `good_trap`（退出码 0，298.583s）
  - 结束：`run/runs/control-noprobe.bin-nemu/emu.log` L55833 `Core 0: HIT GOOD TRAP at pc = 0x8000052c`；L55834 `Core-0 instrCnt = 9,293, cycleCnt = 9,265, IPC = 1.003022`；L55835 `Core 1: HIT GOOD TRAP at pc = 0x800481dc`；L55836 `Core-1 instrCnt = 6,412, cycleCnt = 9,265, IPC = 0.692067`；无 Assertion/ERROR/Refill failed
- `control-noprobe.bin`（raw，同上）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0，224.997s）
  - 结束：`run/runs/control-noprobe.bin-selfcheck/emu.log` L55829 `Core 0: HIT GOOD TRAP at pc = 0x8000052c`；L55830 `Core-0 instrCnt = 9,293, cycleCnt = 9,265, IPC = 1.003022`；L55831 `Core 1: HIT GOOD TRAP at pc = 0x800481dc`；L55832 `Core-1 instrCnt = 6,412, cycleCnt = 9,265, IPC = 0.692067`；无 Assertion/ERROR/Refill failed

四次运行均使用 trace-enabled EMU 并采集完整 VCD 波形到 `run/wave_full/`（`complete=true`、`truncated=false`，分析/报告完成后清理并保留路径、字节数、SHA256 与清理元数据；详见 `run/wave/wave_manifest.json`、`report/wave_analysis.json`）。

## RTL 分析

- 触发路径：Core 0 在 `0x8000047c` 执行 `sd t0,0(s8)`（s8=0x85014800，数据 0x5a5a5a5a5a5a5a5a），ROB 于波形 cycle 9013 提交；同一 set 0x20 内有 4 个 BtoT entry（entries_1 占 way3、entries_2 占 way3、entries_3 占 way0、entries_4 占 way1）以及该非 BtoT store miss entries_0。Core 1 对 0x8500c800 的 `amoswap.d` 产生 Probe(toN)（Core 0 波形 cycle 8995 到达，s3 于 9000 以 way_en=0x8 将 way3 meta 清为 Nothing；此时 entries_1 尚未 `w_grantfirst`，`missQueue.io_probe_block=0`，未阻塞 entries_1），随后 0x85010800 重新 refill 进同一 way3，使 entries_1 与 entries_2 的 `occupy_way` 都指向 way3（0x8）。
- 缺陷 1（`src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:1268-1284` @ `f2145ad6dd`）：`btot_evict_set_hit` 与 `btot_occupy_ways` 逐 entry 计算后按位 OR 合并，每个 entry 贡献 `Fill(nWays, hit) & way`；重复 way 位在 OR 中折叠，`io.btot_ways_for_set` 只是 4 位 way 位图而非计数，`io.occupy_fail(i) := PopCount(occupy_ways) > (nWays-2).U` 因此低估占用。4-way set 上 4 个 BtoT entry 的 way 集合为 {way3, way0, way1} 时 `btot_ways_for_set=4'b1011`（3 位），PopCount=3>2 触发 `io_occupy_fail`，但 `MainPipe.scala:466-468` 的 `s2_has_more_then_3_ways_BtoT = PopCount(io.btot_ways_for_set) > (nWays-2).U` 仅看到 3 位而放行第 4 个 BtoT entry 占入重复 way，最终 `btot_ways_for_set` 变为 4'hf。
- 缺陷 2（`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:1047-1054,1013-1019,375-394,534`）：波形 cycle 9076-9077 entries_1 在 s2 因 `s2_replace_block`（`io_replace_way_way=0x1`、`s2_tag=0x85008`、`replace.req.bits.addr=0x85008800` 与 entries_4 的 BtoT store 请求地址匹配）触发 `s2_can_go_to_mq_evict_fail`，`io.mainpipe_info.s2_evict_BtoT_way=1`、`s2_next_evict_way=PriorityEncoderOH(~io.btot_ways_for_set)`；entries_1 将 `evict_BtoT_way` 置 1 并改占 way2（occupy_way 0x8→0x4），`btot_ways_for_set` 于 9077 变为 4'hf。cycle 9079 entries_0（非 BtoT store miss，addr 0x85014800）在 s2 同样命中 `s2_replace_block`，`next_evict_way=PriorityEncoderOH(~4'hf)=4'h0`，于 9080 锁存 `evict_BtoT_way=1`、`miss_fail_cause_evict_btot=1`，而 `occupy_way` 保持 4'h0。重试握手于 9080 进入 MainPipe：s1 9081 携带 `fce=1, occupy_way=0`，`s1_repl_way_en = Mux(s1_req.miss_fail_cause_evict_btot, s1_req.occupy_way, UIntToOH(io.replace_way.way))` 选到 `s1_req.occupy_way=0`，`s1_way_en=0`；经 `s2_way_en=0`（9082）锁存到 `s3_way_en=0`（9083，`MainPipe.scala:534`）。
- 缺陷 3（`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:906-946,963-964,870-874,508-514`）：cycle 9083 该 store 在 s3 `s3_fire=1`，`io_data_write.valid=1`、`wmask=0xff`、`data_0=0x5a5a5a5a5a5a5a5a`（数据来自 `Mux(s2_req.miss, io.refill_info.bits.store_data, s2_req.store_data)`），`io_meta_write.valid=1`、`io_tag_write.valid=1`，但三者 `way_en` 均为 `s3_way_en=0`，写入全部无效；同时 `io.store_hit_resp.valid := s3_valid && (s3_store_can_go || (s3_miss_can_go && s3_req.isStore))` 为 1（id=0），该 store 被当作已完成返回并释放 LSQ/ROB 资源。随后 0x85014800 行的 tag/data 仍为旧值。
- 缺陷 4（`src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:901-907,1261-1266,282-295,1206`、`MainPipe.scala:743-754,955-957,859-880`）：Probe(toN) 到达时 entries_1 尚未 `w_grantfirst`，`probe.block` 条件 `req_valid && w_grantfirst && 同 block && alias` 为 0，因此未阻塞；`MainPipe` 的 `s2_replace_block` 通过各 entry `io.replace.block` 的 OR 与 `miss_req_pipe_reg.block_and_alias_match` 形成，使同 set 替换冲突将 entries_1、entries_0 依次推入 `evict_BtoT_way` 路径；`MissQueue.scala:1206` 按 `s2_miss_id` 将 `evict_BtoT_way`/`next_evict_way` 分发到对应 entry。`XSError(req_valid && req.isBtoT && io.main_pipe_evict_BtoT_way, "BtoT request will never evict a way")`（`MissQueue.scala:713-715`）在 entries_1 于 cycle 9076 收到 `evict_BtoT_way` 时触发，对应 emu.log `[ERROR][time= 9027] ...missQueue.entries_1: BtoT request will never evict a way`。
- 架构后果（波形 cycle 9245-9320）：后续 `ld s4,0(s8)`（`0x800004c0`）在 9247 提交，DCache refill 于 9245 从旧数据返回 `difftest_refill_data_0=0x1111222233334444`（emu.log L55833-L55836 `Gold: 5a5a...` vs `Core: 1111...`），`bne` 于 9252 提交并跳转 `lost_store_trap`，XSTrap `0x80000570` 于 9320 提交（`basicDebug_isXSTrap=1`）；期间 ROB 无 redirect/flush 干扰 store 生命周期（仅 9110-9112 有 fence 相关 flush/redirect）。波形 VCD cycle 与 issue/emu.log cycle 存在约 49-50 个 reset 周期偏移（VCD 在 time=100 释放 reset；emu.log `time=9027` 对应 VCD cycle 9076/9077）。
- 对照验证：`control-noprobe.bin` 仅去掉 Core 1 的 `amoswap.d` Probe(toN)，在相同 EMU 上无断言、无 refill 失配，Core 0 `HIT GOOD TRAP at pc=0x8000052c`、Core 1 `HIT GOOD TRAP at pc=0x800481dc`（cycleCnt=9,265），说明缺陷依赖 Probe(toN) 与 BtoT 占用的交互。
- 重建与回编译：原始附件 `dcache-btot-zero-onehot.zip` 仅含 raw BIN、`.S` 源、`link.ld` 与 `build.sh`，未提供 ELF；包内 `case/programs/src/btot-lost-store.s`、`case/programs/src/control-noprobe.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh` 隔离重建的 BIN 与原始附件 BIN 逐字节一致（`btot-lost-store.bin` SHA256 `3e66f7fd838301db320d76eb8b71e6fd91eab9b8f4167c091cb20bf7845c4098`，`control-noprobe.bin` SHA256 `fee7525b4810fa7b0499156aadfc61d31474857e43b4027f9bdd410c70bfe1db`）；包内 `.elf`/`.disasm` 标为 `reconstructed`，不声称与不存在的原始 ELF 逐字节一致。
- EMU 构建与运行环境：按 issue 的 commit/config/cores 在隔离目录构建（Verilator 5.052、mill 0.12.3、`EMU_TRACE=1`、`EMU_TRACE_ALL=1`、`EMU_THREADS=8`、`WITH_CHISELDB=1`、`WITH_CONSTANTIN=1`、`EMU_OPTIMIZE="-O3 -fno-table"`、`STOP_COND=0`）；issue 使用 `EMU_TRACE=fst`，本次使用 VCD。原静态链接 EMU 在双核 difftest 下因 `dlmopen` 报 `Failed loading so_handler: invalid namespace`，改为由同一批 Verilator 对象去掉 `-static` 动态重链，二进制 SHA256 `7621abd9271a594556e3ae3086956547a6d2dfa1cfeeec5ec29e1c30227f9c16`（641,587,960 字节），运行行为与提交校验一致。

## RISC-V 规范分析

判定 `violation`（置信度 high），详见 `report/spec_analysis_report.md` / `report/spec_analysis.json`（手册 The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture v20260120，最新核验正式版）：
- F1 §2.6 Load and Store Instructions（手册第 33 页 / PDF 第 52 页）：Loads copy a value from memory to register rd；Stores copy the value in register rs2 to memory —— 已提交的 `sd t0,0(s8)` 必须将 0x5a5a5a5a5a5a5a5a 写入 0x85014800，后续同 hart 的 `ld s4,0(s8)` 应读到该值；DUT 写端口 way_en=0 导致 store 未落地、load 读回旧值 0x1111222233334444，`violation`。
- F2 §18.1.4.1 Load Value Axiom（第 89 页 / PDF 第 108 页）：load 返回的每个字节必须是 global memory order 中最新写入该字节的 store 的值 —— DUT 的 load 返回的旧值不是任何在前的 store 所写，`violation`。
- F3 §18.1.4 Memory Model Axioms（第 89 页 / PDF 第 108 页）：符合 RVWMO 的执行需存在满足 preserved program order、load value axiom、atomicity axiom、progress axiom 的 global memory order —— DUT 执行违反 load value axiom，`violation`。
- F4 §18.1 Definition of the RVWMO Memory Model（第 85 页 / PDF 第 104 页）：单 hart 从其他访存指令视角按序执行，多 hart 访存顺序由内存模型约束 —— 本 case 中同 hart 的 store 后 load 观察到旧值，不属于允许的乱序，`violation`。
- F5 §20.4.1.2 Load Values（第 100 页 / PDF 第 119 页）：该条针对 CMO invalidate 操作对 load 返回值的放宽，本 case 的 Probe(toN) 是缓存一致性探针而非 CMO invalidate，`not_applicable`。
- F6 §2.6 Load and Store Instructions（第 33 页 / PDF 第 52 页）：自定义 `0x0005006b`/`0x000bad6b` trap 指令与 HIT BAD TRAP 判定属实现自定义环境，规范未规定，`not_specified`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：匹配 commit/config/cores 的 RTL EMU 上程序实际触发 `MissQueue.entries_1: BtoT request will never evict a way` 断言，`--no-diff` 自检同样触发并以 HIT BAD TRAP 0x80000570 结束；对照程序在相同 EMU 上 HIT GOOD TRAP；RTL 源码与波形逐周期追踪确认 btot_ways_for_set 重复 way 折叠、next_evict_way=0、way_en=0 空写与 store 丢失）
- Issue 期望：4-way set 最多 3 个 BtoT entry 占不同 way，`s2_next_evict_way` 不为 0；Core 0 已提交的 `sd t0,0(s8)` 写入 0x5a5a5a5a5a5a5a5a，后续 `ld s4,0(s8)` 读回该值并走成功路径 `HIT GOOD TRAP at pc=0x8000052c`（instrCnt=9,293，cycleCnt=9,265）。
- 实际观察：difftest 报 `Refill test failed!`（`addr: 85014800`，`Gold: 5a5a5a5a5a5a5a5a...`，`Core: 1111222233334444...`）、`Core 0: HIT BAD TRAP at pc = 0x80000570`（instrCnt=9,292，cycleCnt=9,268），并伴随 `missQueue.entries_1: BtoT request will never evict a way` 断言（time=9027）；`--no-diff` 同样断言并 HIT BAD TRAP 0x80000570。与 issue 描述逐项一致。
- 理由：失败签名（断言位置与 time、refill 失配地址/数据、HIT BAD TRAP PC 与周期计数）与 issue 完全吻合；NEMU 参考期望值 `0x5a5a5a5a5a5a5a5a` 符合 RISC-V 规范；对照程序 `control-noprobe.bin` 在同一 EMU 上无断言、HIT GOOD TRAP 0x8000052c；issue 标签 `type: bug/reported`、`module: memory`、`version: kunminghu-v2`；RTL `MissQueue.scala:1268-1284` 与 `MainPipe.scala:466-468,375-394,1047-1054` 直接解释缺陷机制。
- 替代解释：程序自身、参考模型或环境错误、Probe(toN) 本身导致 store 丢失等均不成立；control-noprobe 仅去掉 Core 1 的 `amoswap.d` 探针即恢复正常，且波形显示 store 在 s3 以 `way_en=0` 完成 `store_hit_resp`，数据端口上已出现正确数据 `0x5a5a5a5a5a5a5a5a`，排除 store 数据错误；`MissQueue.scala:713-715` 的 XSError 条件与波形 entries_1 `evict_BtoT_way` 脉冲精确对应。issue 默认 ABORT 位置 0x8000036c 与本次 STOP_COND=0 构建的断言位置差异属于构建配置差异（LogUtils.scala:133 统一日志位置），断言模块与 time 相同；Core 1 HIT BAD TRAP pc 0x80048144 为自旋等待点，与 issue 的 Core 1 行为一致。
  - 证据：`run/runs/btot-lost-store.bin-nemu/emu.log`、`run/runs/btot-lost-store.bin-selfcheck/emu.log`、`run/runs/control-noprobe.bin-nemu/emu.log`、`run/runs/control-noprobe.bin-selfcheck/emu.log`、`case/programs/disasm/btot-lost-store.disasm`、`report/wave_analysis.json`

## 波形与规范产物

- 完整波形（分析期间位于 `run/wave_full/`，分析/报告后清理并保留元数据）、关键窗口与清单：`run/wave/wave_manifest.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`

## 结论

`reproduced`：issue #7304 在精确匹配 RTL `f2145ad6dd`、`KunminghuV2Config`、2 cores 的 trace-enabled EMU 与 ready-to-run NEMU 参考模型上复现，属于真实运行时 RTL bug，满足交付门禁（`deliver=true`）。

产物目录 `2026_issue_kmhv2/deliver/issue-7304` · [result.json](../run/result.json) · [version.json](../run/version.json)
