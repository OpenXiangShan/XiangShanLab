# #7108 带程序复现 · reproduced

核心bug:LoadUnit 将带 corrupt 的转发错误只并入 s2_real_exceptionVec 而未进入 s2_exception，同一 s2 周期的 nuke 又触发 fast replay，使 load 被写回两次且 ROB 表项 7 位 uopNum 从 1 递减到 0 后再下溢回绕为 127、永不提交，核心挂起。

原始 difftest 判定：`reproduced`（`selfcheck_signature`；issue Environment 指定 `--no-diff`，以 UART/trap 计数与 HIT GOOD TRAP/周期上限自检）

RTL 提交 `3624cdcaa6e8db6f969120fb983d800a2d9005d7` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`（SHA256 `87cef6a82b9c2fd27c0783272c51960ce2c8a5491a0150e0ed07b6f757c864b0`）
参考模型：selfcheck（`--no-diff`，无外部 Spike/NEMU 参考库）

候选程序 6 个 · 实际运行 3 次（最小构造复现与两个控制；原始三个全尺寸附件程序保留并验证可回编译但未运行）
- `min-fwd-err.bin` 反汇编：`case/programs/disasm/min-fwd-err.disasm`
- `min-control-noerr.bin` 反汇编：`case/programs/disasm/min-control-noerr.disasm`
- `min-control-nonuke.bin` 反汇编：`case/programs/disasm/min-control-nonuke.disasm`

## 运行结果

- `min-fwd-err.bin`（constructed，最小复现）× selfcheck → `limit`（退出码 0）
  - `run/runs/min-fwd-err-selfcheck/emu.log` L5：`A 04 0017d3`，其后无 trap、无 `E` 输出
  - L27926-27927：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000f0`，`instrCnt = 395`，`cycleCnt = 10,000`；完整波形证明 ROB 表项 101（目标 `ld a2,0(t2)` pc `0x80000254`）uopNum 回绕且永不提交，核心挂起
- `min-control-noerr.bin`（constructed，无 corrupt 注入）× selfcheck → `good_trap`（退出码 0）
  - `run/runs/min-control-noerr-selfcheck/emu.log` L5-6：`A 04 001758`、`E 000 000`
  - L27927-27928：`Core 0: HIT GOOD TRAP at pc = 0x800001a8`，`instrCnt = 494`，`cycleCnt = 7,456`；仅 nuke 触发 fast replay，之后单次正常写回并提交
- `min-control-nonuke.bin`（constructed，store 写 `Y_4+8` 不重叠）× selfcheck → `good_trap`（退出码 0）
  - `run/runs/min-control-nonuke-selfcheck/emu.log` L5-6：`A 04 0017d3`、`tE 001 000`
  - L27927-27928：`Core 0: HIT GOOD TRAP at pc = 0x800001d8`，`instrCnt = 518`，`cycleCnt = 7,727`；corrupt 但无 nuke 时仅单次异常写回，走 cause 19 trap 后完成

三次运行均使用精确匹配 RTL commit/config/1-core 的 trace-enabled EMU，并通过 `--dump-wave-full` 采集约 1.51–1.92 GB 完整波形于 `run/wave_full/`（分析后清理，不交付）。目标指令都是尝试 4 的 `ld a2,0(t2)`。`min-fwd-err.bin` 的挂起与 issue 原始 `fwd-err.bin` 尝试 4 的挂起签名结构一致；两个控制程序对应 issue 的 `control-noerr.bin`（`E 000 000` 完成）与 `control-nonuke.bin`（每次 cause 19、`E 060 000` 完成）。

## RTL 分析与最小复现

- 触发条件（合取式）：可缓存 load 在 L1 miss 且其 refill 数据通过 D-channel/MSHR 转发，同一 s2 周期满足：(1) 转发数据带 `corrupt`（硬件错误注入，cause 19）且未被 denied；(2) 同一地址的较旧 store 解析产生 `nuke`；并且转发有效掩掉 miss/nack 异常。三者合取时 `s2_real_exceptionVec(19)=1` 而 `s2_exception=0`，同时选中写回（`s2_safe_writeback` 含 `s2_real_exception`）与 fast replay（`s2_troublem` 仍为真且 `s2_nuke_fast_rep` 成立）；`s3_late_writeback_error` 只查延迟 DCache 错误（miss 为 0），不取消 replay。
- RTL 缺陷链：
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1262-1263`：`s2_exception` 由 `s2_exception_vec` 计算，看不到仅由转发产生的 `hardwareError`。
  - `LoadUnit.scala:1373-1375`：`s2_real_exceptionVec(hardwareError)` 纳入 `s2_fwd_frm_d_chan && s2_d_corrupt && !s2_d_denied`（以及 MSHR 分支）。
  - `LoadUnit.scala:1284-1290`：转发有效时掩掉 `s2_dcache_miss`/`s2_mq_nack`。
  - `LoadUnit.scala:1334-1357`：`s2_troublem = !s2_exception && ...`；`s2_nuke_fast_rep` 由 `s2_nuke` 选中；`s2_fast_rep` 包含 `s2_troublem`。
  - `LoadUnit.scala:1387,1658`：`s2_safe_writeback` 含 `s2_real_exception`，s3 产生第一次 `io_ldout` 写回。
  - `LoadUnit.scala:1731-1733,1851`：`s3_late_writeback_error` 仅查 `s3_hw_err || tl_error_delayed`；`s3_fast_rep := RegNext(s2_fast_rep) && !s3_late_writeback_error`，同一周期发出 `io_fast_rep_out.valid`。
  - `src/main/scala/xiangshan/cache/dcache/loadpipe/LoadPipe.scala:320`：`s1_tl_error = Mux(s1_need_replacement, 0, s1_hit_error)`，miss/替换路径延迟错误为 0。
  - `LoadUnit.scala:1444`：`s2_out.uop.exceptionVec := s2_real_exceptionVec`，重放的 uop 携带 `exceptionVec(19)`；第二次 s2 时 `s2_exception=1` 不再 replay，却再次写回同一 ROB 表项。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:1053-1056`：ROB flush 分支对每次写回无下界检查地递减 `uopNum`；`RobBundles.scala:99` 的 `isWritebacked = !uopNum.orR && stdWritebacked` 在 7 位 `uopNum` 由 1→0→127 回绕后永不成立，表项不提交。
- 源程序与最小构造：附件 `load-fwd-err-replay.zip` 提供 `fwd-err.S`、三个 raw BIN（`fwd-err.bin`、`control-noerr.bin`、`control-nonuke.bin`）、`build.sh`、`README.md`、`SHA256SUMS`，未提供 ELF。三个原程序通过 `case/programs/src/{fwd-err,control-noerr,control-nonuke}.s` 与 `build.sh` 重建的 BIN 与附件逐字节一致（原 `control-noerr`/`control-nonuke` 通过文件头 `#define NOINJ 1`/`#define NONUKE 1` 表达原构建的 `-DNOINJ`/`-DNONUKE`），其 ELF/disasm 标记为 `elf_kind=reconstructed`。由于原 `fwd-err.bin` 需 700000 周期、controls 需约 188097/211437 周期，完整 VCD 成本约 50–180 GB，包内另构造 `min-fwd-err`/`min-control-noerr`/`min-control-nonuke`：保留原 `fwd-err.S` 中被注入缓存行 `Y_4=0x80500100`、`Z_4=0x80602100`、一次 dry 预热和一次真实 attempt 4（8 个依赖 `divu`、`ld Z_4`、`sd Y_4`、4 个 `ori`、`ld a2,0(t2)`）及 trap cause 19 计数逻辑，真实 attempt 4 的目标 load 在 `0x80000254`（原程序为 `0x80000458`，同一条 `ld a2,0(t2)`）。
- 编译/重建：`case/programs/src/build.sh <output-dir>`（clang-19 + riscv64-linux-gnu-ld + llvm-objcopy-19，`-march=rv64gc -mabi=lp64d`）；六个 BIN 重建 SHA256 均与包内 BIN 一致（原始三个亦与附件 BIN 逐字节一致）。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit/config/1-core 的 RTL EMU 上 `min-fwd-err.bin` 在尝试 4 挂起并达到周期上限，完整波形直接捕获 `inner_LoadUnit_2` cycle 6693 的 corrupt 转发+same-cycle nuke、cycle 6694 同周期 `io_ldout_valid` 与 `io_fast_rep_out_valid`、cycle 6696 重放携带 `exceptionVec(19)`、cycle 6697 第二次 `io_ldout_valid`，以及 ROB 表项 101 `uopNum` 1→0→127、deqPtr 停滞 101、最后 commitValid 脉冲 cycle 6870 后无提交；两个控制程序分别去掉 corrupt 或 nuke 后均不出现双写回/回绕并正常完成）
- Issue 期望：带 corrupt 转发的 load 与 same-cycle nuke 不应同时写回与 fast replay；load 应一次写回（带 hardware error/cause 19）或 fast replay，ROB 表项应提交并产生 cause 19 trap。原 `fwd-err.bin` 尝试 00–03 各 trap 一次、尝试 04 挂起；`control-noerr.bin` 零 trap（`E 000 000`）；`control-nonuke.bin` 每次 cause 19（`E 060 000`）。最小程序期望 `min-fwd-err` 尝试 4 trap 一次后完成，`min-control-noerr` 为 `E 000 000`，`min-control-nonuke` 为 `tE 001 000`。
- 实际观察：`min-fwd-err.bin` 打印 `S`、`R`、`A 04 0017d3` 后无 trap/E 输出，10,000 周期达到上限（pc `0x800000f0`，instrCnt 395），波形显示 ROB 表项 101 永不提交；`min-control-noerr.bin` 打印 `E 000 000` 并以 `HIT GOOD TRAP at pc=0x800001a8` 完成（494/7456）；`min-control-nonuke.bin` 打印 `tE 001 000` 并以 `HIT GOOD TRAP at pc=0x800001d8` 完成（518/7727）。
- 理由：最小程序保留原 attempt 4 的地址、指令序列与 trap 计数；波形事件链与 issue 原文及 RTL 片段（LoadUnit.scala/loadpipe/Rob.scala）逐项对应，两个控制分别破坏合取条件之一后双写回与挂起消失，证明是同一 LoadUnit 运行时缺陷而非参考模型或环境问题。
- 替代解释：已排除外部参考模型影响（`--no-diff` 自检）；两个控制在相同 emu 上完成并给出与 issue 一致的签名，排除了启动/镜像/自检问题；`min-fwd-err` 仅在 corrupt 转发与 nuke 同时发生的真实 attempt 4 出现挂起，而 dry 预热及其他 load 正常。
- 证据：`run/runs/*/emu.log`、`run/runs/*/result.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`case/attachments/issue-7108/description.md`、`case/programs/disasm/*.disasm`。

## RISC-V 规范分析

未进行 RISC-V 规范分析（本缺陷是 LoadUnit/ROB 内部写回与重放互斥及 ROB 计数器一致性问题，依赖实现定义的伪 ECC 注入，未主张任何 RISC-V 规范条文违背；issue 期望是内部写回一次或 fast replay 而不同时发生并保持 ROB 进展）。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（三个 run 分别 1.92 GB / 1.51 GB / 1.57 GB，均 `complete=true`），使用 wavekit 0.8.3 按 `TOP.clock` 上升沿解析，完成自动 C1–C7 与人工 LoadUnit/ROB 深度追踪后清理；原始路径、字节数、SHA256 及清理元数据保留在各 JSON 记录中，不进入 deliver。交付关键窗口在 `run/wave/`，清单见 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`；`bug_consistency.verdict = consistent`（置信度 `high`）。

关键波形证据：`min-fwd-err` `inner_LoadUnit_2` cycle 6693 `s2_fwd_frm_d_chan=1, s2_d_corrupt=1, s2_nuke=1, s2_exception=0, s2_real_exception=1, s2_real_exceptionVec_19=1`（robIdx 101，pc `0x80000254`）；cycle 6694 `io_ldout_valid=1`（exceptionVec_19=1）与 `io_fast_rep_out_valid=1` 同周期；cycle 6696 重放 `s2_in_r_uop_exceptionVec_19=1`、`s2_exception=1`；cycle 6697 第二次 `io_ldout_valid=1`；ROB 101 `uopNum` 1→0→127、`needFlush=1`、valid 持续到 10055、deqPtr 停在 101、最后 commitValid 脉冲 6870。`min-control-noerr` cycle 6569 仅 `s2_d_corrupt=0` + `s2_nuke=1`，cycle 6570 仅 fast replay，随后单次正常写回并提交；`min-control-nonuke` cycle 6691 `s2_d_corrupt=1` + `s2_nuke=0`，cycle 6692 仅单次异常写回，cycle 6870 cause 19 重定向 robIdx 102 并正常完成。

## 结论

`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。issue #7108 在精确匹配 RTL 提交 `3624cdcaa6` / `KunminghuV2Config` / 1 core 的 trace-enabled EMU 上复现：最小构造的尝试 4 程序挂起达到周期上限，完整波形直接证明 LoadUnit corrupt 转发错误未进入 `s2_exception`、与 same-cycle nuke 并存时同周期写回与 fast replay，重放携带 `exceptionVec(19)` 后再次写回，ROB 表项 `uopNum` 回绕且永不提交；两个控制程序验证无 corrupt 或无 nuke 时均无双写回/挂起并正常完成。RISC-V 规范分析未进行；波形一致性为 `consistent`（`high`）。原始三个全尺寸程序未运行属于已记录限制，不改变匹配 EMU 上的运行时 RTL 缺陷结论。

产物目录 `deliver/issue-7108` · [result.json](../run/result.json)
