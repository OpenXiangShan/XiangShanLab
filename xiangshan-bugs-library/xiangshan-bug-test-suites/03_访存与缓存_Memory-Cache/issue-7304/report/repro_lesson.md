# #7304 复现经验：BtoT way 位图按位 OR 折叠导致 store miss 以 way_en=0 空写并丢失已提交 store

## 现象签名

- 缺陷程序 difftest（`run/runs/btot-lost-store.bin-nemu/emu.log` L94-L96）：`Assertion failed`；`at LogUtils.scala:133 assert(false.B) //assert at current module for better error location`；`[ERROR][time= 9027] SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner.dcache.dcache.missQueue.entries_1: BtoT request will never evict a way`。
- 同一日志 L55833-L55840：`cacheid=1,mask=ff,realpaddr=0x85014820: Refill test failed!`、`addr: 85014800`、`Gold: 5a5a5a5a5a5a5a5a...`、`Core: 1111222233334444...`、`Core 0: HIT BAD TRAP at pc = 0x80000570`（instrCnt=9,292，cycleCnt=9,268）；Core 1 也在自旋点 `0x80048144` HIT BAD TRAP（instrCnt=6,340，cycleCnt=9,268）。
- `--no-diff` 自检（`run/runs/btot-lost-store.bin-selfcheck/emu.log` L94-L96、L55829-L55832）：相同断言与错误（time=9027），Core 0 HIT BAD TRAP at pc=0x80000570（instrCnt=9,292，cycleCnt=9,268）。
- 对照 `control-noprobe.bin`（去掉 Core 1 对 0x8500c800 的 `amoswap.d` 探针）：无断言、无 refill 失配，Core 0 `HIT GOOD TRAP at pc = 0x8000052c`（instrCnt=9,293，cycleCnt=9,265），Core 1 `HIT GOOD TRAP at pc = 0x800481dc`（instrCnt=6,412，cycleCnt=9,265）。

## 定位要点

1. 现象换算：触发指令 `sd t0,0(s8)` @ `0x8000047c`（s8=0x85014800）ROB 已提交（波形 cycle 9013），但后续 `ld s4,0(s8)` @ `0x800004c0` 读回旧值 0x1111222233334444（difftest refill 于 cycle 9245 报 Core=1111... vs Gold=5a5a...），说明 store 在微架构上“完成”却未写入 cache。断言指向 `missQueue.entries_1` 的 BtoT 请求被 evict，是入口线索。
2. 触发组合：2-core SMP；同一 4-way L1D set 0x20 内并发 4 个 BtoT entry（entries_1/2 都占 way3、entries_3 way0、entries_4 way1）+ 1 个非 BtoT store miss（entries_0，目标 0x85014800）。Core 1 的 `amoswap.d` 对 0x8500c800 产生 Probe(toN)（波形 cycle 8995 到达），在 entries_1 尚未 `w_grantfirst` 时到达，`probe.block=0` 未阻塞；Probe(toN) 将 way3 meta 清为 Nothing（cycle 9000），随后 0x85010800 重新 refill 进同一 way3，形成重复 way 占用。
3. RTL 根因：`MissQueue.scala:1268-1284` 把各 BtoT entry 的 `Fill(nWays, hit) & way` 按位 OR 成 `btot_ways_for_set`，重复 way 位折叠；`MainPipe.scala:466-468` 用 `PopCount(io.btot_ways_for_set) > (nWays-2).U` 判断，无法阻止第 4 个 BtoT entry 落入重复 way。替换冲突触发 `evict_BtoT_way` 后，`MainPipe.scala:1047-1054` 计算 `next_evict_way = PriorityEncoderOH(~io.btot_ways_for_set)`，在 `btot_ways_for_set=4'hf` 时返回 4'h0；`MissQueue.scala:706-715` 将 0 锁存进非 BtoT store entry 的 `occupy_way`，重试时 `MainPipe.scala:375-394` 因 `miss_fail_cause_evict_btot` 选择 `s1_req.occupy_way=0` 作为 `s1_repl_way_en`，经 `s2_way_en` 传到 `s3_way_en=0`（`MainPipe.scala:534`）。s3 数据/元数据/tag 写 `way_en` 全为 0 成为 no-op，但 `store_hit_resp`（`MainPipe.scala:870-874`）仍报告完成。
4. 替换冲突来源：`MainPipe` 的 `s2_replace_block` 由各 entry `io.replace.block` 与 `miss_req_pipe_reg.block_and_alias_match` OR 得到（`MissQueue.scala:901-907,1261-1266,282-295`），entries_4 的 BtoT store 请求地址 0x85008800 恰好等于被替换 victim line 地址（`io_replace_way_way=0x1`、`s2_tag=0x85008`），因此 entries_1 与 entries_0 在 s2 依次被推入 `evict_BtoT_way` 路径；`MissQueue.scala:1206` 按 `s2_miss_id` 分发。
5. 规范判据：Volume I v20260120 §2.6（手册第 33 页 / PDF 第 52 页）要求 store 将 rs2 写入内存；§18.1.4.1 Load Value Axiom（第 89 页 / PDF 第 108 页）要求 load 返回 global memory order 中最新 store 写入的值；本 case 已提交 store 后同 hart load 读旧值，属 `violation`。§20.4.1.2 的 invalidate 放宽针对 CMO invalidate，不适用于一致性 Probe（`not_applicable`）。

## 可复用构造经验

- 用共享 `.S` 源生成缺陷与对照程序（`CONTROL_NOPROBE` 去掉 Core 1 的 `amoswap.d`），对照能证明缺陷依赖远端 Probe(toN) 与 BtoT 占用的交互；两程序均用 hart0/hart1 共享地址 handshake 控制时序，并用 `fence rw,rw` 保证 store/load 顺序。
- 构造 4 个 BtoT entry 占满同一 set 的关键是让同 set 不同 line 的 store miss 并发进入 MissQueue，并安排远端 Probe(toN) 在 BtoT 尚未 `w_grantfirst` 时到达、随后重新 refill 同一 way，制造两个 BtoT entry 的 `occupy_way` 重复；再让一个 BtoT 请求地址等于替换 victim line 地址，触发 `s2_replace_block` 链。
- 判定“store 是否真正写入”可依赖后续同地址 load 自检 + NEMU difftest refill 对比；波形上检查 `s3_way_en`、`io_data_write_bits_wmask/data_0`、`io_meta_write_valid`、`io_tag_write_valid` 与 `io_store_hit_resp_valid` 是否同时出现 way_en=0。
- 调试这类位图信号时，注意 `btot_ways_for_set` 是 way 位图（4 bits）而非计数器，`PopCount` 与 `PriorityEncoderOH(~vec)` 在 `vec=4'hf` 时给出 0；检查 `io_mainpipe_info_s2_next_evict_way` 是否为 0 可直接定位。
- 原始附件只有 raw BIN 时，用原始 `.S` + `link.ld` + `build.sh`（clang 21.1.2 与 binutils 2.42/objdump 15.2.0）重建 BIN 并逐字节比对，ELF/disasm 标 `reconstructed`。
- 构建选项差异：issue 为 `EMU_THREADS=8 EMU_TRACE=fst`，包内使用同 commit/config/cores 的隔离构建 `EMU_THREADS=8 EMU_TRACE=1` VCD 变体；因双核 difftest 的 `dlmopen` 与静态链接不兼容，EMU 由同一批 Verilator 对象去掉 `-static` 动态重链，运行结果与 issue 一致。波形 VCD cycle 与 emu.log time 存在约 49-50 个 reset 周期偏移（VCD 在 time=100 释放 reset），对照 issue 周期时需换算。
