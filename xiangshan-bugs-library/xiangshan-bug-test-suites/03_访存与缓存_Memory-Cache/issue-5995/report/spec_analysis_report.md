# #5995 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/hlvx-pma-xperm-riscv64-xs-nemu/emu.log`、`case/programs/src/main.c`、`case/programs/disasm/hlvx-pma-xperm-riscv64-xs.disasm:147`、`case/issue.json`

本案在匹配 RTL 提交 `4d1d56db9374d8163c1475e0ebf41265ec85d240` 的 `XSNoCTopConfig` trace-enabled EMU 上复现：PoC 将目标页配置为 `R=1, W=1, X=0` 的最终 PMA 区域后执行 `HLVX.WU`，实际未触发任何异常并返回了页内数据 `0xc33ca55a`；规范要求 HLVX 的最终 supervisor physical memory attributes 同时授予 execute 与 read 权限，并应触发 load access fault。该行为构成对 Volume II §15.3.1 的明确违背。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II (Privileged Architecture), v20260120 Official Release
- URL：`https://docs.riscv.org/reference/isa/v20260120/`

### Volume II §15.3.1 Hypervisor Virtual-Machine Load and Store Instructions

- 卷/章节：Volume II §15.3.1 Hypervisor Virtual-Machine Load and Store Instructions
- 页码：手册第 168 页 / PDF 第 175 页
- 规范原文：
  > Instructions HLVX.HU and HLVX.WU are the same as HLV.HU and HLV.WU, except that execute permission takes the place of read permission during address translation. That is, the memory being read must be executable in both stages of address translation, but read permission is not required. For the supervisor physical address that results from address translation, the supervisor physical memory attributes must grant both execute and read permissions. (The supervisor physical memory attributes are the machine’s physical memory attributes as modified by physical memory protection, Physical Memory Protection, for supervisor level.)
- 规范要求：HLVX 在地址翻译阶段以 execute 替代 read 检查；而在最终 supervisor physical address 上，PMA（含 PMP 修改）必须同时授予 execute 与 read 权限。

- 卷/章节：Volume II §15.3.1（异常类型）
- 页码：手册第 168 页 / PDF 第 175 页
- 规范原文：
  > Although HLVX instructions’ explicit memory accesses require execute permissions, they still raise the same exceptions as other load instructions, rather than raising fetch exceptions instead.
- 规范要求：HLVX 权限失败应表现为普通 load 类异常（load access fault），而不是 fetch 异常。

### Volume II §3.7.1 Physical Memory Protection

- 卷/章节：Volume II §3.7.1 Physical Memory Protection
- 页码：手册第 72 页 / PDF 第 79 页
- 规范原文：
  > Attempting to execute a load, load-reserved, or cache-block management instruction which accesses a physical address within a PMP region without read permissions raises a load access-fault exception.
- 规范要求：PMP 的 R/W/X 权限按访问类型检查；缺少所需权限时应触发相应 access-fault 异常。对 HLVX 而言，§15.3.1 进一步要求最终物理属性同时具备 execute 与 read。

## 行为对比

- Issue/架构期望：程序把 `target_page` 配置为 4 KiB NAPOT PMA 区域，属性为 `R=1, W=1, X=0`，然后执行位于 `0x800001fe` 的 `HLVX.WU a0,(a1)`（word `0x6835c573`）。由于缺少最终 PMA 的 execute 权限，应产生 `mcause=5`（load access fault）、`mtval=0x80002000`、`trap_count=1`，且不返回 `target_page` 中的数据；修复后的 PoC 应打印 `hlvx-pma-xperm pass` 并进入 `HIT GOOD TRAP`。
- 实际 RTL 行为：`run/runs/hlvx-pma-xperm-riscv64-xs-nemu/emu.log` 记录 `trap_count=0 mcause=0 mtval=0x0 mtval2=0x0 htval=0x0 hlvx=0xc33ca55a`，随后打印 `FAIL hlvx bypassed PMA execute permission`，以 `HIT BAD TRAP at pc = 0x800002ca` 结束。`0xc33ca55a` 正好是 `target_page` 初始化的四个字节 `5a a5 3c c3`，证明 HLVX 实际完成了读取。
- 偏差与证据：`case/programs/src/main.c` 将 PMA 配置字写为 `PMA_C | PMA_A_NAPOT | PMA_W | PMA_R`，其中未包含 `PMA_X`；`case/programs/disasm/hlvx-pma-xperm-riscv64-xs.disasm:147` 确认目标指令为 `HLVX.WU`。RTL 未执行最终 PMA execute 检查，直接把读取结果返回给通用寄存器，属于规范禁止的权限绕过。

## 判定与推理

- 根据 Volume II §15.3.1，HLVX 除了在地址翻译阶段使用 execute 权限替代 read 权限外，在最终 supervisor physical address 上仍要求物理属性同时授予 execute 与 read 权限。目标区域 `X=0, R=1`，缺少 execute，因此必须拒绝访问。
- 规范同时要求 HLVX 以普通 load 异常形式报告权限失败。本次既未触发 `mcause=5`，也未阻止数据返回，直接违反这两项要求。
- PoC 使用的是 XiangShan 自定义 PMA CSR（`0x7c0`/`0x7c8`），而不是标准 PMP 条目。因此 §3.7.1 的 PMP 路径未被独立覆盖；但 §15.3.1 明确把 PMP 包含在最终 supervisor PMA 中，且本案的 PMA 属性本身已足以判定违规。
- 不存在“实现定义”或“允许忽略”的例外：HLVX 是特权架构定义的显式内存访问，不能被实现当作无权限检查的普通 load。因此 `is_rtl_bug=true` 与规范判定 `violation` 一致。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.3.1（权限替换与最终物理属性检查、异常归类）与 §3.7.1（PMP 权限语义）。
- 未核对 / 待确认：未运行完整架构合规套件；未单独配置标准 PMP 条目或开启 VS/G 阶段翻译；未验证其它 HLVX 宽度（`HLVX.HU`）与 M-mode/HS-mode 组合；未独立复验上游修复源码。

## 参考

- Volume II v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=175`、`#page=79`
- Issue：`https://github.com/OpenXiangShan/XiangShan/issues/5995`
- RTL：XiangShan `4d1d56db9374d8163c1475e0ebf41265ec85d240`，`XSNoCTopConfig` trace-enabled EMU（packaged under `artifacts/emulator/`）
