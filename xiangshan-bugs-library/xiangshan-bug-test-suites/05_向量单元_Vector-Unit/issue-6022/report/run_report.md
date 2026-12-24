# #6022 带程序复现 · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `abd0f867a86b66a92d4fc5d3c6d62944725c747f` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f`
参考模型：nemu `e79a6313ecb0`（`commit_verified=false`）

候选程序 1 个 · 实际运行 1 次
- `seeds_221_.elf` 反汇编：`case/programs/disasm/seeds_221_.disasm`

## 触发条件合取式

(RTL 提交 abd0f867a86b66a92d4fc5d3c6d62944725c747f)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (执行指令 vlse64.v v16,(s5),a6)
∧ (指令 PC=0x80001348)
∧ (前序指令 0x8000133c 的 mulhu 将 s5 写为 0xffff)
∧ (vl=8)
∧ (vtype=0x0)
∧ (基址 s5=0xffff)
∧ (步长 a6=0x615d09cf)
∧ (首个元素有效地址 0xffff 未通过平台 PMA 检查)

完整规则：
(RTL 提交 abd0f867a86b66a92d4fc5d3c6d62944725c747f) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (执行指令 vlse64.v v16,(s5),a6) ∧ (指令 PC=0x80001348) ∧ (前序指令 0x8000133c 的 mulhu 将 s5 写为 0xffff) ∧ (vl=8) ∧ (vtype=0x0) ∧ (基址 s5=0xffff) ∧ (步长 a6=0x615d09cf) ∧ (首个元素有效地址 0xffff 未通过平台 PMA 检查) ⇒ 精确触发 load access fault，架构状态为 mcause=5、mepc=0x80001348、mtval=0x000000000000ffff，且不出现无指令提交的挂起

## 运行结果

- `seeds_221_.elf`（elf，source/seed.zip:seeds_221_.elf）× nemu → `diff_mismatch`（退出码 1，`instrCnt=537`，`cycleCnt=26052`）
  - `mstatus` different at `pc=0x008000110c`：right=`0x8000040a00407fa2`，wrong=`0x8000000a004067aa`
  - `mepc` different at `pc=0x008000110c`：right=`0x0000000080001348`，wrong=`0x000000008000133c`
  - `mtval` different at `pc=0x008000110c`：right=`0x000000000000ffff`，wrong=`0x000000004923a657`
  - `mcause` different at `pc=0x008000110c`：right=`0x0000000000000005`，wrong=`0x0000000000000002`

运行证据（`run/runs/seeds_221_.elf-nemu/emu.log`）：
- L5：`Core  0's Commit SHA is: abd0f867a8, dirty: 0`
- L14：`No instruction of core 0 commits for 15000 cycles, maybe get stuck`
- L68：最后提交组位于 `pc=0x8000133c`，`mulhu` 将 `x21`（`s5`）写为 `0x000000000000ffff`
- L94：NEMU 寄存器转储为 `mcause=0x5`、`mepc=0x80001348`、`mtval=0xffff`
- L192-L195：上述四项 CSR 差异
- L197：`Core-0 instrCnt = 537, cycleCnt = 26052, IPC = 0.020613`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：同一 RTL/config/core 与参考模型下，目标向量 load 未触发期望异常且出现无提交挂起，与 issue 描述和评论确认的 vec load hang 完全一致）
- Issue 期望：在 `PC=0x80001348` 执行 `vlse64.v v16,(s5),a6` 且 `s5=0xffff` 时，应精确触发 load access fault（`mcause=5`、`mepc=0x80001348`、`mtval=0xffff`）。
- 实际观察：DUT 在 `pc=0x8000133c` 提交 `mulhu` 写入 `s5=0xffff` 后，15000 cycles 无指令提交；REF 推进一条指令并在 `pc=0x008000110c` 报四项 CSR 差异。DUT 侧仍保留更早 illegal-instruction 异常的状态 `mcause=2`、`mepc=0x8000133c`、`mtval=0x4923a657`。
- 理由：`0x80001348` 在反汇编中确为 `vlse64.v v16,(s5),a6`（编码 `0b0af807`），而 DUT 既未完成该 load，也未产生对应的 load access fault；日志与 issue 的失败 PC 和四项差异逐字段一致。
- 替代解释：无实质替代解释。NEMU 寄存器转储中的随机向量值与 issue 日志不同，但未进入 difftest 差异列表，不影响判定。
  - 证据：L14 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`
  - 证据：L68 `commit pc 000000008000133c inst 0262bab3 wen 1 dst 21 data 000000000000ffff`
  - 证据：L94 `mcause=0x0000000000000005 mepc=0x0000000080001348 mtval=0x000000000000ffff`
  - 证据：L192-L195 四项 CSR mismatch
  - 证据：`80001348: 0b0af807 vlse64.v v16,(s5),a6`

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume I §31.7.2、§31.7.5：`vlse64.v` 的首元素访问地址由 `rs1` 给定，本例为 `s5=0xffff`，必须完成访问或精确报告异常。
- Volume II §3.6、§3.1.14-§3.1.16：平台对非法访问应精确报告 access fault；load access fault 的架构状态应为 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`。
- Volume I §31.17、§31.17.1：向量同步异常必须指向 trapping vector instruction，并保证被报告元素最终前进；DUT 长时间无提交且保留旧异常状态违反该要求。

## 波形分析

- 分析工具：wavekit 0.8.3；完整波形 `run/wave_full/seeds_221_.elf-nemu.vcd`（4,941,147,755 bytes，SHA256 `96075086f9697424cf463dae3337791ad19e3aa41f58d6d1ce2bd3acf58918a0`，`complete=true`）在报告完成后已清理，清理元数据保留在各 JSON 中。
- 交付衍生文件：`run/wave/seeds_221_.elf-nemu_window.vcd`（cycles `9433..11390`，time `18866..22780`）、`run/wave/text/seeds_221_.elf-nemu_events.txt`、`run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（置信度 `high`）。目标 PC `0x80001348` 在 ROB commit-debug PC 信号中出现（cycles `11071-11078`、`11083-11090`）；窗口后期 CSR 仍为 `mcause=2`、`mepc=0x8000133c`、`mtval=0x4923a657`、`mstatus=0x8000000a004067aa`，从未出现 `mcause=5` 或 `mepc=0x80001348`，与日志的 DUT wrong 值逐字段一致，并与 issue 描述的“缺失 load access fault”一致。

## 程序重建验证

- 可回编译源：`case/programs/src/seeds_221_.s`；链接脚本 `case/programs/src/link.ld`；构建脚本 `case/programs/src/build.sh`。
- 构建命令：使用 `<external-toolchain>/xPacks/riscv-none-elf-gcc/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc`（`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh_zkr_zksed_zksh_zkt -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--no-relax -Wl,--build-id=none -T link.ld seeds_221_.s -o seeds_221_.elf`）编译链接，并用 `riscv-none-elf-objcopy --set-section-flags .bss=alloc,load,contents -O binary` 导出 `.bin`。
- 重建一致性：导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `b159c9a95c18025142c408ef11e0dbbe815bf76e8ca544633c572cb9ce39a2f9`）；重建 ELF 因符号表、RISC-V 属性与 `.text` 对齐元数据不同而 SHA256 不同（重建 `005bd09c605a0133c5a74053d2edf5ba6cd31bb63d5054c85479500fb71a45d3`，原 ELF `c30421a3013abb20bc087398e78fbba36b8018a302f06c337b31965207a7ad7a`），已记录为警告。

## 结论

`reproduced`。在 RTL `abd0f867a8`、匹配 `DefaultConfig` 1-core EMU 与 NEMU 参考库下，`seeds_221_.elf` 精确复现了 `vlse64.v` 缺失 load access fault、15000 cycles 无提交以及在 `pc=0x008000110c` 出现的四项 CSR 差异。评论确认该问题由 vec load hang 引起，并已由 PR #6020（`6af73d2b6a`）修复。规范分析判定为 `violation`（`high`），波形一致性判定为 `consistent`（`high`）。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis_report.md](spec_analysis_report.md) · [wave_analysis_report.md](wave_analysis_report.md)
