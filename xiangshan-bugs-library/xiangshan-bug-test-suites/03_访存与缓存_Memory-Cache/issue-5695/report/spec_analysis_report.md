# #5695 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`（推荐性条款未被遵循）
- 置信度：`medium`（原文为 NOTE 内 `should`，非 `must` 强制条款）
- 对应运行证据：`run/runs/repro_mmio_misaligned.bin-selfcheck/emu.log`、`run/runs/repro_mmio_misaligned.bin-selfcheck/result.json`、`report/wave_analysis_report.md`
- 静态证据：`src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1331-1335`、`src/main/scala/xiangshan/mem/lsqueue/LoadMisalignBuffer.scala:515-522`、`src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:403,492`（RTL commit `ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec`）

## 规范依据

- 手册版本：RISC-V Privileged Architecture, v20260120 Official Release, `edition_status=latest_verified`，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=76
- 卷/章节：Volume II (Privileged Architecture) §3.6.7 Idempotency PMAs
- 页码：手册印刷第 69 页 / PDF 第 76 页
- 规范原文：
  > Non-idempotent regions might not support misaligned accesses. Misaligned accesses to such regions should raise access-fault exceptions rather than address-misaligned exceptions, indicating that software should not emulate the misaligned access using multiple smaller accesses, which could cause unexpected side effects.
- 规范要求：非幂等区域可能不支持非对齐访问；对这类区域的非对齐访问应（should）触发 access-fault 异常而不是 address-misaligned 异常，提示软件不要用多次更小访问模拟非对齐访问，以免产生意外副作用。

## 行为对比

- Issue/架构期望：对非幂等（MMIO/uncacheable I/O，PMA c=0）区域的非对齐 load 触发 `loadAccessFault`（mcause=5）而不是 `loadAddrMisaligned`（mcause=4）；非对齐 store 触发 `storeAccessFault`（mcause=7）而不是 `storeAddrMisaligned`（mcause=6）。
- 运行时观察（精确匹配 RTL EMU `ea1c3d0e`、DefaultConfig、1 core）：
  - 地址 0x20000001 位于 DefaultConfig PMA 区间 `[0x20000000,0x30010000)`，配置为 r=1、w=1、c=0，即非幂等/uncache 区域；M 模式 satp=0 下无地址转换副作用。
  - 0x80000038 处的 `lw x5,0(x19)`（4 字节非对齐 load）触发异常，trap handler 记录 `mcause=4`、`mtval=0x20000001`。
  - 0x80000054 处的 `sw x5,0(x19)`（4 字节非对齐 store）触发异常，trap handler 记录 `mcause=6`、`mtval=0x20000001`。
  - UART 输出 `RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 MTVAL=0000000020000001 0000000020000001 TRAPS=0000000000000002 FLAGS=0000000000000001 0000000000000000 0000000000000001 0000000000000000 STATUS=0000000000000000`（LOAD_AM=1、LOAD_AF=0、STORE_AM=1、STORE_AF=0），程序随后在 0x8000021c 触发平台 good trap 正常结束。
- 实际 RTL 行为（静态与运行时一致）：
  - `LoadUnit.scala:1331-1335` 对 `(s2_out.isMisalign || s2_out.isFrmMisAlignBuf) && s2_uncache && !s2_isvec` 置位 `loadAddrMisaligned`；
  - `LoadMisalignBuffer.scala:515-522` 在 uncache 拆分 load 响应时置位 `loadAddrMisaligned`；
  - `StoreUnit.scala:403` 对 `s1_out.mmio && s1_in.isMisalign` 置位 `storeAddrMisaligned`；`:492` 对 `s2_actually_uncache` 的非对齐 store（非 vector）置位 `storeAddrMisaligned`。
- 偏差与证据：RTL 对被标识为 mmio/uncache 的非对齐访问选择了 address-misaligned 异常，与 §3.6.7 NOTE 推荐的 access-fault 异常方向相反；运行时日志、UART RESULT 行、反汇编与波形分析互相一致。

## 判定与推理

- v20260120 当前编号为 §3.6.7（issue 文本引用的 §3.6.1 为旧版编号）；该段文字位于 NOTE 中且使用 `should`，属于推荐性要求而非 `must` 级强制要求。
- 已检视 RTL 与运行时行为明确偏离该推荐方向，因此判定 `violation`；置信度记为 `medium`，以反映其 NOTE/`should` 的非强制性质。
- 上游修复 PR #5700（`fix(LoadUnit): raise af for unalign access on MMIO region`，`cfd6b14`，仅存在于 kunminghu-v3，且只修复 load 侧并说明 store 侧后续另行修复）表明维护者接受该缺陷方向，但该修复未进入 `origin/kunminghu-v2`。
- 该行为由正式版（`latest_verified` v20260120）Privileged 手册 §3.6.7 的 NOTE 给出推荐，非 draft；准确性上应表述为“未遵循推荐”，而不是“违反强制规范”。若将 NOTE/`should` 视为非约束性建议，则属于实现与推荐不一致。

## 覆盖范围与未确认项

- 已核对章节：Privileged Architecture v20260120 §3.6.7 Idempotency PMAs（印刷页 69 / PDF 页 76）。
- 已核对运行证据：`run/runs/repro_mmio_misaligned.bin-selfcheck/emu.log`、`run/runs/repro_mmio_misaligned.bin-selfcheck/result.json`、`report/wave_analysis.json`。
- 未核对 / 保留项：issue 未给出精确 commit 与 NUM_CORES（已记录推断）；构造程序与 reconstructed ELF 非原始附件；采用 selfcheck（`--no-diff`），无外部 Spike/NEMU 参考模型；异常 cause 数值以 issue/RTL 与运行时实测 mcause=4/6 为准；规范段落为 NOTE 内 `should` 推荐措辞。

## 参考

- RISC-V Privileged Architecture v20260120 PDF（§3.6.7，印刷第 69 页 / PDF 第 76 页）：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=76
- Issue #5695：https://github.com/OpenXiangShan/XiangShan/issues/5695
- 上游修复 PR #5700：https://github.com/OpenXiangShan/XiangShan/pull/5700
- 结构化结果：`report/spec_analysis.json`
