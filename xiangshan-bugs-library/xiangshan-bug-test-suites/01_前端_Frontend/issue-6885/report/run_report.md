# #6885 带程序复现 · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `1fd6f257469ba99a00004595c92a3e5d482e9619` · EMU `matched`（`KunminghuV2Config`，1 core）· `artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2`
参考模型：nemu `112f2fd1e68d`（按 `riscv64-xs-ref_defconfig` 构建，`ready-nemu.so` SHA256 `599c7d16d58bb63b421635ea24db9ea20bfbe725368a39a541eaba3481083283`）
配置说明：issue Environment 要求 `KunminghuV2Config`（one core）。固定 build 中同 commit 的 EMU 为 `DefaultConfig`，不能作为本次复现证据。本次已在隔离 worktree `/dev/shm/xs-repro-6885-1fd6/XiangShan` 从精确 commit `1fd6f257469ba99a00004595c92a3e5d482e9619` 重建 `KunminghuV2Config`/1 core EMU（`config_match=true`，`difftest_profile.json` 记录 `cpu=XIANGSHAN_KMHV2`、`numCores=1`，内嵌 marker 为 `1fd6f25746, dirty: 0`），并用该精确配置 EMU 重跑两条程序。
运行参数：`--diff=ready-nemu.so --flash=boot.bin --ram-size=256MB --max-cycles=50000 --max-instr=20000 --no-squash --seed=1`
Flash 说明：必须显式传入 `--flash=boot.bin`。Native Difftest 在未指定 flash 时对 KMHV2 使用 6 条指令内置 boot flash（`difftest@589f7a09` `src/test/csrc/common/flash.cpp` L63-L75），而 NEMU `112f2fd1` 未指定 flash 时使用 3 条指令内置 boot flash（`src/device/Kconfig` L215-L217），不传会立即出现非目标差异。本次按 DUT 内置序列构造并保留 `case/programs/src/boot.s` 与 `case/programs/bin/boot.bin`。

候选程序 3 个 · 实际运行 2 次
- `IGPFOFF01.elf` 反汇编：`case/programs/disasm/IGPFOFF01.disasm`
- `IGPFOFF06.elf` 反汇编：`case/programs/disasm/IGPFOFF06.disasm`
- `boot.bin` 反汇编：`case/programs/disasm/boot.disasm`

## 触发条件合取式

(KunminghuV2Config)
∧ (numCores=1)
∧ (blockOffBits=6)
∧ (instOffsetBits=1)
∧ (发起跨页取指)
∧ (目标 PC=0x80200000)
∧ (VS-stage 地址转换隐式读取 PTE)
∧ (PTE 的 GPA=0x8003f000)
∧ (该隐式读取在 G-stage 发生 guest-page fault)
∧ (故障取指端口索引=1)
∧ (isForVSnonLeafPTE=1)
∧ (GPAMem 异常读请求的 ftqOffset=2)

完整规则：
(KunminghuV2Config) ∧ (numCores=1) ∧ (blockOffBits=6) ∧ (instOffsetBits=1) ∧ (发起跨页取指) ∧ (目标 PC=0x80200000) ∧ (VS-stage 地址转换隐式读取 PTE) ∧ (PTE 的 GPA=0x8003f000) ∧ (该隐式读取在 G-stage 发生 guest-page fault) ∧ (故障取指端口索引=1) ∧ (isForVSnonLeafPTE=1) ∧ (GPAMem 异常读请求的 ftqOffset=2) ⇒ instruction guest-page fault 的 cause=20，xepc=0x80200000，xtval∈{0, 0x80200000}。按陷入目标取 M 态的 mtval2 或 HS 态的 htval，其值须属于 {0, 0x2000fc00}，其中 0x2000fc00 = 0x8003f000 >> 2。该值非零时，对应的 mtinst 或 htinst 必须为 0x3000。

## 运行结果

- `IGPFOFF01.elf`（elf，comments.md:incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip:IGPFOFF01.elf）× nemu → `diff_mismatch`（退出码 1，19.178 s，instrCnt=435，cycleCnt=6369）
  - `mtval2 different at pc=0x008020000e`：right=`0x000000002000fc00`，wrong=`0x000000002000fbf1`
  - `[31] exception pc 0000000080200000 inst 00000000 cause 0000000000000014 <--`
  - 参考侧：`mcause: 0x14`，`mepc: 0x80200000`，`mtval: 0x80200000`，`mtval2: 0x2000fc00`，`mtinst: 0x3000`
  - `Core 0: ABORT at pc = 0x8020000e`（difftest 打印的 cursor PC；真实异常 EPC 为 `0x80200000`）
  - `Core-0 instrCnt = 435, cycleCnt = 6,369, IPC = 0.068300`
- `IGPFOFF06.elf`（elf，comments.md:incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip:IGPFOFF06.elf）× nemu → `diff_mismatch`（退出码 1，13.069 s，instrCnt=444，cycleCnt=6403）
  - `htval different at pc=0x008020000e`：right=`0x000000002000fc00`，wrong=`0x000000002000fbf1`
  - `[31] exception pc 0000000080200000 inst 00000000 cause 0000000000000014 <--`
  - 参考侧：`scause: 0x14`，`sepc: 0x80200000`，`stval: 0x80200000`，`htval: 0x2000fc00`，`htinst: 0x3000`
  - `Core 0: ABORT at pc = 0x8020000e`
  - `Core-0 instrCnt = 444, cycleCnt = 6,403, IPC = 0.069342`

两次运行均加载 issue 评论附件中的原始 ELF，并使用 issue 指定的 NEMU commit `112f2fd1`；M-route 和 HS-route 的首个 CSR 差异分别为 `mtval2` 和 `htval`，与 issue 正文给出的两行 mismatch 完全一致。

## 配置与构建验证

- Issue 要求：XiangShan `1fd6f257469ba99a00004595c92a3e5d482e9619`、`KunminghuV2Config`、1 core。
- 固定 `build/` 中同 commit 的 `emu-1fd6f257469ba99a00004595c92a3e5d482e9619` 为 `DefaultConfig`（`mismatch`），未作为复现证据。
- 为满足严格配置一致性，在隔离 worktree 从精确 commit 以 trace-enabled 方式重建：
  `make config=KunminghuV2Config threads=16 trace=1 difftest=1 chisel=1 jobs=8 ldflags=-static`，构建退出码 0。
- 构建日志证据：`artifacts/emulator/build.log` L2 `config=KunminghuV2Config threads=16 trace=1 difftest=1 chisel=1`、L680 `make config=KunminghuV2Config threads=16 trace=1 difftest=1 chisel=1 jobs=8 ldflags=-static`、L684 `--config KunminghuV2Config`、L685 `--num-cores 1 --with-chiseldb ... --enable-difftest --full-stacktrace`、L1072 `enableCHI: true`、L3152 `make complete`、L3153 `unshare/make rc=0 timeout=False`。
- 构建产物：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`），内嵌 marker `1fd6f25746, dirty: 0`；`difftest_profile.json` 记录 `cpu=XIANGSHAN_KMHV2`、`numCores=1`。两条程序运行均使用该 EMU，`config_match=true`。

## RTL 分析

- `IPrefetch.scala@1fd6f257` L246-L253：`s1_req_gpaddr` 对发生 guest-page fault 的取指端口统一执行 `s1_req_gpaddr_tmp(i) - (i << blockOffBits).U`，没有排除 `isForVSnonLeafPTE`。
- `GPAMem.scala@1fd6f257` L29-L35：`val gpa = gpabase + Cat(ftqOffset, 0.U(instOffsetBits.W))`，同样没有排除 `isForVSnonLeafPTE`。
- `Parameters.scala@1fd6f257` L866-L867：`instBytes = if (HasCExtension) 2 else 4`，`instOffsetBits = log2Ceil(instBytes)`；在支持 C 扩展时 `instOffsetBits = 1`。
- 对本 case 的故障 PTE GPA `0x8003f000`，issue 记录的 GPAMem 项为 base `0x8003efc0`、`isForVSnonLeafPTE=1`、`ftqOffset=2`，因此：
  - `0x8003f000 - 64 = 0x8003efc0`（fetch-port 调整）
  - `0x8003efc0 + (2 << 1) = 0x8003efc4`（instruction offset 调整）
  - `0x8003efc4 >> 2 = 0x2000fbf1`（DUT 报告的 `mtval2/htval`）
- 正确的 PTE 地址右移 2 位为 `0x8003f000 >> 2 = 0x2000fc00`，规范也允许写 0。DUT 的报告值因此低了 60 字节（`0x3c`），并落到了前一个仍可访问的 G-stage 页。
- 维护者在评论中确认 v2 修复已合并；v3 因新的 BP、prefetch 条件和 `FtqOffset` 定义使总偏移为 0，原始程序在 v3 上不复现，这与本 case 针对 `kunminghu-v2` 的根因不矛盾。

## 规范依据

- RISC-V Privileged Manual（本地知识库资产 `<knowledge-base>/workflow/knowledge_base/datasheet/knowledge-base/text/riscv-privileged_en.txt`）L9345-L9353（H extension 15.2.8 `htval`）：guest-page fault 时 `htval` 为 0 或故障 GPA 右移 2 位；若故障来自 VS-stage 地址转换的隐式内存访问，写入的 GPA 必须是该隐式访问的地址。
- 同手册 L10100-L10106（`mtval2`）：M-mode 下的 guest-page fault 同样要求 `mtval2` 为 0 或故障 GPA 右移 2 位，隐式 VS-stage 访问报告隐式访问地址。
- 同手册 L10793-L10813（Table 56）：当故障来自隐式 VS-stage 访问且 `mtval2/htval` 非零时，`mtinst/htinst` 必须写特殊伪指令；RV64 implicit read 为 `0x3000`，与本次参考侧观测一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：程序在匹配 commit 与 `KunminghuV2Config` 的 RTL EMU 上实际执行，触发目标隐式 VS-stage PTE 读取 guest-page fault，但 DUT 的 `mtval2/htval` 与规范及 NEMU 参考不一致，且与 RTL 偏移算术精确吻合；issue 标记 `type: bug/confirmed`，维护者确认 v2 修复已合并。）
- Issue 期望：故障 PTE GPA 为 `0x8003f000`，`mtval2/htval` 允许为 0 或 `0x2000fc00`，`mtinst/htinst` 为 `0x3000`；异常 `cause=20`、`xepc=0x80200000`、`xtval=0/0x80200000`。
- 实际观察：M-route `IGPFOFF01.elf` 在 `pc=0x008020000e` 报告 `mtval2 different`（right=`0x2000fc00`，wrong=`0x2000fbf1`）；HS-route `IGPFOFF06.elf` 在相同 PC 报告 `htval different`（right=`0x2000fc00`，wrong=`0x2000fbf1`）。两条运行均以 `ABORT at pc = 0x8020000e` 结束，参考侧异常 EPC 均为 `0x80200000`、cause 为 `20`。
- 理由：目标异常由程序真实执行触发，`cause`、`EPC`、`tval`、`mtinst/htinst` 均与 issue 一致，只有 `mtval2/htval` 被指令偏移污染。`IPrefetch.scala` 的 fetch-port 减偏移与 `GPAMem.scala` 的 instruction offset 加偏移都作用于 `isForVSnonLeafPTE=1` 的隐式 PTE GPA，数值链 `0x8003f000 - 64 + 4 = 0x8003efc4 → >>2 = 0x2000fbf1` 与观测值精确一致。
- 替代解释：未发现。NEMU 使用 issue 指定的 `112f2fd1` 和 `riscv64-xs-ref_defconfig`；本次 EMU 在精确 commit `1fd6f257` 上按 issue 要求的 `KunminghuV2Config` 与单核配置重建，构建日志、内嵌 marker 和 `difftest_profile.json` 均验证通过（`config_match=true`）。v3 不复现是维护者说明的 `FtqOffset` 定义变化，不影响 v2 结论。
  - 证据：L5 `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`
  - 证据：L69 `[31] exception pc 0000000080200000 inst 00000000 cause 0000000000000014 <--`
  - 证据：IGPFOFF01 L95 `mcause: 0x0000000000000014      mepc: 0x0000000080200000     mtval: 0x0000000080200000`
  - 证据：IGPFOFF01 L99-L100 `mtval2: 0x000000002000fc00`、`mtinst: 0x0000000000003000`
  - 证据：IGPFOFF01 L193 `mtval2 different at pc = 0x008020000e, right = 0x000000002000fc00, wrong = 0x000000002000fbf1`
  - 证据：IGPFOFF06 L96 `scause: 0x0000000000000014      sepc: 0x0000000080200000     stval: 0x0000000080200000`
  - 证据：IGPFOFF06 L99-L100 `htval: 0x000000002000fc00`、`htinst: 0x0000000000003000`
  - 证据：IGPFOFF06 L193 `htval different at pc = 0x008020000e, right = 0x000000002000fc00, wrong = 0x000000002000fbf1`
  - 证据：`IPrefetch.scala@1fd6f257` L246-L253、`GPAMem.scala@1fd6f257` L29-L35、`Parameters.scala@1fd6f257` L866-L867
  - 证据：`riscv-privileged_en.txt` L9345-L9353、L10100-L10106、L10793-L10813

## 程序重建验证

- 原始附件 `incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip` 仅含预编译 `IGPFOFF01.elf`、`IGPFOFF06.elf`、原始日志和 `.fst`，无生成器 Python 源码；已保留原始 ZIP 到 `case/incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip`，原始日志到 `case/original_logs/`，并保留两个原始 ELF。
- 已保留：
  - `case/programs/elf/IGPFOFF01.elf`（SHA256 `7cb9b0aef8cd87b48720022b4660d926c7d3040365fe51f61c30cc99080f5712`）与 `case/programs/bin/IGPFOFF01.bin`（SHA256 `07dc72f7dc02d18156dff2cb413836d09cdd057c1ef5bceeca17f5557d09bec9`）
  - `case/programs/elf/IGPFOFF06.elf`（SHA256 `71d460086b0ed0fc9749ea9ca5aef627edf2dc9cc3d038a997e0ca1d21e3200a`）与 `case/programs/bin/IGPFOFF06.bin`（SHA256 `0908633df4fca30de55f2e0259534652911904b219876926b70f46932c400eb3`）
- 可回编译源：`case/programs/src/IGPFOFF01.s`、`case/programs/src/IGPFOFF06.s`、`case/programs/src/boot.s`，对应链接脚本 `link_IGPFOFF01.ld`、`link_IGPFOFF06.ld`、`link_boot.ld` 与 `build.sh`。
- 构建命令：`build.sh` 使用 `<external-toolchain>/riscv-toolchain/bin` 的 `riscv64-unknown-elf-as`、`ld`、`objcopy`；指令集为 `-march=rv64gv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh -mabi=lp64`，链接使用 `ld -m elf64lriscv -n --strip-all -T link_*.ld`，再以 `objcopy -O binary` 导出 BIN。未使用 `.incbin` 绕过重建。
- 重建一致性：`IGPFOFF01.bin`、`IGPFOFF06.bin` 均与原 BIN 逐字节一致（`cmp -s` 通过且 SHA256 相同）。重建 ELF 因段头/属性等链接元数据不同未与原 ELF 逐字节一致：IGPFOFF01 有 59 字节差异（重建 SHA256 `45ca77c02978ef679fb1c9498c0b0d4199cd5dbbb93ca4e565fe72805684af10`），IGPFOFF06 有 60 字节差异（重建 SHA256 `0167979b904351bd2807b29c0fb4a40c26d7bad3c12cb80e208bdfbe32db9732`）；该限制已明确记录为警告，不声称重建 ELF 逐字节一致。
- `boot.bin` 为 24 字节、6 条指令，与 Native Difftest 的 KMHV2 内置默认启动序列逐字节对应；由 `boot.s` 重建的 `boot.bin` 与原 `boot.bin` 逐字节一致（SHA256 `02dc30a731b855987e452409b608251133dd4cc40cc40c82f7c7c5e68fbcb6ac`）。`case/programs/elf/boot.elf` 亦由 `boot.s` + `link_boot.ld` 经 `build.sh` 确定性构建（SHA256 `30e34bdb2e8f9e34c752f999d62c7cbb45e6de12257a621cfa9b897980d51242`，隔离重建 ELF 与保留 ELF `cmp -s` 一致）；原 issue 无 boot ELF。

## 结论

`reproduced`：在精确匹配 commit `1fd6f25746` 与 `KunminghuV2Config`（1 core）的 RTL EMU、NEMU `112f2fd1` 下，issue 评论附件中的 `IGPFOFF01.elf` 和 `IGPFOFF06.elf` 均精确复现 #6885 的运行时 RTL 缺陷。跨页取指在 `PC=0x80200000` 产生 `cause=20` 的隐式 VS-stage PTE 读取 guest-page fault 时，DUT 的 `mtval2/htval` 被错误报告为 `0x2000fbf1`（GPA `0x8003efc4`），而规范/参考模型为 `0x2000fc00`（故障 PTE GPA `0x8003f000 >> 2`；规范也允许 0）。根因对应 `IPrefetch.scala` 的 fetch-port 偏移和 `GPAMem.scala` 的 instruction offset 未排除 `isForVSnonLeafPTE`。该 issue 是程序运行触发的真实 RTL bug，满足交付 `deliver/` 的门槛。

产物目录 `.` · [result.json](../run/result.json)
