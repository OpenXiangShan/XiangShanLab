# #5995 带程序复现 · reproduced

核心bug:HLVX 请求在最终 PMA/PMP 检查前丢失 hlvx 旁带、仅保留 TlbCmd.read，使 pma_check/pmp_check 对 R=1、X=0 的物理区域只校验读权限而不校验执行权限，导致 HLVX.WU 非法读出目标页数据且未产生 load access fault。

原始 difftest 判定：`reproduced`（`selfcheck_assertion`；difftest 已启用但未报 mismatch，退出码 1，`HIT BAD TRAP at pc = 0x800002ca`）

RTL 提交 `4d1d56db9374d8163c1475e0ebf41265ec85d240` · EMU matched（`XSNoCTopConfig`，`NUM_CORES=1`） · `artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`
参考模型：NEMU e79a6313ecb0（difftest 开启；复现程序同时为自检程序）

候选程序 1 个 · 实际运行 1 次
- `hlvx-pma-xperm-riscv64-xs.elf` 反汇编：`case/programs/disasm/hlvx-pma-xperm-riscv64-xs.disasm`

## 触发条件合取式

(XSNoCTopConfig --enable-difftest NUM_CORES=1)
∧ (RTL 提交 4d1d56db9374d8163c1475e0ebf41265ec85d240)
∧ (pmaaddr0 将目标页 0x80002000 配置为 4KB NAPOT 区域)
∧ (pmacfg0 将该区域权限配置为 R=1、W=1、X=0、C=1)
∧ (hstatus bit 8 清零)
∧ (执行 0x800001fe 处的 hlvx.wu a0,(a1))
∧ (a1=0x80002000)
∧ (目标页首 4 字节为 5a a5 3c c3)
∧ (页表权限检查允许该 HLVX 访问)
∧ (最终 pma_check/pmp_check 未收到 hlvx 旁带仅收到 cmd)

完整规则：
(XSNoCTopConfig --enable-difftest NUM_CORES=1) ∧ (RTL 提交 4d1d56db9374d8163c1475e0ebf41265ec85d240) ∧ (pmaaddr0 将目标页 0x80002000 配置为 4KB NAPOT 区域) ∧ (pmacfg0 将该区域权限配置为 R=1、W=1、X=0、C=1) ∧ (hstatus bit 8 清零) ∧ (执行 0x800001fe 处的 hlvx.wu a0,(a1)) ∧ (a1=0x80002000) ∧ (目标页首 4 字节为 5a a5 3c c3) ∧ (页表权限检查允许该 HLVX 访问) ∧ (最终 pma_check/pmp_check 未收到 hlvx 旁带仅收到 cmd) ⇒ 产生 load access fault，mcause=5，mtval=0x80002000，mtval2=0x0，htval=0x0，且 a0 不返回目标页数据

## 可直接运行产物

- 附件 `source/hlvx-pma-xperm-upload-review.zip` 内包含可直接运行的预编译 `.bin` 与 `.elf`，无需重新编译：
  - `case/programs/bin/hlvx-pma-xperm-riscv64-xs.bin`（12344 B，SHA256 `f0ce97dfc0278301f760669bf6daf5ec2442368c44331ee50a54566968e06ca8`）
  - `case/programs/elf/hlvx-pma-xperm-riscv64-xs.elf`（ELF64 RISC-V little-endian，入口 `0x80000000`，SHA256 `4b611f98e510835819578f6a265d36dd15c2721719688b8d5ca6e6decd2993db`）
  - 两个文件及反汇编的 SHA256 均与附件 `binaries/SHA256SUMS.txt` 一致；源码保留在 `case/programs/src/main.c`。
- 目标 HLVX 指令位于 `0x800001fe`（`6835c573`，`hlvx.wu a0, (a1)`）；自检失败后 `_halt(1)` 位于 `0x800002ca`（`0005006b`），对应 Issue 中报告的 `HIT BAD TRAP at pc = 0x800002ca`。

## EMU 与参考模型

- Issue 指定 RTL 提交：`4d1d56db9374d8163c1475e0ebf41265ec85d240`（`description.md` 与附件 `source-version/SOURCE_VERSION.md`）。
- 固定 build 匹配：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`，内嵌 `Core 0's Commit SHA is: 4d1d56db93, dirty: 0`，SHA256 `590ed1b2a56a9cbc9f42503d0d0090796bbeb062ee89b02009b5d9226aa30cc8`，状态 `matched`。
- 配置核验：`artifacts/emulator/build.log` 记录 `CONFIG=XSNoCTopConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、`WITH_CHISELDB=1`、difftest 开启与 `-static` 链接；对应 Issue 指定的 `XSNoCTopConfig --enable-difftest`。运行时 EMU 接受 `--diff` 并输出 `The first instruction of core 0 has commited. Difftest enabled.`。历史记录 SHA256 `2bbe8ec99a0c5d76dc2e2c9c8eeebf76315896fc5f8e992f56df0439fbad6ea4` 保留在 `run/version.json` 的 `historical_sha256` 字段，未伪造历史运行记录。
- Reference 判断：NEMU，非 Spike。依据为 Issue 复现命令 `--diff=<nemu-ref-so>`、附件 pre-fix status 中的 `ref_so=.../riscv64-nemu-interpreter-so`，以及 `ready-to-run` 子模块；已从 `4d1d56db...` 对应的 `ready-to-run` 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9` 提取 `artifacts/references/ready-nemu.so`（SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`）。
- 评论补充了附件压缩包，并确认问题存在（共 3 条评论，保存于 `case/comments.json` 与 `case/comments.md`）。
- NEMU 不建模该测试动态写入的 PMA CSR，因此本次 difftest 没有出现 mismatch；复现判定依据程序自身的自检失败输出和 `HIT BAD TRAP`。附件原始 pre-fix 日志记录 EMU 为 `4d1d56db93, dirty: 1`，本次使用固定 build 中 clean 的 `4d1d56db93, dirty: 0` EMU 仍复现出完全一致的失败签名。

## 运行结果

- `hlvx-pma-xperm-riscv64-xs.elf`（elf，附件 `binaries/hlvx-pma-xperm-riscv64-xs.bin`）× NEMU → `bad_trap`（退出码 1，19.10 s，instrCnt=7956，cycleCnt=38136）
  - 备注：使用真实 `XSNoCTopConfig --enable-difftest` 16 线程 EMU 运行，耗时 19.10 秒完整结束；此前的 `DefaultConfig` EMU 运行（cycleCnt=34474）已不再作为交付运行记录。
  - 命令：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240 -i case/programs/bin/hlvx-pma-xperm-riscv64-xs.bin --diff artifacts/references/ready-nemu.so --max-instr=500000 --ram-size=256MB`
  - L9: `hlvx-pma-xperm start`
  - L10: `trap_count=0 mcause=0 mtval=0x0 mtval2=0x0 htval=0x0 hlvx=0xc33ca55a`
  - L11: `FAIL hlvx bypassed PMA execute permission`
  - L12: `Assertion fail at .../cases/hlvx-pma-xperm/main.c:124`（原日志该行包含远端构建绝对路径，已省略路径前缀）
  - L27920: `Core 0: HIT BAD TRAP at pc = 0x800002ca`（raw 日志中该行与一条未换行的 `[PERF ]` 行拼接，已按原始字节确认）
  - L27921: `Core-0 instrCnt = 7956, cycleCnt = 38136, IPC = 0.208622`
  - 说明：目标页写入字节 `5a a5 3c c3`，`hlvx.wu` 返回 `0xc33ca55a` 且 `trap_count=0`，与 Issue 中 pre-fix 失败签名逐项一致。

## RTL 分析

- `DecodeUnit.scala@4d1d56db` L506-L507：`HLVX_HU`/`HLVX_WU` 解码到 `LSUOpType.hlvxhu`/`hlvxwu`。
- `LoadUnit.scala@4d1d56db` L384-L393：HLVX 以 `TlbCmd.read` 发出 TLB 请求，同时用独立旁带 `io.tlb.req.bits.hlvx := s0_tlb_hlvx` 传递 HLVX 意图；L761-L773 从 `LSUOpType.isHlvx` 产生该旁带。
- `TLB.scala@4d1d56db` L415-L436：页表权限检查 `perm_check` 使用 `Mux(hlvx, perm.x, perm.r || mxr(idx) && perm.x)`，因此 TLB 页表检查正确要求执行权限；L614 将 `req_out(idx).hlvx` 传入 `perm_check`。
- `TLB.scala@4d1d56db` L394-L399、L261、L616：最终 `pmp_check` 只传递 `addr/size/cmd`，没有传入 `hlvx` 旁带。
- `PMP.scala@4d1d56db` L369-L378：`PMPReqBundle` 仅包含 `addr`、`size`、`cmd`，没有 `hlvx` 字段。
- `PMA.scala@4d1d56db` L210-L219 与 `PMP.scala@4d1d56db` L404-L413：`pma_check(cmd, cfg)` 与 `pmp_check(cmd, cfg)` 仅按 `TlbCmd.isRead(cmd)`/`TlbCmd.isExec(cmd)` 检查 `cfg.r`/`cfg.x`；PMP.scala L590-L592 最终只传 `cmd` 调用二者。
- 结论：触发链与 Issue 根因描述一致；HLVX 的 `hlvx` 意图在最终 PMA/PMP 请求路径丢失，导致 `R=1, X=0` 区域被当作普通 load 检查，只校验 `R` 而不校验 `X`，因此未产生 load access fault。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- Issue 期望：对配置为 `R=1, X=0` 的最终物理 PMA/PMP 区域执行 `HLVX.HU/WU` 时应产生 load access fault（`mcause=5`），不得返回数据；修复后 PoC 应输出 `trap_count=1 mcause=5 mtval=0x80002000 hlvx=0x15`、`hlvx-pma-xperm pass`、`HIT GOOD TRAP`。
- 实际观察：匹配 EMU 运行 PoC 输出 `trap_count=0 mcause=0 mtval=0x0 mtval2=0x0 htval=0x0 hlvx=0xc33ca55a`、`FAIL hlvx bypassed PMA execute permission`，并在 `main.c:124` `assert(0)` 后以 `HIT BAD TRAP at pc = 0x800002ca` 退出（退出码 1）；difftest 已启用但未报 mismatch。
- 理由：目标页字节 `5a a5 3c c3` 被 `HLVX` 作为 `0xc33ca55a` 成功读出且未触发 trap，直接证明最终物理执行权限检查被绕过；随后程序按预期打印 `FAIL` 并 trap。观察到的失败签名与 Issue 的 Actual behavior 逐项一致。RTL 页表权限检查保留了 `hlvx`，但最终 PMA/PMP 请求链路仅传 `cmd`，与缺陷机制完全吻合。
- 替代解释：无。NEMU 不建模动态 PMA CSR 更新，因此 difftest 未报 mismatch 可由参考模型限制解释，不影响 PoC 自检结论；本次使用匹配 commit 的干净 EMU，排除了构建版本差异。
  - 证据：L10: `trap_count=0 mcause=0 mtval=0x0 mtval2=0x0 htval=0x0 hlvx=0xc33ca55a`
  - 证据：L11: `FAIL hlvx bypassed PMA execute permission`
  - 证据：L12: `Assertion fail at .../cases/hlvx-pma-xperm/main.c:124`（原日志路径前缀已省略）
  - 证据：L27920: `Core 0: HIT BAD TRAP at pc = 0x800002ca`
  - 证据：L27921: `Core-0 instrCnt = 7956, cycleCnt = 38136, IPC = 0.208622`
  - 证据：`800001fe: 6835c573 .word 0x6835c573 (hlvx.wu a0, (a1))`
  - 证据：`800002ca: 0005006b .word 0x0005006b (AM _halt(1) trap)`
  - 证据：`TLB.scala` L436、L614-L616、`PMP.scala` L369-L378、`PMA.scala` L211-L215、`PMP.scala` L405-L409（均在 `4d1d56db`）

## 程序重建验证

- 可回编译源：`case/programs/src/hlvx-pma-xperm-riscv64-xs.s`；链接脚本 `case/programs/src/link.ld`；构建脚本 `case/programs/src/build.sh`；原始源码 `case/programs/src/main.c`。
- 构建命令：使用 `<external-toolchain>/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc`（`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh_zkr_zksed_zksh_zkt -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none -T link.ld hlvx-pma-xperm-riscv64-xs.s -o hlvx-pma-xperm-riscv64-xs.elf`）编译链接，并用 `riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents -O binary` 导出 `.bin`。
- 重建一致性：导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `f0ce97dfc0278301f760669bf6daf5ec2442368c44331ee50a54566968e06ca8`）；重建 ELF 因 DWARF 调试信息、符号表与 RISC-V 属性元数据不同，SHA256 为 `dd7e48a291e800024faab12bd1a059fdae3b23ad535177ff9697ccce87ee34fc`，原 ELF 为 `4b611f98e510835819578f6a265d36dd15c2721719688b8d5ca6e6decd2993db`（差异仅为元数据，已记录为警告）。

## 结论

`reproduced`：在匹配提交 `4d1d56db9374d8163c1475e0ebf41265ec85d240` 且配置为 `XSNoCTopConfig --enable-difftest`（`NUM_CORES=1`）的固定 EMU 上，附件自检程序输出与 Issue 完全一致的 pre-fix 失败签名（`trap_count=0`、`hlvx=0xc33ca55a`、`FAIL hlvx bypassed PMA execute permission`、`HIT BAD TRAP at pc = 0x800002ca`）。Issue 的 reference 为 NEMU；本 PoC 同时以自检方式判定缺陷，NEMU difftest 未出现 mismatch 符合 Issue 对参考模型限制的说明。

产物目录 `.` · [result.json](../run/result.json)
