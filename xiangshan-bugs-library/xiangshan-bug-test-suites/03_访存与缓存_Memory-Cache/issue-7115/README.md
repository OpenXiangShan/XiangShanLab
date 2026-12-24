# #7115 LLPTW does not range-check a cached VS-stage pointer (l1Hit): GPA 2^41 + x is walked as GPA x, no guest-page fault — 交付说明

## 结论

- 审计结论：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`issue_validity=valid`，`semantic_verdict=matches_issue`，`deterministic_verdict=reproduced`，`evidence=diff_mismatch_with_full_fence_controls`。
- 复现环境：XiangShan commit `0485f906d9441563db81a77dd4cfcefdedcd3636`、Config `MinimalConfig`、NUM_CORES `1`；包内 trace-enabled EMU `artifacts/emulator/emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig`（SHA256 `191596341263597cdd89515eeb0381da9b49d7fb1462fb7affc395660679e3e5`）为精确 `matched`；运行内嵌 marker `Core  0's Commit SHA is: 0485f906d9, dirty: 0`。
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`（SHA256 `9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`）；ready-to-run 子模块 commit `4cf9983569432035d41956c65e6a58724b5954be` 的 blob SHA256 与包内一致，commit message 记录 NEMU commit `513786c4c597dd628c6126144937372d6f7fc92e`，二进制无可独立读取 commit，记录 `commit_verified=false`。
- 复现签名：
  - `h5_0.bin`（under-fenced `hfence.gvma`）：`diff_mismatch`（退出码 1，75 指令 / 2716 cycles，ABORT 伪 pc `0x2138a2d3e96b`）；第二次 `HLV.D` 提交 `a1=0x5a5a5a5a5a5a5a5a` 且无 trap；difftest 报 `mcause right=0x15 wrong=0xd`、`mtval2 right=0x8000000200 wrong=0x0`、`mepc right=0x800008ce wrong=0x800008b4`、`mtinst right=0x3000 wrong=0x0`。
  - `h5_1.bin`（`hfence.gvma x0,x0` 对照）：`HIT GOOD TRAP at pc = 0x800008f6`，`diffs=[]`，91 指令 / 2949 cycles；两次 trap cause 13、21。
  - `h5_2.bin`（`hfence.gvma x0,t0` VMID 0 对照）：`HIT GOOD TRAP at pc = 0x800008f8`，`diffs=[]`，92 指令 / 2954 cycles；两次 trap cause 13、21。
- 根因：匹配 commit 中 `PageTableCache.scala:709-710` 将缓存命中的 VS-stage L1 pointer 作为 `toFsm.ppn` 返回，`L2TLB.scala:348-357` 在 `l1Hit` 且非 `stage1Hit` 时送入 LLPTW；`PageTableWalker.scala:973/1249/1260` 将 LLPTW 的 `ppn` 直接作为 `io.hptw.req.bits.gvpn`，缺少 PTW 路径在 `:403/:414` 的 `check_gpa_high_fail` 检查；HPTW 在 `:1432/:1437` 用 `getGVpnn(vpn, 2, Sv39)` 丢弃 GPA/gvpn 高位，将 GPA 2^41 折叠为 GPA 0x800，读出预置叶 PTE `0x200800cf` 并返回 `0x5a5a...`，而非按 Sv39x4 报 guest-page fault（cause 21）。
- 规范判定：`violation`（硬件，置信度 `high`）；软件 under-fenced 义务与硬件 G-stage 范围检查分开判定，详见 `report/spec_analysis_report.md`。
- `report/run_report.md` 为完整复现报告；`report/repro_lesson.md` 为复现经验；详细字段见 `run/result.json`。

## 目录结构

```text
issue-7115/
├── README.md
├── case/
│   ├── issue.json
│   ├── attachments/issue-7115/{metadata.json,description.md,source/...,attachment/LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug/...}
│   └── programs/
│       ├── programs.json
│       ├── bin/{h5_0.bin,h5_1.bin,h5_2.bin}
│       ├── elf/{h5_0.elf,h5_1.elf,h5_2.elf}
│       ├── disasm/{h5_0.disasm,h5_1.disasm,h5_2.disasm}
│       └── src/{h5_0.s,h5_1.s,h5_2.s,build.sh,link.ld,xs_end.h}
├── artifacts/
│   ├── emulator/{emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig,build.log,local_index.json,metadata.json}
│   └── references/ready-nemu.so
├── run/
│   ├── version.json
│   ├── result.json
│   ├── runs/{h5_0-nemu,h5_1-nemu,h5_2-nemu}/{command.json,environment.json,emu.log,result.json}
│   └── wave/
│       ├── wave_manifest.json
│       ├── h5_0-nemu_window.vcd
│       ├── h5_1-nemu_window.vcd
│       ├── h5_2-nemu_window.vcd
│       └── text/{h5_0-nemu_events.txt,h5_1-nemu_events.txt,h5_2-nemu_events.txt}
├── report/
│   ├── run_report.md
│   ├── repro_lesson.md
│   ├── spec_analysis.json
│   ├── spec_analysis_report.md
│   ├── wave_analysis.json
│   └── wave_analysis_report.md
├── environment/{versions.json,dependencies.json}
├── validation/{portability.json,reproduce.json,integrity.json}
├── manifest.json
└── SHA256SUMS
```

- `run/wave_full/**` 为分析期完整波形，按策略在报告完成后清理，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据；不进入本交付包、`manifest.json` 或 `SHA256SUMS`。交付包只包含 `run/wave/` 派生窗口、事件文本与报告。

## 快速校验

在交付包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 "${XSREPRO_SKILL_DIR:-$HOME/.claude/skills/xs-repro}/scripts/build_delivery_package.py" --check .
```

预期 `sha256sum` 全部 `OK`，包校验输出 `result: PASS`、`errors: 0`。`validation/integrity.json` 记录生成时完整性校验结果；`validation/reproduce.json` 记录隔离 `/dev/shm` 复跑验证；`report/run_report.md`、`report/spec_analysis_report.md`、`report/wave_analysis_report.md` 与 `run/result.json` 记录证据与判定。

## 快速复跑

在包根目录执行（相对路径，无需修改环境变量）：

```bash
artifacts/emulator/emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig \
  -i case/programs/bin/h5_0.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 300000
```

预期退出码 1，difftest 报 `a1`（right `0x0` / wrong `0x5a5a5a5a5a5a5a5a`）、`mepc`（right `0x8000088ce` 应为 `0x800008ce` / wrong `0x800008b4`）、`mcause`（right `0x15` / wrong `0xd`）、`mtval2`（right `0x8000000200` / wrong `0x0`）等差异并 `Core 0: ABORT at pc = 0x2138a2d3e96b`（实际目标指令为 PC `0x800008ce` 的第二次 `HLV.D`）。完整 fence 对照复跑：

```bash
artifacts/emulator/emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig \
  -i case/programs/bin/h5_1.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 300000

artifacts/emulator/emu-0485f906d9441563db81a77dd4cfcefdedcd3636-MinimalConfig \
  -i case/programs/bin/h5_2.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 300000
```

预期 `h5_1` 退出码 0、`HIT GOOD TRAP at pc = 0x800008f6`（91 指令 / 2949 cycles），`h5_2` 退出码 0、`HIT GOOD TRAP at pc = 0x800008f8`（92 指令 / 2954 cycles），两者 `diffs=[]`。需要复现完整波形时追加 `--dump-wave-full --wave-path=run/wave_full/<run>.vcd`；不得用 `-b/-e` 缩短波形窗口，分析完成后按策略清理。

## 证据与判定

- 输入：`case/attachments/issue-7115/metadata.json`、`description.md`、`source/` 与附件 `attachment/LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug`；`has_comments=false`，未抓取或伪造评论。
- 程序：三个程序四件套 BIN/ELF/disasm/src 的 SHA256 均记录在 `case/programs/programs.json` 与 `run/result.json:programs`；附件仅提供 raw BIN、共享 `.S` 与 `build.sh/link.ld/xs_end.h`，包内 ELF/disasm 由验证过的 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致。
- 构建与匹配：`artifacts/emulator/build.log` 记录 `--config MinimalConfig`、`--num-cores 1`、`--with-chiseldb`、`--enable-difftest`、`[CommitIDModule] SHA=0485f906d9 dirty=0`、`build_exit=0`；`artifacts/emulator/local_index.json` 记录 trace=vcd、difftest=1、chiseldb=1；运行内嵌 marker 与 `run/version.json` 证明确切匹配。
- 运行：`run/runs/h5_0-nemu/emu.log` L4/L31/L43/L231-L238、`h5_1-nemu/emu.log` L4/L43/L54/L22762-L22763、`h5_2-nemu/emu.log` L4/L43/L55/L22763-L22764 记录 commit marker、目标 `HLV.D`、trap、diff 与指标；每个 run 的 `result.json`、`command.json`、`environment.json` 记录完整命令与指标。
- 判定：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；`h5_0` 在 RTL EMU 上实际触发运行时 RTL 缺陷，完整 fence 对照 `h5_1/h5_2` 正确产生 cause 21，排除参考模型/环境不匹配；issue 未提供修复 commit/PR（`fix_commit=null`），本次未做修复版对照。

## RISC-V 规范分析

- 已调用 `/xs-riscv-manual` 校验最新正式版：来源 `https://docs.riscv.org/reference/isa/`，2026-12-23T11:27:27+08:00 校验为最新，实际检索版本 `v20260120`；手册为 RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`（官方 PDF `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`）。
- 规范判定：`violation`（硬件，置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- F1 §15.5.1 Guest Physical Address Translation（手册第 175 页 / PDF 第 182 页，`#page=182`）：`Address bits 63:41 must all be zeros, or else a guest-page-fault exception occurs.` DUT 将 GPA 2^41 高位丢弃按 GPA 0x800 遍历并返回 `0x5a5a...`，未报 guest-page fault（cause 21），违反该强制规则。
- F2 §15.3.2 Hypervisor Memory-Management Fence Instructions（手册第 170 页 / PDF 第 177 页，`#page=177`）：`If hgatp.MODE is changed for a given VMID, an HFENCE.GVMA with rs1=x0 (and rs2 set to either x0 or the VMID) must be executed to order subsequent guest translations with the MODE change—even if the old MODE or new MODE is Bare.`；同页操作数语义：`If operand rs1≠x0, it specifies a single guest physical address, shifted right by 2 bits, and if operand rs2≠x0, it specifies a single virtual machine identifier (VMID).` `h5_0` 的 `hfence.gvma t0` 只针对无关 guest page，属软件 under-fenced 义务；`h5_1/h5_2` 的 `rs1=x0` fence 满足要求并正确得到 cause 21。软件 fence 不足不豁免硬件对非零 GPA 位 63:41 的强制范围检查。
- F3 §15.2.10 hgatp（手册第 162 页 / PDF 第 169 页，`#page=169`）：写 `hgatp` 不隐含排序约束，需按规范执行 `HFENCE.GVMA`，作为区分软件义务与硬件范围检查的背景条款。

## 波形分析

- 分析工具与结论：wavekit 0.8.3，按 `TOP.clock` 上升沿采样；`report/wave_analysis.json` 与 `report/wave_analysis_report.md` 记录 `status=pass`、`bug_consistency=consistent`（置信度 `high`）。自动脚本在 `h5_0` 的 R1.C5/C6 启发式初判经人工深度波形复核修正：R1.C5 为 `unknown`（第二次 HLV.D 在缺陷硬件上不发生 trap，仅有前置预期 cause 0xd trap），R1.C6 为 `pass`（波形确认无 cause 0x15 trap，读取 GPA 0x800 预置叶 PTE 并返回 `0x5a5a...`，与日志/issue DUT 实际行为一致）；R2/R3 trap 检查 pass，C7 为 `unknown`。
- 完整波形：`run/wave_full/h5_0-nemu.vcd`（396,189,520 bytes，SHA256 `a5ae91f807498f4238dbcf732362f3727ae7daa3a0ee32f9679b5d1df4225f7c`，`complete=true`）、`run/wave_full/h5_1-nemu.vcd`（426,004,174 bytes，SHA256 `11d76b1a88d50d55d82662bd769b5a05216e9cbd2fc0420f0c0c75d4c1b5c1dc`，`complete=true`）、`run/wave_full/h5_2-nemu.vcd`（426,634,863 bytes，SHA256 `8458cba2489f804c955554ede43231884722b351aebb0e9f1aff2579e8d79b93`，`complete=true`）；分析完成后按策略清理，仅保留元数据，不随本包交付。
- 关键窗口：`run/wave/h5_0-nemu_window.vcd`（cycles `2128..2770`，106,101 bytes，SHA256 `94dc56bcf5b2a6b1704d1fee201999bae56204985add5103c9a7d70778e306d7`）、`run/wave/h5_1-nemu_window.vcd`（cycles `2128..3004`，161,978 bytes，SHA256 `355904cecff370bfd2eab31c6abde05d205de598b74f6b8010b51fe02c46bca6`）、`run/wave/h5_2-nemu_window.vcd`（cycles `2128..3009`，163,693 bytes，SHA256 `c083e8810cddc81bde11c2460b428c37c082a212a2379976942463779e31408d`），清单见 `run/wave/wave_manifest.json`。
- 关键波形证据（`h5_0`）：cycle 2468 `llptw.io_in_bits_ppn=0x20000000`、vpn=`0x40100`，cycle 2470 `llptw.io_mem_req_bits_addr=0x20000000800`，cycle 2522 输出 `ppn=0 level=0`，cycle 2536 第一次 HLV.D trap `mcause=0xd, mepc=0x800008b0, mtval=0x40100000`，cycle 2586 `mepc=0x800008b4`；第二次 HLV.D cycle 2690 `llptw.io_in_bits_ppn=0x20000000`，cycle 2691 `llptw.io_hptw_req_bits_gvpn=0x20000000`，cycle 2696 `hptw.gpaddr=0x20000000000` 但 `hptw.io_mem_req_bits_addr=0x80100000`，cycle 2723 `hptw.io_resp_valid=1 ppn=0x80000 level=2 gpf=0`，cycle 2725 `llptw.io_mem_req_bits_addr=0x80000800`，cycle 2737 `llptw.io_mem_resp_bits_value[63:0]=0x200800cf`，cycle 2739 `llptw.io_hptw_req_bits_gvpn=0x80200`，cycle 2744 `hptw.io_mem_req_bits_addr=0x80100010`，cycle 2757 `hptw` gpf=0，cycle 2758 `llptw.io_out_valid=1 vpn=0x40100 ppn=0x80000 level=2 gpf=0` 且无 cause 0x15 trap，mcause 保持 0xd。对照 `h5_1` cycle 2768 trap `mcause=0x15, mepc=0x800008ca, mtval2=0x8000000200, mtinst=0x3000`，`h5_2` cycle 2773 trap `mcause=0x15, mepc=0x800008cc, mtval2=0x8000000200, mtinst=0x3000`。

## 已知限制与未验证项

- `h5_0` 的 `hfence.gvma` 只覆盖一个无关 guest page，不满足 §15.3.2 对 `hgatp.MODE` 变更的完整 fence 要求；规范硬件违规依据 §15.5.1 的强制 guest-page fault 规则，完整 fence 对照 `h5_1/h5_2` 已运行并正确得到 cause 21。
- 原始附件仅提供 raw BIN、共享 `h5_l1hit.S` 与 `build.sh/link.ld/xs_end.h`，包内 ELF/disasm 为重建件（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致，不声称与不存在的原始 ELF 逐字节一致。
- issue 另报道 kunminghu-v2 `3624cdcaa` 与首次发现 commit `45f62db40` 得到相同现象；本次只找到并运行精确匹配的 `0485f906d` MinimalConfig 1-core EMU，其余 commit 未运行。
- `ready-nemu.so` 的 NEMU commit 来自 ready-to-run `4cf99835` commit message，二进制无可独立读取 commit 字符串，`commit_verified=false`；其 blob SHA256 与子模块一致。
- difftest 日志打印的比较 pc `0x2138a2d3e96b` 为伪 pc，不是实际失败指令 PC；实际第二条 `HLV.D` 为 `h5_0` PC `0x800008ce`，由反汇编与 commit trace 佐证。
- 波形未直接探测 `PageTableCache` 内部命中寄存器与 `PageTableWalker` 每个内部信号；缓存 pointer 复用与 HPTW 高位丢弃机制由 LLPTW/HPTW/PTW/TLB 端口波形、日志与匹配 commit 源码交叉确认。
- 规范分析仅覆盖 issue 附件的 M-mode `HLV.D` 场景；未覆盖 VS-mode 取指/访存、VU-mode、Sv48x4/Sv57x4 等组合，未做修复版本 EMU 对照（issue 未提供修复 commit/PR），未运行外部 RISC-V 架构合规套件。
- `h5_0/h5_1/h5_2` 无自检 UART RESULT 行，波形 C7 检查保持 `unknown`；完整波形按策略清理，仅保留元数据（路径、字节数、SHA256、complete、purged）。
- 隔离 `/dev/shm` 复跑结果以 `validation/reproduce.json` 为准。

## 文件来源

- Issue 输入：`case/attachments/issue-7115/`，来自只读 issue 输入目录，未修改；`metadata.json` 标明 `has_comments=false`，无评论文件。
- 程序：`case/programs/` 由附件 `LLPTW_OUT_OF_RANGE_GPA_WRAPS_bug` 的 raw BIN、共享 `h5_l1hit.S` 与 `build.sh/link.ld/xs_end.h` 复制/构建；四件套及构建脚本哈希见 `case/programs/programs.json`。
- 共享构建产物：`artifacts/emulator/` 只读复制自共享 `artifacts/emu/` verified 索引（commit `0485f906d9441563db81a77dd4cfcefdedcd3636` / `MinimalConfig` / 1 core / difftest=1 / trace=vcd / chiseldb=1），附 `build.log` 与 `local_index.json` 副本；`artifacts/references/ready-nemu.so` 为用户提供参考库副本；均未修改共享目录、共享索引、issue 输入或 legacy build。
- 运行与分析：`run/`、`report/` 由本包运行、wavekit 分析与 `/xs-riscv-manual` 规范核验生成；`environment/`、`validation/`、`manifest.json`、`SHA256SUMS` 由打包与收尾脚本生成。
