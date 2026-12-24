# #7093 MainPipe: AMO executes twice on BtoT grow-permission failure · reproduced

核心bug:MainPipe 在 BtoT grow-permission 失败时用未过滤 miss 的 `s2_req.isAMO` 生成 `atomic_replay_resp_valid`（MainPipe.scala:897，应为 `s2_isAMO`），同一 AMO 重填请求既向 AtomicsUnit 发 replay 又仍进入 s3 执行并写缓存；AtomicsUnit 因 replay 回到 state4 忽略首次返回后重试并第二次执行同一 `amoadd.d`，使架构返回值为第一次写入后的旧值 1（应为 0），程序自检失败进入 BAD TRAP。

原始 issue 判定：`reproduced`（issue 报告 difftest mismatch `atomic instr mismatch goldenMem, mem: 0x0, t: 0x1, op: 0xf, addr: 0x808000c8`）

RTL 提交 `3624cdcaa6e8db6f969120fb983d800a2d9005d7` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`
参考模型：`selfcheck`（`--no-diff` 独立自检程序，无外部 Spike/NEMU 参考库；判定依靠程序自身计数与终端 Ztrap trap PC）

候选程序 2 个 · 实际运行 2 次
- `case/programs/bin/amo-refill-replay.bin` 反汇编：`case/programs/disasm/amo-refill-replay.disasm`
- `case/programs/bin/amo-control.bin` 反汇编：`case/programs/disasm/amo-control.disasm`

## 运行结果

- `amo-refill-replay.bin`（raw，reconstructed ELF，issue 附件原始 BIN + 验证过的 `.s` 重建）× selfcheck → `bad_trap`（退出码 1）
  - `HIT BAD TRAP at pc = 0x800001b0`，`instrCnt = 12,951`，`cycleCnt = 29,823`，duration 864.381 s，日志 `run/runs/amo-refill-replay-selfcheck/emu.log`
  - 64 个动态 AMO 组中 28 个 `t0=1`、36 个 `t0=0`；首个异常组（第 4 个动态 AMO）AU 输入 cycle 15308，AU_OUT cycle 15405 输出 `data=0x1`，ROB lane0 cycle 15407 提交触发 AMO PC `0x80000174`（`006732af amoadd.d t0,t1,(a4)`）；最终 `bad_trap` 终端提交 cycle 29875。
- `amo-control.bin`（raw，reconstructed ELF）× selfcheck → `good_trap`（退出码 0）
  - `HIT GOOD TRAP at pc = 0x800001b0`，`instrCnt = 12,895`，`cycleCnt = 27,858`，duration 686.855 s，日志 `run/runs/amo-control-selfcheck/emu.log`
  - 64/64 动态 AMO 组均 `t0=0`，全 run 无 `s2_grow_perm_fail`；同一第 4 个动态 AMO AU 输入 cycle 15258，AU_OUT cycle 15329 输出 `data=0x0`；最终 `good_trap` 终端提交 cycle 27910。

两次运行均使用 trace-enabled 精确匹配 EMU，命令行（包内相对路径）：
`artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 -i case/programs/bin/<bin> --no-diff -C 600000 --dump-wave-full --wave-path=run/wave_full/<run>.vcd`

EMU 证据：`artifacts/emulator/build.log` 与 `artifacts/emulator/local_index.json` 记录 commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`KunminghuV2Config`、`NUM_CORES=1`，运行时日志均含 `Core  0's Commit SHA is: 3624cdcaa6, dirty: 0`；二进制 SHA256 `87cef6a82b9c2fd27c0783272c51960ce2c8a5491a0150e0ed07b6f757c864b0`，大小 296,436,240 字节。`run/version.json` 中有完整 commit 解析、构建日志和匹配记录。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：在精确匹配的 RTL EMU 上实际运行程序，波形完整观察到同一 AMO 被执行两次并返回第一次写入后的值 1，与 issue 报告的 difftest mismatch `mem: 0x0, t: 0x1, op: 0xf, addr: 0x808000c8` 及 RTL 源码缺陷机制一致。）
- Issue 期望：`amoadd.d` 对每个 set 的地址 A+8 做一次原子加 1，返回旧值应恒为 0；若 MainPipe 在 BtoT grow-permission 失败时错误 replay AMO 重填请求并继续执行，会导致 AMO 执行两次而返回错误值 1。
- 实际观察：`amo-refill-replay.bin` 28/64 动态 AMO 返回 1，触发自检 BAD TRAP；`amo-control.bin` 64/64 返回 0，GOOD TRAP。
- 理由：首个异常组（AU 输入 15308..15407）显示初始 AMO miss 使用 source2/BtoT refill（15314 `isBtoT=1`），重填回到 s2 时 `s2_grow_perm_fail=1`（btot=7）且 `s2_isAMO=0`、`s2_req.isAMO=1`；15325-15326 `atomic_replay_resp_valid=1` 同时 `s2_fire_to_s3=1`，15326 AU 在 state5 收到 replay 进入 state4，15328 s3 仍执行 AMO 写 0→1 并返回 data=0，15329 AU 在 state4 忽略该 hit；重试 15381/15383/15397/15400/15402 第二次执行 AMO 返回 data=1，15405 AU_OUT `data=0x1`。对照程序无 gpf，仅单次执行返回 0。
- 替代解释：
  - 检查程序自身错/环境不匹配：排除。同一 commit/config/cores EMU、同一 PC/指令，唯一差异是是否触发 BtoT grow-perm 失败；对照程序同地址同指令全部返回 0。
  - 自检 trap 退出方式误报：排除。issue 程序在 0x80000174 执行 AMO 后将返回值累加/判定，最终在 `0x800001b0` 用 `.word 0x0005006b` 触发 trap；repro 与 control 的 trap PC 相同，差异来自 `t0=1` 与 `t0=0`，且 `amo-refill-replay` 的 28/64 非零与 BtoT 失败组吻合。
  - 参考模型差异：不适用。本包按 issue 程序设计使用 `--no-diff` 自检，不使用 NEMU/Spike；issue 原始 difftest 报错值与波形 AU_OUT 值一致。

## RTL 分析与最小复现

- RTL 源码（commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`）：
  - `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:406`：`s1_isAMO` 定义排除 `miss`（`!replace && !probe && !miss && isAMO && cmd =/= M_XSC`）。
  - `MainPipe.scala:412-413`：`s2_isAMO = RegEnable(s1_isAMO, s1_fire)`（因此 miss 重填请求到 s2 时为 0）；`:466-467`：`s2_grow_perm_fail = s2_has_more_then_3_ways_BtoT && s2_grow_perm`，无 `s2_valid` 门控。
  - `MainPipe.scala:478-485`：miss 的 `s2_can_go_to_s3` 条件包含 refill ready 且非 replace，允许重填请求继续进 s3；`:857-864` 注释表明仅 Sbuffer 请求应在 BtoT fail replay，store replay 使用 `s2_isStore`。
  - `MainPipe.scala:897`：`atomic_replay_resp_valid = s2_valid && (s2_can_go_to_mq && replay || s2_grow_perm_fail) && s2_req.isAMO`，这里错误使用原始请求字段 `s2_req.isAMO` 而非 `s2_isAMO`；`:898` `atomic_hit_resp_valid` 及 `:900-901` replay 优先于 hit。
  - `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:337-369`：state4 发 cache_req，state5 等 resp，miss 且 replay 时回 state4，hit 时进入 state6/7；在 state4 收到的 hit 响应不会被消费。
  - `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:1469-1471`：atomic_resp 经 `RegNext` 到 LSU atomics resp，1 周期延迟。
- 触发条件合取式：AMO 首次 miss 使用 BtoT/source2 refill 且重填返回 s2 时该 set 已有超过 `nWays-2` 个 BtoT way（`s2_grow_perm_fail=1`）→ s2 同时产生 `atomic_replay_resp_valid` 并允许 refill 请求进 s3 → AtomicsUnit 因 replay 回到 state4 后 s3 AMO 执行一次 → 重试 AMO 再次 refill 执行一次，返回第二次读到的值 1。
- 上游修复：本地 git 检查 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（2026-12-10 `fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`），diff 仅将 `MainPipe.scala:897` 的 `s2_req.isAMO` 改为 `s2_isAMO`；修复版 RTL 未在本包运行。
- 程序：issue 原始附件仅提供 `.bin`，包内从验证过的 `.s`/linker script 重建 ELF（`elf_kind=reconstructed`），重新构建的 BIN 与原始附件逐字节一致；两程序同地址 `0x80000174` 指令均为 `006732af amoadd.d t0,t1,(a4)`，终端自检 trap 位于 `0x800001b0` 的 `.word 0x0005006b`。详见 `case/programs/programs.json` 与 `case/programs/src/`。
- 波形分析：`report/wave_analysis.json` 与 `report/wave_analysis_report.md`，一致性 `consistent`（high，21 项检查，无矛盾项；C5/C7 标 unknown 为 CSR/UART 无关限制）。完整波形在 `run/wave_full/` 采集并经 wavekit 分析后清理，元数据保留于 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`。

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。精确匹配的 RTL EMU 上实际运行 issue 自检程序复现了由 `MainPipe.scala:897` 使用错误的 AMO 判定信号导致的重复执行；对照程序通过。规范判定（RISC-V Unprivileged v20260120 §13.4 Zaamo `amoadd.d` 语义）见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`（`overall_verdict=violation`，高置信度）。

产物目录 `.` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis_report.md](wave_analysis_report.md) · [spec_analysis_report.md](spec_analysis_report.md)
