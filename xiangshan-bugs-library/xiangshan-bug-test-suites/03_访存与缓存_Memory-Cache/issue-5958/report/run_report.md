# #5958 带程序复现 · reproduced

核心bug:VL merge buffer 在跨页向量 load 对应的 LoadQueueReplay entry 8（同 robIdx=0x4a、uopIdx=0）仍 allocated 时发出 COMMIT 反馈（redirect 下一拍才释放该 entry），触发 LoadQueueReplay 断言使核在 pc=0x80000258 ABORT。

原始 difftest 判定：`reproduced`（assertion）

RTL 提交 `4d1d56db9374d8163c1475e0ebf41265ec85d240` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`
参考模型：nemu `e79a6313ecb0`（`ready-to-run` 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`）
配置说明：issue 评论确认报告者使用 `CONFIG=KunminghuV2Config NUM_CORES=1`。本包使用在隔离工作区按同 commit `4d1d56db93` + `KunminghuV2Config` + `NUM_CORES=1` 重建的 EMU 重跑原始 BIN，在 `pc=0x80000258` 触发同一断言，`instrCnt=5361`、`cycleCnt=7468`、`time=7472`，与 issue 原日志逐项一致。

候选程序 1 个 · 实际运行 1 次
- `kmh-v2-vector-replay-min-poc.bin` 反汇编：`case/programs/disasm/kmh-v2-vector-replay-min-poc.disasm`

## 触发条件合取式

(RTL 提交=4d1d56db9374d8163c1475e0ebf41265ec85d240)
∧ (CONFIG=KunminghuV2Config)
∧ (NUM_CORES=1)
∧ (seed=241027)
∧ (mstatus.VS=Dirty)
∧ (mstatus.MPRV=1)
∧ (mstatus.MPP=S)
∧ (satp.MODE=Sv39)
∧ (vtype 为 e8,m1)
∧ (vl=16)
∧ (执行 vle8.v v8,(a0))
∧ (load 虚拟地址=0x900210ff8)
∧ (执行 vse8.v v8,(a1))
∧ (store 虚拟地址=0x900220ff8)
∧ (起始页内偏移=0xff8)
∧ (访问长度=16 字节)
∧ (访问跨越 4 KiB 页边界)
∧ (LoadQueueReplay entry 8 绑定 robIdx=0x4a、uopIdx=0)
∧ (LoadQueueReplay entry 8 的 vecReplay_8_mbIndex=2)
∧ (VL merge buffer 索引 2 接收该向量 load 的 replay 返回)
∧ (VL merge buffer 对 robIdx=0x4a、uopIdx=0 发出 feedback_1=1 的 COMMIT 反馈)
∧ (level=1 redirect 与 COMMIT 反馈同拍到达 LoadQueueReplay)
∧ (COMMIT 反馈到达同拍 allocated_8=1)

完整规则：
(RTL 提交=4d1d56db9374d8163c1475e0ebf41265ec85d240) ∧ (CONFIG=KunminghuV2Config) ∧ (NUM_CORES=1) ∧ (seed=241027) ∧ (mstatus.VS=Dirty) ∧ (mstatus.MPRV=1) ∧ (mstatus.MPP=S) ∧ (satp.MODE=Sv39) ∧ (vtype 为 e8,m1) ∧ (vl=16) ∧ (执行 vle8.v v8,(a0)) ∧ (load 虚拟地址=0x900210ff8) ∧ (执行 vse8.v v8,(a1)) ∧ (store 虚拟地址=0x900220ff8) ∧ (起始页内偏移=0xff8) ∧ (访问长度=16 字节) ∧ (访问跨越 4 KiB 页边界) ∧ (LoadQueueReplay entry 8 绑定 robIdx=0x4a、uopIdx=0) ∧ (LoadQueueReplay entry 8 的 vecReplay_8_mbIndex=2) ∧ (VL merge buffer 索引 2 接收该向量 load 的 replay 返回) ∧ (VL merge buffer 对 robIdx=0x4a、uopIdx=0 发出 feedback_1=1 的 COMMIT 反馈) ∧ (level=1 redirect 与 COMMIT 反馈同拍到达 LoadQueueReplay) ∧ (COMMIT 反馈到达同拍 allocated_8=1) ⇒ 对应 LoadQueueReplay entry 已释放，不触发 LoadQueueReplay 断言且程序正常完成

## 运行结果

- `kmh-v2-vector-replay-min-poc.bin`（raw，`kmh-v2-vector-replay-issue.tar.gz:attachments/bin/kmh-v2-vector-replay-min-poc.bin`）× nemu → `assertion`（退出码 1）
  - `Assertion failed at .../LoadQueueReplay.sv:22765.`
  - `Core 0: ABORT at pc = 0x80000258`
  - `Core-0 instrCnt = 5361, cycleCnt = 7468, IPC = 0.717863`
  - `vector load, should not have replay entry 8 when commit or flush.`

## EMU 配置与构建验证

- Issue 要求：XiangShan `4d1d56db9374d8163c1475e0ebf41265ec85d240`、`KunminghuV2Config`、1 core（见 `case/comments.md`）。
- 共享 `build/` 中同 commit 的 EMU 为 `DefaultConfig`，不满足配置要求，未作为最终复现证据。
- 为满足严格配置一致性，在隔离 `/dev/shm` 工作区从精确 commit 重建 `KunminghuV2Config` / 1 core EMU（共享 `build/` 未改动），构建退出码 0。
- 构建日志证据：`artifacts/emulator/build.log` L1 `=== start`、L2 `HEAD=4d1d56db93...`、L7 `--config KunminghuV2Config ... --num-cores 1 ... --enable-difftest`、L140 `FPGASoC cores: 1`、L398 `enableCHI: true`、L2462 `=== make complete`。
- 构建产物：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`（SHA256 `750e105f1c5fe64f450efa435765ea9068962e1d794f1012194179ce8050cb8f`），内嵌 marker `4d1d56db93, dirty: 0`；`artifacts/emulator/difftest_profile.json` 记录 `numCores=1` 与 `--config KunminghuV2Config`。
- 该 EMU 重跑原始 BIN 后，PC、instrCnt、cycleCnt、错误时间均与 issue 原日志一致，`config_match=true`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- Issue 期望：带 Sv39 地址翻译的向量 byte load/store 序列不应触发 `LoadQueueReplay` 断言；根因指向 VL merge buffer commit/flush 反馈与 `LoadQueueReplay` 残留 replay entry 的生命周期处理。
- 实际观察：原始 BIN 在 seed `241027`、NEMU 参考库与 `4d1d56db93`（`KunminghuV2Config`，1 core）EMU 下于 `pc=0x80000258` 触发 `LoadQueueReplay.sv:22765` 的 `vector load, should not have replay entry 8 when commit or flush.` 断言，随后 ABORT（`instrCnt=5361`, `cycleCnt=7468`，退出码 1）。
- 理由：失败断言文本、ABORT PC、`instrCnt` 与 `cycleCnt` 与 issue 原始日志完全一致，且直接落在 issue 描述与参考补丁所指向的 `LoadQueueReplay` 向量 load commit/flush 反馈路径上。
- 替代解释：无已知替代解释；当前 EMU 的 commit、CONFIG、核数、seed 与参考模型均与 issue 报告一致，失败签名与周期/指令计数完全匹配。
  - 证据：L5: `Core  0's Commit SHA is: 4d1d56db93, dirty: 0`
  - 证据：L10: `Assertion failed at .../LoadQueueReplay.sv:22765.`
  - 证据：L12: `Core 0: ABORT at pc = 0x80000258`
  - 证据：L13: `Core-0 instrCnt = 5361, cycleCnt = 7468, IPC = 0.717863`
  - 证据：L18: `vector load, should not have replay entry 8 when commit or flush.`

## 程序重建验证

- 原始附件 `kmh-v2-vector-replay-issue.tar.gz` 提供预编译 raw BIN 与完整源码树；已保留原始 `case/programs/bin/kmh-v2-vector-replay-min-poc.bin`（SHA256 `be312ebce2e5e091d4938e3742d19f6df5c3a95165a5dfcad9f59a782336d34e`）和源码 `case/programs/src/{Makefile,README.md,linker.ld,main.c,start.S}`。
- 保留 ELF `case/programs/elf/kmh-v2-vector-replay-min-poc.elf` 由附件源码通过原 `Makefile` 构建，与源码构建输出逐字节一致（SHA256 `ecaac421bc57f6fab2c8c5946acf9c8e5c345728be4b314538ccd1b96c8e5636`）。
- 可回编译源：`case/programs/src/kmh-v2-vector-replay-min-poc.s`；链接脚本 `linker.ld`；构建脚本 `build.sh`（使用 `riscv64-unknown-linux-gnu-gcc`，工具链前缀由 `case/programs/src/Makefile` 的 `TOOLCHAIN_PREFIX` 配置；参数 `-march=rv64gc -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -static -Wl,--build-id=none -Wl,-Tlinker.ld`）。
- 重建一致性：`build.sh` 导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `be312ebce2e5e091d4938e3742d19f6df5c3a95165a5dfcad9f59a782336d34e`）；重建 ELF 因 `.rodata`/`.comment`/符号表等链接元数据不同，SHA256 为 `02edef05d190a15bcdd14e6c1b76eac7b9f686b8c67c98dd188bf18ccba48ef1`，与保留 ELF 不同，已记录为警告。

## 结论

`reproduced`：在 RTL `4d1d56db9374d8163c1475e0ebf41265ec85d240`（`KunminghuV2Config`，1 core）EMU 与 `ready-to-run` NEMU 参考库下，使用 issue 原始 `kmh-v2-vector-replay-min-poc.bin` 和 seed `241027` 稳定复现 issue #5958 的 `LoadQueueReplay` 断言：`vector load, should not have replay entry 8 when commit or flush.`，ABORT 于 `pc=0x80000258`（`instrCnt=5361`，`cycleCnt=7468`）。issue 附件中的参考补丁保留了针对同一反馈路径的释放方向，本次未修改 RTL。

产物目录 `.` · [result.json](../run/result.json)
