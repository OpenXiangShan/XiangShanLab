# #6259 带程序复现 · reproduced

原始运行判定：`reproduced`（`selfcheck_bad_trap`）

RTL 提交 `7be121c71ff0534982ee0521e0b7fe8f2605a67c` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`
参考模型：NEMU `67da68a2590e3402d81729c7f9103fb1041fff80`（ready-to-run@`e79a6313ecb05b3beb85954baf555bcfe427eae9` 的 `riscv64-nemu-interpreter-so`），同时启用 PoC 自检

候选程序 1 个 · 实际运行 1 次
- `bug-6126-hlv-spvp-pmp-riscv64-xs.bin` 反汇编：`case/programs/disasm/bug-6126-hlv-spvp-pmp-riscv64-xs.disasm`
- 可回编译汇编：`case/programs/src/bug-6126-hlv-spvp-pmp-riscv64-xs.s`

配置说明：issue 未显式给出 `CONFIG`/`NUM_CORES`。`7be121c71f` 的 Makefile 默认 `CONFIG ?= DefaultConfig`、`NUM_CORES ?= 1`，且索引中该提交的 `DefaultConfig`/1-core EMU 由 build log 验证（`--config DefaultConfig`、`--num-cores 1`、`NUM_CORES=1`、`rc=0`）。索引另有 `MinimalConfig`/1-core 候选但未使用。`metadata.json` 标明 `has_comments=false`，issue 无评论文件，未抓取评论。

## 触发条件合取式

(RTL 提交 7be121c71ff0534982ee0521e0b7fe8f2605a67c)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (hstatus.SPVP=0)
∧ (vsatp=0)
∧ (hgatp=0)
∧ (pmpcfg0=0x1f18)
∧ (pmpaddr0=0x200401ff)
∧ (PMP entry0 为未锁定 NAPOT deny)
∧ (PMP entry0 覆盖 0x80100000 的 4 KiB 页)
∧ (pmpaddr1=0x3fffffffffff)
∧ (PMP entry1 为全地址空间 NAPOT RWX fallback)
∧ (执行 HLV.WU a0,(a1))
∧ (指令地址=0x8000029a)
∧ (X(a1)=0x80100000)
∧ (HLV.WU 的显式访存有效权限为 VU)

完整规则：
(RTL 提交 7be121c71ff0534982ee0521e0b7fe8f2605a67c) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (hstatus.SPVP=0) ∧ (vsatp=0) ∧ (hgatp=0) ∧ (pmpcfg0=0x1f18) ∧ (pmpaddr0=0x200401ff) ∧ (PMP entry0 为未锁定 NAPOT deny) ∧ (PMP entry0 覆盖 0x80100000 的 4 KiB 页) ∧ (pmpaddr1=0x3fffffffffff) ∧ (PMP entry1 为全地址空间 NAPOT RWX fallback) ∧ (执行 HLV.WU a0,(a1)) ∧ (指令地址=0x8000029a) ∧ (X(a1)=0x80100000) ∧ (HLV.WU 的显式访存有效权限为 VU) ⇒ HLV.WU 应触发 load access fault（mcause=5，mtval=0x80100000），a0 不更新，不得返回受保护数据 0x5ec3e7

## 运行结果

issue 原始命令为 `artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c -i case/programs/bin/bug-6126-hlv-spvp-pmp-riscv64-xs.bin --diff artifacts/references/ready-nemu.so`。本次由 `run_emu.py` 在相同 program/reference 基础上追加默认 `-C 200000` 与完整波形捕获参数 `--dump-wave-full --wave-path=run/wave_full/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu.vcd`，未添加额外的 `-I`/`--ram-size` 限制，并设置 3600 s 墙钟超时：

```bash
artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c \
  -i case/programs/bin/bug-6126-hlv-spvp-pmp-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 200000 \
  --dump-wave-full \
  --wave-path=run/wave_full/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu.vcd
```

- `bug-6126-hlv-spvp-pmp-riscv64-xs.bin`（raw，`source/hlv-spvp-variant.zip:bug-6126-hlv-spvp-pmp-riscv64-xs.bin`）× NEMU → `bad_trap`（退出码 1，未触发 difftest mismatch，`diffs=[]`，本次运行耗时 `1039.394 s`，EMU 日志记录 `Host time spent: 1038505ms`）
- 关键日志：
  - `L5: Core  0's Commit SHA is: 7be121c71f, dirty: 0`
  - `L6: Using simulated 8386560MB RAM`
  - `L9: The first instruction of core 0 has commited. Difftest enabled.`
  - `L10: === issue #6126: HLV.WU must use hstatus.SPVP effective privilege for PMP check ===`
  - `L11: [setup] direct load at 0x80100000 = 0x5ec3e7 (expect 0x5ec3e7)`
  - `L12: [setup] hstatus = 0x200000000 (SPVP cleared), vsatp = 0x0, hgatp = 0x0`
  - `L13: [setup] pmpaddr0 = 0x200401ff, pmpaddr1 = 0x3fffffffffff, pmpcfg0 = 0x1f18`
  - `L15: [control b: M-mode lw] val = 0x5ec3e7, trap_count = 0 -> OK (M bypass, expected)`
  - `L16: [test: hlv.wu SPVP=VU] val = 0x5ec3e7, trap_count = 0, mcause = 0, mtval = 0x0`
  - `L17: [setup] pmpcfg0 = 0x1f98 (entry0 locked deny)`
  - `L18: [control a: hlv.wu, entry0 locked] val = 0x2e, trap_count = 1, mcause = 5 -> OK (locked entry applies to M-mode too)`
  - `L19: BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`
  - `L29841: Core 0: HIT BAD TRAP at pc = 0x800003c2`（原始日志中该行前拼接了不完整的 `[PERF ]` 前缀，已去除 ANSI 控制码）
  - `L29842: Core-0 instrCnt = 22664, cycleCnt = 82384, IPC = 0.275102`
  - `L29844: Host time spent: 1038505ms`

## RTL 分析与复现依据

触发条件：M-mode 下 `hstatus.SPVP=0`（HLV.WU 的有效访问权限为 VU）、`vsatp=0`、`hgatp=0`（Bare）；PMP entry0 为未锁定 NAPOT deny（`pmpaddr0=0x200401ff`、`pmpcfg0=0x1f18`，覆盖 `0x80100000` 的 4 KiB 页），entry1 为全地址空间 NAPOT RWX fallback。目标指令为 `0x8000029a` 的 `HLV.WU a0,(a1)`（原始编码 `0x6815c573`，匹配 `HLV_WU = 011010000001?????100?????1110011`）。按 H 扩展语义，HLV.WU 的显式内存访问使用 `hstatus.SPVP` 决定的 VS/VU 有效权限，因此应命中未锁定的 PMP entry0 并触发 load access fault（`mcause=5`，`mtval=0x80100000`）。

在 `7be121c71f` 的 RTL 中可确认因果链：

- `LoadUnit.scala` L748-L760 生成 `s0_tlb_hlv`，L392 将其写入 `io.tlb.req.bits.hyperinst`。
- `TLB.scala` L84-L90 对 hypervisor 指令计算 `mode(i) = Mux(isHyperInst(i), csr.priv.spvp, mode_tmp)`，正确使用 SPVP 作为有效权限。
- `TLB.scala` L394-L399 的 `pmp_check` 只向外部输出 `addr/size/cmd`，没有把 TLB 已计算出的有效 `mode(i)` 传给最终 PMP checker。
- `MemBlock.scala` L790-L800 为所有 DTLB 请求实例化 `PMPChecker`，并统一传入 `tlbcsr.priv.dmode`。在 M-mode 中 `dmode=3`。
- `PMP.scala` L425-L442 中 `passThrough = (mode > 1.U)`，且 `ignore = passThrough && !pmp.cfg.l`。因此 M-mode 下未锁定的 deny entry0 被忽略，由 entry1 的 allow-all 放行，HLV.WU 不会 trap 并返回受保护数据 `0x5ec3e7`；当 entry0 被锁定后 `ignore` 为假，控制 HLV.WU 才如预期产生 `mcause=5`。
- 后续修复提交 `04c0d157ef640ae8a1dad564953c846d7551e7d5`（`fix(MMU): use SPVP mode for HLV, HLVX, and HSV PMP checks (#6250)`）在 `TlbIO` 增加 `pmpMode`，由 TLB 按 `mode(i)` 输出，并在 `MemBlock` 将其传入 `PMPChecker`，直接证实该根因为本 issue 的真实修复点。

参考模型说明：issue 明确说明 ready-to-run NEMU 的最终 PMP 权限检查仅从 `cpu.mode`/`mstatus.MPRV`/`mstatus.MPP` 推导 `mode`，同样未使用 `hstatus.SPVP`。因此本次 NEMU difftest 未报 mismatch 是预期行为；复现依据是 PoC 自身对 `trap_count/mcause/mtval` 的架构自检，以及随后主动 `_halt(1)` 产生的 bad trap。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 规范依据：Volume II §15.3.1 规定 `hstatus.SPVP=0` 时 HLV 系列显式访存使用 VU 有效权限；§15.2/§15.4 规定 SPVP 控制 HLV/HLVX/HSV 有效权限且不受 MPRV 影响；§3.7 规定有效权限为 S/U 的访问必须经过 PMP 检查，违规必须精确 trap。
- 行为对比：预期按 VU 命中未锁定 PMP entry0 deny 并产生 `mcause=5, mtval=0x80100000` 的 load access fault；实际 `HLV.WU` 返回 `0x5ec3e7` 且 `trap_count=0`，仅在锁定 entry0 后才 trap。该行为直接违反上述规范，且由上游修复提交 `04c0d157ef` 佐证。

## 波形分析

- 完整波形：`run/wave_full/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu.vcd`，大小 `16,956,178,111` bytes，SHA256 `5d8389a0f67af0deee188c346ca1ca6b6ebb3b711dd2966792bf34317689952f`，`complete=true`；分析完成后已 purge，仅保留元数据，不进入 deliver。
- 目标 PC：`0x8000029a`（`HLV.WU`，反汇编编码 `0x6815c573`），在波形 `rob_commit` 中观察到 2 次（`cycle=52667`、`53228`）。
- 控制组证据：`cycle=65612` 观察到 `mcause=0x5, mepc=0x80000320, mtval=0x80100000`，对应日志中锁定 PMP entry0 后的控制 `HLV.WU` trap；波形 UART 输出包含运行日志 L19 的 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`。
- 一致性判定：`consistent`（置信度 `high`）。自动分析 C1–C4 通过、C5/C6 为 unknown；人工复核确认 C7（波形 UART 与运行日志自检结果行一致）通过，因此将 C7 提升为 `pass`。关键窗口波形保留在 `run/wave/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu_window.vcd`，详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 程序重建验证

- 保留的原始程序只有 `case/programs/bin/bug-6126-hlv-spvp-pmp-riscv64-xs.bin`（7116 bytes，SHA256 `431a91bdfe724cfb5ed3b8f5638cab056d970f8afb1a47e3c7cd8c729cdb8f9d`）；附件未提供 ELF 或原始源码。
- 已从实际二进制与反汇编恢复 `case/programs/src/bug-6126-hlv-spvp-pmp-riscv64-xs.s`、`link.ld`、`build.sh`。`.text`（`0x80000000..0x8000157c`）使用逐指令 `.half`/`.word` 与反汇编注释，保留压缩指令及 objdump 未识别的 HLV.WU 编码；`.rodata`（`0x80001580..0x80001baf`）按实际字节重建；零初始化尾部（`0x80001bb0..0x80001bcc`）重建为 `.bss` 并在导出 BIN 时包含。
- 隔离临时目录构建命令：`case/programs/src/build.sh /tmp/issue-6259-build.XXXXXX`，内部使用 xPack GNU RISC-V GCC 15.2.0（`riscv-none-elf-gcc`，`-march=rv64imafdc_zicsr_zifencei -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none -T link.ld ...`，再用 `riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents -O binary` 导出）。
- 重建结果：`cmp -s` 通过，重建 BIN 与原始 BIN 逐字节一致，SHA256 均为 `431a91bdfe724cfb5ed3b8f5638cab056d970f8afb1a47e3c7cd8c729cdb8f9d`。原附件无原始 ELF；现有 `case/programs/elf/bug-6126-hlv-spvp-pmp-riscv64-xs.elf` 由重建 `.s` 与 `build.sh` 确定性生成（SHA256 `7f25c21121bafc75294dcc010bf096445e44bec38cb2da02a605dbba63b0446d`，隔离重建 ELF 与保留 ELF `cmp -s` 一致），不声称与原缺失 ELF 一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：程序在匹配提交的 RTL EMU 上执行，直接观测到 HLV.WU 在本应触发 load access fault 的未锁定 PMP deny 页上未 trap 且返回受保护数据；RTL 代码链路和后续修复提交 `04c0d157ef` 均证实该行为违反 H 扩展 SPVP 有效权限语义，属于运行时 PMP 检查缺陷）
- Issue 期望：`HLV.WU` 在 `hstatus.SPVP=0`（VU）时对 PMP entry0 未锁定 deny 页 `0x80100000` 触发 load access fault（`mcause=5`、`mtval=0x80100000`），不得返回数据。
- 实际观察：`HLV.WU SPVP=VU` 返回 `val=0x5ec3e7, trap_count=0, mcause=0, mtval=0x0`；锁定 entry0 后控制 HLV.WU 才以 `mcause=5` 触发 trap；程序打印 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check` 并在 `pc=0x800003c2` 的 AM `_halt(1)` 指令处 `HIT BAD TRAP`。
- 理由：PoC 同时对 M-mode 直接 load 和锁定 PMP 控制组做了校验，结果均符合预期；只有 SPVP=VU 的 HLV.WU 路径错误放行，精确指向最终 PMP 检查使用了 M-mode `dmode` 而非 TLB 计算的 SPVP 有效权限。观察到的失败签名与 issue 的 Observed behavior 逐项一致。
- 替代解释：无证据支持“NEMU difftest 未报 mismatch 即非 RTL bug”的解释；issue 已说明 NEMU 共享同一缺陷，且 PoC 自检独立于 difftest 给出了架构状态违例。本次使用匹配提交、匹配 `DefaultConfig`/1-core 的已验证 EMU，排除了配置或构建不一致。
  - 证据：`L16: [test: hlv.wu SPVP=VU] val = 0x5ec3e7, trap_count = 0, mcause = 0, mtval = 0x0`
  - 证据：`L19: BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`
  - 证据：`L29841: Core 0: HIT BAD TRAP at pc = 0x800003c2`
  - 证据：`TLB.scala@7be121c71f` L84-L90、L394-L399；`MemBlock.scala@7be121c71f` L790-L800；`PMP.scala@7be121c71f` L425-L442
  - 证据：修复提交 `04c0d157ef640ae8a1dad564953c846d7551e7d5`（PR #6250）

## 结论

`reproduced`：使用匹配 RTL 提交 `7be121c71ff0534982ee0521e0b7fe8f2605a67c`、`DefaultConfig`/1-core 的 EMU 和 ready-to-run NEMU 运行原始自检 PoC（本次运行耗时 `1039.394 s`），复现了 issue 的全部关键失败签名（HLV.WU 在 SPVP=VU 下绕过未锁定 PMP deny entry，`trap_count=0/mcause=0/mtval=0` 返回 `0x5ec3e7`，随后打印 `BUG REPRODUCED` 并以 `HIT BAD TRAP at pc = 0x800003c2` 结束）。NEMU 因共享同一缺陷而保持 difftest 静默，符合 issue 说明；RTL 源码链路、规范分析（`violation`）与波形分析（`consistent`）均一致，后续修复提交 `04c0d157ef` 证实这是程序运行时触发的真实 RTL bug。

产物目录 `.` · [result.json](../run/result.json)
