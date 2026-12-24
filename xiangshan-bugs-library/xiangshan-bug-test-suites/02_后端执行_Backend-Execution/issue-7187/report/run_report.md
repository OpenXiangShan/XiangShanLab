# #7187 带程序复现 · reproduced

核心bug:vsetvl(rd!=x0) 译码交换两个 uop 后，ROB 仅锁存 firstUop 的 rfWen/ldest（写 vl 的 uop0，rfWen=false、ldest=Vl_IDX），并用该字段生成 DiffInstrCommit，导致提交记录漏报对 rd 的架构写（wen 0/dst 00），破坏依赖提交轨迹的检查器语义；实际架构 x9 由 uop1 正确写入。

RTL 提交 `ab00d4358062c21b334d02e8df73a0a0c8ddd766` · Config `MinimalConfig` · NUM_CORES `1` · EMU `matched`

- EMU：`artifacts/emulator/emu-ab00d4358062c21b334d02e8df73a0a0c8ddd766-MinimalConfig`（SHA256 `5fefa2956f9f06f25efa2f8656c5490ebeaaece0ccdd10172f88ea2508ae8120`，195,524,440 bytes）
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`（SHA256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`，1,511,392 bytes）
- 候选程序 1 个 · 实际运行 1 次

## 原始 difftest 判定

- 本 issue 的缺陷签名是 `--dump-commit-trace` 提交记录，而非 difftest 报错；本次运行启用 `--diff artifacts/references/ready-nemu.so`，退出码 0，`diffs=[]`，`assertions=[]`，程序在 `0x800000aa` 的 ebreak 以 `HIT GOOD TRAP` 结束，说明寄存器状态与参考模型一致，仅提交记录字段错误。
- issue 附件 `case/attachments/issue-7187/source/program-02.txt` 给出的 8 条关键 trace 行与本包运行完全逐字节一致，判定 `reproduced`。

## 参考模型

- 模型：`nemu`；路径 `artifacts/references/ready-nemu.so`。
- issue Environment 记录 NEMU commit `75ef4aed4`（`riscv64-xs-kmhv2-ref_defconfig`）；XiangShan `ab00d4358` 的 ready-to-run 子模块 commit `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8` commit message 记录 NEMU commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`。
- 该 `.so` 为用户提供文件，无法从独立 NEMU 对象或二进制内嵌字段独立验证 commit，因此记录 `commit_verified=false`、`commit_source=user_supplied_unverified`。

## 候选程序与实际执行

- 候选程序：`case/programs/{bin,elf,disasm,src}/vset_rd.*`，`.s` 与 issue 附件 `program-01.S` 逐字节一致；BIN/ELF/disasm 由 `case/programs/src/build.sh` 构建。
- 四件套记录于 `case/programs/programs.json` 与 `run/result.json:programs`：

| 文件 | 大小 | SHA256 |
| --- | ---: | --- |
| `case/programs/bin/vset_rd.bin` | 176 | `6e6f35a27dc7a5a6b8a7213cf0ef4eaa26b603619439bcec6b34aab0746d274a` |
| `case/programs/elf/vset_rd.elf` | 5560 | `0cb78ce06b405574224c8d7176e36ea42844f738d08c48f0a12a1b058726714f` |
| `case/programs/disasm/vset_rd.disasm` | 2985 | `e4838f4d6a8ff18d9122225d8184035a0ce81dd0bc2134b9ec356d42410c2d88` |
| `case/programs/src/vset_rd.s` | 818 | `4797d7ab0564c6d4ae60cfdcc8f6bfbac076b111206fa23a05138f3a1efa79f7` |

- 构建脚本：`case/programs/src/build.sh`（SHA256 `52af005f1ac24d5b088a53cd332a82fbd29efb42109dfad2d0584da45e90ad81`）；使用 `riscv64-unknown-elf-gcc (g6afcc4f6da9) 16.1.0`，显式对象文件并固定 `-Ttext=0x80000000`，隔离目录重建 BIN/ELF/disasm 逐字节一致。
- 实际运行 1 次，运行目录 `run/runs/vset_rd-nemu/`，命令：

```bash
artifacts/emulator/emu-ab00d4358062c21b334d02e8df73a0a0c8ddd766-MinimalConfig \
  -i case/programs/bin/vset_rd.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 60000 \
  --dump-wave-full --wave-path=run/wave_full/vset_rd-nemu.vcd \
  --dump-commit-trace -s 1
```

- issue 原始命令包含 `-b 0 -e 60000` 窗口限制；本包按全波形采集策略省略窗口参数并保留 `--dump-commit-trace`。EMU 运行内嵌 marker：`Core  0's Commit SHA is: ab00d43580, dirty: 0`（`run/runs/vset_rd-nemu/emu.log` L5）。

## 运行结果

- `exit_code=0`，`timed_out=false`，耗时 3.951 秒；`instrCnt=59`，`cycleCnt=1524`；`outcome=good_trap`，终止事件 `HIT GOOD TRAP`，终止 PC `0x800000aa`；`diffs=[]`，`assertions=[]`。
- 关键提交记录（与 `case/attachments/issue-7187/source/program-02.txt` 8 行逐字节一致）：

```text
[16] commit pc 0000000080000042 inst 811174d7 wen 0 dst 00 data 5555aaaa5555b000 idx 010
[17] commit pc 0000000080000046 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 011
[21] commit pc 0000000080000062 inst 0d0174d7 wen 1 dst 09 data 0000000000000004 idx 015
[22] commit pc 0000000080000066 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 016
[27] commit pc 0000000080000082 inst 811074d7 wen 0 dst 00 data 0005555aaaa5555b idx 01b
[28] commit pc 0000000080000086 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 01c
[32] commit pc 00000000800000a2 inst 812174d7 wen 0 dst 00 data 0005555aaaa5555b idx 020
[33] commit pc 00000000800000a6 inst 00048a13 wen 1 dst 20 data 0000000000000000 idx 021
```

对应 `run/runs/vset_rd-nemu/emu.log` L26、L27、L31、L32、L37、L38、L42、L43。3 条 `vsetvl x9, ...`（`0x80000042`、`0x80000082`、`0x800000a2`）提交记录均为 `wen 0 dst 00`，但紧随其后的 `addi x20,x9,0` 读回提交分别为 `data 4`、`4`、`0`，证明架构 x9 已正确写入；对照 `vsetvli x9, x2, e32, m1, ta, ma`（`0x80000062`）记录为 `wen 1 dst 09 data 4`。

## AI 语义复核

- 判定：`matches_issue`（置信度 0.98）；`issue_validity=valid`；`semantic_verdict=matches_issue`；`deterministic_verdict=reproduced`；`evidence=difftest_commit_trace`。
- 预期：vsetvl（rd!=x0）的 DiffInstrCommit 应像 vsetvli 一样记录 `rfwen=1/wdest=rd`，commit trace 显示 `wen 1 dst 09 data <vl>`。
- 实际：3 条 `vsetvl x9` 记录 `wen 0 dst 00`，后续读回 `x20` 为 `4/4/0`，vsetvli 对照 `wen 1 dst 09 data 4`；difftest 无差异且 `HIT GOOD TRAP`。
- 已排除架构写入错误与参考模型差异；程序仅 59 条指令、4 个案例覆盖有效 vtype/rs1=x0/vill，控制 `vsetvli` 正常，差异只出现在 rd!=x0 的 vsetvl 提交记录字段。
- 运行时 RTL 缺陷成立：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；非构建期/配置/参考模型不匹配问题。

## RTL 分析与最小复现

- 复现程序来自 issue 原始附件 `program-01.S`（与 `case/programs/src/vset_rd.s` 逐字节一致），未另行构造程序。反汇编关键地址（`case/programs/disasm/vset_rd.disasm`）：
  - `0x80000042 vsetvl s1,sp,a7`，紧随 `0x80000046 mv s4,s1`（压缩 addi，RTL trace 展开为 `00048a13`）
  - `0x80000062 vsetvli s1,sp,e32,m1,ta,ma`，紧随 `0x80000066` 读回
  - `0x80000082 vsetvl s1,zero,a7`，`0x80000086` 读回
  - `0x800000a2 vsetvl s1,sp,s2`（vill），`0x800000a6` 读回
  - `0x800000aa ebreak`（good trap），`0x800000ae j .`
- 本地 GCC 16.1.0 把读回 addi 压缩为 2 字节 `c.mv`，RTL trace 展开显示 `00048a13`；4 个关键 `vset*` 地址与指令字同 issue 一致，`li` 常量展开导致提交序号 16/21/27/32 与关键 PC 一致而指令总数与 issue 快照不同。
- 根因位置（RTL commit `ab00d4358062c21b334d02e8df73a0a0c8ddd766`）：
  - `src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala:340-353`：`vsetvl` 交换两个 uop；uop0 为 `fuType=vsetiwf`、`ldest=Vl_IDX`、`rfWen=false`、`vlWen=true`；uop1 为 `fuType=vsetiwi`、`ldest=dest`、`rfWen=true`、`vlWen=false`。`rd!=x0` 时真正写 GPR 的 uop1 不是 firstUop。
  - `src/main/scala/xiangshan/backend/rob/RobBundles.scala:149,159-160` 与 `Rob.scala:195,202`：ROB 入队仅锁存 `firstUop` 的 `ldest`/`rfWen` 等字段。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:1558-1570`：用 ROB 表项 `rfWen`、`ldest` 生成 `difftest.rfwen`、`dpdest/wpdest`、`wdest`，于是 uop0 的 `rfWen=false`、`ldest=0` 泄漏到 `DiffInstrCommit`。
- 官方修复：`609d04c7162de02e2d9044e4db215bcd44cc8a51`（`fix(rob): fix DiffInstrCommit destination for vsetvl with rd != x0 (#7189)`，Fixes #7187）仅修改 `Rob.scala`（+33/-3），追踪 in-flight 的 vsetvl uop1 GPR 目的并在提交时覆盖 `difftest.rfwen/wpdest/wdest`，与观察机制一致。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 为 `DiffInstrCommit` 提交记录元数据缺陷：vsetvl 的架构寄存器写回、vl/vtype 状态与参考模型寄存器比较均正确，判定不依赖任何规范性 RISC-V 规则的版本或章节核验，因此未调用 `/xs-riscv-manual`，也未创建空的 spec 记录文件。

## 波形分析

- 完整波形：`run/wave_full/vset_rd-nemu.vcd`，286,596,907 bytes，SHA256 `c8a505b117454b81fa7d2adf223dbbce3c0650bfc9546c19500f6169a0f85400`，`complete=true`；仅用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver、`manifest.json` 或 `SHA256SUMS`。
- 关键窗口：`run/wave/vset_rd_window.vcd`，44,685 bytes，SHA256 `11691de9f608e984c431019de6d5dda65271b2b476721f420f7afcb658da3d68`，cycles `1335..1579`，81 个信号（PC/CSR/UART、ROB DiffInstrCommit lane0-2 与 `io_commits_info` lane0-1）；事件文本 `run/wave/text/vset_rd_events.txt`（126,844 bytes，SHA256 `6ffff4ba5b61675b25e563142c613369bdd42c4985a959fb17d8a17c4581326a`）。
- 使用 wavekit 0.8.3，按 `TOP.clock` 上升沿采样。报告与结构化结果：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`。
- 判定：`status=pass`，`bug_consistency.verdict=consistent`，置信度 `high`。C1/C2/C3/C4/C6 为 `pass`；C5（无 trap，按设计 ebreak 结束）与 C7（无 RESULT/UART 自检）保持 `unknown`，不虚报。
- 关键周期证据：
  - cycle 1492（目标 vsetvl `0x80000042` lane0）：DiffInstrCommit `valid=1 rfwen=0 wdest=0x00 wpdest=0x01 robIdx=0x10`；ROB lane0 在 cycles 1485..1492 为 `isVset=1 rfWen=0 ldest=0 pdest=1 vd=9 fuType=0x20000000`，与 issue 的 `wen 0 dst 00` 一致。
  - cycle 1505（读回 addi `0x80000046` lane0）：`valid=1 rfwen=1 wdest=0x14(20) wpdest=0x15 robIdx=0x11`，提交数据为 `4`，证明架构 x9 已写入。
  - cycle 1514（对照 vsetvli `0x80000062` lane1）：`valid=1 rfwen=1 wdest=0x09 wpdest=0x1d(29) robIdx=0x15`；同周期 lane2 读回 `0x80000066` 共享物理目的 `p29`（move elimination 别名），佐证架构写回。
  - cycle 1525/1538 与 1555/1568（另外两组 vsetvl 与读回）同样呈 `rfwen=0 wdest=0` 与 `rfwen=1 wdest=0x14`；cycle 1576 ebreak `0x800000aa` 后程序以 `HIT GOOD TRAP` 正常结束。

## 结论

- `verdict=reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`；`deterministic_verdict=reproduced`。
- 判定依据：附件 8 行 commit trace 与运行逐字节一致；架构读回证明写入正确；RTL 源码与官方修复 commit 解释 uop0 字段泄漏到 DiffInstrCommit 的机制；波形一致性 `consistent`（high）。
- 未进行 RISC-V 规范分析（原因见上节）；完整波形按策略清理；交付包仅包含关键窗口 `run/wave/` 与报告。

产物目录：2026_issue_kmhv2/deliver/issue-7187 · [result.json](../run/result.json)
