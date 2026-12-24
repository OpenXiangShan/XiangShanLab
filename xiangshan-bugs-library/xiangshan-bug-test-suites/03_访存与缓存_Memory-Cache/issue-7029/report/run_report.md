# #7029 带程序复现 · reproduced

核心bug:VirtualLoadQueue 对 NC load 的迟到数据回写仅按保存的旧 uop.lqIdx.value 非幂等置位 committed、未校验槽位仍属同一 load；该槽位被 72 条后复用为 B 时，A 的迟到回写提前把 B 标记 committed，使 ldWbPtr 越过 B，LoadQueueRAR 释放或漏收 B 所需检查的较年轻同址 load C，导致本应发生的 ld-ld 冲突回滚缺失（单核表现为 ld_ld_violation 计数 171→0，双核场景下可出现读读一致性违背）。

原始 difftest 判定：`reproduced`（`perf_counter_contrast_with_control`）

RTL 提交 `9c53db086a3b5bfe7a95a57e18de0e9662d64a38` · Config `KunminghuV2Config`/`KunminghuV2Config` · NUM_CORES `1` · EMU `matched` · `artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config`
参考模型：`nemu`（commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`，`commit_verified=false`）

- EMU：`artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config`（SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`，296,821,848 bytes）
- 参考模型：`nemu`，`artifacts/references/ready-nemu.so`（SHA256 `f0c3361bb8f3e186ad55567918a7e8b93c28341366e02ba354229e825cfb8d0f`，1,502,000 bytes）
- 候选程序 4 个（四件套均完整）· 实际运行 2 次（单核 repro/control）

## 触发条件合取式

(KunminghuV2Config)
∧ (RTL commit=9c53db086a)
∧ (NUM_CORES=1)
∧ (S 模式执行且 satp 启用 Sv39 分页)
∧ (menvcfg.PBMTE=1)
∧ (Sv39 将 VA 0xC0300000 映射为 PA 0x80300000 且 PBMT=NC)
∧ (执行 NC load A（ld a1,0(s1) @ 0x800001c8，VA 0xC0300000）)
∧ (执行 A 之后的 71 条独立 load（ld t6,0(s2)）)
∧ (执行 older load B（ld a2,0(t0) @ 0x800002f0，PA 0x80600000）)
∧ (执行较年轻 load C（ld a3,0(s3) @ 0x800002f4，PA 0x80600000）)
∧ (执行 8 条同 cache set 的 evict load)
∧ (FILL=71)
∧ (B 与 C 访问相同物理地址 0x80600000)
∧ (C 先于 B 执行完成)
∧ (程序循环执行 100 次迭代)
∧ (执行前 A 的 NC 读请求尚未返回数据)
∧ (执行前 B 依赖 A 的返回数据且尚未写回)
∧ (执行前 B 分配到的 VirtualLoadQueue 槽位索引为 3，与 A 先前使用的槽位相同)
∧ (执行前 C 已进入 LoadQueueRAR 且 8 条 evict load 已使 C 可被释放)

完整规则：
(KunminghuV2Config) ∧ (RTL commit=9c53db086a) ∧ (NUM_CORES=1) ∧ (S 模式执行且 satp 启用 Sv39 分页) ∧ (menvcfg.PBMTE=1) ∧ (Sv39 将 VA 0xC0300000 映射为 PA 0x80300000 且 PBMT=NC) ∧ (执行 NC load A（ld a1,0(s1) @ 0x800001c8，VA 0xC0300000）) ∧ (执行 A 之后的 71 条独立 load（ld t6,0(s2)）) ∧ (执行 older load B（ld a2,0(t0) @ 0x800002f0，PA 0x80600000）) ∧ (执行较年轻 load C（ld a3,0(s3) @ 0x800002f4，PA 0x80600000）) ∧ (执行 8 条同 cache set 的 evict load) ∧ (FILL=71) ∧ (B 与 C 访问相同物理地址 0x80600000) ∧ (C 先于 B 执行完成) ∧ (程序循环执行 100 次迭代) ∧ (执行前 A 的 NC 读请求尚未返回数据) ∧ (执行前 B 依赖 A 的返回数据且尚未写回) ∧ (执行前 B 分配到的 VirtualLoadQueue 槽位索引为 3，与 A 先前使用的槽位相同) ∧ (执行前 C 已进入 LoadQueueRAR 且 8 条 evict load 已使 C 可被释放) ⇒ 较年轻同址 load C 被回滚（LoadQueueRAR 检测到 ld-ld violation，ld_ld_violation 计数非零并随迭代递增），C 与 B 的读取满足 read-read coherence（C 读到的值不小于 B）

## 原始 difftest 判定

- 本 issue 的运行时签名是 `[PERF] loadQueueRAR: ld_ld_violation` 计数对照，而非 difftest 报错。两次运行均启用 `--diff artifacts/references/ready-nemu.so`，`exit_code=0`、`diffs=[]`、`assertions=[]`，最终 `HIT GOOD TRAP`；单核架构寄存器输出与参考模型一致（两程序均打印 `i 0000000000000064`），缺陷仅在 RAR 计数器上暴露。
- repro/control 的运行周期、结束 PC 与计数器与 issue 表格完全一致：
  - `repro-fill71.bin`：`HIT GOOD TRAP` pc `0x80000338`，`instrCnt=16505`，`cycleCnt=26857`，`ld_ld_violation=0`（issue 表：26857 cycles，0）。
  - `control-fill70.bin`：`HIT GOOD TRAP` pc `0x80000334`，`instrCnt=16405`，`cycleCnt=30526`，`ld_ld_violation=171`（issue 表：30526 cycles，171）。
- 判定：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`evidence=perf_counter_contrast_with_control`。

## 参考模型

- 模型：`nemu`；路径 `artifacts/references/ready-nemu.so`。
- issue Environment 记录单核 difftest with NEMU。XiangShan `9c53db086a` 与 `f7e05ec27c` 的 ready-to-run 子模块均为 `c5a45bc861b64db88e7048a62f6ed350c75639cf`，其 `riscv64-nemu-interpreter-so` blob SHA256 与包内 `ready-nemu.so` 一致；ready-to-run commit message 记录 NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`。
- 二进制内无独立可读 commit 字符串，无法独立验证 commit，因此记录 `commit_verified=false`、`commit_source=user_supplied_unverified`、`provenance_verified=true`。

## 候选程序与实际执行

- 四个程序四件套均完整，来源为 issue 附件 `vlq-nc-stale-commit.zip` 的 raw BIN 与共享汇编源；附件未提供 ELF，包内 ELF/disasm 由验证过的 `.s` + `link.ld` + `build.sh` 重建（`elf_kind=reconstructed`），四个重建 BIN 与附件原 BIN 逐字节一致。
- 程序来源与差异：
  - `repro-fill71`：单核 FILL=71，来自附件 `repro.S`；A 为 PBMT=NC load，后接 71 条独立 load 使 B 复用 A 的 `lqIdx.value`。
  - `control-fill70`：单核 FILL=70，仅将 `repro.S` 的 `#define FILL 71` 改为 70（等价 `-DFILL=70`）。
  - `repro-2core-fill71`、`control-2core-fill70`：双核镜像，四件套完整但本次未运行（完整波形空间限制，见已知限制）。
- 四件套哈希记录于 `case/programs/programs.json` 与 `run/result.json:programs`：

| 程序 | 文件 | 大小 | SHA256 |
| --- | --- | ---: | --- |
| `repro-fill71` | `case/programs/bin/repro-fill71.bin` | 1092 | `eaee99b21c7f60a6000a4821d7c50166717cf4c33bc2fb392c7c051690d058ec` |
| `repro-fill71` | `case/programs/elf/repro-fill71.elf` | 5888 | `9cd48113444687411e5848faab31f0a048f15a13cc285d06bd6c493eaa4e9e76` |
| `repro-fill71` | `case/programs/disasm/repro-fill71.disasm` | 10791 | `0674e3c50689a425c421b549121e51889fbe9fdd1338b5ec17d82875ee2ce6b9` |
| `repro-fill71` | `case/programs/src/repro-fill71.s` | 4920 | `0d34b270fdab2720e337fa77412451be178f6e954991b7ead38af3431dd928da` |
| `control-fill70` | `case/programs/bin/control-fill70.bin` | 1092 | `017be7d77274e409f44a82ab177960bd472f38dcabeebb7ce616666ba877ca56` |
| `control-fill70` | `case/programs/elf/control-fill70.elf` | 5888 | `fa203bdbce66c69a5b0d78959ec056e832f36cf8e0e34c960cf8ffe16f8537bb` |
| `control-fill70` | `case/programs/disasm/control-fill70.disasm` | 10782 | `d18193e83a161e6ff362b9aca0599e29b91900b6d1638e7c5ab42afb8a3a6d8d` |
| `control-fill70` | `case/programs/src/control-fill70.s` | 4920 | `cf43885ccf08cd4035e4b8f4faeb734bd8939fa2537288bad36771eecc68e6fb` |
| `repro-2core-fill71` | `case/programs/bin/repro-2core-fill71.bin` | 1156 | `2c65661a68819199fd53c1ad148a40f65aa38fa8480d412201c6b6942ba0f4d2` |
| `repro-2core-fill71` | `case/programs/elf/repro-2core-fill71.elf` | 6016 | `6188e0d1adb48782840b760e4be7de847dba22585498abed75ee20765b4504f4` |
| `repro-2core-fill71` | `case/programs/disasm/repro-2core-fill71.disasm` | 11584 | `56ac8771aa2a4f95aa4522bb4ec396cb29bc74265f0b417e4feb272d466fc5a6` |
| `repro-2core-fill71` | `case/programs/src/repro-2core-fill71.s` | 5519 | `e62a98aed7dc3aa14af748063e2ed698b83a45740ba4733cd5e27b078eb2934f` |
| `control-2core-fill70` | `case/programs/bin/control-2core-fill70.bin` | 1156 | `1b6df0fee95da3b2a370b455f535e828abf433abc23e9700dfab6891aaa024ed` |
| `control-2core-fill70` | `case/programs/elf/control-2core-fill70.elf` | 6024 | `861ca4e3e8b0e03f5de709de10ce87012faa24121829e5648bca154f4f19aa95` |
| `control-2core-fill70` | `case/programs/disasm/control-2core-fill70.disasm` | 11575 | `eaa4145fd72314d3bd7914c8c3f6fbe703a7efe3fdb0f9ab72b52e17b02006fb` |
| `control-2core-fill70` | `case/programs/src/control-2core-fill70.s` | 5519 | `d58ace7a6f2cf296af244109e322ac269efbac30b9c70581b468d782fa1b92b1` |

- 构建脚本：`case/programs/src/build.sh`（SHA256 `f74553cdb0250283c9029803944807e7c2f82e7f51bc1ea0a093cc7c5c4f059f`），链接脚本 `case/programs/src/link.ld`（SHA256 `1d43e421196e7b7bb5d3319b5f796b66233fc1ff26e106229851b360f062b574`）；工具链 `clang-19 (Ubuntu clang 19.1.1) + llvm-objcopy-19 + llvm-objdump-19 + riscv64-unknown-elf-gcc 16.1.0 linker (GNU ld 2.42)`；小写 `.s` 显式使用 `-x assembler-with-cpp`；隔离目录重建 BIN 与附件原 BIN 逐字节一致。
- 实际运行 2 次，运行目录 `run/runs/repro-fill71-nemu/` 与 `run/runs/control-fill70-nemu/`，命令：

```bash
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config \
  -i case/programs/bin/repro-fill71.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 400000 \
  --dump-wave-full --wave-path=run/wave_full/repro-fill71-nemu.vcd

artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config \
  -i case/programs/bin/control-fill70.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 400000 \
  --dump-wave-full --wave-path=run/wave_full/control-fill70-nemu.vcd
```

- 两次运行均使用 trace-enabled EMU 生成完整 VCD，未通过 `--extra-arg` 传波形参数，未使用 `-b/-e` 缩短波形窗口；issue 原始命令的 `-C 400000` 保留。EMU 运行内嵌 marker：`Core  0's Commit SHA is: 9c53db086a, dirty: 0`（`run/runs/repro-fill71-nemu/emu.log:27924`、`run/runs/control-fill70-nemu/emu.log:27924`）。

## 运行结果

- `repro-fill71-nemu`：`exit_code=0`，`timed_out=false`，耗时 84.703 秒；`instrCnt=16505`，`cycleCnt=26857`；`outcome=good_trap`，终止事件 `HIT GOOD TRAP`，终止 PC `0x80000338`；`diffs=[]`，`assertions=[]`。
  - `run/runs/repro-fill71-nemu/emu.log:3`：`i 0000000000000064`
  - `run/runs/repro-fill71-nemu/emu.log:5958`：`[PERF ][time= 26862] ... loadQueueRAR: ld_ld_violation, 0`
  - 关键地址（`case/programs/disasm/repro-fill71.disasm`）：A `0x800001c8`（NC load），fill 首/末 `0x800001cc`/`0x800002e4`，B `0x800002f0`，C `0x800002f4`，evict 首 `0x800002f8`，exit trap `0x80000338`。
- `control-fill70-nemu`：`exit_code=0`，`timed_out=false`，耗时 69.348 秒；`instrCnt=16405`，`cycleCnt=30526`；`outcome=good_trap`，终止事件 `HIT GOOD TRAP`，终止 PC `0x80000334`；`diffs=[]`，`assertions=[]`。
  - `run/runs/control-fill70-nemu/emu.log:3`：`i 0000000000000064`
  - `run/runs/control-fill70-nemu/emu.log:5958`：`[PERF ][time= 30531] ... loadQueueRAR: ld_ld_violation, 171`
  - 关键地址（`case/programs/disasm/control-fill70.disasm`）：A `0x800001c8`，fill 首/末 `0x800001cc`/`0x800002e0`，B `0x800002ec`，C `0x800002f0`，evict 首 `0x800002f4`，exit trap `0x80000334`。
- 两程序均执行 100 次迭代并输出 `i 0000000000000064`；差异仅在 B 是否复用 A 的 `lqIdx`：FILL=71 时 RAR `ld_ld_violation=0`，FILL=70 对照恢复为 171。`HIT GOOD TRAP` 仅表示程序按设计结束，程序始终以退出码 0 结束。

## AI 语义复核

- 判定：`matches_issue`（置信度 0.97）；`issue_validity=valid`；`semantic_verdict=matches_issue`；`deterministic_verdict=reproduced`；`evidence=perf_counter_contrast_with_control`。
- 预期：FILL=71 时 NC load A 的迟到数据回发按旧 `lqIdx` 将复用槽位 B 提前标记 committed，`ldWbPtr` 越过 B，LoadQueueRAR 不保留或提前释放较年轻同址 load C，`ld_ld_violation` 为 0；FILL=70 对照不复用槽位，应观察到 171 次 ld-ld violation。
- 实际：repro/control 分别为 0/171，运行周期 26857/30526、PC `0x80000338`/`0x80000334`、instrCnt 16505/16405，与 issue 表格完全一致；difftest 无差异，两者均输出 `i 0000000000000064`。
- 其他解释排除：两程序仅在相同 EMU/配置/参考模型下改变 FILL=71/70（B 是否与 A 复用同一 `lqIdx`）即产生对照差异；RTL 源码机制可完整解释。单核程序按设计以 PERF 计数器暴露缺陷；双核架构级 read-read coherence 现象本次未重跑，不将其作为已实测证据。
- 运行时 RTL 缺陷成立：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`；非构建期/配置/参考模型不匹配问题。

## RTL 分析与最小复现

- 本 issue 附件已提供单核 repro/control 与双核 repro/control 程序；本次直接使用附件程序，未另行构造程序（`constructed=false`）。关键反汇编与关键字：
  - A 为 PBMT=NC load（`ld a1,0(s1)`，地址映射 `0x800001c8`）；其后 FILL 条独立 `ld t6,0(s2)`；B 为依赖 A 数据的 older load（`and t0,a1,zero; add t0,t0,s3; ld a2,0(t0)`，repro `0x800002f0`/control `0x800002ec`）；C 为较年轻同址 load（`ld a3,0(s3)`，repro `0x800002f4`/control `0x800002f0`）；随后 8 条同 set evict load 使 C 可被释放；100 次迭代后 UART 输出 `i <hex>` 并以自定义 EXIT 指令结束。
- 根因位置（RTL commit `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`）：
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala:364`：`s2_enqueue(w)` 对 `s2_req(w).mmio || s2_req(w).nc` 的 NC 首趟无数据 pass 也入队。
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1617`：`io.lsq.ldin.bits.updateAddrValid := !s3_mis_align && (!s3_frm_mabuf || s3_in.isFinalSplit) || s3_exception`，未排除 NC 首趟。
  - `src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:251-258`：`loadWbIndex = io.ldin(i).bits.uop.lqIdx.value`；在 `!need_rep && need_valid && !isvec` 时 `committed(loadWbIndex) := true.B`，未校验槽位仍属于同一 load。
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala:205-209`：数据返回时 `io.ncOut.valid := ...`，`io.ncOut.bits.uop := req.uop`、`lqIdx := req.uop.lqIdx`，把旧 `lqIdx` 带回同一写回逻辑。
  - `src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:138`：`deqLookup = ... allocated(ptr.value) && committed(ptr.value) && ptr =/= enqPtrExt(0)`；`:155` `io.ldWbPtr := deqPtr`。复用槽位被误置 `committed` 后提前出队并推进 `ldWbPtr`。
  - `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala:142`：`hasNotWritebackedLoad = ... isAfter(lqIdx, io.ldWbPtr)`；`:200-205`：`deqNotBlock = !isBefore(io.ldWbPtr, uop(i).lqIdx)`，`allocated(i) && (deqNotBlock || needFlush)` 时释放。`ldWbPtr` 越过 B 后，B 所需检查的较年轻同址 load C 已被释放或不再入队，本应触发的 ld-ld violation 消失。
- 本次未做修复版 EMU 对照；issue 未给出修复 PR 或修复 commit（`fix_commit=null`），根因依据 RTL 源码与波形证据核对。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 的判定依据是 issue 预期的 RAR PERF 计数器对照、运行时 RTL 波形证据与 RTL commit `9c53db086a` 源码机制，不依赖规范性 RISC-V 规则的版本、章节或印刷页核验；因此未调用 `/xs-riscv-manual`，也未创建空的规范记录文件。

## 波形分析

- 完整波形：
  - `run/wave_full/repro-fill71-nemu.vcd`，6,044,807,560 bytes，SHA256 `4cb01431f994620615e8b418762fe511cba192619c61ae669d296646f9d3aa2d`，`complete=true`；
  - `run/wave_full/control-fill70-nemu.vcd`，6,888,879,550 bytes，SHA256 `892370084db9559f94d620eb87dd4d91af89f1bf71d439a8ffaf6777637b2338`，`complete=true`。
  - 完整波形仅用于分析，分析/报告完成后按策略清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver、`manifest.json` 或 `SHA256SUMS`。
- 关键窗口：`run/wave/repro-fill71-nemu_window.vcd`（201,692 bytes，SHA256 `69e205779adc04893fcba2c57a9d00ee00e0643d892eea1ad064051037bfee84`）与 `run/wave/control-fill70-nemu_window.vcd`（234,659 bytes，SHA256 `8eaff56fbae0d399081fec3a49e889ddb3daea4ad0221a52001706a8ffb0928f`），cycles `6545..9545`；清单 `run/wave/wave_manifest.json`。
- 分析工具与结论：wavekit 0.8.3，按 `TOP.clock` 上升沿采样；`report/wave_analysis_report.md` 与 `report/wave_analysis.json` 记录 `status=pass`、`bug_consistency=consistent`（置信度 `high`）。C1/C2/C3/C4/C6 通过；C5（无 trap CSR 更新）与 C7（无自检 RESULT 行）保持 `unknown`。
- 关键波形证据：
  - `repro-fill71`：A（`0x800001c8`）首趟 cycle 6632 `ldin2 lqIdx=3 updateAddrValid=1` 置 `committed[3]`；NC 请求/响应/`ncOut` 过程后，cycle 6684 迟到回写 `ldin2 lqIdx=3 updateAddrValid=1` 再次置位复用槽位 3（cycle 6685），VLQ `ldWbPtr/deqPtr` 于 cycle 6687 由 3 跳到 5，早于 B 自己 cycle 6690 的 `ldin0 lqIdx=3`；ROB cycle 6695 lane5/lane6 提交 B/C。全周期 `LoadQueueRAR.ldLdViolationCount_probe` 无有效脉冲（仅 cycle 0→1 初始瞬态 3→0），与 PERF `ld_ld_violation=0` 一致。
  - `control-fill70`：A 的时间线相同，但 B 使用 `lqIdx=2`，C 已于 cycle 6655 `ldin0 lqIdx=3` 并在 cycle 6656 置 `committed[3]`；cycle 6684 迟到回写仅重写已提交的 C 槽位，B 于 cycle 6690 `ldin0 lqIdx=2` 写回、cycle 6691 提交、cycle 6693 指针由 2 推进到 4。全周期 RAR 计数共 171 个有效脉冲（首脉冲 cycle 6913..6914，末脉冲 cycle 29137..29138），与 PERF `ld_ld_violation=171` 一致。

## 已知限制与未验证项

- 双核程序 `repro-2core-fill71.bin` 与 `control-2core-fill70.bin` 已提供完整四件套，但本次未运行：issue 双核环境为 `f7e05ec27c`、`NUM_CORES=2`、无 difftest，且每次完整 VCD 波形预计约 111 GB，超过当前 NFS 可用空间（约 79–84 GB），未使用 `/dev/shm` 绕过；因此双核 read-read coherence 架构级现象未实测，仅作为 issue 背景说明。
- NEMU 参考库 `artifacts/references/ready-nemu.so` 为用户提供，commit `de1cb67b...` 来自 ready-to-run 子模块 commit message，二进制无可独立读取 commit 字符串，`commit_verified=false`；已核验 blob SHA256 与包内文件一致。
- 原始附件只提供 raw BIN、共享 `.S` 与 `build.sh`，未提供 ELF；包内四个 ELF/disasm 均由 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致，不声称与不存在的原始 ELF 逐字节一致。
- 单核程序仅在 `[PERF] loadQueueRAR: ld_ld_violation` 计数上暴露缺陷，架构寄存器输出与 difftest 无差异；单核未直接观测到架构读读一致性错误，架构影响依据 issue 描述、双核场景说明与 RTL 源码分析。
- 未做修复版 EMU 对照；issue 无修复 commit/PR。
- 波形 C5/C7 因程序以自定义 EXIT 指令结束、无 trap CSR 更新且无自检 RESULT 行保持 `unknown`；未在波形内单列 LoadUnit 内部所有流水级信号，NC 回写与 `ldin` 的对应关系由端口信号与 RTL 源码交叉核对。
- 未进行 RISC-V 规范分析；完整波形按策略清理，仅保留元数据（路径、字节数、SHA256、complete、purged）。
- 隔离 `/dev/shm` 复跑结果以 `validation/reproduce.json` 为准。

## 结论

- `verdict=reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`；`deterministic_verdict=reproduced`。
- 判定依据：单核 repro/control 的周期、PC、instrCnt 与 `ld_ld_violation` 计数（0/171）与 issue 表格完全一致；波形深度追踪证明迟到 NC 回写提前置位复用槽位并推进 `ldWbPtr`，对照 B 不复用槽位则正常回写并产生 171 次冲突脉冲；RTL 源码行号解释完整机制。
- 未进行 RISC-V 规范分析（原因见上节）；完整波形按策略清理；双核程序因波形空间限制未运行，单核程序与对照足以确认运行时 RTL 缺陷；交付包仅包含关键窗口 `run/wave/`、报告与四件套程序。

产物目录：2026_issue_kmhv2/deliver/issue-7029 · [result.json](../run/result.json)
