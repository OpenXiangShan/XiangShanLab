# #6602 vl=0 unit-stride vector loads (vle8/16/32/64.v, masked and unmasked) wrongly set mstatus.VS to Dirty on kunminghu-v2 — residual load path of #6561 · reproduced

## 触发条件合取式

(MinimalConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=f86f50b834c26597426b5ede7c25afaff84d11ce)
∧ (difftest 参考模型为 NEMU)
∧ (privilege mode=M)
∧ (执行 0x80000020 的 vsetivli zero,0,e64,m1,tu,ma)
∧ (vl=0)
∧ (vstart=0)
∧ (执行 0x80000034 的 csrw sstatus,t0 将 sstatus.VS 写为 Clean(10) 且 SD=0)
∧ (执行前 mstatus=0x0000000a00000400)
∧ (执行前 sstatus=0x0000000200000400)
∧ (执行 0x80000038 的 vle64.v v0,(t1))
∧ (基址 t1=0x80001000)
∧ (vle64.v 为 unit-stride vector load，不写任何向量寄存器元素与向量 CSR)
∧ (RTL Rename.scala 未对 vector load 豁免 dirtyVs（isVStore=false 且不在只读指令豁免列表）)
∧ (Rob 提交阶段汇总 info.dirtyVs 生成 dirty_vs 并送 CSR 更新 mstatus.VS)

完整规则：
(MinimalConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=f86f50b834c26597426b5ede7c25afaff84d11ce) ∧ (difftest 参考模型为 NEMU) ∧ (privilege mode=M) ∧ (执行 0x80000020 的 vsetivli zero,0,e64,m1,tu,ma) ∧ (vl=0) ∧ (vstart=0) ∧ (执行 0x80000034 的 csrw sstatus,t0 将 sstatus.VS 写为 Clean(10) 且 SD=0) ∧ (执行前 mstatus=0x0000000a00000400) ∧ (执行前 sstatus=0x0000000200000400) ∧ (执行 0x80000038 的 vle64.v v0,(t1)) ∧ (基址 t1=0x80001000) ∧ (vle64.v 为 unit-stride vector load，不写任何向量寄存器元素与向量 CSR) ∧ (RTL Rename.scala 未对 vector load 豁免 dirtyVs（isVStore=false 且不在只读指令豁免列表）) ∧ (Rob 提交阶段汇总 info.dirtyVs 生成 dirty_vs 并送 CSR 更新 mstatus.VS) ⇒ 按精确跟踪口径 mstatus.VS 保持 Clean(10) 且 SD=0（mstatus=0x0000000a00000400，sstatus=0x0000000200000400）；RTL 缺陷表现为 vle64.v 提交后 mstatus.VS 变为 Dirty(11)、SD=1（mstatus=0x8000000a00000600，sstatus=0x8000000200000600），difftest 报告 mstatus/sstatus 差异并 ABORT

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f86f50b834c26597426b5ede7c25afaff84d11ce`（`kunminghu-v2`）；CONFIG：`MinimalConfig`；NUM_CORES：`1`（issue 未显式给出，按 verified EMU、构建日志与运行日志推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`）；EMU：`artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig`（SHA256 `0588f5b521a747681330b056cb37b2316c6b87e8fa7e2f53a3804378f8660aa2`）
- 结论摘要：在匹配 RTL `f86f50b834` 的 MinimalConfig 1-core EMU 与 NEMU 参考模型下，`poc.elf` 在 `PC 0x80000038` 执行 `vl=0` 的 `vle64.v v0,(t1)` 后，difftest 报告 `mstatus`/`sstatus` 差异（`right=0x0000000a00000400` / `0x0000000200000400`，`wrong=0x8000000a00000600` / `0x8000000200000600`），随后 `ABORT at pc=0xffff2efa24e3c5ae`，`instrCnt=21`、`cycleCnt=1488`，与 issue 给出的差异签名一致；`--no-diff` 运行独立到达 `HIT GOOD TRAP at pc = 0x80000054`（exit B，程序自检确认 VS 变为 Dirty）。波形确认 `cycle=1520` `csrw sstatus` 写入 Clean 后，`cycle=1541` 目标指令提交同拍将 VS 置 Dirty 并置 SD=1。

## 运行结果

- RTL：`f86f50b834c26597426b5ede7c25afaff84d11ce`；`case/issue.json:metadata.rtl_commit`、`case/attachments/issue-6602/description.md` Environment、`artifacts/emulator/build.log` L62 与本次运行日志 L5 marker `Core  0's Commit SHA is: f86f50b834, dirty: 0` 一致。
- CONFIG / NUM_CORES：issue 明确 `CONFIG=MinimalConfig`；NUM_CORES 未显式给出，按 verified MinimalConfig/1-core EMU 索引行、`artifacts/emulator/build.log` 的 `--config MinimalConfig` / `--num-cores 1` 与单 `Core 0` 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 共享 `artifacts/emu/index.json` 在本构建完成前仍标记 `in_progress`；包内 `artifacts/emulator/local_index.json` 记录本次已完成构建的 verified 状态，未修改共享索引或只读 `build/`。
- 参考模型：`artifacts/references/ready-nemu.so`（567,384 字节，SHA256 `7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`）；NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67` 来自 RTL `f86f50b834` 的 ready-to-run 子模块 `5a63554d` 提交说明，库哈希已校验，但二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 程序：`case/programs/elf/poc.elf`（SHA256 `44aa869bc85be35b25bde75ede691ef91f2fe443dd52301147f8ec453d702fb4`），按 issue `source/program-03.S` 与 `description.md` 内联的 `link.ld` 使用 xPack GNU RISC-V Embedded GCC 15.2.0（`-march=rv64gcv -mabi=lp64d`）构建；重建 BIN（SHA256 `fa02fe38fbfa538f2b86d2c0046ef90f917ea1711aaadcb76620e182fe1f84f9`）与反汇编（SHA256 `c2899110547867784ebcc7efa9f8c34a072e27e8ebe0f0857196bbf3503abc4d`）逐字节一致，重建 ELF 仅在偏移 4452-4457 有 6 字节嵌入对象文件名差异，loadable 内容一致。
- 运行命令（包内可移植形式见 `README.md`）：

  ```bash
  artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig \
    -i case/programs/elf/poc.elf \
    --diff artifacts/references/ready-nemu.so \
    --ram-size=256MB -I 100000 -C 100000 \
    --dump-wave-full \
    --wave-path=run/wave_full/poc.elf-nemu.vcd
  ```

- difftest 运行记录：`run/runs/poc.elf-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`duration_seconds=2.289`。
  - `emu.log:L175`：`mstatus different at pc = 0xffff2efa24e3c5ae, right = 0x0000000a00000400, wrong = 0x8000000a00000600`
  - `emu.log:L176`：`sstatus different at pc = 0xffff2efa24e3c5ae, right = 0x0000000200000400, wrong = 0x8000000200000600`
  - `emu.log:L177`：`Core 0: ABORT at pc = 0xffff2efa24e3c5ae`
  - `emu.log:L178`：`Core-0 instrCnt = 21, cycleCnt = 1,488, IPC = 0.014113`
- `--no-diff` 自检运行记录：`run/runs/poc.elf-nodiff/`，`outcome=good_trap`，`exit_code=0`，`duration_seconds=2.452`，`emu.log:L19161`：`Core 0: HIT GOOD TRAP at pc = 0x80000054`，`instrCnt=26`、`cycleCnt=1515`。exit A（`0x80000050`）是 VS 保持 Clean 分支，exit B（`0x80000054`）是 VS 变为 Dirty 分支；本次到达 exit B。
- 触发链（反汇编 `case/programs/disasm/poc.disasm`）：
  - `0x80000020 vsetivli zero,0,e64,m1,tu,ma`（设置 `vl=0`）
  - `0x80000034 csrw sstatus,t0`（写入 VS=Clean）
  - `0x80000038 vle64.v v0,(t1)`（真正触发指令，`target_pc=0x80000038`）
  - `0x80000050` exit A（VS stayed Clean）、`0x80000054` exit B（VS became Dirty）
- 说明：difftest 日志中的 `0xffff2efa24e3c5ae` 是 difftest mismatch / ABORT 报告的 PC，不是程序指令地址；目标 PC 由 issue 描述与反汇编确认为 `0x80000038`，并在波形中确认提交。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：issue 为 open 的有效 `type: bug/reported` 报告，未标记 invalid；差异签名与 issue 完全一致，且 `--no-diff` 独立自检确认 VS 变为 Dirty；与 #6561 同属 XiangShan `dirtyVs` 精确跟踪逻辑的真实运行时精度/difftest 缺陷）
- Issue 期望：`vle64.v` 在 `vl=0` 时不写向量寄存器、不写向量 CSR，按精确跟踪口径 `mstatus.VS` 应保持 Clean(10)、SD=0，预期 `mstatus=0x0000000a00000400`、`sstatus=0x0000000200000400`。
- 实际观察：RTL `f86f50b834` 的 MinimalConfig 1-core EMU 在 `0x80000038` 提交 `vle64.v` 后，difftest 报 `mstatus=0x8000000a00000600`、`sstatus=0x8000000200000600`（差异 `0x8000000000000200` 对应 SD=1 与 VS 0b10→0b11）；`--no-diff` 运行到达 exit B（`0x80000054`）。
- 判定理由：v20260120 明确允许实现随时随地不精确地把 VS 置 Dirty（只是优化），因此不构成 ISA 违背；但该 issue 报告的是 XiangShan 与 NEMU 精确对齐的缺陷，且 RTL 在已有 PR #6570 store 豁免后仍对 vector load 置 `dirtyVs`，故判定为真实 RTL 精度/difftest bug。

## RTL 分析

- `src/main/scala/xiangshan/backend/rename/Rename.scala:369-386 @ f86f50b834`：`dirtyVs` 的计算在 PR #6570 后已识别 `isVStoreUop`/`isVStoreInst`，并仅对 `isVStore && in.bits.vpu.vstart =/= 0.U` 保留 `vectorStateChange`；同时豁免 `vfmv.f.s`、`vcpop.m`、`vfirst.m`、`vmv.x.s`。但 vector load（`vle8/16/32/64.v`）既不是 `isVStore` 也不在只读指令豁免列表中，因此即使 `vl=0`（`vsetivli` 设置）也仍产生 `dirtyVs=true`。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:720-728,835 @ f86f50b834`：提交阶段汇总各提交项的 `info.dirtyVs` 生成 `dirty_vs` 并通过 `io.csr.dirty_vs := GatedValidRegNext(dirty_vs)` 送 CSR；`Rob.scala:728` 的 `resetVstart = dirty_vs && !io.vstartIsZero` 也说明该信号同时承担 `vstart` 复位语义，而 `vl=0` 且 `vstart=0` 时实际上没有向量状态改变。
- `src/main/scala/xiangshan/backend/fu/CSR.scala:1059-1064 @ f86f50b834`：当 `csrw_dirty_vs_state || RegNext(csrio.vpu.dirty_vs)` 为真时，把 `mstatusNew.vs` 置为 `ContextStatus.dirty`、`mstatusNew.sd` 置为 `true` 并写回 `mstatus`，同时影子到 `sstatus`。
- 与 #6561 的关系：PR #6570 / commit `db2a9c26b424ba7733abe11a66db83835548a5a4` 修复了 vector store 路径，但未覆盖 vector load；本 issue 即该残留路径。波形 `cycle=1520` 写入 Clean、`cycle=1541` 目标 `vle64.v` 提交同拍置 Dirty、SD=1，与该 RTL 逻辑完全对应。

## RISC-V 规范依据

- 已完成规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume I v20260120 §31.3.2（手册第 280 页 / PDF 第 299 页）：`When mstatus.VS is set to Initial or Clean, executing any instruction that changes vector state, including the vector CSRs, will change mstatus.VS to Dirty. Implementations may also change mstatus.VS from Initial or Clean to Dirty at any time, even when there is no change in vector state.` 同页 NOTE：`Accurate setting of mstatus.VS is an optimization.`
- Volume I §31.3.7（手册第 286 页 / PDF 第 305 页）：所有向量指令结束时将 `vstart` 复位为 0。
- Volume I §31.5.4（手册第 297 页 / PDF 第 316 页）：`vl=0` 时不会更新任何目标向量寄存器元素（含 tail/agnostic）。
- Volume II §3.1.6.7（手册第 39 页 / PDF 第 46 页；SD 定义第 40 页 / PDF 第 47 页）：实现可选择不精确地跟踪向量状态置脏；`SD=(FS==0b11 OR XS==0b11 OR VS==0b11)`。
- 结论：本次 RTL 的 VS Clean→Dirty 行为属于规范允许的实现定义/不精确跟踪，不构成 ISA 违背；`SD=1` 与 `VS=0b11` 一致。但该行为与 NEMU 精确参考失配，且违背 XiangShan 自身的精确跟踪意图，属于真实 RTL 精度/difftest 缺陷。

## 波形分析

- 使用 wavekit 0.8.3（`VcdReader`）对 difftest 运行的完整波形 `run/wave_full/poc.elf-nemu.vcd`（277,734,876 bytes，SHA256 `259d1bbad307121cafb5a8f3f5a7bbcef8851de0a8c4bd199eccde2ad60bd12f`）执行分析，按 `TOP.clock` 上升沿采样，生成 `run/wave/poc.elf-nemu_window.vcd`（cycles `1375..1542`，time `2750..3084`，40 个选定信号）、`run/wave/text/poc.elf-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4 全部 `pass`，C6 `pass`；C5 `trap_mepc_matches_target` 为 `unknown`（本 issue 无 trap 路径），C7 `uart_matches_run_result` 为 `unknown`（difftest 运行无 `RESULT:` 自检行），均不构成矛盾。
- 目标 PC：`0x80000038`，反汇编为 `02037007 vle64.v v0,(t1)`；波形 cycles `1525..1532`（port 0）与 `1538..1542`（port 7）观察到该 PC 提交。
- 关键证据：`W1/W4` 确认目标 PC 与指令；`cycle=1520` `mstatus=0x0000000a00000400`、`sstatus=0x0000000200000400`（VS=Clean、SD=0）；`cycle=1541` 目标指令最后提交同拍 `mstatus=0x8000000a00000600`（VS=Dirty、SD=1）、`sstatus=0x8000000200000600`，差值 `0x8000000000000200`；C6 核对波形值与 difftest `wrong` 值逐位一致。
- 另有 `--no-diff` 运行完整波形 `run/wave_full/poc.elf-nodiff.vcd`（281,993,740 bytes，SHA256 `243f1100732632f6ef169a0ff343a23c70230817599b028491c2b6ef9eba5593`），已同样完成波形分析并派生 `run/wave/poc.elf-nodiff_window.vcd`（cycles `1375..1570`）；本报告引用其运行日志作为独立自检证据。
- 两份完整波形均在分析/报告完成后从 `run/wave_full/` 自动删除并保留完整 provenance 元数据；deliver 仅包含派生关键窗口 `run/wave/`、事件摘录、`run/wave/wave_manifest.json` 与两份分析报告。

## 结论

在 RTL commit `f86f50b834c26597426b5ede7c25afaff84d11ce`、MinimalConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：`vl=0` 的 `vle64.v` 在 `PC 0x80000038` 提交后使 `mstatus.VS` 由 Clean 变为 Dirty、SD 置 1，difftest 报告 `mstatus different at pc = 0xffff2efa24e3c5ae, right=0x0000000a00000400, wrong=0x8000000a00000600` 与 `sstatus` 对应差异，`ABORT at pc=0xffff2efa24e3c5ae`，`instrCnt=21`、`cycleCnt=1488`，差异签名与 issue 一致；`--no-diff` 运行独立到达 exit B（`0x80000054`）。波形分析 `bug_consistency=consistent`（high）并定位到 `Rename.scala` 的 `dirtyVs` 逻辑（PR #6570 仅修复 store 路径）；规范分析判定 `implementation_defined`（high，不构成 ISA 违背，但属于真实 RTL 精度/difftest 缺陷）。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
