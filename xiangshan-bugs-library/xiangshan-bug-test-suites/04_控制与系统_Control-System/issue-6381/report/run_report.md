# #6381 带程序复现 · reproduced

原始运行判定：`reproduced`（`selfcheck_bad_trap`）

RTL 提交 `e12436c7cba86b195deec24981976d78bc263661` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`
参考模型：无（issue 明确说明 NEMU/Spike 也可能存在同类 SDT/SIE 缺陷，本次使用 `--no-diff` 程序内自检）

候选程序 1 个 · 实际运行 1 次
- `sstatus_dte0_sdt1.bin` 反汇编：`case/programs/disasm/sstatus_dte0_sdt1.disasm`
- 可回编译汇编：`case/programs/src/sstatus_dte0_sdt1.s`

配置说明：issue 未显式给出 `CONFIG`/`NUM_CORES`。`e12436c7c` 的 Makefile 默认 `CONFIG ?= DefaultConfig`、`NUM_CORES ?= 1`，且匹配该提交的 EMU 由 build log 验证（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）并在运行时输出 `Core  0's Commit SHA is: e12436c7cb, dirty: 0`。`metadata.json` 标明 `has_comments=false`，输入目录无评论文件，未抓取评论。

## 触发条件合取式

(RTL 提交 e12436c7cba86b195deec24981976d78bc263661)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (EXT_DBLTRP=true（已实现 Ssdbltrp）)
∧ (执行前特权级为 M-mode)
∧ (menvcfg.DTE=0)
∧ (预先通过 csrrs mstatus,(1<<24) 将 mstatus.SDT 置 1)
∧ (执行 0x80000022 的 csrs sstatus,t0)
∧ (t0=2（仅写 sstatus.SIE=1，未写 sstatus.SDT=1）)

完整规则：
(RTL 提交 e12436c7cba86b195deec24981976d78bc263661) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (EXT_DBLTRP=true（已实现 Ssdbltrp）) ∧ (执行前特权级为 M-mode) ∧ (menvcfg.DTE=0) ∧ (预先通过 csrrs mstatus,(1<<24) 将 mstatus.SDT 置 1) ∧ (执行 0x80000022 的 csrs sstatus,t0) ∧ (t0=2（仅写 sstatus.SIE=1，未写 sstatus.SDT=1）) ⇒ sstatus.SIE=1，且 mstatus.SIE=1，且 mstatus.SDT 保持 1，且 sstatus.SDT 读为 0

## 运行结果

运行命令（包内可移植形式）：

```bash
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 \
  -i case/programs/bin/sstatus_dte0_sdt1.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/sstatus_dte0_sdt1.bin-selfcheck.vcd
```

- `sstatus_dte0_sdt1.bin`（raw，`constructed:case/programs/src/sstatus_dte0_sdt1.s`）× selfcheck → `bad_trap`（退出码 1，未启用 difftest，`diffs=[]`）
- 关键日志（`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log`）：
  - `L3: RESULT: 00 00 00 01 00 01 01 00 00 00 00 00 00 00 00 00`
  - `L29893: Core  0's Commit SHA is: e12436c7cb, dirty: 0`
  - `L29896: Core 0: HIT BAD TRAP at pc = 0x80000122`
  - `L29897: Core-0 instrCnt = 781, cycleCnt = 10,939, IPC = 0.071396`
- 自检期望（`case/programs/src/sstatus_dte0_sdt1.s` 内嵌，前 7 字节）：`00 01 01 01 00 01 01`
- 实际输出（前 7 字节）：`00 00 00 01 00 01 01`；byte 0=`menvcfg.DTE=0`，byte 1=`sstatus.SIE=0`，byte 2=`mstatus.SIE=0`，byte 3=`mstatus.SDT=1`，byte 4=`sstatus.SDT=0`，byte 5=`control sstatus.SIE=1`，byte 6=`control mstatus.SIE=1`。
- 自检按“buggy RTL 应失败”的预期匹配 `^RESULT: 00 00 00 01 00 01 01`，随后在 `0x80000122` 的 AM `_halt(1)` 指令处触发 `HIT BAD TRAP`；运行结果记录 `outcome=bad_trap`、`instrCnt=781`、`cycleCnt=10939`、耗时 142.526 s。

## RTL 分析与最小复现

### RTL 源码证据

在 XiangShan `e12436c7cba86b195deec24981976d78bc263661` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala` 中确认：

- L576-L582：`writeSstatusSDT := Mux(this.menvcfg.DTE.asBool, wAliasSstatus.wdataFields.SDT.asBool, reg.SDT.asBool)`，随后 `writeSDT := Mux(w.wen, writeMstatusSDT, wAliasSstatus.wen && writeSstatusSDT)`。
- L587-L589：`when (!this.menvcfg.DTE.asBool && wAliasSstatus.wen) { reg.SDT := reg.SDT }` 只阻止 `sstatus` 别名写改写 `mstatus.SDT`，但没有阻止 `writeSstatusSDT` 取 `reg.SDT`。
- L590-L593：`when (writeSDT) { reg.SIE := false.B }`。因此当 `menvcfg.DTE=0` 且 `mstatus.SDT=1` 时，任何 `sstatus` 写（包括写 `SIE=1`）都会令 `writeSDT=true` 并清除 `reg.SIE`。
- L597：`sstatus.SDT := regOut.SDT && menvcfg.DTE`；正常读路径在 DTE=0 时返回 0，但上述写副作用未使用该只读 0 值。
- `MstatusBundle` 中 `SIE` 为 bit 1、`SDT` 为 bit 24；`MEnvCfg` 中 `DTE` 为 bit 59（复位 0）；该配置中 `EXT_DBLTRP = true`。

触发条件：M-mode 下 `menvcfg.DTE=0`，先以 `csrrs mstatus, (1<<24)` 设置 `mstatus.SDT=1`，再执行 `0x80000022: 1002a073 csrs sstatus,t0`（`t0=2`，写 `sstatus.SIE=1`）。按 RISC-V `Ssdbltrp` 语义，`menvcfg.DTE=0` 时实现应表现得如同未实现 `Ssdbltrp`，`sstatus.SDT` 为只读 0，该写不应触发 SDT=1 的 SIE 清零副作用；随后 `sstatus.SIE` 和 `mstatus.SIE` 均应为 1。RTL 却清除了 `mstatus.SIE`，使写操作静默失效，并在 `sstatus` 读回时看到 SIE=0。

### 构造程序与重建验证

- 输入 issue 只有 `description.md`、`metadata.json` 与 6 个源码/片段文件，没有预编译 `.bin`/`.elf`。已依据 issue 触发条件与上述 RTL 构造最小纯汇编自检程序 `case/programs/src/sstatus_dte0_sdt1.s`（配套 `case/programs/src/link.ld`、`case/programs/src/build.sh`）。
- 程序流程：读取 `menvcfg.DTE`（结果 byte 0）；case 1 在 `mstatus.SDT=1` 下写 `sstatus.SIE=1`，记录 `sstatus.SIE`、`mstatus.SIE`、`mstatus.SDT`、`sstatus.SDT`（bytes 1-4）；case 2 清 `mstatus.SDT/SIE` 后重复写 `sstatus.SIE=1` 作为对照（bytes 5-6）；通过 UART 输出 16 字节 `RESULT:`，自检不匹配时执行 `0x0005006b` 触发 `HIT BAD TRAP`。
- 关键地址：`set_mstatus_sdt=0x8000001c`、触发指令 `0x80000022`、`read_sstatus=0x80000026`、`read_mstatus=0x8000002a`、对照 `csrc/csrs=0x80000054/0x8000005a`、自检 halt `0x80000122`。
- 编译/链接命令：`case/programs/src/build.sh /tmp/issue6381-build`，内部使用 Simular RISC-V GCC 16.1.0（`riscv64-unknown-elf-gcc -march=rv64imafdc_zicsr_zifencei -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none -Wl,--no-relax -T link.ld`，再用 `riscv64-unknown-elf-objcopy -O binary` 导出 BIN，`objdump -d` 导出反汇编）。
- 隔离重建验证：在临时目录重新执行 `build.sh` 后，`sstatus_dte0_sdt1.bin`、`sstatus_dte0_sdt1.elf` 与 `sstatus_dte0_sdt1.disasm` 均与保留文件逐字节一致（`cmp -s` 通过，SHA256 相同）：
  - BIN `150d92df1b218394e5e10ceff3efeaa63fa25fa7dc2f3bbdc91d283f70562a3d`
  - ELF `24603236eab3e7b7272a4fce212c876733d47398f9d88d5f3bdd80d8c3a470b5`
  - disasm `ecd1d1134441c40713e0373abe16d425be42725f7658199e444b331b8353fd54`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：匹配提交与配置的 RTL EMU 实际执行了触发指令，输出与 issue 的 buggy `RESULT` 字节逐项一致，且清 SDT 的对照组成功；RTL 源码中的 `writeSstatusSDT`/`writeSDT`/`reg.SIE := false.B` 链路直接解释了原因）
- Issue 期望：`menvcfg.DTE=0` 时 `sstatus.SDT` 只读 0；`mstatus.SDT=1` 下显式写 `sstatus.SIE=1` 不应清 `mstatus.SIE`，结果应为 `sstatus.SIE=1`、`mstatus.SIE=1`、`mstatus.SDT=1`、`sstatus.SDT=0`。
- 实际观察：`RESULT: 00 00 00 01 00 01 01 ...`，case 1 写 `sstatus.SIE=1` 后 `sstatus.SIE=0`、`mstatus.SIE=0`，`mstatus.SDT=1`、`sstatus.SDT=0`；case 2 清 `mstatus.SDT` 后写 `sstatus.SIE=1` 正常得到 `sstatus.SIE=1`、`mstatus.SIE=1`，随后在 `0x80000122` 触发 `HIT BAD TRAP`。
- 理由：程序内同时验证了 `menvcfg.DTE=0` 与清 SDT 的对照组；唯一失败点是 `mstatus.SDT=1` 时的 `sstatus.SIE` 写入，与 issue 标题和 RTL 代码路径完全吻合。期望字节 7 个中仅 case 1 的 SIE 两位为 0，不是一般 CSR 访问故障。
- 替代解释：NEMU/Spike 参考模型可能同样存在该缺陷，不能以 difftest 静默否定问题；本次未使用参考模型，而是采用与规范及 issue 期望一致的程序内自检与 bad trap 终止信号。
  - 证据：`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log:L3`
  - 证据：`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log:L29893-L29897`
  - 证据：`case/programs/disasm/sstatus_dte0_sdt1.disasm:0x80000022`
  - 证据：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:576-597 @ e12436c7cba86b195deec24981976d78bc263661`

## RISC-V 规范分析

规范分析结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：

- Volume II v20260120 §3.1.18 `menvcfg`（手册第 56 页 / PDF 第 63 页）：`menvcfg.DTE=0` 时实现应表现得如同未实现 `Ssdbltrp`，`sstatus.SDT` 只读 0。
- Volume II v20260120 §12.1.1.5 `Double Trap Control in sstatus Register`（手册第 115 页 / PDF 第 122 页）：只有显式写将 SDT 置 1 时才要求清 SIE；SDT 已为 0 或同写清 0 时，显式写 SIE=1 应可置位。
- 实际 RTL 在 DTE=0 时仍用 `mstatus.SDT=1` 触发 `writeSDT` 并清 `mstatus.SIE`，违反上述组合要求。

## 波形分析

已使用 wavekit 0.8.3 对完整波形 `run/wave_full/sstatus_dte0_sdt1.bin-selfcheck.vcd`（2,176,926,654 bytes，SHA256 `39c033220e462dc672cad68ab6ebac7c462d6292805fddab29e8f8f21b04a319`）进行分析；完整波形在分析/报告完成后已按策略清理，并在 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中保留路径、字节数、SHA256、complete 与 `purged`/`purged_at`/`purge_reason` 元数据；`run/wave_full/` 不进入交付包。交付窗口与文本摘录位于 `run/wave/sstatus_dte0_sdt1.bin-selfcheck_window.vcd`（cycles 8206..9106）和 `run/wave/text/sstatus_dte0_sdt1.bin-selfcheck_events.txt`，清单见 `run/wave/wave_manifest.json`，完整报告见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- `bug_consistency.verdict=consistent`（置信度 `high`）；C1/C2/C3/C4/C6/C7 均通过，C5 因自检 bad trap 不与触发 PC 0x80000022 对应而保持 `unknown`（自动脚本未读取到 trap CSR 更新）。
- 波形直接观察到：cycle 8343 `mstatus=0xa01000000`（`mstatus.SDT=1`、`mstatus.SIE=0`）；cycle 8356..8368 目标 PC `0x80000022`（`csrs sstatus,t0`）提交，期间 `mstatus` 未置 SIE=1；cycle 8392 对照组清 SDT/SIE 后为 `0xa00000000`；cycle 8409 对照组写 `sstatus.SIE=1` 后 `mstatus=0xa00000002`、`sstatus=0x200000002`。
- 波形 UART 输出与运行日志完全一致：`RESULT: 00 00 00 01 00 01 01 00 00 00 00 00 00 00 00 00`。

## 结论

`reproduced`：在匹配 RTL 提交 `e12436c7cba86b195deec24981976d78bc263661`、`DefaultConfig`/1-core 的 trace-enabled EMU 上，构造的最小自检程序复现了 issue 描述的精确失败签名；波形 CSR 轨迹、程序内 RESULT 字节、bad trap 与 `MachineLevel.scala` RTL 代码路径形成一致证据链，且 RISC-V v20260120 规范分析判定为 `violation`。`deliver=true`；完整波形在分析/报告完成后已清理并保留元数据，交付包只包含派生关键窗口。

产物目录 `.` · [result.json](../run/result.json)
