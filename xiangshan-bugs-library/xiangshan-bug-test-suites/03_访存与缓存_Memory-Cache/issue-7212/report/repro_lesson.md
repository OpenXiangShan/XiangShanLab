# #7212 复现经验

- 精确匹配 EMU 是前提：必须同时匹配 RTL commit `47611becf66bebe8e48856b1accb5993ba71ff23`、`DefaultConfig` 和 `NUM_CORES=1`；`artifacts/emulator/build.log` 与运行期 marker 均确认 `SHA=47611becf6, dirty: 0`。
- issue 无原始可执行附件时，可基于 issue 指向的 gist 源程序构造最小自检程序：保留原 8 个 case 和 Sv39/PBMT/PMP 场景，增加 UART 输出与 `E 000` 后 `HIT GOOD TRAP` 退出；`case/programs/src/build.sh` 需从链接后的 ELF 提取 `.text.init`，并在输出目录内运行 objdump，才能得到跨目录逐字节一致的重建 BIN/ELF/disasm。
- 缺陷触发条件要写成合取式：跨 4 KiB 页的非对齐标量 load/store + head 为 PMA 页（无异常）+ tail 为 PBMT=NC 页（触发 cause 4/6）时，LoadUnit/StoreUnit 在 S3 因 `s4HeadHasException`/`headHasException=false` 选择 tail 的 `in.fullva=0x2000`；C5（head 自身异常）与 C6/C7（page-fault）对照可排除选择逻辑的一般性错误。
- 波形追踪应读取显式信号：`inner_LoadUnit_0.s3` / `inner_StoreUnit_0.s3` 的 `io_pipeIn_bits_*`、`exceptionVec_4/6`、`exceptionFullva`、`io_exceptionInfo_bits_vaddr`、`io_lqWrite_bits_fullva`、`io_stout_toRob_bits_debugInfo_vaddr` 与 `s3.io_unalignConcat_*`；head 无异常由 head 的 exception 位与最终选择 tail `in.fullva` 证明，不能依赖 VCD 未导出的 `pipeIn_bits_hasException`。
- 不要把内部 `uop_pc` 当架构 PC：本包中内部 `uop_pc` 与 `mepc` 存在固定 +2 偏移；指令定位应使用 `mepc`、`case/programs/disasm/repro_misaligned_pbmt.disasm`、ROB/LQ/SQ 索引和 CSR 提交周期。
- 规范结论先查最新正式版：v20260120 Volume II §3.1.16（印刷页 52 / PDF 59）明确 cause 4/6 的 `mtval` 必须为 faulting virtual address，仅 access-fault/page-fault/hardware-error 才用“引发 fault 部分访问 VA”，因此 `0x2000` 对 cause 4/6 构成 violation，而 C6/C7 page-fault 的 `0x4000` 合规。
- 清理完整波形前保留 tombstone：`run/wave_full/repro-misaligned-pbmt-selfcheck.vcd` 仅分析期间存在，写入报告后由 `purge_full_waves.py --require-run-report --verify-sha256` 清理；交付包仅保留 `run/wave/` 派生窗口与事件文本。
