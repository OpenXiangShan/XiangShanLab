# #7212 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；输入为 `run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`（完整波形，分析后已按生命周期清理，元数据保留）。自动窗口摘录与派生波形位于 `run/wave/`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000015c`（`ld t3,0(a0)`，C1 跨页 load）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro-misaligned-pbmt-selfcheck_window.vcd`（cycles `8258..9838`）
- 完整波形：`run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`（2,882,067,968 bytes，SHA256 `0814f4abb3196f54f0d02c9123717aa2d19ba021d4041badc3f2376efdbc7329`，`complete=true`；分析/报告完成后清理并保留元数据，不进入 deliver）
- 结论：波形直接确认 issue 描述的缺陷机制。跨页非对齐 load/store 的 head 位于 PMA 页且无异常，tail 位于 PBMT=NC 页且在 S2/S3 产生 `AddrMisaligned`（cause 4/6）；LoadUnit/StoreUnit 异常地址选择器仅在 head 有异常时选择 head.fullva，否则选择 tail `in.fullva=0x2000`，导致 `exceptionFullva`/`exceptionInfo.vaddr` 为 `0x2000`，最终提交 `mtval=0x2000`。对照 C5 在 head 自身异常时得到 `0x2ffd`，C6/C7 page-fault 得到 `0x4000`，C8 无 trap。

## 方法与覆盖范围

- Reader/tool：wavekit `0.8.3`，VCD reader；自动分析读取 64 个显式信号（PC/CSR/UART），深层追踪额外读取 `inner_LoadUnit_0`/`inner_StoreUnit_0` S0–S3 的显式信号集合（见 `report/wave_analysis.json:covered.signals`）。未使用 `TOP.**` 通配，不加载未声明信号。
- 时钟与采样：`TOP.clock`，`posedge`，事件周期按波形周期索引记录。
- 程序：`repro_misaligned_pbmt.bin`；全波形覆盖 run 结束的全部 19,887 个采样周期（EMU 报告 `cycleCnt=19831`）。
- 时间窗口：自动关键窗口 cycles `8258..9838`，time `16516..19676`；深层事件实际集中在 cycles `8780..9560`。
- 信号层级：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_LoadUnit_0`、`inner_StoreUnit_0`；CSR 为 `TOP.SimTop.endpoint.csr.*` 与 `hcsr.*`；UART 为 `TOP.SimTop.difftest_uart_out_ch/valid`。
- 输入证据：`run/runs/repro-misaligned-pbmt-selfcheck/emu.log`、`run/runs/repro-misaligned-pbmt-selfcheck/result.json`、`case/programs/disasm/repro_misaligned_pbmt.disasm`、`report/wave_analysis.json`。

## 架构可见状态与运行结果

- EMU：`artifacts/emulator/emu-47611becf66bebe8e48856b1accb5993ba71ff23`，commit `47611becf66bebe8e48856b1accb5993ba71ff23`，config `DefaultConfig`，1 core，trace `vcd`。
- 运行命令：`--no-diff -C 30000 --dump-wave-full --wave-path=run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`。参考模型对比被显式关闭（`reference=null`，`diffs=[]`）；本包不以 difftest 分叉作为判据，而以上述架构 CSR/UART 与程序期望对照。
- 运行结果：`good_trap`，exit 0，duration 92.046s，`instrCnt=1885`，`cycleCnt=19831`，`HIT GOOD TRAP at pc = 0x80000324`；运行期 marker `Core 0's Commit SHA is: 47611becf6, dirty: 0`。
- UART 输出（波形 `[uart output]` 与 `emu.log` 一致）：
  - `C1 04 00002000`
  - `C2 06 00002000`
  - `C3 04 00002000`
  - `C4 06 00002000`
  - `C5 04 00002ffd`
  - `C6 0d 00004000`
  - `C7 0f 00004000`
  - `C8 deadbeefcafebabe 0000000000000000`
  - `E 000`
- CSR 关键提交事件（来自 `run/wave/text/repro-misaligned-pbmt-selfcheck_events.txt`）：
  - `cycle=8857`: `mcause=0x4, mepc=0x8000015c, mtval=0x2000, mstatus=0x40a00000800, privilegeMode=0x3`
  - `cycle=8939`: `mcause=0x6, mepc=0x80000188, mtval=0x2000`
  - `cycle=9020`: `mcause=0x4, mepc=0x80000194, mtval=0x2000`
  - `cycle=9102`: `mcause=0x6, mepc=0x800001a0, mtval=0x2000`
  - `cycle=9183`: `mcause=0x4, mepc=0x800001ac, mtval=0x2ffd`
  - `cycle=9264`: `mcause=0xd, mepc=0x800001b8, mtval=0x4000`
  - `cycle=9346`: `mcause=0xf, mepc=0x800001c4, mtval=0x4000`
  - `cycle=9538`: `mcause=0x9, mepc=0x80000200, mtval=0x0`（程序末尾 `ecall`）

## 逐案例深层因果追踪

以下列出的周期为 VCD 采样周期；内部信号来自完整波形中 LoadUnit/StoreUnit 作用域。说明：内部 `uop_pc` 信号与架构 `mepc` 观察到固定 +2 偏移（例如内部 `0x8000015e` 对应 `mepc=0x8000015c`），因此指令定位一律使用 `mepc`、反汇编和 ROB/LQ/SQ 索引，不把内部 `uop_pc` 当作架构 PC。LoadUnit/StoreUnit S4 的 `io_unalignConcat` 是把 head 保持给 S3 的接口；VCD 路径为 `s3.io_unalignConcat_*`。StoreUnit 输出 `Sc` 行中部分未导出的 `robIdx` 字段显示为 0，本报告不以该 0 作为 ROB 索引证据，而使用 `Sr`/`Se` 与 S3 `io_pipeIn_bits_uop_robIdx_value`。

### C1（ld 0x1ffd，`mepc=0x8000015c`）

| cycle | 证据 |
| --- | --- |
| 8845 | LoadUnit S0 head `v/f=0x1ffd/0x1ffd, uh=1, rob=42`；同一周期 `io_unalignTail_valid=1`，tail `v/f=0x2000/0x2000, rob=42` |
| 8846 | S1 head `0x1ffd/0x1ffd, uh=1, rob=42`；S0 进入 tail `0x2000/0x2000, uh=0, rob=42` |
| 8847 | S3 `inV=1` head `rob=42 v/f=0x1ffd/0x1ffd uh=1 hexc=0 c4/6=0/0`。注意 L3 侧 `io_pipeIn_bits_hasException` 未导出，head 无异常由 head 自身的 `exceptionVec_4/6=0`、`s4HeadHasException=0` 与最终被选中的 tail `in.fullva` 共同确认。 |
| 8848 | S3 `inV=1` tail `rob=42 v/f=0x2000/0x2000 uh=0 hexc=0 c4/6=1/0`；`outV=1 out(rob=42 v/f=0x1ffd/0x1ffd hexc=0 c4/6=0/0)`；`ex4=1 excFullva=0x2000`；`Lc vaddr=0x1ffd fullva=0x1ffd rob=42 hexc=0 c4=0`；`Lq pc=0x8000015e rob=42 v/f=0x1ffd/0x2000 c4=1`；`Le rob=42 vaddr=0x2000 c4=1 vne=1` |
| 8854 | `REDIR lu=1 su=1` |
| 8857 | CSR 提交 `mcause=0x4, mepc=0x8000015c, mtval=0x2000` |

机制结论：tail `0x2000` 因 PBMT=NC 在 S3 产生 cause 4；head `0x1ffd` 无异常。`exceptionFullva` 选择 tail 的 `in.fullva=0x2000`，经 `lqWrite.fullva` 和 `exceptionInfo.vaddr` 传给 CSR。

### C2（sd 0x1ffd，`mepc=0x80000188`）

| cycle | 证据 |
| --- | --- |
| 8928 | S3 `inV=1` head `rob=53 v/f=0x1ffd/0x1ffd uh=1 hexc=0 c6=0` |
| 8929 | S3 `inV=1` tail `rob=53 v/f=0x2000/0x2000 uh=0 hexc=1 c6=1`；`outV=1 out(rob=0 v/f=0x1ffd/0x1ffd hexc=0 c6=0)`；`Sc vaddr=0x1ffd fullva=0x1ffd hexc=0 c6=0 vne=1` |
| 8930 | `Sr rob=53 dbgV=0x1ffd c6=1`；`Se rob=53 vaddr=0x2000 c6=1 vne=1` |
| 8936 | `REDIR lu=1 su=1` |
| 8939 | CSR 提交 `mcause=0x6, mepc=0x80000188, mtval=0x2000` |

机制结论：StoreUnit 的 ROB 写回侧（`stout_toRob.debugInfo.vaddr`）保留 head `0x1ffd`，但异常信息侧（`exceptionInfo.vaddr`）选择 tail `0x2000`，最终 `mtval=0x2000`。

### C3（lh 0x1fff，`mepc=0x80000194`）

| cycle | 证据 |
| --- | --- |
| 9010 | S3 `inV=1` head `rob=63 v/f=0x1fff/0x1fff uh=1 hexc=0 c4/6=0/0` |
| 9011 | S3 `inV=1` tail `rob=63 v/f=0x2000/0x2000 uh=0 hexc=0 c4/6=1/0`；`outV=1 out(rob=63 v/f=0x1fff/0x1fff hexc=0 c4/6=0/0)`；`ex4=1 excFullva=0x2000`；`Lc vaddr=0x1fff fullva=0x1fff rob=63 hexc=0 c4=0`；`Lq pc=0x80000196 rob=63 v/f=0x1fff/0x2000 c4=1`；`Le rob=63 vaddr=0x2000 c4=1 vne=1` |
| 9020 | CSR 提交 `mcause=0x4, mepc=0x80000194, mtval=0x2000` |

### C4（sh 0x1fff，`mepc=0x800001a0`）

| cycle | 证据 |
| --- | --- |
| 9091 | S3 `inV=1` head `rob=73 v/f=0x1fff/0x1fff uh=1 hexc=0 c6=0` |
| 9092 | S3 `inV=1` tail `rob=73 v/f=0x2000/0x2000 uh=0 hexc=1 c6=1`；`outV=1 out(rob=0 v/f=0x1fff/0x1fff hexc=0 c6=0)`；`Sc vaddr=0x1fff fullva=0x1fff hexc=0 c6=0 vne=1` |
| 9093 | `Sr rob=73 dbgV=0x1fff c6=1`；`Se rob=73 vaddr=0x2000 c6=1 vne=1` |
| 9099 | `REDIR lu=1 su=1` |
| 9102 | CSR 提交 `mcause=0x6, mepc=0x800001a0, mtval=0x2000` |

### C5 对照：NC head 自身有异常时选择 head.fullva

| cycle | 证据 |
| --- | --- |
| 9173 | S3 `inV=1` head `rob=83 v/f=0x2ffd/0x2ffd uh=1 hexc=0 c4/6=1/0`；`ex4/6=1/0 excFullva=0x2ffd` |
| 9174 | S3 `inV=1` tail `rob=83 v/f=0x3000/0x3000 uh=0 hexc=0 c4/6=0/0`；`outV=1 out(rob=83 v/f=0x2ffd/0x2ffd hexc=1 c4/6=1/0)`；`Lc vaddr=0x2ffd fullva=0x2ffd rob=83 hexc=1 c4=1`；`Lq pc=0x800001ae rob=83 v/f=0x2ffd/0x2ffd c4=1`；`Le rob=83 vaddr=0x2ffd c4=1 vne=1` |
| 9183 | CSR 提交 `mcause=0x4, mepc=0x800001ac, mtval=0x2ffd` |

机制结论：当 head（`s4Head`）自身 `hasException=1` 时，`exceptionFullva` 选择 `s4Head.fullva=0x2ffd`，报告正确有效 VA；这排除了“实现总是报告 tail VA”的替代解释。

### C6/C7 对照：page-fault 报告引发 fault 的尾页部分地址

| cycle | 证据 |
| --- | --- |
| 9254 | LoadUnit S3 head `rob=93 v/f=0x3ffd/0x3ffd uh=1 hexc=0 c4=0` |
| 9255 | LoadUnit S3 tail `rob=93 v/f=0x4000/0x4000 uh=0 hexc=0 c4/6=0/0`；`outV=1 out(rob=93 v/f=0x3ffd/0x3ffd hexc=0)`；`excFullva=0x4000`；`Lc vaddr=0x3ffd fullva=0x3ffd rob=93 hexc=0`；`Lq pc=0x800001ba rob=93 v/f=0x3ffd/0x4000 c4=0`；`Le rob=93 vaddr=0x4000 vne=1` |
| 9264 | CSR 提交 `mcause=0xd, mepc=0x800001b8, mtval=0x4000` |
| 9335 | StoreUnit S3 head `rob=103 v/f=0x3ffd/0x3ffd uh=1 hexc=0 c6=0` |
| 9336 | StoreUnit S3 tail `rob=103 v/f=0x4000/0x4000 uh=0 hexc=1 c6=0`；`outV=1 out(rob=0 v/f=0x3ffd/0x3ffd hexc=0 c6=0)`；`Sc vaddr=0x3ffd fullva=0x3ffd hexc=0 c6=0` |
| 9337 | `Sr rob=103 dbgv=0x3ffd c6=0`；`Se rob=103 vaddr=0x4000 c6=0 vne=1` |
| 9346 | CSR 提交 `mcause=0xf, mepc=0x800001c4, mtval=0x4000` |

### C8 对照：PMA→PMA 跨页与对齐 NC 访问，无额外 trap

| cycle | 证据 |
| --- | --- |
| 9398 | C7 trap 返回 S-mode（`privilegeMode=0x1`）；此后至 `ecall` 之前无 `mcause/mepc/mtval` trap 更新 |
| 9415 | C8 跨页 head `0xffd` → tail `0x1000`（`Ls0 head ... io_unalignTail_bits_vaddr=0x1000`；StoreUnit S0 同样拆分） |
| 9425 | LoadUnit S3 tail `rob=115 v/f=0x1000/0x1000 uh=0 hexc=0 c4/6=0/0`；out head `rob=115 v/f=0xffd/0xffd hexc=0`；`Lq pc=0x800001f6 rob=115 v/f=0xffd/0x1000 c4/6=0/0` |
| 9538 | 仅程序末尾 `ecall`：`mcause=0x9, mepc=0x80000200, mtval=0x0`；UART `C8 deadbeefcafebabe 0000000000000000` |

C8 的第二个输出 `s2=0` 是诊断观察（初始内存写入为 `0x5566778899aabbcc`），issue/上游程序未断言 `s2`；本报告仅记录该诊断值，不将其作为本 issue 的缺陷证据。

## 前端与 redirect/提交路径

- 目标 PC `0x8000015c` 在 decode/rename 出现：decode `cycle=8447..8452`，rename `cycle=8610..8617`，与 `case/programs/disasm/repro_misaligned_pbmt.disasm` 的 `0x8000015c: ld t3,0(a0)` 对应（W1/W4）。
- 异常后前端 redirect 由后端异常/重定向驱动；波形在 `cycle=8854`（C1）、`8936`（C2）、`9099`（C4）、`9343`（C7）记录到 `lu=1 su=1` redirect，随后约 3 个周期 CSR trap 提交（`8857/8939/9102/9346`）。这证明 trap 提交前存在乱序/推测执行后的 redirect 取消，且 CSR 写入与正确指令 `mepc` 对齐。
- 波形中还可见较年轻/重复尝试（如 `cycle=8801..8802` 的早期 spec C5、重新取指后的最终提交 `cycle=9173..9183`）；最终架构状态只取最后一次 redirect 后的提交，与 UART/CSR 一致。未把推测尝试当作最终结果。

## Bubble/背压检查与限制

- 目标 head/tail 在 S0–S3 的 valid 逐周期推进（例如 C1 `Ls0 cycle=8845 head+tail → Ls1 8846 head → Ls2 8847 head → L3 8848 tail`；C2 `S1..S3 8928..8929` 等），未观察到目标访问在 S0–S3 之间出现长时间无 valid 的停顿。
- 限制：所选 VCD 中 LoadUnit/StoreUnit 的 S1–S4 通用管道只导出 `io_pipeIn_valid`/`io_pipeOut_valid`，未导出每个通用边界的 `ready`；只有少量 ready 信号（如 S0 `io_unalignTail_ready`、`io_replay_ready`、`io_ldcacheReq_ready` 等）可选读取。因此不能从本 VCD 严谨统计全局 `ready && !valid` bubble 数，也不把缺少 ready 推定为无背压。已核对目标访问的 valid 推进与 redirect 取消，未发现与缺陷相关的异常停顿。

## 信号来源与状态机（FSM）说明

- 信号来源：自动 W1–W4 读取顶层时钟、CSR、decode/rename/ibuffer PC 与 UART；深层追踪读取 `inner_LoadUnit_0.s0/s1/s2/s3`、`inner_StoreUnit_0.s0/s1/s2/s3` 的显式 `io_pipeIn/io_pipeOut/io_unalignTail/io_unalignConcat/io_exceptionInfo/io_lqWrite/io_stout_toRob/io_redirect_valid` 字段（完整列表见 `report/wave_analysis.json:covered.signals`）。所有符号均在加载前显式声明；未导出信号（5 个）已记录在分析日志中并避免使用。
- FSM：所选 stage 作用域未导出独立 FSM/状态寄存器（如 `state`/`fsm`）；LoadUnit/StoreUnit 为固定 valid 阶段流水线加 redirect 过滤，异常地址选择是组合逻辑（`Mux`）。因此本报告不虚构内部状态机编号，只以阶段 valid、exceptionInfo、lqWrite、stout_toRob 与 CSR 提交证据推断因果链。

## XiangShan RTL 对照（commit `47611becf66bebe8e48856b1accb5993ba71ff23`）

仓库相对路径：`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`、`src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`。

LoadUnit S3 异常地址选择（L1431/L1449/L1456-1459）：
```scala
val vaddr = Mux(s4HeadValid, s4HeadVAddr, in.vaddr)
val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
val exceptionVaNeedExt = Mux(s4HeadValid && s4HeadHasException,
  s4Head.tlbException.get.vaNeedExt, in.tlbException.get.vaNeedExt)
```
`exceptionFullva` 写入 `lqWrite.fullva`（L1587）和 `exceptionInfo.vaddr`（L1703）。当 head 无异常（`s4HeadHasException=false`）且 tail 因 `am` 触发 cause 4 时，选择 `in.fullva`（tail 的 4 KiB 对齐地址 `0x2000`），与波形 D1/D3 完全一致。

LoadUnit NC 非对齐判定（L947-958）：
```scala
val am = !in.align.get && accessType.isScalar() && isNC && !pmpUnaccessable
exceptionVec(loadAddrMisaligned) := TraceRTLDontCareValue(am)
```
StoreUnit S3 异常地址选择（L762-769）：
```scala
val headValid = io.unalignConcat.valid
val head = io.unalignConcat.bits
val headHasException = headValid && head.hasException.get
wbData.fullva := Mux(headHasException, head.fullva, in.fullva)
wbData.hasException.get := hasException || headHasException
wbData.tlbException.get := Mux(headHasException, head.tlbException.get, in.tlbException.get)
```
`wbData.fullva` 经 delayPipe 到 `sxData`（L796），`io.exceptionInfo.bits.vaddr := sxData.fullva`（L834），与波形 D2/D4 的 `exceptionInfo.vaddr=0x2000` 而 `stout_toRob.debugInfo.vaddr=0x1ffd/0x1fff` 一致。S0/S1 拆分在 LoadUnit L599/L616/L662-677、StoreUnit L377-389；S4 把 head 通过 `io.unalignConcat`（`io.unalignConcat.valid := io.pipeIn.get.valid; io.unalignConcat.bits := io.pipeIn.get.bits`）传给 S3，对应波形 `s3.io_unalignConcat_*`。
StoreUnit NC 非对齐判定（L639-657）：
```scala
val am = !align && isScalar && isNC && !pmpInaccessible
hasException = in.hasException.get || af || am
exceptionVec(storeAddrMisaligned) := am
```

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000015c 来源：cli:--target-pc；issue/description 也给出该失败 PC |
| C3 target_pc_in_disasm | `pass` | 反汇编 `0x8000015c: 00053e03 ld t3,0(a0)` |
| C4 target_pc_in_waveform | `pass` | decode/rename 多个周期观察到 0x8000015c（30 个自动事件，另见 D1） |
| C5 trap_mepc_matches_target | `pass` | cycle 8857 `mcause=0x4, mepc=0x8000015c, mtval=0x2000` |
| C6 reported_actual_matches_waveform | `pass` | issue/日志 C1–C4 实际 `mtval=0x2000` 与波形 CSR `cycle=8857/8939/9020/9102` 一致；C5 `0x2ffd` 与 C6/C7 `0x4000` 也与 CSR 一致 |
| C7 uart_matches_run_result | `pass` | 波形 `[uart output]`（C1..C8/E 000）与 `emu.log`/`result.json` 一致 |

### 未验证项

- 通用 S1–S4 pipeIn/pipeOut 只导出 valid，未导出每个边界对应的 ready；无法从本 VCD 独立统计 ready&&!valid 的全局 bubble 数，仅能报告目标 head/tail 的逐周期 valid 推进与 redirect 取消。
- 所选 stage scope 中未导出专用 FSM/state 寄存器；流水线为 valid 阶段加 redirect 过滤结构，报告不对未导出状态做推断。
- C8 的 s2 诊断值（0）未被 issue/gist 断言且未调查，不作为缺陷证据；issue 仅断言 s1 与 0 次 trap。
- 未直接实测委派 S-mode/VS-mode 的 stval/vstval、Sv48/Sv57、AMO/向量访问与 PMP access-fault 组合。

## 矛盾与未覆盖

- 矛盾：未发现。issue 描述的机制、预期/实际 UART、CSR mtval、内部 exceptionInfo.vaddr 与 RTL 逻辑一致。
- 未覆盖：仅当前选中程序与 Sv39 PMA/PBMT NC 跨页场景；深层追踪依赖 VCD 中导出的有限信号；完整波形不随交付包分发。
- 关键窗口为选定信号的派生 VCD（wavekit 生成），不是对完整 FST/VCD 的二进制截断。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 完整波形元数据：`run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`，`bytes=2882067968`，`sha256=0814f4abb3196f54f0d02c9123717aa2d19ba021d4041badc3f2376efdbc7329`，`complete=true`，`delivery_included=false`。
- 派生窗口元数据：`run/wave/repro-misaligned-pbmt-selfcheck_window.vcd`（503,796 bytes，SHA256 `80e3b58ae8132f72d236d130591bfcfdd9db6492ec7b63255e7826f0e2689fc0`）；文本摘录 `run/wave/text/repro-misaligned-pbmt-selfcheck_events.txt`；清单 `run/wave/wave_manifest.json`。

## 备注

- 波形分析使用 wavekit 0.8.3；时钟 TOP.clock，posedge 采样。
- 内部 uop_pc 与架构 mepc 的 +2 偏移仅作为信号观察说明，不作为缺陷声明。
- 报告与 JSON 使用包内相对路径，不含开发者绝对路径。
