# #5832 [BUG] `vl8re64.v` truncates upper 64-bit data in whole-register loads

核心bug: XiangShan kmhv3 的 StoreQueue 对跨 16 字节边界的未对齐存储拆分掩码构造错误（NewStoreQueue.scala 中 unalignMask 由全 false 向量右移得到恒 0，且端口 0 的 if(i == 0) 分支被后续 if(i == 1)...else 覆盖），使 0x8fffffce 的 8 字节零存储以错误掩码 0xc03f 额外清零 0x8fffffc0 高 6 字节，把内存 qword 0x741d51bb851a03db 破坏为 0x741d000000000000；随后整寄存器向量加载 vl8re64.v v8,(a0) 从 0x8fffffb8 读取 16 字节时将截断值装入 v8_high，与 Spike 参考模型产生失配。

- issue: #5832 `[BUG] vl8re64.v truncates upper 64-bit data in whole-register loads`（state=open；labels: `type: bug/confirmed`, `module: unknown`；作者 jimmymtest；创建 2026-04-20T08:54:26Z，更新 2026-04-21T04:56:06Z）
- 分支/RTL commit: `kunminghu-v3` / `1e64239649566a1217ea26efad20ace05771cb11`（归档 `source/bug-report.tar.gz` 内 repo git HEAD；短 commit `1e64239649`）
- EMU: `artifacts/emulator/emu-1e64239649566a1217ea26efad20ace05771cb11`（SHA256 `996f1d554500cb7a26adec9549ab9c2a8c99a56bea5e1c0e1053ddec1bec3073`，317,789,648 字节；内嵌 `Core  0's Commit SHA is: 1e64239649, dirty: 0`；静态 ELF x86-64）
- EMU 配置来源：共享 `artifacts/legacy-build` 精确匹配预构建复用；实际构建配置 `DefaultConfig`、`NUM_CORES=1`（`--num-cores 1`）、`EMU_TRACE=1(vcd)`、`EMU_THREADS=0`、`WITH_DIFFTEST=1`、`WITH_CHISELDB=1`，构建日志 `artifacts/emulator/build.log` 记录最终 rc=0；issue 未显式给 CONFIG/NUM_CORES，按归档与共享匹配记录推断为 DefaultConfig、1 核
- 参考模型: `spike`，`artifacts/references/ready-spike.so`（SHA256 `45329fdec4c8ae8cfd3f931cdd2636745d0575c6179cc4cc0f90576c340442eb`，9,960,808 字节；来自 issue 归档 ready-to-run 子模块，归档记录 commit `e745a730a26626ca2f3ab6ecb0d7ca8087b6f8b2`；`sha256_verified=true`、`commit_verified=false`、`commit_source=user_supplied_unverified`）
- 程序四件套: stem `program`，原始归档 ELF 与原始 `program.S` 均保留并可从包内脚本逐字节重建 BIN/ELF/disasm
  - `case/programs/bin/program.bin`（4,120 字节，SHA256 `7013737aed6056ce8a911b7d64227e367fd83f68032cf09ac571a242fc1ebaca`）
  - `case/programs/elf/program.elf`（11,560 字节，SHA256 `a16bbcb668dae652f974246425a66753a67d1c644fc8366d6e1e68e12381ea71`）
  - `case/programs/disasm/program.disasm`（15,310 字节，SHA256 `dd05bcf53e0b64f85d578a1cb7d68989afefd2419a1a5e0c0779220fd86664dd`）
  - `case/programs/src/program.s`（3,070 字节，SHA256 `d718c8488057f817a5f82201954bc3ab179c31f421909bf626aac3ffe31af542`）
- 运行: 1 次 EMU 运行，日志 `run/runs/program-spike/emu.log`，outcome=`diff_mismatch`，exit_code=1，未超时；完整波形 `run/wave_full/program-spike.vcd`（1,522,798,289 字节，SHA256 `5dc1d821f3fbde408596cc39f1cd7b16496384947ab9c24bbda73b459a915f3c`，`complete=true`），分析完成后清理并保留元数据
- 程序说明: 程序在 PC `0x800002ee` 附近初始化 8 个 qword（基址 `0x8fffffb8`），在 PC `0x800002ea` 执行 `sd a1, 16(sp)`（`sp=0x8fffffbe`、`a1=0`，有效地址 `0x8fffffce`），随后在 PC `0x800002fa` 执行 `vl8re64.v v8,(a0)`（`a0=0x8fffffb8`）；预期 `v8_low=0x0000000000010000`、`v8_high=0x741d51bb851a03db`。

## 触发条件合取式

(XiangShan kmhv3，DefaultConfig，NUM_CORES=1)
∧ (RV64 向量扩展启用，VLEN=128)
∧ (执行存储指令 sd a1, 16(sp)，其 PC=0x800002ea)
∧ (随后执行整寄存器向量加载指令 vl8re64.v v8, (a0)，其 PC=0x800002fa)
∧ (a1=0)
∧ (sp=0x8fffffbe)
∧ (该存储的地址为 0x8fffffce)
∧ (该存储写入 8 字节零值)
∧ (该存储跨越 16 字节边界并覆盖 0x8fffffce..0x8fffffd5)
∧ (向量加载基址 a0=0x8fffffb8)
∧ (vl8re64.v 的 NFIELDS=8，EEW=64)
∧ (vl8re64.v 未启用掩码，vm=1)
∧ (执行前 vstart=0)
∧ (执行前内存 0x8fffffb8..0x8fffffbf 的值为 0x0000000000010000)
∧ (执行前内存 0x8fffffc0..0x8fffffc7 的值为 0x741d51bb851a03db)
∧ (执行前内存 0x8fffffd0..0x8fffffd7 的值为 0xfcfe328c54590753)

完整规则：(XiangShan kmhv3，DefaultConfig，NUM_CORES=1) ∧ (RV64 向量扩展启用，VLEN=128) ∧ (执行存储指令 sd a1, 16(sp)，其 PC=0x800002ea) ∧ (随后执行整寄存器向量加载指令 vl8re64.v v8, (a0)，其 PC=0x800002fa) ∧ (a1=0) ∧ (sp=0x8fffffbe) ∧ (该存储的地址为 0x8fffffce) ∧ (该存储写入 8 字节零值) ∧ (该存储跨越 16 字节边界并覆盖 0x8fffffce..0x8fffffd5) ∧ (向量加载基址 a0=0x8fffffb8) ∧ (vl8re64.v 的 NFIELDS=8，EEW=64) ∧ (vl8re64.v 未启用掩码，vm=1) ∧ (执行前 vstart=0) ∧ (执行前内存 0x8fffffb8..0x8fffffbf 的值为 0x0000000000010000) ∧ (执行前内存 0x8fffffc0..0x8fffffc7 的值为 0x741d51bb851a03db) ∧ (执行前内存 0x8fffffd0..0x8fffffd7 的值为 0xfcfe328c54590753) ⇒ 仅地址 0x8fffffce..0x8fffffd5 的 8 字节被清零，地址 0x8fffffc0..0x8fffffc7 的 64 位值保持 0x741d51bb851a03db，随后 vl8re64.v v8, (a0) 从 0x8fffffb8 完整载入 16 字节，得到 v8_low=0x0000000000010000、v8_high=0x741d51bb851a03db

## 运行结果

- 命令（包内相对路径，isolated rerun 以包副本执行同一命令）：
  `artifacts/emulator/emu-1e64239649566a1217ea26efad20ace05771cb11 -i case/programs/bin/program.bin --diff artifacts/references/ready-spike.so -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/program-spike.vcd`
- 退出码与结果: `exit_code=1`，`timed_out=false`，`outcome=diff_mismatch`、`base_outcome=diff_mismatch`，`startup_error=false`，运行耗时约 116.907 秒。
- 关键日志行（`run/runs/program-spike/emu.log`）：
  - 第 2 行: 启动时提示缺少常量文件（仅警告，不影响后续模拟执行与确定性失配）。
  - 第 5 行: `Core  0's Commit SHA is: 1e64239649, dirty: 0`
  - 第 96 行: `v8_high different at pc = 0x00800002fa, right = 0x741d51bb851a03db, wrong = 0x741d000000000000`
  - 第 97 行: `Core 0: ABORT at pc = 0xa1261b051ae`（原始 issue 的 `diff.log` 为 `Core 0: ABORT at pc = 0xfffe1653366d752b`；ABORT 行的 pc 取自失配中止路径的 trap event，在不同构建/随机状态下不稳定，不作为触发条件或期望签名）
  - 第 98 行: `Core-0 instrCnt = 246, cycleCnt = 8,464, IPC = 0.029064`（与原始 `diff.log` 完全一致）
- 确定性判定: PC `0x00800002fa` 的失配行、寄存器/期望值/错误值、`instrCnt=246`、`cycleCnt=8464` 与原始 issue 证据一致；上述不确定项已从 isolated rerun 的期望事件/指标中剔除（保留 `terminal_event=ABORT` 而不固定其 pc），避免将不稳定状态写入复跑判据。
- 运行记录: `run/runs/program-spike/result.json`、`run/runs/program-spike/environment.json`、`run/runs/program-spike/command.json`；`run/result.json` 汇总 verdict=`reproduced`、reproduced=true、is_rtl_bug=true、deliver=true。

## AI 语义复核

- issue 预期: `vl8re64.v v8, (a0)` 在 PC `0x800002fa` 执行后，`v8_low=0x0000000000010000`、`v8_high=0x741d51bb851a03db`；issue 认为整寄存器加载截断了 v8 高 64 位。
- 实际观察: RTL EMU 在 PC `0x00800002fa` 报告 `v8_high different at pc = 0x00800002fa, right = 0x741d51bb851a03db, wrong = 0x741d000000000000`，输出错误值为高 6 字节被清零后的 `0x741d000000000000`，最后 `ABORT` 且退出码 1。
- 语义匹配结论: `semantic_verdict=matches_issue`、`issue_validity=valid`。运行日志中的寄存器 `v8_high`、失配 PC、right/wrong 值与 issue 描述逐字符一致，且同一程序/参考模型/配置链路可重复触发。
- 排除其他原因:
  - 程序：四件套 BIN/ELF/disasm/source 与归档程序对应，`case/programs/src/build.sh` 重建的 BIN/ELF/disasm 与保留文件逐字节一致，排除程序构建/反汇编错误。
  - 参考模型：采用 issue 命令指定的 Spike 共享库，SHA256 与归档 `ready-to-run` 子模块文件一致，`right=0x741d51bb851a03db` 符合 §31.7.9 整寄存器加载语义。
  - EMU：commit `1e64239649`、DefaultConfig、NUM_CORES=1、trace=vcd、difftest=1、chiseldb=1 与 RTL 源码/归档一致；内嵌标记 `dirty: 0`，构建日志最终 `rc=0`。
  - 环境：运行日志失配行/指令计数与原始归档 `diff.log` 一致；本包无其他外部依赖或脚本改写。
- 结论: 程序在 RTL EMU 上实际运行并触发真实运行时 RTL 数据损坏，属于有效 issue 与运行时 RTL bug；并非参考模型、程序、配置或环境问题。

## RTL 分析与最小复现

- 最小复现程序为原始归档程序的干净源 `case/programs/src/program.s`，无需额外重构：它以确定性指令序列构造“跨 16 字节边界的未对齐标量零存储”紧接“整寄存器向量加载”的组合。
- 关键指令与地址（见 `case/programs/disasm/program.disasm`）：
  - `800002e6: addi sp,sp,-66`，随后 `800002ea: sd a1,16(sp)`。进入该存储时 `sp=0x8fffffbe`、`a1=0`，有效地址 `0x8fffffce`，写入 8 字节零。
  - 此前程序在 `0x8fffffb8` 起布置 `0x0000000000010000`、`0x741d51bb851a03db`、`0x0`、`0xfcfe328c54590753` 等 qword；其中 `0x8fffffc0` 处 qword 为 `0x741d51bb851a03db`。
  - `800002ec: vsetivli s0,10,e8,m8,tu,mu`、`800002f0: addiw a0,zero,9`、`800002f4: slli a0,a0,0x1c`、`800002f6: addi a0,a0,-72` 得到 `a0=0x8fffffb8`，随后 `800002fa: vl8re64.v v8,(a0)`。
- RTL 缺陷机制（XiangShan 仓库 `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `1e64239649566a1217ea26efad20ace05771cb11`）：
  - 第 1094 行：`unalignMask(i) := VecInit(Seq.fill(VLENB)(false.B)).asUInt >> dataEntries(i).vaddr(3, 0)`。全 false 向量右移仍为全 0，因此 `unalignMask(i)` 恒为 0。
  - 第 1097-1122 行：先写 `if(i == 0) { writeSbufferData(i) := outData(i); writeSbufferMask(i) := outMask(i) & unalignMask(i); ... }`，随后同一作用域内又写 `if(i == 1) { writeSbufferData(i) := Mux(headCross16B, outData(0), outData(i)); writeSbufferMask(i) := Mux(headCross16B, outMask(0) & (~unalignMask(0)).asUInt, outMask(i)); ... } else { writeSbufferData(i) := outData(i); writeSbufferMask(i) := outMask(i); ... }`。后者的 `else` 覆盖了端口 0 的分支，使端口 0 直接使用 `outMask(i)`，端口 1 的掩码逻辑也受到错误 `unalignMask` 影响。
  - 对本例 `0x8fffffce` 的 8 字节零存储：跨 16 字节块 `0x8fffffc0..0x8fffffcf`（块内字节偏移 14、15）与 `0x8fffffd0..0x8fffffdf`（块内字节偏移 0..5），正确拆分应分别使用掩码 `0xc000` 与 `0x003f`；实际波形 cycle 8460 两个 Sbuffer 写请求端口掩码均为 `0xc03f`，端口 0 错误清零块内字节偏移 0..5（即 `0x8fffffc0..0x8fffffc5`），使 qword `0x741d51bb851a03db` 变为 `0x741d000000000000`。
  - 后续 `vl8re64.v v8,(a0)` 按整寄存器加载规范从 `0x8fffffb8` 转移 16 字节到 v8；因为内存 `0x8fffffc0` 已被提前破坏，LoadUnit 返回 `0x741d000000000000` 作为 v8 高 64 位，Spike 参考模型从正确内存返回 `0x741d51bb851a03db`，difftest 在 PC `0x00800002fa` 报 `v8_high` 失配。
- 缺陷定位旁证（仅 commit 历史读取，不用于本次运行）：XiangShan 后续提交 `d5e8c274682882b03348a73995497cfe7eb07922`（`fix(StoreQueue): use DecoupledIO for fromUnalignQueue/toDeqModule and initialize unalignMask properly`）将 `unalignMask` 初始化改为全 `true.B` 左移并对齐分支改为 `} else if (i == 1) {`，与上述机制一致。该提交作为 `role=fix_commit` 线索记录，不是本次复现所用 commit。
- 结论: `is_rtl_bug=true`，根因在 StoreQueue 未对齐跨块存储拆分，`vl8re64.v` 是触发该内存损坏的架构行为入口，而非向量加载算法自身截断。

## 波形分析与规范分析

- 波形策略: `wave_policy_version=1`，运行使用 trace-enabled EMU 生成完整波形；派生窗口与事件文本由 `scripts/wave_analyze.py` 使用 wavekit 0.8.3 从完整波形生成。
- 完整波形: `run/wave_full/program-spike.vcd`，1,522,798,289 字节，SHA256 `5dc1d821f3fbde408596cc39f1cd7b16496384947ab9c24bbda73b459a915f3c`，`complete=true`、`truncated=false`；分析/报告完成后清理，记录保留 `purged`/`purged_at`/`purge_reason` 及字节/SHA256；不进入 deliver、manifest 或 SHA256SUMS。
- 派生关键窗口: `run/wave/program_window.vcd`（cycles `8273..8517`，time `16546..17034`，105,293 字节，SHA256 `eef3b35244f7ae35d868dc9dc9a7b273b00fa3741ea0182b1de37b6c2c26b4b8`）与文本事件 `run/wave/text/program_events.txt`（36,136 字节，SHA256 `e2ef369be233a6505ed2b2417a89a8ab68b1c581cd4166af664c0c049266c9f8`）；清单 `run/wave/wave_manifest.json`；分析 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形发现:
  - 目标 PC `0x800002fa` 在 rename（cycle 8423 等 lanes）、dispatch（cycle 8424 等）与 ROB commit（cycles 8455..8467）出现；`run/wave_full/` 全波中 rename/ROB 命中分布在 cycles 8423..8467，窗口覆盖全部因果事件 cycles 8453..8486。
  - cycle 8460 Sbuffer `inner_sbuffer.io_in_req_0_bits_vaddr=0x8fffffc0`、`mask=0xc03f`，`io_in_req_1_bits_vaddr=0x8fffffd0`、`mask=0xc03f`；正常拆分应为 `0xc000` 与 `0x003f`。
  - cycle 8483 `inner_LoadUnit_1.io_vecldout` 在 `vaddr=0x8fffffc0` 输出 `vecdata=0x741d000000000000`；cycle 8484 `inner_LoadUnit_0` 在 `vaddr=0x8fffffc0` 输出同一损坏值 `0x741d000000000000`，与日志 `wrong` 一致。
  - 自动一致性检查 C1-C4 均为 `pass`（reproduced+rtl_bug、目标 PC 解析、反汇编包含目标 PC、波形观察到目标 PC）；C5-C7 因无 trap CSR 更新/无可映射 CSR 值/无 UART RESULT 为 `unknown`。按 `07-wavekit-instruction-trace` 人工复核加入 C8（Sbuffer 掩码→LoadUnit vecldout→日志 wrong 值→RTL 分支）为 `pass`，最终 `bug_consistency=consistent`、置信度 `high`、无矛盾项。
- RISC-V 规范分析（`/xs-riscv-manual` 校验 v20260120 Official Release，详见 `report/spec_analysis.json` 与 `report/spec_analysis_report.md`）：
  - Volume I §31.7.9 Vector Load/Store Whole Register Instructions（印刷页 313-314，PDF 页 332-333）：`vl8re64.v` 为整寄存器加载，`evl=NFIELDS*VLEN/EEW=8*128/64=16`，不受当前 vtype/vl 影响、未掩码，按内存字节布局写入目的寄存器组；`v8_high` 应为 `0x741d51bb851a03db`。观察到的 `v8_high=0x741d000000000000` 使程序架构结果违反该规范（F1，violation）。
  - Volume I §4.3 Load and Store Instructions（印刷页 42-43，PDF 页 61-62）：`SD` 存储 64 位值，故 `0x8fffffce` 的 `sd a1,16(sp)` 只应影响 `0x8fffffce..0x8fffffd5`；Sbuffer 掩码 `0xc03f` 额外清零 `0x8fffffc0..0x8fffffc5`，违反 SD 宽度语义（F2，violation）。
  - Volume I Preface 小端内存说明（印刷页 11，PDF 页 30）与 §31.8 Vector Memory Alignment Constraints（印刷页 315，PDF 页 334）分别支持高低 64 位布局解释与排除向量基址未对齐歧义（F3 compliant、F4 not_applicable）。总体规范判定 `violation`（high）。

## 结论

- 复现判定: `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`。
- 缺陷性质: `is_rtl_bug=true`。真实运行时 RTL 缺陷：StoreQueue 未对齐跨 16 字节块存储拆分掩码恒 0/端口分支覆盖，导致 `sd` 写坏相邻 qword，随后 `vl8re64.v` 读出截断的 `v8_high`。
- 交付门禁: 精确匹配 EMU（commit/config/cores/trace）已复用，完整波形采集成功，波形一致性 `consistent`（high），触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致，四件套程序与重建字节一致，故设置 `deliver=true`。`isolated_rerun.py` 的 `/dev/shm` 包副本复跑与严格校验由 `scripts/finalize_repro.py` 执行并记录于 `validation/reproduce.json` 等验证文件。
- 已知限制:
  - issue 未显式给 CONFIG/NUM_CORES，按归档与共享精确 EMU 记录推断 `DefaultConfig`、`NUM_CORES=1`。
  - 原始 issue `diff.log` 来自 `dirty: 1` 构建且 ABORT pc 为 `0xfffe1653366d752b`；本包复用 `dirty: 0` 共享预构建 EMU，实际 ABORT pc 为 `0xa1261b051ae`。失配值、`instrCnt=246`、`cycleCnt=8464`、`IPC=0.029064` 与原始证据完全一致；不稳定 ABORT pc 未作为复现判据。
  - 参考 `ready-spike.so` 文件 SHA256 已核对，但其内嵌 commit 未运行时验证，记录为 `commit_verified=false`、`commit_source=user_supplied_unverified`。
  - 未在修复后 EMU 上对照复跑；修复提交仅作旁证记录。

产物目录 . · [result.json](../run/result.json)
