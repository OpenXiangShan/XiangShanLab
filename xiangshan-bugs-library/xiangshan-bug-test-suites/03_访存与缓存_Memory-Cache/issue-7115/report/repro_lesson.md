# #7115 复现经验：LLPTW l1Hit 缓存 VS-stage pointer 缺少 G-stage 高位范围检查

## 问题模式

- `0485f906d9441563db81a77dd4cfcefdedcd3636` 中，`PageTableCache.scala:709-710` 在读页缓存命中 `l1Hit` 时直接返回缓存的 VS-stage L1 pointer `toFsm.ppn`；`L2TLB.scala:348-357` 将 `l1Hit` 且非 `stage1Hit` 的请求送往 LLPTW。
- `PageTableWalker.scala:1249,1260` 把 LLPTW 的 `ppn` 直接赋给 `io.hptw.req.bits.gvpn`；LLPTW 路径缺少 PTW 请求路径在 `:403/:414` 的 `check_gpa_high_fail` 检查，仅靠读叶 PTE 后的 `isStage1Gpf`（`:920/:926`）检查，无法拦截“pointer 本身 GPA 高位非法”的情况。
- HPTW 在 `:1432/:1437` 用 `getGVpnn(vpn, 2.U, mode = Sv39)` 只索引 Sv39 层级 VPN 位，忽略 GPA/gvpn 高位；`gpaddr=0x20000000000` 实际访存根表地址 `0x80100000`（根索引 0），于是 GPA 2^41 + x 被当作 GPA x 遍历。

## 最小复现设计

- 直接复用 issue 附件三程序：
  - `case/programs/bin/h5_0.bin`：`vsatp=Sv39`、`hgatp=Bare` 第一次 `HLV.D` 故意取 load page fault（cause 13）并把 VS-stage L1 pointer（PPN `0x20000000`，GPA 2^41）缓存；随后 `hgatp=Sv39x4`（VMID 0）并执行 under-fenced `hfence.gvma t0`（t0=无关 guest page `0x80300000>>2`，PC `0x800008ca`）；第二次 `HLV.D`（PC `0x800008ce`）在缺陷 RTL 上不 trap 并返回 `0x5a5a5a5a5a5a5a5a`，NEMU 报 guest-page fault cause 21（`mcause=0x15`、`mtval2=0x8000000200`）。
  - `h5_1.bin`：`hfence.gvma x0,x0` 完整 fence 对照，第二次 `HLV.D` PC `0x800008ca` 正确得到 cause 21，最终 `HIT GOOD TRAP at pc = 0x800008f6`。
  - `h5_2.bin`：`hfence.gvma x0,t0`（VMID 0）完整 fence 对照，第二次 `HLV.D` PC `0x800008cc` 正确得到 cause 21，最终 `HIT GOOD TRAP at pc = 0x800008f8`。
- 镜像预置关键点：`.org 0x800`（GPA `0x800`、HPA `0x80000800`）放叶 PTE `0x200800cf` 映射数据页 GPA `0x80200000`，数据页内容 `0x5a5a5a5a5a5a5a5a`；G-stage 根页表在 HPA `0x80100000`（16 KiB 对齐），根索引 0/16 映射 1 GiB superpage 到 HPA `0x80000000`。
- 附件只给 raw BIN 与共享 `.S`；包内 ELF/disasm 由验证过的 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与附件原 BIN 逐字节一致。工具链 `riscv64-unknown-elf-gcc 16.1.0`。

## 判定经验

- 判定不能只看 under-fenced 说明：`h5_0` 的 `hfence.gvma t0` 确实不满足 §15.3.2 对 `hgatp.MODE` 变更的完整 fence 义务，但 RTL 返回的 `0x5a5a...` 只存在于 GPA `0x80200000` 数据页；该结果既不是旧 Bare 行为也不是合法 Sv39x4 翻译，反而证明实际读取了 GPA `0x800` 预置叶 PTE，违反 §15.5.1 “bits 63:41 must all be zeros, or else guest-page-fault” 强制规则。规范判定把软件 fence 义务（F2 `software_obligation`）与硬件范围检查（F1 `violation`）分开写。
- 完整 fence 对照是排除参考模型/环境问题的关键：同一精确 EMU（`0485f906d9`、`MinimalConfig`、1 core、difftest=1、`--diff artifacts/references/ready-nemu.so`）上 `h5_1/h5_2` 均正确得到 cause 13、21 并 `HIT GOOD TRAP`、`diffs=[]`；只有 `h5_0` under-fenced 路径出现 `0x5a5a...` 与 cause 21 缺失。
- 波形必须追踪到 LLPTW/HPTW/TLB 端口：自动 wave_analyze 的 PC/CSR 启发式会在 `h5_0` 把“未 trap”记为 C5 fail、把 difftest 的 NEMU mstatus 期望与波形 CSR 混比记为 C6 fail；人工 wavekit 采样全部 2771 个采样周期后确认：cycle 2690 `llptw.io_in_bits_ppn=0x20000000`，cycle 2691 `llptw.io_hptw_req_bits_gvpn=0x20000000`，cycle 2696 `hptw.gpaddr=0x20000000000` 但 `io_mem_req_bits_addr=0x80100000`，cycle 2723 `hptw` 响应 `ppn=0x80000 level=2 gpf=0`，cycle 2725 读 `0x80000800`、cycle 2737 得 `0x200800cf`，cycle 2739 请求 `gvpn=0x80200`，cycle 2758 `llptw` 输出 `ppn=0x80000 level=2 gpf=0` 且无 cause 0x15 trap。据此将 R1.C5 保持 `unknown`（缺陷即不 trap），R1.C6 改判 `pass`，wave 一致性 `consistent`/`high`。
- 交付前将 `report/wave_analysis_report.md`、`report/spec_analysis_report.md`、`report/run_report.md` 的证据与 JSON/清单对齐；`run/wave_full/` 完整波形在分析完成后清理，仅保留路径、字节数、SHA256、`complete` 与 purge 元数据，`run/wave/` 派生窗口随包交付。
