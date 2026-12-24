# #5779 HFENCE.GVMA fails to ignore upper bits of rs2 (VMID) · reproduced

核心bug:HFENCE.GVMA 将 64-bit rs2 截断进 16-bit `SfenceBundle.id` 时未按 `VmidLength=14` 屏蔽保留位，使 rs2[15:14]（如 `0x4001` 的 bit14）参与 VMID 比较与哈希，导致 VMID=1 的旧 G-stage TLB/PageTableCache 项失效遗漏，后续加载读取陈旧页值。

原始 difftest 判定：`reproduced`（`difftest_mismatch`，`s2 different at pc = 0x00800000c6, right = 0x3333333333333333, wrong = 0x2222222222222222`）

RTL 提交 `54944b0202f43034465e3609872cbd7f971eba96` · Config `DefaultConfig`/`DefaultConfig`（1 core）· EMU `matched` · `artifacts/emulator/emu-54944b0202f43034465e3609872cbd7f971eba96`
参考模型：nemu `e79a6313ecb05b3beb85954baf555bcfe427eae9`（`artifacts/references/ready-nemu.so`，用户提供、`commit_verified=false`）

候选程序 1 个 · 实际运行 1 次
- `gvma_vmid_bits.bin` 反汇编：`case/programs/disasm/gvma_vmid_bits.disasm`

## 触发条件合取式

(RTL commit=54944b0202f43034465e3609872cbd7f971eba96)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (hgatp.MODE=Sv39x4)
∧ (hgatp.VMID=1)
∧ (vsatp=0)
∧ (mstatus.MPRV=1)
∧ (mstatus.MPV=1)
∧ (mstatus.MPP=M)
∧ (VA 0x8000a000 的 G-stage TLB 中缓存 VMID=1 指向 page_new 的旧转换 ppn=0x8000b)
∧ (leaf PTE 已由 page_new 改写为 page_third 的 ppn=0x8000c)
∧ (执行 hfence.gvma zero,a1)
∧ (a1=0x4001)
∧ (rs2[13:0]=1)
∧ (rs2[63:14]=1，即保留位 bit14 置位)
∧ (a0=0x8000a000)
∧ (执行 ld s2,0(a0))

完整规则：
(RTL commit=54944b0202f43034465e3609872cbd7f971eba96) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (hgatp.MODE=Sv39x4) ∧ (hgatp.VMID=1) ∧ (vsatp=0) ∧ (mstatus.MPRV=1) ∧ (mstatus.MPV=1) ∧ (mstatus.MPP=M) ∧ (VA 0x8000a000 的 G-stage TLB 中缓存 VMID=1 指向 page_new 的旧转换 ppn=0x8000b) ∧ (leaf PTE 已由 page_new 改写为 page_third 的 ppn=0x8000c) ∧ (执行 hfence.gvma zero,a1) ∧ (a1=0x4001) ∧ (rs2[13:0]=1) ∧ (rs2[63:14]=1，即保留位 bit14 置位) ∧ (a0=0x8000a000) ∧ (执行 ld s2,0(a0)) ⇒ hfence.gvma 忽略 rs2[63:14] 保留位并失效 VMID=1 的 G-stage 转换缓存，ld s2,0(a0) 返回 s2=0x3333333333333333

## 运行结果

- `gvma_vmid_bits.bin`（built，constructed）× nemu → `diff_mismatch`（退出码 1，未超时，日志 `run/runs/gvma_vmid_bits-nemu/emu.log`）
  - `s2 different at pc=0x00800000c6`：right=`0x3333333333333333`，wrong=`0x2222222222222222`
  - `instrCnt = 107`、`cycleCnt = 9,050`、`IPC = 0.011823`，运行耗时 190.096 s
  - 日志 L10-L13 的 l1tlb 探针告警：`REF commits ppn 0x8000c, DUT commits ppn 0x8000b`，支持旧 G-stage TLB 项未失效
  - 日志 L190 的 ABORT 行报告 `pc = 0xfffe482ff9467a8b`；与 issue/程序语义对应的权威差异位置为 difftest 给出的 `0x00800000c6`（记录原始日志，不将其改写为正常退出）

阶段对齐（`report/wave_analysis.json` 与完整波形深层追踪）：

| 阶段 | PC / 指令 | 实际结果 |
| --- | --- | --- |
| phase 1 初始加载 | `0x8000007c: 00053403 ld s0,0(a0)` | `s0=0x1111111111111111`（`page_old`，`emu.log:38`） |
| phase 1 干净 fence | `0x80000094: 62b00073 hfence.gvma zero,a1`（`a1=1`） | 保留位为 0，正常失效 |
| phase 1 对照加载 | `0x800000a0: 00053483 ld s1,0(a0)` | `s1=0x2222222222222222`（`page_new`），DUT/NEMU 一致（`emu.log:51`） |
| phase 2 问题 fence | `0x800000ba: 62b00073 hfence.gvma zero,a1`（`a1=0x4001`，`emu.log:60-61`） | bit14=1，保留位未忽略，VMID=1 项未失效 |
| phase 2 目标加载 | `0x800000c6: 00053903 ld s2,0(a0)` | DUT 提交 `s2=0x2222222222222222`（陈旧 `page_new`）；NEMU 期望 `0x3333333333333333`（`page_third`），difftest mismatch 并 ABORT（`emu.log:64,189`） |

## RTL 分析与最小复现

### RTL 源码证据（commit `54944b0202f43034465e3609872cbd7f971eba96`）

- `src/main/scala/xiangshan/backend/fu/Fence.scala:68-74`：`sfence.bits.rs2 := uop.data.imm(9,5) === 0.U` 仅判断 rs2 字段是否为零；`sfence.bits.id := RegEnable(io.in.bits.data.src(1), io.in.fire)` 在第 74 行把 64-bit rs2 直接写入 16-bit `id`，未按 `VmidLength=14` 屏蔽 `rs2[15:14]`。
- `src/main/scala/xiangshan/Bundle.scala:594-604`（`id` 在第 600 行）：`SfenceBundle.bits.id` 定义为 `UInt(AsidLength.W)`。
- `src/main/scala/xiangshan/common/Parameters.scala:81-82`：`AsidLength = 16`、`VmidLength = 14`（Sv39x4 下规范 VMIDMAX=14）。
- `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:268-276`（比较在第 274 行）：HFENCE.GVMA specific-VMID 分支使用 `entries(i).vmid === sfence.bits.id`；表项 `vmid=1`（14-bit）与 `sfence.bits.id=0x4001`（16-bit）比较失败，匹配项未清除。
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1201-1238`：第 1203-1208 行用 `sfence_dup(0/1/2).bits.id` 计算 `l0hashVmid/l1hashVmid` 并与 `l2vmids/spvmids` 直接比较；第 1221-1232 行按 hit 结果清除缓存项。16-bit `id=0x4001` 与 `vmid=1` 的 hash/比较不匹配，PageTableCache 项同样保留。
- 修复提交 `ad21e8099ed6a16daa4858c29e300435abd56606`（2026-04-16，PR #5788，`Fence.scala`）：新增 `useVmid`、`fenceAsid = src(1)(AsidLength-1,0)`、`fenceVmid = Cat(0.U((AsidLength-VmidLength).W), src(1)(VmidLength-1,0))`，对 HFENCE.GVMA 强制清零 `rs2[15:14]`。该修复提交未包含在本次复现运行的 RTL commit 中；维护者 good-circle 在 issue 评论中确认该缺陷并指向 PR #5788。

### 构造程序与触发路径

issue #5779 是代码审计报告，输入仅含 `source/program-01..04.scala` RTL 片段，没有可运行附件，也未给出运行命令；因此按 issue 报告机制构造了最小裸机程序：

- 源码四件套：`case/programs/src/gvma_vmid_bits.s`、`case/programs/bin/gvma_vmid_bits.bin`、`case/programs/elf/gvma_vmid_bits.elf`、`case/programs/disasm/gvma_vmid_bits.disasm`；链接脚本 `case/programs/src/link.ld`，构建脚本 `case/programs/src/build.sh`。
- 触发条件：`vsatp=0`、`hgatp=Sv39x4`、`hgatp.VMID=1`，M 模式 load 设置 `MPV=1`、`MPRV=1`，从而只经 G-stage 翻译；`page_old=0x8000a000`（0x1111...）、`page_new=0x8000b000`（0x2222...）、`page_third=0x8000c000`（0x3333...）。
- 控制路径：先用 `page_old` 填充 TLB，改写叶 PTE 为 `page_new`，执行 `hfence.gvma zero,a1`（`a1=1`），加载得到 `0x2222...`，证明干净 fence 有效。
- 问题路径：改写叶 PTE 为 `page_third`，把 `a1` 设为 `0x4001`（bit14=1，有效 VMID 仍为 1），执行同一 `hfence.gvma zero,a1`，再执行目标 `ld s2,0(a0)`。按规范需忽略 `rs2[63:14]`（Sv39x4 的 VMIDMAX=14），fence 应按 VMID=1 失效旧转换并读到 `0x3333...`；RTL 因 `SfenceBundle.id` 保留 bit14 而失配，读到旧值 `0x2222...`。
- 程序在确认/差异后通过 `ecall`/退出序列结束；实际运行因 difftest mismatch 在目标加载后 ABORT。

### 编译与重建验证

- 工具链：`riscv64-unknown-linux-gnu-gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0`；标志：`-nostdlib -nostartfiles -static -fno-pic -fno-pie -no-pie -mcmodel=medany -march=rv64gcvh -mabi=lp64d -Wl,--build-id=none -T link.ld`。GCC 13.3.0 需要 `-march=rv64gcvh` 才能汇编 `hfence.gvma`。
- 编译/链接命令：`case/programs/src/build.sh <output-dir>`（两步 `gcc -c` 后链接，再 `objcopy -O binary` 与 `objdump -d`；详见 `case/programs/src/build.sh`）。
- 独立输出目录重建验证（`case/programs/rebuild.log`）：BIN `f90528d565a4c970c1646495a061f19983b0b7fe947be90e743b48841492e0cb` 与 ELF `19ed8c9516170ab16f441121d191d1659e2e539de46473cb878147738b620427` 均与包内原文件逐字节一致（`cmp -s` 退出 0）；disasm 正文指令流一致，仅 objdump 第 2 行文件头嵌入的 ELF 路径不同（`case/programs/disasm/gvma_vmid_bits.disasm` SHA256 `1d325b43fe8f25b5dee4dcb2687534222bff3da8a8cfa442ddb8254624c913b7`；源码 SHA256 `00f472041cf4f69776e53c7025ff69d925577c740c8cfad1d27bfdecd44886c1`）。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit 的 RTL EMU 上真实运行构造程序，phase 1 干净 fence 对照通过而 phase 2 在 rs2 保留位 bit14 置位后出现架构可见的陈旧加载值并触发 difftest mismatch；根因与 issue 报告的 RTL 机制、维护者确认及修复提交一致）
- Issue 期望：`HFENCE.GVMA` 在 rs2≠x0 时必须忽略 `rs2` 的 `XLEN-1:VMIDMAX` 保留位（Sv39x4 的 VMIDMAX=14，即 `rs2[63:14]`）；`rs2=0x4001` 的有效 VMID 为 1，因此 phase 2 fence 应失效 VMID=1 的 G-stage 转换缓存，目标加载应读到 `page_third=0x3333333333333333`。
- 实际观察：phase 1（`rs2=1`）对照加载正确读到 `page_new=0x2222222222222222`；phase 2 执行 `0x800000ba hfence.gvma zero,a1`（`a1=0x4001`）后，`0x800000c6 ld s2,0(a0)` 在 DUT 提交 `0x2222222222222222`，NEMU 期望 `0x3333333333333333`，difftest 报 `s2 different` 并 ABORT；`emu.log:10-13` 显示 REF 叶 PTE ppn `0x8000c` 而 DUT ppn `0x8000b`（陈旧 TLB 项未失效）。
- 理由：运行观察与 issue 报告的缺陷机制完全一致：RTL 将 rs2 截断为 16-bit 后未屏蔽保留位 `rs2[15:14]`，导致 TLBStorage/PageTableCache 用 `id=0x4001` 与 14-bit `vmid=1` 比较/哈希失败。issue 为代码审计报告但维护者已确认是 bug，且 issue 状态 closed 是修复合并后由作者关闭，并非 invalid/wontfix。
- 替代解释：已排除程序错误或配置不一致：phase 1 以 `rs2=1` 的干净 `HFENCE.GVMA` 验证了相同 G-stage 翻译与 TLB 失效路径在 DUT/NEMU 一致；phase 2 仅把 `rs2` 改为 `0x4001`（保留位 bit14=1，VMID 仍为 1），DUT 才残留旧转换。issue 明确引用 `Fence.scala` / `SfenceBundle.id` / `TLBStorage.scala` / `PageTableCache.scala` 代码位置，维护者 good-circle 评论确认是 bug 并指向 PR #5788，修复提交 `ad21e8099e` 正是屏蔽 `rs2[15:14]`。
  - 证据：`case/comments.md`、`case/description.md`、`run/runs/gvma_vmid_bits-nemu/emu.log:10-13,51,60-64,189`、`report/wave_analysis.json`。

## RISC-V 规范分析

- 结论：`violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（`latest_verified`）。
- §15.3.2（印刷页 170 / PDF 页 177）：`rs2≠x0` 时 `XLEN-1:VMIDMAX` 位保留且必须被当前实现忽略；匹配 address/VMID 的 G-stage 缓存项必须被 `HFENCE.GVMA` 清除（允许更宽清除，但不能保留匹配项）。
- §15.2.10（印刷页 163 / PDF 页 170）：Sv39x4 的 `VMIDMAX=14`，故 bit14 及以上为保留位。
- 行为偏差：RTL 让 `0x4001` 的 bit14 参与 16-bit `SfenceBundle.id` 比较/哈希，等价于扩展 VMID 匹配到 16 位且未忽略保留位，旧 `page_new` 映射残留，目标加载返回 `0x2222...` 而非 `0x3333...`。issue 引用 Section 5.3.2，v20260120 对应 §15.3.2，规范文字一致。

## 波形分析

- 完整波形在分析期间生成于 `run/wave_full/gvma_vmid_bits-nemu.vcd`（bytes `1778107305`，SHA256 `c11fdd75c43ec1ced1bdd3267cde70fab32ff9f02c2340a600c634dd425c5731`，`complete=true`），由 trace-enabled EMU 在运行中捕获。
- 使用 `wavekit 0.8.3`（`VcdReader`）按 `TOP.clock` 上升沿（`posedge`）解析并查询波形；自动脚本派生关键窗口 `run/wave/gvma_vmid_bits-nemu_window.vcd`（cycles `8943..9103`）、文本事件 `run/wave/text/gvma_vmid_bits-nemu_events.txt` 与 `run/wave/wave_manifest.json`。
- 为核对 C6（日志实际值与波形一致），使用同一 EMU/程序/参数重新采集完整波形做深层追踪，读取 ROB 提交/写回与 `intRegFilePart0..3` 信号：cycle 9099 `difftest_commit_valid=1`、`pc=0x800000c6`、`instr=0x00053903`、`rfwen=1`、`wdest=18`、`robIdx=77`；cycle 9098 ROB 写回端口 22 `valid=1`、`intWen=1`、`pdest=78`、`robIdx=77`、`data_0=0x2222222222222222`；intRegFile 分片写口 7 于 cycle 9098 写入 `addr=78`、`data=0x2222`，cycle 9099 起读回 `0x2222`。该值与 `emu.log:64,189` 及反汇编指令位完全一致。重采集波形与原始捕获仅 4 字节差异，程序行为/指令数/周期/difftest 结果一致；深层追踪完成后已删除重采集文件。
- 关键窗口与完整波形在分析/报告完成后按策略清理，各记录保留路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据；`run/wave_full/**` 不进入 deliver、manifest 或 SHA256SUMS。
- 一致性判定：`bug_consistency.verdict = consistent`，置信度 `high`（C1-C4 与 C6 通过，C5/C7 因本程序无 trap/UART 而不适用；无已证实矛盾）。详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项

- issue 为代码审计报告，无原始可运行附件；`gvma_vmid_bits.bin` 为根据 `case/description.md` 和确认评论构造的最小复现程序，构造来源与警告见 `case/programs/programs.json` 与 `run/result.json:constructed`。
- issue 未指定 RTL commit、CONFIG 或 NUM_CORES；使用 issue 创建日前 kunminghu-v2 最新提交 `54944b0202f43034465e3609872cbd7f971eba96`（`date_inferred`）及本地精确匹配的 `DefaultConfig`/1-core trace-enabled verified EMU。构建日志 `artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`--enable-difftest` 与 rc=0；EMU SHA256 `32dec1b5fe034e9f887d11139d1d683d580f48af0abbce036d7514b5ac5a030c`。
- 参考模型 `artifacts/references/ready-nemu.so`（SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`）为用户提供，commit 未独立验证（`commit_verified=false`）；期望值由程序 `page_third` 数据及 v20260120 规范分析独立支撑。
- 波形未直接逐周期采样 TLBStorage/PageTableCache 内部条目匹配/失效信号；该机制由 RTL 源码审查、`emu.log:10-13` TLB 探针告警及提交值/写回波形交叉支持。未运行完整 RISC-V 架构合规测试套件。
- 独立环境 `/dev/shm` 复跑结果见 `validation/reproduce.json`（由 `finalize_repro.py` 生成并校验）；交付包不包含完整波形。

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。在精确匹配的 RTL commit 与 DefaultConfig/1-core trace-enabled EMU 上，构造程序真实复现了 `HFENCE.GVMA` 未忽略 rs2 保留位导致 VMID=1 的 G-stage 缓存项未失效、目标 load 读取陈旧值 `0x2222222222222222`（规范/NEMU 期望 `0x3333333333333333`）的运行时缺陷；规范判定为 violation，波形一致性判定为 `consistent`。后续如更新 deliver 应按 skill 重新复制不含 `run/wave_full/**` 的交付树并执行收尾校验。

产物目录 `workplace/kmhv2/issue-5779` / `deliver/kmhv2/issue-5779` · [result.json](../run/result.json)
