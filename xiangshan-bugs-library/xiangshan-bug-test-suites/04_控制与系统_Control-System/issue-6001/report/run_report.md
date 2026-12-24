# #6001 带程序复现 · reproduced

原始自检判定：`reproduced`（`selfcheck_mismatch`）

RTL 提交 `abd0f867a86b66a92d4fc5d3c6d62944725c747f`（推断；issue 未给出显式 SHA） · EMU matched · `artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f`
参考模型：selfcheck（附件 PoC 内置 `stopi` 自检；issue 未指定 Spike/NEMU 或 difftest）

候选程序 1 个 · 实际运行 1 次
- `aia-sei-riscv64-xs` 反汇编：`case/programs/disasm/aia-sei-riscv64-xs.disasm`

## 触发条件合取式

(DefaultConfig)
∧ (commit=abd0f867a86b66a92d4fc5d3c6d62944725c747f)
∧ (cores=1)
∧ (未配置外部 APLIC/IMSIC 提供 SEI 优先级（stopei=0）)
∧ (mstateen0.AIA=1)
∧ (mideleg.SEIP=1)
∧ (mideleg.SSIP=1)
∧ (sie.SEIE=1)
∧ (sie.SSIE=1)
∧ (siselect=0x30)
∧ (sireg=0x500（SSI 优先级编号=5）)
∧ (mvip.SEIP=1（M-mode 注入 SEI）)
∧ (sip.SSIP=1)
∧ (sip.SEIP=1)
∧ (mstatus.MPP=S)
∧ (mstatus.MIE=0)
∧ (mstatus.SIE=0)
∧ (在 S-mode 执行 csrr a0,stopi（0xdb002573，PC=0x80000180）)

完整规则：
(DefaultConfig) ∧ (commit=abd0f867a86b66a92d4fc5d3c6d62944725c747f) ∧ (cores=1) ∧ (未配置外部 APLIC/IMSIC 提供 SEI 优先级（stopei=0）) ∧ (mstateen0.AIA=1) ∧ (mideleg.SEIP=1) ∧ (mideleg.SSIP=1) ∧ (sie.SEIE=1) ∧ (sie.SSIE=1) ∧ (siselect=0x30) ∧ (sireg=0x500（SSI 优先级编号=5）) ∧ (mvip.SEIP=1（M-mode 注入 SEI）) ∧ (sip.SSIP=1) ∧ (sip.SEIP=1) ∧ (mstatus.MPP=S) ∧ (mstatus.MIE=0) ∧ (mstatus.SIE=0) ∧ (在 S-mode 执行 csrr a0,stopi（0xdb002573，PC=0x80000180）) ⇒ 注入 SEI 的优先级编号为 256，与优先级编号 5 的 SSI 竞争时 SSI 胜出，stopi=0x10005（IID=1，IPRIO=5），自检程序输出 === PASS ===

## 运行结果

- `aia-sei-riscv64-xs`（built，aia-sei.zip:aia-sei/{Makefile,src/entry.S,src/main.c}）× selfcheck → `selfcheck_mismatch`（退出码 0）
  - `observed sip=0x202 sie=0x202`
  - `observed stopi=0x90000 iid=9 iprio=0`（期望 `iid=1 iprio=5`）
  - 程序输出 `=== BUG CONFIRMED? ===`
  - `Core-0 instrCnt = 5686, cycleCnt = 27418`

## RTL 分析与最小复现

- 触发版本：issue 未给出显式 SHA；正文称使用 `master (kunminghu-v2)` 最新提交复现，`metadata.created_at=2026-05-21T14:55:37Z`，本地 `kunminghu-v2` 在该时间前的最新提交为 `abd0f867a86b66a92d4fc5d3c6d62944725c747f`（2026-05-20 17:26:46 +0800）。EMU 内嵌 marker 为 `Core  0's Commit SHA is: abd0f867a8, dirty: 0`，构建日志为 `CONFIG=DefaultConfig`。
- 缺陷代码：`src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala` 在 `abd0f867a8` 的 L97-L101 中，SEI 分支的 `iprio.greaterThan255` 仅取 `stopei.IPRIO[10:8]`，未识别 M-level `mvip.SEIP` 注入且无外部 EIC 的情形。
- 优先级比较：同文件 L173-L179 的 `minSelect` 在双方 `!isZero && !greaterThan255` 时比较 `prioNum` 最小值；注入 SEI 得到 `prioNum=0`，因此错误胜过优先级为 5 的 SSI。
- 修复对照：`kunminghu-v2` 上的 PR #6010 提交 `4bece77adfda491d393e697ce8d5734492b0a359` 新增 `injectSEI` / `SEIfromEIC`，并将 `greaterThan255` 改为 `(injectSEI && !SEIfromEIC) || stopeiGreaterThan255`（`kunminghu-v3` 对应提交为 `7dd6d6934273b889a9a477cd7b369edaad3e49eb`）。
- 程序构建：`aia-sei.zip` 仅含源码；使用隔离的 `nexus-am` 副本和 `riscv64-unknown-linux-gnu-` 工具链执行 `make -C case/programs/src/aia-sei ARCH=riscv64-xs`，生成 ELF（入口 `0x80000000`）、BIN 和反汇编。
- 自检逻辑：`s_mode_check` 在 `0x80000180` 执行 `csrr a0,stopi`（`0xdb002573`），`iid==1 && iprio==5` 时输出 `=== PASS ===`，否则输出 `=== BUG CONFIRMED? ===`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.98）
- Issue 期望：M-mode 注入且无外部中断控制器提供的 SEI 应被赋优先级 256（`isZero=0, greaterThan255=1, prioNum=0`）；与优先级 5 的 SSI 竞争时 SSI 应胜出，`stopi` 为 `iid=1, iprio=5`，PoC 输出 `=== PASS ===`。
- 实际观察：`aia-sei-riscv64-xs` 在匹配 EMU 上输出 `observed sip=0x202 sie=0x202`、`observed stopi=0x90000 iid=9 iprio=0` 与 `=== BUG CONFIRMED? ===`；注入 SEI（IID=9）以 IPRIO=0 抢占了 SSI（IID=1, priority=5）。
- 理由：实际输出与 issue 描述的“SEI 被编码为 priority 0 而非 256，从而错误抢占其他中断”完全对应；`InterruptFilter.scala` L97-L101 与 L173-L179 给出直接因果链，PR #6010 的修复提交 `4bece77adfda491d393e697ce8d5734492b0a359` 正好为注入且非 EIC 来源的 SEI 设置 `greaterThan255=1`。
- 替代解释：无外部参考模型或配置差异可解释该结果（本次为 `--no-diff` 直接运行 DUT 自检）。唯一保留项是触发 commit 由分支与创建时间推断，但 EMU marker 及 RTL 缺陷代码均与之吻合。
  - 证据：L4: `Core  0's Commit SHA is: abd0f867a8, dirty: 0`
  - 证据：L7: `[*] observed sip=0x202 sie=0x202`
  - 证据：L8: `[*] observed stopi=0x90000 iid=9 iprio=0`
  - 证据：L9: `[*] spec expects iid=1 iprio=5 when SSI(prio=5) competes with software-only SEI(prio=256)`
  - 证据：L10: `=== BUG CONFIRMED? ===`
  - 证据：`80000180: db002573 csrr a0,stopi`
  - 证据：`InterruptFilter.scala` @ `abd0f867a8` L97-L101 与 L173-L179

## 程序重建验证

- 可回编译源：`case/programs/src/aia-sei-riscv64-xs.s`；链接脚本 `case/programs/src/link.ld`；构建脚本 `case/programs/src/build.sh`；原始源码目录 `case/programs/src/aia-sei/`。
- 构建命令：使用 `<external-toolchain>/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc`（`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh_zkr_zksed_zksh_zkt -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none -T link.ld aia-sei-riscv64-xs.s -o aia-sei-riscv64-xs.elf`）编译链接，并用 `riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents -O binary` 导出 `.bin`。
- 重建一致性：导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `a8cf1d5a43fbdf888174b46a17aad426ec0f1ce45a435fe2f097716eb81c0062`）；重建 ELF 因调试信息与 RISC-V 属性元数据不同，SHA256 为 `925161a313750db4a59ae1f430050eda89da8a1e0d66c939df71794a3a60e97c`，原 ELF 为 `07ae978abc46e53ba1f9430546361c10427e1206da8279d5cabc0fd658bf6edd`（差异仅为元数据，已记录为警告）。

## 结论

`reproduced`：在匹配候选提交 `abd0f867...` 的 EMU 上，附件自检程序输出 `stopi=0x90000 iid=9 iprio=0` 与 `=== BUG CONFIRMED? ===`，与 issue 描述的 SEI 优先级缺陷一致。触发提交号由 `kunminghu-v2` 分支及 issue 创建时间推断（正文未显式给出 SHA），已由 EMU 内嵌 commit marker 和 RTL 源码交叉确认；未使用外部 Spike/NEMU 参考库。

## 规范与波形分析

- 规范分析：`violation`（置信度 `high`）。AIA 1.0 §5.4.1 要求无 APLIC/IMSIC 来源、经 `mvip.SEIP` 注入的 SEI 使用优先级编号 256；RTL 编码为 `prioNum=0`，错误压过优先级 5 的 SSI，导致 `stopi` 返回 `IID=9/IPRIO=0`，违反 AIA §5.4.1、Table 12 与 §5.4.2。详见 `report/spec_analysis_report.md`。
- 波形分析：`consistent`（置信度 `high`）。`wavekit` 分析显示 `cycle=8623` 时注入 SEI 候选 `greaterThan255=0/isZero=0/prioNum=0`，`cycle=8624` 时 `hsipriosReg_3_idx` 由 `0x1c`(SSI) 变为 `0x1b`(SEI)、`stopi_IID` 由 `1` 变 `9`、`stopi_IPRIO` 由 `5` 变 `0`；目标指令 `0x80000180 csrr a0,stopi` 在 `8716..8738` 提交，完整波形 UART 输出与 `emu.log` 一致。详见 `report/wave_analysis_report.md`。
- 完整波形 `run/wave_full/aia-sei-riscv64-xs-selfcheck-2.vcd` 已在分析与报告完成后清理，仅保留完整捕获元数据；关键窗口保留在 `run/wave/`。

产物目录 `.` · [result.json](../run/result.json)
