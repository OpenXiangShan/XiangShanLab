# #5943 带程序复现 · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `f3cc750109cc2a0ff6c12a920221f1a5a324bc75` · EMU `matched` · `artifacts/emulator/emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75`
参考模型：nemu `e79a6313ecb0`
本次重跑使用同一 RTL commit `f3cc750109` 的 trace-enabled `MinimalConfig` EMU（SHA256 `be249681a901c8bef7d1a691f2e3d75792b4a705daf1c7300e2d3aa9de46bfce`，内嵌 marker `Commit SHA is: f3cc750109, dirty: 0`，支持 VCD 完整波形采集）。

配置说明：EMU 配置 `MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`）；issue 评论中报告者明确使用 `MinimalConfig` 复现，维护者确认该配置会暴露 `sqIdx` 回绕问题，而 `DefaultConfig` 下不复现。

候选程序 1 个 · 实际运行 1 次
- `seeds_894_.elf` 反汇编：`case/programs/disasm/seeds_894_.disasm`

## 触发条件合取式

(RTL 提交 f3cc750109cc2a0ff6c12a920221f1a5a324bc75)
∧ (处理器配置为 MinimalConfig)
∧ (StoreQueueSize=20)
∧ (VSMergeBufferSize=8)
∧ (RV64，XLEN=64)
∧ (执行于 M 模式且 satp=0，禁用地址翻译)
∧ (向量扩展已启用，misa.V=1 且 mstatus.VS≠Off)
∧ (VLEN=128)
∧ (SEW=8，LMUL=2)
∧ (VLMAX=32)
∧ (物理地址 0x19 至 0x31 区间不允许存储访问)
∧ (平台契约：store access fault 上报 faulting 虚拟地址而非固定写零)
∧ (执行 vsse16.v v20,(s3),t4)
∧ (vl=25)
∧ (X(s3)=0x19)
∧ (X(t4)=1)
∧ (指令未使用掩码，vm=1)
∧ (执行前 PC=0x800023dc)
∧ (执行前 vstart=0)
∧ (执行前 medeleg=0，store access fault 在 M 模式处理)
∧ (执行前中断关闭，mstatus.MIE=0 且 mie=0)

完整规则：
(RTL 提交 f3cc750109cc2a0ff6c12a920221f1a5a324bc75) ∧ (处理器配置为 MinimalConfig) ∧ (StoreQueueSize=20) ∧ (VSMergeBufferSize=8) ∧ (RV64，XLEN=64) ∧ (执行于 M 模式且 satp=0，禁用地址翻译) ∧ (向量扩展已启用，misa.V=1 且 mstatus.VS≠Off) ∧ (VLEN=128) ∧ (SEW=8，LMUL=2) ∧ (VLMAX=32) ∧ (物理地址 0x19 至 0x31 区间不允许存储访问) ∧ (平台契约：store access fault 上报 faulting 虚拟地址而非固定写零) ∧ (执行 vsse16.v v20,(s3),t4) ∧ (vl=25) ∧ (X(s3)=0x19) ∧ (X(t4)=1) ∧ (指令未使用掩码，vm=1) ∧ (执行前 PC=0x800023dc) ∧ (执行前 vstart=0) ∧ (执行前 medeleg=0，store access fault 在 M 模式处理) ∧ (执行前中断关闭，mstatus.MIE=0 且 mie=0) ⇒ 允许的架构结果：在 M 模式触发同步异常，mcause=7（store access fault），mepc=0x800023dc，vstart=0（精确向量 trap 锚定首个出错元素），mtval=0x19（首个出错元素 element 0 的地址）

## 运行结果

- `seeds_894_.elf`（elf，source/testcase.zip:seeds_894_.elf）× nemu → `diff_mismatch`（退出码 1，4.63 s，instrCnt=2047，cycleCnt=18342）
  - mtval different at pc=0x0080002328：right=0x0000000000000019，wrong=0x0000000000000031
  - `[31] exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007 <--`
  - `mcause: 0x0000000000000007      mepc: 0x00000000800023dc     mtval: 0x0000000000000019`
  - `Core 0: ABORT at pc = 0x80002328`
  - `Core-0 instrCnt = 2047, cycleCnt = 18342, IPC = 0.111602`
  - 说明：commit trace 最后一条异常为 `vsse16.v v20,(s3),t4`（反汇编 `0x800023dc: 0bd9da27`），此时 `s3=0x19`、`t4=1`、`vl=25`；参考侧 `mtval=0x19`（element 0 地址），DUT 侧 `mtval=0x31`（element 24 地址）。

## RTL 分析

- `StoreQueue.scala@f3cc750109` L108-L127：`StoreExceptionBuffer.selectOldest` 在 `valid.length == 2` 时按 `isAfter(bits(0).uop.sqIdx, bits(1).uop.sqIdx)` 选择较老异常；L130 对 `s2_enqueue :+ reqValid` 递归使用该比较。
- `VSplit.scala@f3cc750109` L488-L489、L496：向量 store 拆分时对每个 flow 计算 `val sqIdx = issueUop.sqIdx + splitIdx` 并写回 `uop.sqIdx`。
- `MinimalConfig` 下 `StoreQueueSize = 20`（见 `run/build_minimal_f3cc750.log` L1954-L1970：`VSMergeBuffer Size: 8`、`StoreQueue: size:20`）；本 case `vl=25` 的向量元素拆分跨过 20 项环形队列边界后，`CircularQueuePtr.isAfter` 不能稳定表示跨回绕的异常先后顺序，导致选择 element 24（地址 `0x31`）而非 element 0（地址 `0x19`）。
- 回归与修复：维护者评论指出问题由 `2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e`（PR #5292）引入；上游 `9045e0633128bd6486859a6bbe97f96633a5da4f`（PR #6108）将比较恢复为 `(robIdx, uopIdx)` 顺序。
- 与 issue 初始猜测的关系：issue 正文怀疑 `VMergeBuffer.scala` 的 `entry.vaddr := vaddr` 覆盖；实际 RTL 中 `VSMergeBuffer` 按 `entryElemIdx` 保留最早元素，跨 flow 排序错误来自 `StoreExceptionBuffer.selectOldest` 的 `sqIdx` 比较。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- Issue 期望：在 PC=0x800023dc 执行 `vsse16.v v20,(s3),t4`（`s3=0x19`、`t4=1`、`vl=25`）时触发 store access fault（`mcause=7`），`mtval` 为首个出错元素地址 `0x19`，不能被较晚元素覆盖为 `0x31`。
- 实际观察：匹配 `f3cc750109` 的 `MinimalConfig` EMU 在 commit trace 最后一条记录 `exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007`；difftest 在 `pc=0x0080002328` 报告 `mtval` 差异，参考侧 `0x19`、DUT 侧 `0x31`，随后 ABORT（`instrCnt=2047`, `cycleCnt=18342`）。
- 理由：异常指令、`mcause`、`mepc` 与 issue 描述一致，唯一差异正是 `mtval` 被较晚向量元素（element 24，`0x31`）覆盖；RTL 中 `StoreExceptionBuffer.selectOldest` 的 `sqIdx` 回绕机制与评论给出的根因直接对应，且上游 PR #6108 的修复正好恢复 `(robIdx, uopIdx)` 比较。
- 替代解释：无；本次使用 issue 原始 ELF、报告者指定 commit `f3cc750109` 和 `MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`），结果与 issue 日志逐字段一致。`DefaultConfig` 不复现与维护者“MinimalConfig 队列数量存在已知问题”的说明一致。
  - 证据：L4: `Core  0's Commit SHA is: f3cc750109, dirty: 0`
  - 证据：L64: `[31] exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007 <--`
  - 证据：L90: `mcause: 0x0000000000000007      mepc: 0x00000000800023dc     mtval: 0x0000000000000019`
  - 证据：L188: `mtval different at pc = 0x0080002328, right = 0x0000000000000019, wrong = 0x0000000000000031`
  - 证据：L189: `Core 0: ABORT at pc = 0x80002328`
  - 证据：L190: `Core-0 instrCnt = 2047, cycleCnt = 18342, IPC = 0.111602`
  - 证据：反汇编 L2367 `80002388: c01cf9d7 vsetivli s3,25,e8,m2,tu,mu`；L2388 `800023dc: 0bd9da27 vsse16.v v20,(s3),t4`
  - 证据：`StoreQueue.scala@f3cc750109` L108-L130、`VSplit.scala@f3cc750109` L488-L496

## 程序重建验证

- 原始附件 `source/testcase.zip` 仅含预编译 `seeds_894_.elf`；已保留 `case/programs/elf/seeds_894_.elf`（SHA256 `b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7`），并从其 LOAD 段导出 `case/programs/bin/seeds_894_.bin`（SHA256 `a23af523a62be6d58e07a8890caabcc234650fdf2e960731556accdd9b6e8d35`）。
- 可回编译源：`case/programs/src/seeds_894_.s`；链接脚本 `case/programs/src/seeds_894_.ld`；构建脚本 `case/programs/src/build.sh`。
- 构建命令：使用 `<external-toolchain>/riscv-toolchain/bin/riscv64-unknown-elf-gcc`（`-march=rv64gcv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh -mabi=lp64d -nostdlib -static -no-pie -mno-relax -Wl,--no-relax -Wl,--build-id=none -T seeds_894_.ld seeds_894_.s -o seeds_894_.elf`）编译链接，并用 `riscv64-unknown-elf-objcopy -O binary` 导出 `.bin`。
- 重建一致性：导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `a23af523a62be6d58e07a8890caabcc234650fdf2e960731556accdd9b6e8d35`）；重建 ELF 因符号表、RISC-V 属性等链接元数据不同，SHA256 为 `1ce6e8e93a0c2dfb846248615754f6c15c32d6d9f38559bc41f8e10410c11336`，原 ELF 为 `b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7`（可加载段内容一致，差异仅为元数据，已记录为警告）。

## 结论

`reproduced`：在 RTL `f3cc750109`、`MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`）EMU 与 NEMU 参考库下，原始附件 `seeds_894_.elf` 精确复现 issue #5943 的 `mtval` 错误：`vsse16.v` 在 `0x800023dc` 正确触发 store access fault，但 `mtval` 为 `0x31` 而非期望的 `0x19`。根因是 `StoreExceptionBuffer.selectOldest` 使用环形 `sqIdx` 排序，在队列回绕后选错最早异常；上游已由 PR #6108（`9045e06331`）修复。

产物目录 `.` · [result.json](../run/result.json)
