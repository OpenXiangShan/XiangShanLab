# #7305 复现经验：软件预取清除 PBMT=NC 导致 L1D 污染与 MMIO 非法 AcquireBlock

## 现象签名

- `prefetch-nc-dram.bin` + NEMU difftest：`t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`，`ABORT at pc=0x80000d04`，`instrCnt=1,706, cycleCnt=10,121`（`run/runs/prefetch-nc-dram.bin-nemu/emu.log` L187–L189）。
- 同程序 `--no-diff`：`NC_VAL=deadbeefcafebabe`、`ALIAS_VAL=1111222233334444`、`ALIAS_LAT=0xd`、`TRAPS=0`、`miss_req_prefetch_allocate=1`、`s2_prefetch_accept=1`、`HIT BAD TRAP`（`run/runs/prefetch-nc-dram.bin-nodiff/emu.log` L1–L6、L4867、L5336/5406/5476、L27928–27929）。
- `prefetch-nc-mmio.bin`：`BEFORE_PREFETCH` 后触发 `DCacheWrapper.scala:1718 assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ || _))`（emu.log 打印 `DCache.sv:2031`，issue 表格记为 `DCache.sv:2032`），`ABORT at pc=0x800005c0`，`instrCnt=540, cycleCnt=6,054`（`run/runs/prefetch-nc-mmio.bin-nodiff/emu.log` L1、L8–L15）。
- 对照签名：`control-io-dram.bin` 打印 `ALIAS_VAL=deadbeefcafebabe`、`ALIAS_LAT=0x3f`、`HIT GOOD TRAP`；`control-io-mmio.bin` 打印 `BEFORE_PREFETCH`、`TRAPS=0`、`HIT GOOD TRAP at pc=0x80000dcc`；二者 `miss_req_prefetch_allocate=0`、`s2_prefetch_accept=0`。

## 定位要点

- 关键 RTL 差异在 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`（RTL commit `f2145ad6dd`）：
  - `LoadUnit.scala:1037`：`s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf`，软件预取会把 PBMT=NC 清掉；
  - `LoadUnit.scala:1038`：`s1_out.mmio := Pbmt.isIO(s1_pbmt)`，PBMT=IO 不受 `!s1_prf` 影响，因此 IO 对照行为不同；
  - `LoadUnit.scala:1237-1242`：`s2_actually_uncache` 依赖 `s2_in.nc || s2_in.mmio`，NC 被清后为 false；`s2_uncache` 因 `!s2_prf` 为 false；
  - `LoadUnit.scala:1555`：`io.dcache.s2_kill := ... || s2_actually_uncache || s2_kill` 不为真，预取 miss 不被 kill。
- 波形精确证据（wavekit 0.8.3 `VcdReader`，`TOP.clock` 上升沿，`time=2×cycle`）：
  - `prefetch-nc-dram.bin-nodiff`：c6739 s1 `s1_pbmt=1`、`s1_sw_prf=1`；c6740 s2 `s2_in_r_nc=0`、`s2_actually_uncache=0`、`io_dcache_s2_kill=0`、`io_dcache_resp_bits_miss=1`、`s2_paddr=0x80030100`；c6741 missQueue/A 通道 `opcode=6`、`address=0x80030100`；c6792 `mainPipe.io_prefetch_flag_write_valid=1`、`idx=4`、`way_en=8`；c10167 别名 load `io_dcache_resp_bits_miss=0`、`s2_hit_access=1`、`s2_tag_match=1`、`data=0x1111222233334444`。
  - `prefetch-nc-mmio.bin-nodiff`：c6105 s1 `s1_pbmt=1`；c6106 s2 `s2_actually_uncache=0`、`io_dcache_s2_kill=0`、`s2_paddr=0x38000100`；c6107 missQueue/A 通道 `opcode=6`、`address=0x38000100`，随后断言。
  - `control-io-dram.bin-nemu`：c6748 s1 `s1_pbmt=2`；c6749 s2 `s2_in_r_mmio=1`、`s2_actually_uncache=1`、`io_dcache_s2_kill=1`、`io_lsu_s2_mq_nack=1`；c6750 无 MSHR 分配与 `io_mem_acquire_valid`；c10201 别名 load 正常 miss 后 refill 读回 `0xdeadbeefcafebabe`。
- 规范依据（RISC-V Manual v20260120 Official Release）：Privileged §12.8 Svpbmt（手册 p141 / PDF p148，Table 43；p142 / PDF p149 别名一致性）；Unprivileged §20.4.2.2（p102 / PDF p121）、§20.6.3（p107–108 / PDF p126–127）、§20.7.7（p111 / PDF p130）。PBMT=NC 覆盖 PMA，预取 HINT 不得破坏该属性或缓存一致性。

## 可复用构造经验

- 构造最小对照时只改 PTE.PBMT：NC（1）复现缺陷，IO（2）作为必须通过的对照；两者使用同一物理页和同一别名访问序列，能直接排除程序与参考模型问题。
- 预取指令可直接用 `.word 0x00356013`（`prefetch.w`）编码；用 `ld`/`st` 访问同一物理地址的两个虚拟别名（PBMT=NC 与 PBMT=PMA），通过先预取、再经 NC 别名 store 新值、最后经 cacheable 别名 load 的顺序观察陈旧值。
- MMIO 场景将同一物理页映射到 CLINT 地址（`0x38000100` 附近），预取后若未被 kill 会在 DCacheWrapper A 通道触发 `PmemRanges` 断言；因此可直接以断言/ABORT 作为判据，无需等待自检输出。
- raw BIN 复现需先用验证过的 `.s` 与 `link.ld` 重建 ELF/BIN，并确认重建 BIN 与附件逐字节一致；使用 xPack `riscv64-unknown-elf-gcc 15.2.0` + `objcopy`，`-march=rv64gc_zifencei_zicsr -mabi=lp64d`。
- 波形深度追踪应按 `valid && ready/fire` 周期解释流水线，不要把 PC 寄存器保持周期误当成指令驻留；本次 prefetch 在 s1/s2/s3 分别以 c6739/c6740/c6741 有效，stale load 以 c10166/c10167/c10168 有效。
- `prefetch-nc-dram.bin-nemu` 的 difftest 报告 PC `0x80000d04` 与 emu.log 中实际陈旧 load 提交 PC `0x80000bf8` 不同；波形目标应选实际产生错误值的 load PC，并在 `run_targets` 与 warnings 中保留两个 PC 的关系。
- 深度追踪时注意 `io_refill_req_*`、`io_data_readline_*`、`io_prefetch_flag_write_*` 属于 `mainPipe` 而非 `missQueue`/`ldu_2` 作用域；先核对信号作用域再引用，避免跨模块同名信号混淆。
