# #7115 LLPTW does not range-check a cached VS-stage pointer (l1Hit): GPA 2^41 + x is walked as GPA x, no guest-page fault · reproduced

核心bug:LLPTW 在 l1Hit 路径把页缓存命中的 VS-stage L1 pointer（GPA 2^41+0x800 的 PPN）直接作为 HPTW 请求的 gvpn，未做 G-stage 高位地址检查；HPTW 丢弃 GPA/gvpn 高位并按 GPA 0x800 遍历，读出镜像预置叶 PTE `0x200800cf` 后返回 `0x5a5a5a5a5a5a5a5a`，而 Sv39x4 要求 GPA 位 63:41 全 0，否则必须报 guest-page fault（cause 21）。

- 审计结论：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`issue_validity=valid`、`semantic_verdict=matches_issue`、`deterministic_verdict=reproduced`、`evidence=diff_mismatch_with_full_fence_controls`。
- 原始 difftest 结果：`h5_0` 为 `diff_mismatch`，`h5_1`/`h5_2` 为 `HIT GOOD TRAP`。
- RTL commit：`0485f906d9441563db81a77dd4cfcefdedcd3636`（2026-12-02 01:31:07 +0800 `fix(Bitmap): fix SRAM clock gating for cache refill (#7004)`），分支 `kunminghu-v3`。
- Config / NUM_CORES：`MinimalConfig` / `1`；EMU `artifacts/emulator/emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig`，SHA256 `191596341263597cdd89515eeb0381da9b49d7fb1462fb7affc395660679e3e5`，trace=vcd，difftest=1，chiseldb=1，匹配状态 `matched`。
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`，SHA256 `9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`；ready-to-run 子模块 commit `4cf9983569432035d41956c65e6a58724b5954be` 的 `riscv64-nemu-interpreter-so` blob SHA256 与包内文件一致，commit message 记录 NEMU commit `513786c4c597dd628c6126144937372d6f7fc92e`；二进制无可独立读取 commit，记录 `commit_verified=false`。
- 程序：`h5_0.bin`（缺陷运行，under-fenced）、`h5_1.bin`（完整 fence 对照 `hfence.gvma x0,x0`）、`h5_2.bin`（完整 fence 对照 `hfence.gvma x0,t0`，VMID 0）；四件套与重建信息见 `case/programs/programs.json`。
- 报告文件：`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/repro_lesson.md`。

## 运行环境与配置

- `artifacts/emulator/build.log` 证据：
  - L252 `--target-dir build/rtl --config MinimalConfig --issue E.b \`
  - L253 `--num-cores 1 --with-chiseldb --target systemverilog ... --enable-difftest ... --full-stacktrace`
  - L2570 `[709] [CommitIDModule] SHA=0485f906d9`；L2571 `[709] [CommitIDModule] dirty=0`
  - L4738 `make -C ./difftest emu-mk NUM_CORES=1 RTL_SUFFIX=sv RTL_INCLUDE=""`
  - L4743 `make -C ./difftest emu NUM_CORES=1 RTL_SUFFIX=sv OBJCACHE=`
  - 尾部 `### exit=0 timeout=0 2026-12-22T11:19:28+08:00`、`=== build_exit=0 2026-12-22T11:19:28+08:00`
  - build.log SHA256 `623767d287e366e19b50a75a6e36537f4808f8b6714b7f6fe44264bc37098fb2`；`artifacts/emulator/local_index.json` 记录 `MinimalConfig`、1 core、trace=vcd、difftest=1、chiseldb=1。
- Run 内嵌 marker：三个 `emu.log` 均在第 4 行记录 `Core  0's Commit SHA is: 0485f906d9, dirty: 0`；`run/version.json` 记录 `emulator.status=matched`、`config_match=true`、`commit_verified=true`。
- Issue 输入：`case/attachments/issue-7115/` 中 `metadata.json`、`description.md`、`source/` 与附件 `LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug`；`metadata.json` 标记 `has_comments=false`，无评论文件。
- Issue 环境明确 `kunminghu-v3 0485f906d / MinimalConfig / difftest emulator against NEMU`，运行命令形式为 `build/emu -i <image> --diff ready-to-run/riscv64-nemu-interpreter-so -C 300000 --dump-commit-trace`；本包使用精确匹配的预构建 EMU 与 `--diff artifacts/references/ready-nemu.so -C 300000 --dump-commit-trace --dump-wave-full --wave-path=run/wave_full/<run>.vcd`。
- Issue 另报道 kunminghu-v2 `3624cdcaa` 与首次发现 commit `45f62db40` 得到相同现象；本次只找到并运行 kunminghu-v3 `0485f906d` 的精确 `MinimalConfig`/1-core EMU，其余 commit 未运行。

## 程序与重建验证

- 附件仅提供 raw BIN（`prebuilt/h5_0.bin`、`h5_1.bin`、`h5_2.bin`）、共享汇编 `h5_l1hit.S`、`build.sh`、`link.ld` 与 `xs_end.h`，未提供预编译 ELF；包内 `case/programs/src/h5_{0,1,2}.s` 由共享汇编按 `GVMA_FULL` 变体生成，`case/programs/elf/h5_{0,1,2}.elf` 与 `disasm/*.disasm` 由验证过的 `.s` 用 `riscv64-unknown-elf-gcc 16.1.0` 重建，均标记 `elf_kind=reconstructed`。
- 重建 BIN 与附件原 BIN 逐字节一致（`cmp -s` 退出 0，SHA256 相同）：
  - `h5_0.bin` SHA256 `ed698aea17feff29209cf8d1c8bd7282071de98f090c649c845b43752bf4cb3a`
  - `h5_1.bin` SHA256 `6178aab3ede5118aaef3daab00afaecae995503e79ded90f1bcfd97c502e4744`
  - `h5_2.bin` SHA256 `ea04829bc058a176cab6aa60463ac33383247557c169d8e184e12fde8c2cf9f1`
- 四件套 SHA256 全部记录在 `case/programs/programs.json` 与 `run/result.json:programs`；`src/build.sh` SHA256 `f4fccccdd08370081389daafcf2eb40c67da260eccde60f8d86bdd8f9c7e4e3c`、`src/link.ld` SHA256 `c358429b225d11f0f61d7fcf0106ec024bf483dbc628eed9ca1fb236b9ee72a4`、`src/xs_end.h` SHA256 `1bad626a40f0c7a276fadf79b80b04386efb6672636ebcae78eff7c895820379`。
- 程序布局：
  - G-stage 根页表位于 HPA `0x80100000`（16 KiB 对齐），根索引 0 和 16 分别映射 GPA 0 与 GPA `0x80000000`（1 GiB superpage）到 HPA `0x80000000`（PTE `0x200000df`）。
  - VS-stage 根页表位于 HPA `0x80110000`，L1 位于 HPA `0x80111000`，`L1[0]` 指向 GPA PPN `0x20000000`（GPA 2^41）。
  - 镜像在 `.org 0x800`（GPA `0x800`、HPA `0x80000800`）预置叶 PTE `0x200800cf`（PPN `0x80200`，映射数据页 GPA `0x80200000`，权限 R/W/X/V/U）；数据页位于 GPA `0x80200000`，内容为 `0x5a5a5a5a5a5a5a5a`。
  - `vsatp=Sv39`，`hgatp` 初始为 `Bare`；第一次 `HLV.D` 取 load page fault（cause 13），缓存 VS-stage L1 pointer；随后写 `hgatp=Sv39x4`（VMID 0）并执行不同 `hfence.gvma` 变体，第二次 `HLV.D` 为目标指令。
  - `h5_0`：`hgatp` 写 PC `0x800008c2`，`hfence.gvma t0` PC `0x800008ca`（`0x62028073`，`t0=0x80300000>>2`，仅无关 guest page）；第二次 `HLV.D` PC `0x800008ce`；退出 trap PC `0x800008fa`。
  - `h5_1`：`hgatp` 写 PC `0x800008c2`，`hfence.gvma x0,x0` PC `0x800008c6`（`0x62000073`）；第二次 `HLV.D` PC `0x800008ca`；退出 trap PC `0x800008f6`。
  - `h5_2`：`hgatp` 写 PC `0x800008c2`，`li t0,0` PC `0x800008c6`，`hfence.gvma x0,t0` PC `0x800008c8`（`0x62500073`，VMID 0）；第二次 `HLV.D` PC `0x800008cc`；退出 trap PC `0x800008f8`。

## 运行结果

### h5_0-nemu（缺陷运行，under-fenced）

- 命令记录：`run/runs/h5_0-nemu/command.json`；日志 `run/runs/h5_0-nemu/emu.log`；结果 `exit_code=1`、`outcome=diff_mismatch`、`instrCnt=75`、`cycleCnt=2716`、`difftest_enabled=true`。
- 日志证据：
  - L4 `Core  0's Commit SHA is: 0485f906d9, dirty: 0`
  - L43 `[34] exception pc 00000000800008b0 inst 6c0645f3 cause 000000000000000d`（第一次 `HLV.D` 的预期 load page fault）
  - L31 commit trace：第二次 `HLV.D` `commit pc 00000000800008ce inst 6c0645f3 wen 1 dst 11 data 5a5a5a5a5a5a5a5a idx 027 (01)`（提交数据 `0x5a5a...`）
  - L231-L236 difftest 差异：a1 right `0x0` wrong `0x5a5a5a5a5a5a5a5a`；mstatus right `0x0000044a00001800` wrong `0x0000004a00000080`；mepc right `0x800008ce` wrong `0x800008b4`；mcause right `0x15` wrong `0xd`；mtval2 right `0x8000000200` wrong `0x0`；mtinst right `0x3000` wrong `0x0`。
  - L237 `Core 0: ABORT at pc = 0x2138a2d3e96b`（difftest 伪 pc，不是实际失败指令 PC）；L238 `Core-0 instrCnt = 75, cycleCnt = 2,716`。
- 结论：DUT 第二次 `HLV.D` 未 trap，返回预置数据页 `0x5a5a...`；NEMU 按 Sv39x4 报 guest-page fault（`mcause=0x15`、`mtval2=0x8000000200`）。日志/issue 期望的签名一致。

### h5_1-nemu（完整 `hfence.gvma x0,x0` 对照）

- 命令记录：`run/runs/h5_1-nemu/command.json`；日志 `run/runs/h5_1-nemu/emu.log`；`exit_code=0`、`outcome=good_trap`、`instrCnt=91`、`cycleCnt=2949`、`diffs=[]`、`assertions=[]`。
- 日志证据：
  - L4 `Core  0's Commit SHA is: 0485f906d9, dirty: 0`
  - L43 `exception pc 00000000800008b0 inst 6c0645f3 cause 000000000000000d`（第一次 `HLV.D` cause 13）
  - L54 `exception pc 00000000800008ca inst 6c0645f3 cause 0000000000000015`（第二次 `HLV.D` cause 21，即 guest-page fault）
  - L22762 `HIT GOOD TRAP at pc = 0x800008f6`；L22763 指标（91 条指令 / 2949 cycles）。
- 程序 `mtrap` 记录 trap 次数与 cause，校验 `a0` 为 0 后从 `0x800008f6` 退出；两次 trap、无 difftest 差异与 issue 表格 `good_trap` 一致。

### h5_2-nemu（完整 `hfence.gvma x0,t0` VMID 0 对照）

- 命令记录：`run/runs/h5_2-nemu/command.json`；日志 `run/runs/h5_2-nemu/emu.log`；`exit_code=0`、`outcome=good_trap`、`instrCnt=92`、`cycleCnt=2954`、`diffs=[]`、`assertions=[]`。
- 日志证据：
  - L4 `Core  0's Commit SHA is: 0485f906d9, dirty: 0`
  - L43 `exception pc 00000000800008b0 inst 6c0645f3 cause 000000000000000d`（第一次 `HLV.D` cause 13）
  - L55 `exception pc 00000000800008cc inst 6c0645f3 cause 0000000000000015`（第二次 `HLV.D` cause 21）
  - L22763 `HIT GOOD TRAP at pc = 0x800008f8`；L22764 指标（92 条指令 / 2954 cycles）。
- 与 issue 表格 `good_trap` 完全一致。

## AI 语义复核

- 语义结论：`semantic_verdict=matches_issue`（置信度 0.98）；issue 有效性 `valid`；`is_rtl_bug=true`。
- Issue 期望：`h5_0` 在 `hgatp=Bare` 时第一次 `HLV.D` 取 cause 13 并缓存 VS-stage L1 pointer（GPA 2^41）；写 `hgatp=Sv39x4`（VMID 0）后第二次 `HLV.D` 期望 guest-page fault（cause 21，`mcause=0x15`，`mtval2=0x8000000200`）；`h5_1`/`h5_2` 完整 fence 对照应得到两次 trap（cause 13、21）并 `HIT GOOD TRAP`、`a0=0`。
- 实际观察：`h5_0` 为 `diff_mismatch`，第二次 `HLV.D` 提交 `a1=0x5a5a5a5a5a5a5a5a`，difftest 报 `a1/mepc/mstatus/mcause/mtval2/mtinst` 差异并 ABORT；`h5_1`/`h5_2` 均 `good_trap`、`diffs=[]`。
- 理由：三个程序在同一精确匹配 EMU 上给出与 issue 表格一致的三行结果；差异字段、`0x5a5a...` 数据与对照 trap 行为吻合。`h5_0` 的 under-fenced fence 是 issue 明确设置的触发条件，但 DUT 返回的 `0x5a5a...` 只存在于 GPA `0x80200000` 数据页，说明实际读取了 GPA `0x800` 预置叶 PTE，进而把 GPA 2^41 折叠为 GPA 0x800，既不是旧 Bare 行为也不是合法 Sv39x4 翻译。
- 替代解释排除：EMU commit/config/cores 与运行内嵌 marker 精确匹配（`0485f906d9` dirty 0、MinimalConfig、1 core）；程序重建 BIN 与原 BIN 逐字节一致；NEMU 在同一 PC 明确给出 `mcause=0x15`、`mtval2=0x8000000200`，完整 fence 对照 `h5_1/h5_2` 在同 EMU/参考模型下正确得到 cause 21，排除参考模型或环境不匹配。
- `has_comments=false`，未抓取或伪造评论。

## RTL 分析

匹配 commit `0485f906d9441563db81a77dd4cfcefdedcd3636` 源码分析：

- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:709-710`：页缓存命中时返回缓存的 VS-stage L1 pointer 作为 `toFsm.ppn`。
- `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:348-357`：`l1Hit` 且非 `stage1Hit` 时把该 `l1Hit` pointer 送入 LLPTW。
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:220-260`：PTW 请求路径在 `:234-244` 对 `gvpn_gpf` 做 G-stage 范围检查；`:395-425` 的 `check_gpa_high_fail` 在 `:403`（`onlyStage2`）与 `:414`（`allStage`）检查高 GPA 位。
- `PageTableWalker.scala:900-945`：LLPTW/HPTW 交互信号 `req_paddr`（`:913`）、`req_hpaddr`（`:914`）、`last_hptw_req_pte`（`:916`）、`last_hptw_vsStagePf`（`:919`）、`last_hptw_gStagePf`（`:920`）、`mem_resp_Pf`（`:925`）、`mem_resp_gStagePf`（`:926`）、`to_hptw_req`（`:935`）、`to_last_hptw_req`（`:936`）；LLPTW 路径未复用 `check_gpa_high_fail`，仅在读叶 PTE 后用 `isStage1Gpf` 检查（`:920/:926`）。
- `PageTableWalker.scala:960-990`：`entries.ppn` 在 `:973` 选取 `Mux(to_bitmap_req || to_last_hptw_req || last_hptw_excp, last_hptw_req_ppn, io.in.bits.ppn)`。
- `PageTableWalker.scala:1235-1270`：LLPTW `hptw_req_arb`（`:1241-1246`）；`:1249/:1255` 选择 `ppn`；`:1260` `io.hptw.req.bits.gvpn := hptw_req_arb.io.out.bits.ppn`；`:1265` `mem_paddr`、`:1266` `mem_hpaddr` 生成。
- `PageTableWalker.scala:1410-1450`：HPTW `ppn_l1 = Mux(l1Hit, req_ppn, pte.ppn)`（`:1420`）；`p_pte`（`:1422`）；`:1432/:1437` `pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 2.U, mode = Sv39))`；`:1433/:1438` `mem_addr := Mux(af_level === 2.U, pg_base, p_pte)`。HPTW 路径无高地址范围检查，`getGVpnn(vpn, 2, Sv39)` 只取低位层级索引，GPA/gvpn 高位被丢弃。
- 机制结论：缓存 l1Hit pointer（PPN `0x20000000`，GPA 2^41）被 LLPTW 直接当作 HPTW `gvpn` 发送；HPTW 计算 `gpaddr=0x20000000000` 但根页表索引为 0（访存 `0x80100000`），根 PTE 成功返回后 LLPTW 读 GPA `0x800` 的预置叶 PTE `0x200800cf`，再以 `gvpn=0x80200` 完成第二次 HPTW，返回 `ppn=0x80000`、`gpf=0`，使 `HLV.D` 返回 `0x5a5a...` 而非 guest-page fault。上述源码位置与波形 cycles 2690-2758 的事件逐一对应。

## RISC-V 规范分析

- 规范判定：`violation`（硬件违反规范，置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`（`https://docs.riscv.org/reference/isa/` 于 2026-12-23T11:27:27+08:00 校验为最新正式版）。
- F1 §15.5.1 Guest Physical Address Translation（手册第 175 页 / PDF 第 182 页）：`Address bits 63:41 must all be zeros, or else a guest-page-fault exception occurs.` DUT 将 GPA 2^41 高位丢弃并按 GPA 0x800 遍历返回 `0x5a5a...`，未报 guest-page fault（cause 21），违反该强制规则。
- F2 §15.3.2 Hypervisor Memory-Management Fence Instructions（手册第 170 页 / PDF 第 177 页）：`If hgatp.MODE is changed for a given VMID, an HFENCE.GVMA with rs1=x0 (and rs2 set to either x0 or the VMID) must be executed to order subsequent guest translations with the MODE change—even if the old MODE or new MODE is Bare.` `h5_0` 的 `hfence.gvma t0`（PC `0x800008ca`）只针对无关 guest page，属软件 under-fenced 义务；对照 `h5_1/h5_2` 使用 `rs1=x0` 满足要求并正确得到 cause 21。软件 fence 不足不豁免硬件对非零 GPA 位 63:41 的强制范围检查；DUT 结果既非旧 Bare 也非合法 Sv39x4 翻译。
- F3 §15.2.10 hgatp（手册第 162 页 / PDF 第 169 页）：写 `hgatp` 不隐含排序约束，进一步区分软件 fence 义务与硬件范围检查义务。
- 证据引用：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/runs/h5_0-nemu/emu.log:231-238`、`case/programs/disasm/h5_0.disasm` 及匹配 commit 源码行。

## 波形分析

- 使用 wavekit 0.8.3 对三个完整 VCD 波形按 `TOP.clock` posedge 采样，生成关键窗口 `run/wave/h5_{0,1,2}-nemu_window.vcd`、事件文本 `run/wave/text/*`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`status=pass`、`bug_consistency=consistent`（置信度 `high`）。自动脚本在 `h5_0` 的 R1.C5/C6 启发式初判已按实际语义人工复核：R1.C5 保持 `unknown`（目标 HLV.D 本应 trap 而未 trap，是缺陷表现）；R1.C6 改判 `pass`（波形确认无 cause 0x15 trap、读取 GPA 0x800 预置叶 PTE 并返回 `0x5a5a...`，与日志/issue DUT 实际行为一致）；R2/R3 的 trap 检查均 pass，C7 为 `unknown`。
- 完整波形（分析完成后按策略清理，仅保留元数据，不进入 deliver）：
  - `run/wave_full/h5_0-nemu.vcd`：396,189,520 bytes，SHA256 `a5ae91f807498f4238dbcf732362f3727ae7daa3a0ee32f9679b5d1df4225f7c`，`complete=true`
  - `run/wave_full/h5_1-nemu.vcd`：426,004,174 bytes，SHA256 `11d76b1a88d50d55d82662bd769b5a05216e9cbd2fc0420f0c0c75d4c1b5c1dc`，`complete=true`
  - `run/wave_full/h5_2-nemu.vcd`：426,634,863 bytes，SHA256 `8458cba2489f804c955554ede43231884722b351aebb0e9f1aff2579e8d79b93`，`complete=true`
- 关键波形证据（`h5_0`）：
  - 第一次 HLV.D：cycle 2468 `llptw.io_in_valid=1, io_in_bits_ppn=0x20000000, vpn=0x40100`；cycle 2470 `io_mem_req_bits_addr=0x20000000800`（G-stage Bare）；cycle 2522 `io_out_valid=1, vpn=0x40100, ppn=0, level=0`；cycle 2536 trap `mcause=0xd, mepc=0x800008b0, mtval=0x40100000`，cycle 2586 `mepc=0x800008b4`。
  - 第二次 HLV.D（under-fenced 后）：cycle 2690 `llptw.io_in_bits_ppn=0x20000000`；cycle 2691 `llptw.io_hptw_req_bits_gvpn=0x20000000`；cycle 2696 `hptw.gpaddr=0x20000000000` 但 `hptw.io_mem_req_bits_addr=0x80100000`；cycle 2723 `hptw.io_resp_valid=1, ppn=0x80000, level=2, gpf=0`；cycle 2725 `llptw.io_mem_req_bits_addr=0x80000800`；cycle 2737 `llptw.io_mem_resp_bits_value[63:0]=0x200800cf`；cycle 2739 `llptw.io_hptw_req_bits_gvpn=0x80200`；cycle 2744 `hptw.io_mem_req_bits_addr=0x80100010`；cycle 2757 `hptw.io_resp_valid=1, gpf=0`；cycle 2758 `llptw.io_out_valid=1, vpn=0x40100, ppn=0x80000, level=2, gpf=0`，无 cause 0x15 trap，`mcause` 保持 0xd。
  - 对照 `h5_1` cycle 2768 trap `mcause=0x15, mepc=0x800008ca, mtval2=0x8000000200, mtinst=0x3000`，cycle 2804 `mepc=0x800008ce`；对照 `h5_2` cycle 2773 trap `mcause=0x15, mepc=0x800008cc, mtval2=0x8000000200, mtinst=0x3000`，cycle 2809 `mepc=0x800008d0`。
- 目标 PC 与反汇编对应：三个 run 的第二次 HLV.D 目标 PC 均在 decode cycle 2279 可见，反汇编为 `.word 0x6c0645f3`；`h5_0` commit trace L31 显示该 PC 提交 `0x5a5a5a5a5a5a5a5a`。
- 完整波形已进入分析记录，收尾阶段将清理 `run/wave_full/` 并保留路径、字节数、SHA256、`complete`、`purged` 等元数据；交付仅包含 `run/wave/` 派生窗口与报告。

## 已知限制与未验证项

- `h5_0` 的 `hfence.gvma` 只覆盖一个无关 guest page，不满足 §15.3.2 对 `hgatp.MODE` 变更的完整 fence 要求；规范硬件违规依据 §15.5.1 的强制 guest-page fault 规则（见 `report/spec_analysis_report.md`）。`h5_1/h5_2` 作为完整 fence 对照运行并正确得到 cause 21。
- 原始附件只提供 raw BIN、共享 `h5_l1hit.S`、`build.sh`、`link.ld`、`xs_end.h`；包内 ELF/disasm 为重建件（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致。
- issue 另报道 kunminghu-v2 `3624cdcaa` 与首次发现 commit `45f62db40` 得到相同现象，本次未找到并运行其精确 EMU；只在精确匹配的 `0485f906d` MinimalConfig 1-core EMU 上实测。
- `ready-nemu.so` 的 NEMU commit 来自 ready-to-run `4cf99835` 的 commit message，二进制无法独立读取 commit 字符串，`commit_verified=false`；其 blob SHA256 与 ready-to-run 子模块一致。
- difftest 日志打印的比较 pc `0x2138a2d3e96b` 为伪 pc，不是实际失败指令 PC；实际目标第二条 `HLV.D` 在 `h5_0` PC `0x800008ce`（反汇编与 commit trace 佐证）。
- 波形未直接探测 `PageTableCache` 内部命中寄存器；缓存 pointer 复用及 HPTW 高位丢弃机制由 LLPTW/HPTW/PTW/TLB 端口波形、日志与匹配 commit 源码交叉确认。
- 规范分析仅覆盖 issue 附件的 M-mode `HLV.D` 场景；未覆盖 VS-mode 取指/访存、VU-mode、Sv48x4/Sv57x4 等组合，未做修复版本 EMU 对照（issue 未提供修复 commit/PR），未运行外部 RISC-V 架构合规套件。
- `h5_0/h5_1/h5_2` 无自检 UART RESULT 行，波形 C7 检查保持 `unknown`；完整波形按策略清理，仅保留元数据。

## 结论

在 RTL commit `0485f906d9441563db81a77dd4cfcefdedcd3636`、`MinimalConfig`、1 core、difftest=1 的 trace-enabled EMU 上，issue 附件三程序复现 issue 表格：`h5_0`（under-fenced）第二次 `HLV.D` 返回 `0x5a5a5a5a5a5a5a5a` 且无 trap，difftest 报 `a1/mepc/mstatus/mcause/mtval2/mtinst` 差异并 ABORT；完整 fence 对照 `h5_1`/`h5_2` 均正确得到 cause 13 与 cause 21 并 `HIT GOOD TRAP`。波形直接证明 LLPTW 将缓存 VS-stage L1 pointer 的 GPA 2^41 交给 HPTW 后高位被丢弃、按 GPA 0x800 读出预置叶 PTE，未按 Sv39x4 报 guest-page fault。规范 §15.5.1 要求 GPA 位 63:41 非零必须报 guest-page fault，因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`issue_validity=valid`、`semantic_verdict=matches_issue`。

产物目录 `.` · [result.json](../run/result.json) · [version.json](../run/version.json) · [spec_analysis.json](spec_analysis.json) · [spec_analysis_report.md](spec_analysis_report.md) · [wave_analysis.json](wave_analysis.json) · [wave_analysis_report.md](wave_analysis_report.md)
