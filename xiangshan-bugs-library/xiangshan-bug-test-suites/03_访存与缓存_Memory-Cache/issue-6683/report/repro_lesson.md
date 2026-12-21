# #6683 复用经验：PMA c=0 主存访问被编码为 CHI Device 并触发 memory NCB 断言

## 复现要点
- 必须使用 `KunminghuV2Config`（包含 `WithCHI`，`EnableCHI=true`）及 1-core trace-enabled EMU。`DefaultConfig` 的 `EnableCHI` 默认为 `false`，不会走 CHI memory NCB 路径；共享索引在 42f87803 下只有 `DefaultConfig`，因此需要隔离构建同 commit/config/core 的 EMU。
- 运行方式：`-i case/programs/bin/uncache_pma.bin --no-diff --ram-size=256MB -I 200000 -C 200000 -s 0`。判定签名是 `Core 0: ABORT at pc = 0x800000cc`、`Core-0 instrCnt = 50, cycleCnt = 4,423` 与 `Assertion failed: illegal MemAttr asserted: Device`，退出码 1。
- `0x800000cc` 是 issue 报告的 ABORT PC（反汇编为 `li s2,0`），不是触发请求的 store PC；真正的首个非缓存 store 是 `0x800000b0: sd t3,0(s0)`。

## 波形取证技巧
- 在 memory NCB 层次 `TOP.SimTop.cpu.l_soc.chi_llcBridge_opt.uNCB200` 观测 `io_chi_rxreq_flitv` 与 `io_chi_rxreq_flit_*`：本例 cycle 4475 为 `Addr=0x80100000`、`Opcode=0x1c`、`MemAttr=0x2`、`Size=3`。
- `Opcode=0x1c` 是 `WriteNoSnpPtl`（`WriteNoSnpFull` 是 `0x1d`）；`Size=3` 是 8B，与 `sd` 一致。不要凭直觉把 `0x1c` 当成 Full。
- `MemAttr=0x2` 的 bit1 为 Device（`CHIFieldMemAttr.BIT_DEVICE=1`）。cycle 4476 进入 `uRXREQ` 后同时看 `regRXREQ_flitv=1`、`regRXREQ_flit_MemAttr=2`、`debug_IllegalMemAttr=1`、`debug_IllegalMemAttr_Device=1`，即可把波形与日志断言一一对应。
- 不要用 `io_commits_info_*_commit_v` 单独判退休；它是 ROB 提交项快照。应结合同周期 `io_commits_commitValid_0=1` 与 `commit_w=1`。本例 cycle 4456 目标 PC 0x800000cc 在 ROB item 1，`commit_v=1`、`commit_w=0`、`commitValid_0=0`，未退休；cycles 4458..4477 ROB head 停在 `0x800000b0` 等待访问完成。

## RTL 定位线索（commit 42f87803d10bc21bbc5df2807a2fc07db6c9dc89）
- `src/main/scala/xiangshan/backend/fu/PMA.scala:217`：`resp.mmio := !cfg.c`，PMA c=0 被标记为 MMIO/非缓存。
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:469-470`、`LoadUnit.scala:1223`：`s2_memBackTypeMM = !s2_pmp.mmio`，把 PMA 结果传播到 L2。
- `coupledL2/src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:119,264-268`：`device = !isBackTypeMM`，主存非缓存请求因此带 Device 属性。
- `src/main/scala/top/Top.scala:123-157,521-524`：memory LLC NCB（`chi_llcBridge_opt`）默认 `acceptMemAttrDevice=false`，仅低 2 GiB 的 MMIO NCB 显式设为 `true`；`0x80100000` 路由到 memory NCB。
- `openLLC/openNCB/src/main/scala/openncb/NCBParameters.scala:193` 与 `NCBUpstreamRXREQ.scala:1045-1059`：Device 且不接受时断言 `illegal MemAttr asserted: Device`。
