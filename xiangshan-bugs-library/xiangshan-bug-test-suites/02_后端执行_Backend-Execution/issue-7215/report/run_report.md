# #7215 带程序复现 · reproduced

核心bug:faulting load 未写入冷的 MemRegCache 表项，其被取消的消费者仍经 DataPath.scala:451 未门控的 readRegCache 读使能访问该表项，在 RegCacheDataModule.scala:64 触发 invalid-entry 断言并中止仿真，使对齐未映射地址的 lh 无法干净陷入 loadAccessFault trap。

原始 difftest 判定：`reproduced`（`assertion`）

RTL 提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16`
参考模型：nemu `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`artifacts/references/ready-nemu.so`，provenance verified；二进制内无独立可读 commit 串，故 `commit_verified=false`）

候选程序 2 个 · 实际运行 3 次
- `repro` 反汇编：`case/programs/disasm/repro.disasm`
- `control_valid_ram` 反汇编：`case/programs/disasm/control_valid_ram.disasm`

## 运行结果

- `repro.bin`（built，constructed/issue-7215-repro.S）× `--no-diff`（selfcheck）→ `assertion`（退出码 1）
  - `run/runs/repro.bin-nodiff/emu.log`：`Assertion failed: MemRegCache readPorts 4 read a invalid entry`（`RegCacheDataModule.scala:64`，`RegCacheDataModule_1.sv:509 assert__assert_4`），`Aborting`；耗时 58.528 s。
- `repro.bin`（built，constructed/issue-7215-repro.S）× `--diff artifacts/references/ready-nemu.so`（nemu）→ `assertion`（退出码 1）
  - `run/runs/repro.bin-nemu/emu.log`：同一断言与端口；日志记录 `The first instruction of core 0 has commited. Difftest enabled.`，无 difftest 分叉后断言中止；耗时 49.324 s。
- `control_valid_ram.bin`（built，constructed/issue-7215-repro.S-valid-ram-control）× `--no-diff`（selfcheck）→ `good_trap`（退出码 0）
  - `run/runs/control_valid_ram.bin-nodiff/emu.log`：`Core 0: HIT GOOD TRAP at pc = 0x80000058`，`instrCnt = 28, cycleCnt = 8,443`；耗时 57.443 s。

三次运行均使用同一匹配 EMU（commit `f2145ad6dd`、dirty 0、DefaultConfig、1 core、trace VCD），均生成完整波形（分析后已清理，见 `report/wave_analysis_report.md` 与 `run/wave/wave_manifest.json`）。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：两个 repro 运行在 RTL EMU 上实际触发 issue 所述 MemRegCache 断言；仅把 faulting 地址改为有效 RAM 的对照程序正常 GOOD TRAP，排除程序/工具链/参考模型问题）
- Issue 期望：`0x80000044` 的 `lh`（PA `0x24689de`）触发 loadAccessFault（mcause=5）并干净进入 trap_handler；被取消的投机 `mul`/`subw` 不得读无效 MemRegCache 表项。
- 实际观察：`repro.bin` 在 `--no-diff` 与 `--diff` 下均执行到 `lh` 及其消费者后触发 `MemRegCache readPorts 4 read a invalid entry`（`RegCacheDataModule.scala:64` / `RegCacheDataModule_1.sv:509 assert__assert_4`），Aborting，未进入 trap_handler。
- 理由：断言文本、源位置与端口号 `readPorts 4` 完全对应 issue 报告；`repro.bin` 在无 difftest 时同样触发；`control_valid_ram.bin` 仅改变基址到有效 RAM 即 HIT GOOD TRAP。
- 替代解释：已排除程序错误、工具链差异、参考模型/NEMU difftest 误报与构建配置问题。
  - 证据：`run/runs/repro.bin-nodiff/emu.log` 与 `run/runs/repro.bin-nemu/emu.log` 断言一致；`run/runs/control_valid_ram.bin-nodiff/emu.log` GOOD TRAP；波形显示 MemRegCache 整次运行无写入且 `v` 全 0，8480 `subw` 以 `dataSources=6`、`rcIdx=27` 发射，8481 `MemRegCache readPorts 4 addr=11 v=0` 触发断言。

## RTL 分析与最小复现

RTL 源（commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`）：

- `src/main/scala/xiangshan/backend/datapath/DataPath.scala:448-456`：`IssueBundle2RCReadPort` 以 `issue.valid && issue.bits.common.dataSources(idx).readRegCache` 驱动 RegCache 读使能 `r.ren`，未受 `s0_ldCancel`/`s1_flush` 门控（对照 `DataPath.scala:622-626` 对 `s1_valid` 的门控）。
- `src/main/scala/xiangshan/backend/datapath/DataSource.scala:12,33`：`readRegCache = (value === DataSource.regcache)`，`regcache = "b0110"`（6）。
- `src/main/scala/xiangshan/backend/regcache/RegCache.scala:64-71`：wrapper 寄存读请求，`mem_ren = GatedValidRegNext(r_in.ren & addr(4))`，低 4 位作表项地址；故 `subw` 的 `ren=1, addr=27` 在下一拍变为 `MemRegCache readPorts 4 ren=1, addr=11`。
- `src/main/scala/xiangshan/backend/regcache/RegCacheDataModule.scala:57,61-66,75-81`：有效位 `v` 复位为全 0，仅写端口命中时置 1；读时 `when(r.ren){ assert(v(r.addr), s"$name readPorts $i read a invalid entry") }`。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1663,1831-1839`：异常 load 响应仍置 `valid`，但 `rfWen := s3_rfWen && !exceptionVec.asUInt.orR` 在 `exceptionVec_5=1` 时清 0，导致不产生寄存器/RegCache 写回。
- `src/main/scala/xiangshan/backend/regcache/RegCacheTagTable.scala:79-85`：RegCache 写使能要求 `rfWen && !LoadShouldCancel(...)`，faulting load 不写 cold MemRegCache。
- `src/main/scala/xiangshan/backend/rename/CompressUnit.scala:49-93`：连续可压缩消费者共享 ROB 项，解释 `mul`/`subw` 位于 ROB 22。

触发条件（合取）：

1. 冷 MemRegCache（无先前写入，目标表项 `v=0`）；
2. 对齐的标量 load 访问不可映射物理地址，产生 `loadAccessFault`（`exceptionVec_5=1`）且 `rfWen=0`；
3. 被取消/依赖该 load 的后续可压缩消费者（`mul`/`subw`）从 `readRegCache` 数据源发射，`rcIdx` 低位指向未写表项；
4. 仿真在异常/刷新传播前处理该读请求，`RegCacheDataModule` 检查 `assert(v(addr))` 失败。

最小复现程序 `case/programs/src/repro.s`：`x1=0x2468ace`，在 `payload_start`（`0x80000044`）执行 `lh t6,-240(ra)` 指向未映射 PA `0x24689de`，随后 `mul t5,t6,zero`、`subw t4,t6,t5`，最后 `GOODTRAP`（`.word 0x6b`）。对照 `case/programs/src/control_valid_ram.s` 仅将基址改为有效 RAM `0x80010100`，其余相同。

编译/链接命令（`case/programs/src/build.sh`）：

```bash
riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic \
  -march=rv64gcv_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d \
  -Wl,-T,linker.ld -Wl,-e,_start -o <out>.elf <src>.s
riscv64-unknown-elf-objcopy -O binary <out>.elf <out>.bin
```

重建验证：`repro.bin` 与 `control_valid_ram.bin` 均使用 `case/programs/src/build.sh <output-dir>` 隔离重建，重建 BIN 与保留产物逐字节一致（`bin_byte_identical=true`，SHA256 相同：`34031331...` / `134d659d...`）。`case/programs/src/linker.ld` 来自 issue 的 `linker.ld`；源码与保留产物均可回编译。

## 波形分析

详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。使用 wavekit `0.8.3` 解析并查询 `run/wave_full/` 下三个完整 VCD（分析后已清理，保留路径/字节数/SHA256/complete/purged 元数据）。关键证据：目标 PC `0x80000044`/`lh` 在 decode 8399、rename 8420 握手并进入 ROB 21（8423）；load 于 8426 接收地址 `0x2468ace`，8429 `ld2Cancel=1` 且 `io_ldout_valid=0`（仅残留载荷，无有效响应）；8477 `mul` 重发；8478 真实 fault 响应 `io_ldout_valid=1, rfWen=0, exceptionVec_5=1, pa=0x24689de`；8479 写回 ROB 21 异常且 `exception/redirect/flushOut` 均为 0；8480 `rob21 needFlush=1` 时 `subw`（ROB 22）以 `rcIdx=27, dataSources=6` 发射，wrapper `readPorts 4 ren=1 addr=27`；8481 `MemRegCache readPorts 4 ren=1 addr=11` 且 `v_0..v_11` 全 0，触发断言中止；整次运行 `MemRegCache` 无写事件。`repro.bin-nemu` 呈现相同 8480/8481 因果链。对照 `control_valid_ram` 的 `lh` 位于 `0x8000004c`（`0x80000044` 在对照中是 `addi`），8482 写 MemRegCache entry0、8484 读 entry0 `v` 有效，8495 commit `0x80000058` 并 GOOD TRAP。波形一致性判定 `consistent`（confidence `high`，无矛盾）。窗口波形与事件文本见 `run/wave/` 与 `run/wave/text/`。

## 结论

`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；issue #7215 在精确匹配 RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`、DefaultConfig、1 core 的 trace-enabled EMU 上完整复现。根因是 `DataPath.scala:451` 的 RegCache 读使能未受取消/刷新门控，而 faulting load 又不写冷的 MemRegCache，导致被取消消费者的读触发 `RegCacheDataModule.scala:64` 断言并中止仿真。未到达 trap CSR/UART，相关架构值未验证（见 `report/wave_analysis_report.md` 的未验证项）。

产物目录 `workplace/issue-7215` / `deliver/issue-7215` · [result.json](../run/result.json)
