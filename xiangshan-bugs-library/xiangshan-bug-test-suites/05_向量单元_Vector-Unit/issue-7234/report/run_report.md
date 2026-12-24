# #7234 带程序复现 · reproduced

核心bug:向量访存元素1命中 mcontrol6 地址 trigger 时 DUT 以 vstart=1 陷入，但 Store 路径因 StoreQueue.toSbufferVecValid 在异常标志有效时把整个 16 字节请求的 vecValid 置 0，Sbuffer 门控后元素0字节从未写入；Load 路径在 s1_exception 已 kill DCache 的情况下仍把被 kill 的 s3_merged_data_frm_pipe 数据经 VLMergeBuffer 合并进元素0，mret 从 vstart=1 重执行后元素0永久丢失或被破坏。

## 基本信息

- Issue：`issue-7234`，标题 `[Bug] Unit-stride vector load/store hitting non-zero-element mcontrol6 trigger sets vstart > 0 without committing lower elements, causing silent element-0 loss/corruption after mret (kunminghu-v2)`。
- 状态：open，标签 type bug / reported，模块 vector，版本 kunminghu-v2，作者 msuadOf，创建 2026-12-15T04:56:29Z，更新 2026-12-18T10:17:01Z，`has_comments=false`。
- RTL 基线：`kunminghu-v2` commit `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`（`fix(tso): ignore inactive flows in sbuffer merge restrictions`，2026-11-12）。Issue 另提到最新 HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` RTL 相同，以及 v3 对比 commit `04d38fe2acf604921bc3fe74b34e39a93a0115bc`；本包只按精确匹配的 7a1bbc EMU 复现，未测试 v3 与 HEAD。
- EMU：`artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`，SHA256 `f67e5409ab45a3aa9b007afa045a25ac70ac21df1209c8ddf0d4c989dbb75b32`，内嵌 commit `7a1bbc6087`（dirty 0），DefaultConfig，1 core，EMU_THREADS=16，trace VCD，difftest 1，chiseldb 1，status verified。构建日志证据见 `run/version.json`。
- 参考模型：NEMU `artifacts/references/ready-nemu.so`，SHA256 `f0c3361bb8f3e186ad55567918a7e8b93c28341366e02ba354229e825cfb8d0f`，来自 ready-to-run commit `c5a45bc861b64db88e7048a62f6ed350c75639cf` 的 `riscv64-nemu-interpreter-so`（NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`）。
- 工具链：`riscv64-unknown-elf-gcc` 15.2.0 xPack；issue 原日志使用 GCC 14.2.0，因此本包 PC 偏移与 issue 日志不同，但指令与触发条件一致。

## 程序与最小复现

- 两个程序均按四件套提供：`case/programs/bin/<stem>.bin`、`case/programs/elf/<stem>.elf`、`case/programs/disasm/<stem>.disasm`、`case/programs/src/<stem>.s`；SHA256 记录在 `case/programs/programs.json` 与 `run/result.json:programs`。
- `s1_vse32_single_elem1_mret`：由 issue `program-02.S` 派生的 `vse32.v` 单元素1 trigger 复现程序。设置 `tdata1=0x600000000000005a`（mcontrol6 Store，action=0，match=EQ，chain=0），`tdata2=target_buf+4`；`vsetivli vl=4, e32, m1, tu, ma`；`test_insn`（PC `0x80000080`）执行 `vse32.v v8,(a5)`；回读 `target_buf` 四个字，期望 `0xaaaaaaaa/0xbbbbbbbb/0xcccccccc/0xdddddddd`。trap handler 清除 trigger 并 `mret`。
- `s2_vle32_single_elem1_mret`：按 issue 描述构造的 `vle32.v` 对应复现程序（issue 未附带 load 源码）。`tdata1=0x6000000000000059`（Load，match=EQ），`tdata2=target_buf+4`；`test_insn`（PC `0x80000080`）执行 `vle32.v v8,(a5)`；将 `v8` 写回 `readback_buf` 后检查四个元素，期望 `0x11111111/0x22222222/0x33333333/0x44444444`。
- 重建说明：issue 输入无预编译二进制，两程序均由 `case/programs/src/build.sh` 从 `.s` 重建（`elf_kind=built_from_issue_source`），无原始二进制可逐字节对比。为让 XSTrap 退出码传播到 a0，所有 `.4byte 0x0000006b` 改为 `.4byte 0x0005006b`（rs1=a0，0=good，非0=bad）；指令宽度不变，地址不受影响。其余逻辑与 issue 源码一致。详见 `case/programs/programs.json`。

## 运行结果

| run | 模型 | 期望/实际 outcome | exit | 关键证据 | 完整波形 |
|---|---|---|---|---|---|
| `s1_vse32_single_elem1_mret.bin-nemu` | NEMU difftest | unknown_exit / unknown_exit（runner 未识别 store mismatch 文本；selfcheck 三条正则全部匹配） | 1 | `Mismatch for store commits`；REF addr `0x80001040` data `0xaaaaaaaa` mask `0x0f` pc `0x80000080`；DUT data `0xbbbbbbbb00000000` mask `0xf0`；`DUT origin ... mask:0xfff0`；ABORT at pc `0x800000a2`；instrCnt 50 cycleCnt 8681 | `run/wave_full/s1_vse32_single_elem1_mret.bin-nemu.vcd`（1707110945 B，SHA256 `680f319b1d4838a4ea330bd878adfb8b89b5d091e0ff548f6f47d928850c213c`，complete） |
| `s1_vse32_single_elem1_mret.bin-nodiff` | 无 difftest | bad_trap / bad_trap | 1 | `Core 0: HIT BAD TRAP at pc = 0x800000e4`（`bug_elem0_lost+2`）；instrCnt 60 cycleCnt 8722 | `run/wave_full/s1_vse32_single_elem1_mret.bin-nodiff.vcd`（1717031002 B，SHA256 `97149433b1af2c7d553f4cf22a85406e2d8b6c7ceef103b6722da32490806047`，complete） |
| `s2_vle32_single_elem1_mret.bin-nemu` | NEMU difftest | diff_mismatch / diff_mismatch | 1 | `v8_low different at pc = 0x008000009c, right = 0xbbbbbbbb11111111, wrong = 0xbbbbbbbbb639f6c8`；REF v8 `0xddddddddcccccccc_bbbbbbbb11111111`；vstart=1；ABORT at pc `0x8000009c`；instrCnt 43 cycleCnt 8588 | `run/wave_full/s2_vle32_single_elem1_mret.bin-nemu.vcd`（1685772021 B，SHA256 `9ee33bbfd0b4ef03dfc1987c3a310ce81ab4a4a72b208bc5d77882aae4e1e4d0`，complete） |
| `s2_vle32_single_elem1_mret.bin-nodiff` | 无 difftest | bad_trap / bad_trap | 1 | `Core 0: HIT BAD TRAP at pc = 0x800000d8`（`bug_elem0_corrupt+2`）；instrCnt 61 cycleCnt 8806 | `run/wave_full/s2_vle32_single_elem1_mret.bin-nodiff.vcd`（1735274486 B，SHA256 `a866c4d2c95530a1ead83660b3cb5cc5d77f38a36c5ff4cf4c2a603a57b74bdd`，complete） |

- 完整命令、环境、日志与哈希见各 `run/runs/<run>/result.json` 和 `run/result.json`；日志为各 run 目录下 `emu.log`。
- 说明：`s1` difftest 的 `base_outcome` 被 runner 记为 `unknown_exit`，因为其解析器只识别 `different at pc`/`difftest...mismatch` 文本，而 store 路径输出为 `Mismatch for store commits`；该 run 的 selfcheck 用 `Mismatch for store commits`、`ABORT at pc`、`DUT origin:.*mask:0xfff0` 三条正则确认为预期失败，非环境错误。
- 运行参数：`--cycles 30000 --ram-size 256MB --timeout 3600`，DefaultConfig，1 core，精确匹配 EMU，未通过 `--extra-arg` 传波形参数。

## AI 语义复核

- `reproduced=true`：四个 run 的日志与波形都显示 PC `0x80000080` 的目标向量指令在元素1触发 trigger 并陷入（`mcause=3, mepc=0x80000080, mtval=0x80001044, vstart=1`）；difftest 观察到 store 提交掩码/数据不匹配与 load `v8_low` 不匹配，无 difftest 时程序命中 `bug_elem0_lost`/`bug_elem0_corrupt` 的 BAD TRAP。两次运行结果一致、可重复。
- `is_rtl_bug=true`：缺陷在 RTL 运行时路径中实际触发，根因是 XiangShan commit 7a1bbc 的 `StoreQueue.scala:1261`/`Sbuffer.scala:529,538` 与 `LoadUnit.scala:929,964,968,984,1860-1876`/`VMergeBuffer.scala:443-449` 对异常向量的处理；不是构建期、配置或参考模型问题。
- `verdict=reproduced`，`deliver=true`。issue 描述的现象（非零元素 trigger 报告 `vstart>0` 但低元素未提交/被破坏，mret 后永久错误）与实测完全对应。
- 与 issue 的差异：本包使用 GCC 15.2.0 而非 issue 的 14.2.0，PC 与 issue 日志不同（如 s1 test_insn `0x80000080` vs issue `0x8000008a`，s2 `0x80000080` vs issue `0x800000a6`）；issue 的 s3–s6 对照程序未在本包重复运行；issue 提到的 v3 commit 与最新 HEAD 未测试。
- 参考模型与环境：NEMU 为 ready-to-run 构建的 `riscv64-nemu-interpreter-so`，与 EMU 构建配套；s1 difftest 日志解析限制已记录，不影响判定。

## RTL 分析与最小复现

- Trigger 匹配：`Debug.scala:268-269` 令 `triggerVaddr = tdata2`、`triggerMask = UIntToOH(tdata2(lowBitWidth-1,0))`。两程序 `tdata2=0x80001044`（元素1），波形观测 `triggerVaddr=0x80001044`、`triggerMask=0x0010`、`triggerAction=0`、`triggerFireVec_0=1`、`tiggerVaddrHit_0=1`、`breakPointExp=1`。
- Store 路径：
  - `StoreUnit.scala:405-410` 计算 `vecVaddrOffset = Mux(debug/breakpoint, triggerVaddr - vecBaseVaddr, ...)` 与 `vecTriggerMask = Mux(..., triggerMask, 0)`；`:502` 得 `vstart = vecVaddrOffset >> veew`，即 `4 >> 2 = 1`。
  - `VMergeBuffer.scala:119-120` 在 `hasExp` 时发送 `VecFeedbacks.FLUSH`；波形 8616 `feedback_0=1`。
  - `StoreQueue.scala:1261` 的 `toSbufferVecValid` 包含 `!exceptionValid && !vecHasExceptionFlagValid`；异常标志有效时 `vecValid=0`。波形 8620 `io_sbuffer_0_valid=1`、mask `0xffff`、data 完整，但 `vecValid=0`。
  - `Sbuffer.scala:529` `writeReq(i).valid := in.fire && in.bits.vecValid`，`:538` `accessValid := in.fire && in.bits.vecValid`；即使 `io_in_0_valid=1`、`ready=1`，整个 16 字节请求（含元素0字节）不被接受，Sbuffer 无写入/分配。
  - `mret` 从 `vstart=1` 重执行时 `VSplit` 只产生元素1–3 的掩码（元素掩码 `0x000e`，byte mask `0xfff0`），元素0不再被写；最终 `DUT origin mask:0xfff0`，`target_buf[0]` 保持 `0x11111111`。
- Load 路径：
  - `LoadUnit.scala:929,964,968,984` 在 `s1_exception`（`breakPoint`）时置 `io.dcache.s1_kill` 并关闭 sbuffer/ubuffer/forward。
  - `LoadUnit.scala:1155-1160` 生成 `vecVaddrOffset/vecTriggerMask`，`:1436` 生成 `vstart=1`；`:1860-1876` 仍以被 kill 的 `s3_merged_data_frm_pipe` 驱动 `vecldout`。波形 8614 观测 `vecldout_valid=1`、`vecdata=0xc49e08ec0e37cad862c1214db639f6c8`。
  - `VMergeBuffer.scala:443-449` 在 trigger 异常时 `maskWithexceptionMask = ~x.bits.vecTriggerMask & x.bits.mask`，对 byte mask `0xffff` 得到 `0xffef`；结合 split 条目元素掩码 `entries_1_mask=0x000f`，合并后 8616 `entries_1_data=0xc49e08ec0e37cad862c12100b639f6c8`，元素0低字被写成被 kill 的 `0xb639f6c8`；8618 写回 `vstart=1`、`vmask=0x000f`。
  - `mret` 从 `vstart=1` 重执行：split 请求 `mask=0x000e`，流水 byte mask `0xfff0`；8763 `LoadUnit_2` 实际读回正确数据 `0x44444444333333332222222211111111`，但 8767 写回 `vstart=0` 时元素0仍为 `0xb639f6c8`（VLMergeBuffer 未重写元素0），与 difftest `wrong=0xbbbbbbbbb639f6c8` 一致。
- 编译与运行：`case/programs/src/build.sh` 使用 `riscv64-unknown-elf-gcc -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -nostdlib -nostartfiles -static -fno-pic` 构建 ELF/BIN，链接脚本 `case/programs/src/link.ld`（`_start` 在 `0x80000000`）；运行由 `tools/run_emu/run_emu.py` 完成。
- XSTrap 退出码：目标程序通过 `.4byte 0x0005006b`（XiangShan `DecodeUnit.scala:563` 的 `TRAP` BitPat，opcode `0x6b`）把 a0 作为 trap code 传播；0=GOOD TRAP，非0=BAD TRAP。修改仅为退出码传播，不改变触发逻辑。

## RISC-V 规范分析

- 判定：`violation`，置信度 `high`；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，edition `v20260120`（`latest_verified`，经 `/xs-riscv-manual` 校验），URL：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf>。
- F1 Volume I §31.3.7 Vector Start Index (vstart) Register（printed p286 / PDF p305）：陷入时 `vstart` 表示恢复元素下标；从该下标重执行时，编号小于 `vstart` 的目标元素必须保持不被破坏。
- F2 Volume I §31.17.1 Precise vector traps（printed p369–370 / PDF p388–389）：精确向量陷入第 3 条要求 `vstart` 之前的元素结果已提交；第 4 条要求 `vstart` 及之后元素不改变架构状态，除非重执行能产生正确最终状态。
- F3 Volume I §31.17 Exception Handling（printed p369 / PDF p388）：陷入时 `*epc` 指向陷入向量指令，`vstart` 记录陷入元素下标。
- F4 Volume I §31.7.7 Unit-stride Fault-Only-First Loads（printed p308 / PDF p327）：load 允许覆盖陷入报告元素之后的元素，但不放宽 `vstart` 之前元素必须正确的约束。
- F5 RISC-V Debug Specification 1.0（Revised 2025-02-21: Ratified）§5.6 Multiple State Change Instructions（printed p64–65 / PDF p69–70）：多状态变更指令在中间触发 trigger 后，部分执行再重执行必须得到接近单次执行的状态。
- 结论：DUT 报告 `vstart=1` 却使元素0在 Store 路径从未提交、在 Load 路径被 killed DCache 数据破坏，并在 `mret` 后不再恢复元素0，直接违反上述强制要求；不是实现定义行为，§31.7.7 的放宽也不适用于 `vstart` 之前的元素0。

## 波形分析

- 完整波形已通过 trace-enabled EMU 生成于 `run/wave_full/`，使用 wavekit 0.8.3 对 `TOP.clock` posedge 采样分析；关键窗口与文本事件摘录位于 `run/wave/`。分析完成后已按策略清理完整波形，仅保留路径、字节数、SHA256、`complete` 与 `purged` 元数据；`run/wave_full/**` 不进入交付包。
- 自动分析：`report/wave_analysis.json`（schema v2）与 `report/wave_analysis_report.md`，4 个 run 共 28 项 C1–C7 检查；`bug_consistency.verdict = consistent`，`confidence = high`，`contradictions = []`。C6 自动检查因缺少可映射 CSR 实际值记为 unknown，C7 因无 UART/RESULT 行记为 unknown；人工深度核对已在报告中补齐 C6 所需的微架构证据。
- 人工深度波形核对（详见 `report/wave_analysis_report.md` 的“人工深度波形核对”）：确认 8612 元素1 trigger 命中、8614 s3 vstart=1、8620 StoreQueue/Sbuffer `vecValid=0` 导致元素0未写入、8719–8721 重执行 mask `0xfff0`；Load 8614 `vecldout` 为被 kill 数据、8616 `entries_1_data` 元素0为 `0xb639f6c8`、8763 `LoadUnit_2` 重执行读回正确数据但 8767 写回仍保留元素0垃圾；并确认 8455 取指/译码、8626–8631 trap 重定向到 mtvec、8687 mret 重定向回 `0x80000080`、8695 重取目标。目标窗口内观测到的握手 ready 均为 1，无 target 相关反压气泡；VCD 缺失 `io_vecldout_ready` 与 `pipelineOut_2_valid` 已在报告中列为未验证项。

## 结论

- 结论：`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`verdict=reproduced`。
- 两个最小复现程序（store 与 load）在精确匹配 RTL commit 7a1bbc 的 trace-enabled EMU 上均稳定触发非零元素 mcontrol6 trigger、`vstart=1` 陷入与元素0丢失/破坏；根因分别位于 Store 路径的 `vecValid` 整体抑制与 Load 路径的 killed DCache 数据合并，均违反 RISC-V Vector 1.0 `vstart`/精确向量陷入及 Debug Spec §5.6。
- 交付件见 `deliver/issue-7234`（不含完整波形）；本报告、`report/spec_analysis_report.md`、`report/wave_analysis_report.md`、`run/result.json` 与 `case/programs/` 构成完整证据链。
