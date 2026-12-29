### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2 kunminghu-v3

### Describe the bug

In `L2TLB`, internal `L2TlbPrefetch` requests (`source == 2`) are excluded from `tlbCounter` and never enter `MissQueue`, yet `cache.io.resp.ready` still routes a prefetch that misses both L0 and L1 (`!hit && !l1Hit && isFirst && !isHptwReq`) to `mq_arb.io.in(0).ready`.

When `MissQueue` is full (`40/40`, `mq_arb.io.in(0).ready == 0`) with its head entry waiting on `LLPTW`, three consecutive `L2TlbPrefetch` requests fill all three `PtwCache` stages, hold `cache.io.resp.ready = 0` and `cache.io.req.ready = 0`, and permanently block `arb2` and `MissQueue.io.out`. Even after all six `LLPTW` entries finish their memory reads and become idle, `MissQueue` can never dequeue and the core deadlocks permanently.

#### Root cause

- `tlbCounter` counts only L1 demand ports (`L2TLB.scala:189-202` on `kunminghu-v2`, `:231-244` on `kunminghu-v3`), while `L2TlbPrefetch` enters `arb2` directly (`L2TLB.scala:292-297` / `v3:294-299`) with `cache.io.req.bits.isFirst = true.B` (`L2TLB.scala:358` / `v3:387`).
- `mq_arb.io.in(0).valid` drops prefetches via `!from_pre(...)`, but `cache.io.resp.ready` omits `!from_pre(...)` on the `(bypassed || isFirst)` branch:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:311-317 (kunminghu-v2)
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:319-325 (kunminghu-v3)
  val mq_arb = Module(new Arbiter(new L2TlbWithHptwIdBundle, 2))
  mq_arb.io.in(0).valid := cache.io.resp.valid && !cache.io.resp.bits.hit &&
    !from_pre(cache.io.resp.bits.req_info.source) && !cache.io.resp.bits.isHptwReq && // hptw reqs are not sent to missqueue
    (cache.io.resp.bits.bypassed || (
      ((((!cache.io.resp.bits.toFsm.l1Hit && !toFsm_toLLPTW) || toFsm_toPTW) || cache.io.resp.bits.toFsm.stage1Hit) && !cache.io.resp.bits.isHptwReq && (cache.io.resp.bits.isFirst || !ptw.io.req.ready)) // send to ptw, is first or ptw is busy;
      || (((cache.io.resp.bits.toFsm.l1Hit && !toFsm_toPTW) || toFsm_toLLPTW) && !llptw.io.in.ready) // send to llptw, llptw is full
    ))
```

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:366-372 (kunminghu-v2)
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:395-401 (kunminghu-v3)
  cache.io.resp.ready := MuxCase(mq_arb.io.in(0).ready || ptw.io.req.ready, Seq(
    (!cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw.io.req.ready,
    (cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw_resp_arb.io.in(HptwRespArbCachePort).ready,
    cache.io.resp.bits.hit -> outReady(cache.io.resp.bits.req_info.source, outArbCachePort),
    ((toFsm_toLLPTW || (cache.io.resp.bits.toFsm.l1Hit && !toFsm_toPTW)) && !cache.io.resp.bits.bypassed && llptw.io.in.ready) -> llptw.io.in.ready,
    (cache.io.resp.bits.bypassed || cache.io.resp.bits.isFirst) -> mq_arb.io.in(0).ready
  ))
```

#### Deadlock sequence (verified in waveform on default `XiangShan.ini`)

1. **Block `MissQueue.io.out` on `LLPTW`**: Six `L2TlbPrefetch` requests with warm L1 / cold L0 PTEs fill all 6 `LLPTW` slots; an `l1Hit` ITLB request (`D0`) enqueues at the head of `MissQueue` (`isLLptw = 1`), holding `MissQueue.io.out` stalled while `LLPTW` is full.
2. **Fill `MissQueue` to `40/40`**: A 2 MiB superpage walk (`P1`) enters `PTW` while 19 Wave-1 accesses inside `P1` enqueue behind `D0`. When `P1` completes, the superpage response frees all 20 DTLB `PTWNewFilter` slots while Wave 1 stays in `MissQueue`. Wave 2 then issues 20 accesses under a cold L1 PTE, driving `tlbCounter` and `MissQueue` to `40/40` (`mq_arb.io.in(0).ready = 0`).
3. **Lock `PtwCache` with 3 prefetches**: Three `L2TlbPrefetch` requests spawned by Wave 2 fill `PtwCache` stages `0..2` (`t = 9707` on `kunminghu-v2`, `t = 14701` on `kunminghu-v3`). The exiting stage-2 prefetch has `source = 2, hit = 0, l1Hit = 0, isFirst = 1, isHptwReq = 0`, so it takes `(bypassed || isFirst) -> mq_arb.io.in(0).ready` (`0`), stalling both `cache.io.resp.ready = 0` and `cache.io.req.ready = 0`.
4. **Permanent deadlock**: All six `LLPTW` entries finish their DRAM reads and return to idle (`t = 10229` on `kunminghu-v2`, `t = 15157` on `kunminghu-v3`), yet `MissQueue` waits for `cache.io.req.ready` while `PtwCache` waits for `mq_arb.io.in(0).ready`. Commit halts permanently (`cache.out_blocked = 110,294` on V2 / `105,300` on V3 through cycle `120,000`).


### Expected behavior

An `L2TlbPrefetch` missing both L0 and L1 should be dropped without stalling `PtwCache` when `MissQueue` is full, and `l2tlb_pf_pos.bin` should finish with `HIT GOOD TRAP`.


### Environment

- `kunminghu-v2`: `b9764a813920b83b3e93794ea1b592835b3adad9` (`difftest` `9c8bd2b004`, `ready-to-run` `d7c4ecac0f`), `KunminghuV2Config`, `NUM_CORES=1`, Verilator 5.052 (`clang++` 21.1.8), DRAMSim3 (`DRAMsim3-1d2a9bf6da8e050d975ef2669c42faa93943f489`, default `configs/XiangShan.ini`, `libdramsim3.a` built with `cmake -DCOSIM=1`):
  ```bash
  make sim-verilog CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 WITH_DRAMSIM3=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 WITH_DRAMSIM3=1 EMU_THREADS=8 EMU_TRACE=fst
  ```
- `kunminghu-v3`: `0028c75b86`, `NUM_CORES=2`, `WITH_DRAMSIM3=1`, default `configs/XiangShan.ini`:
  ```bash
  make emu NUM_CORES=2 WITH_DRAMSIM3=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[l2tlb-prefetch-missqueue-full-deadlock.zip](https://github.com/user-attachments/files/36926142/l2tlb-prefetch-missqueue-full-deadlock.zip)

Attachment: `l2tlb-prefetch-missqueue-full-deadlock.zip` (`repro.S`, `build.sh`, `README.md`, `SHA256SUMS`, and prebuilt `*.bin`).

```bash
unzip l2tlb-prefetch-missqueue-full-deadlock.zip -d repro && cd repro
sh build.sh   # optional: rebuilds all three images and verifies SHA256SUMS
mkdir -p dramsim3_out

# Positive (deadlocks permanently)
./build/emu -i l2tlb_pf_pos.bin -C 120000 --diff ./ready-to-run/riscv64-nemu-interpreter-so --stuck-check=50000 \
  --dramsim3-ini "$DRAMSIM3_HOME/configs/XiangShan.ini" --dramsim3-outdir dramsim3_out
./build/emu -i l2tlb_pf_pos.bin -C 120000 --no-diff \
  --dramsim3-ini "$DRAMSIM3_HOME/configs/XiangShan.ini" --dramsim3-outdir dramsim3_out

# Controls: warm Wave-2 L1 PTE (ctl_l1) or keep MissQueue <= 39 (ctl_39)
for img in l2tlb_pf_ctl_l1.bin l2tlb_pf_ctl_39.bin; do
  ./build/emu -i "$img" -C 120000 --diff ./ready-to-run/riscv64-nemu-interpreter-so --stuck-check=50000 \
    --dramsim3-ini "$DRAMSIM3_HOME/configs/XiangShan.ini" --dramsim3-outdir dramsim3_out
done
```

#### Observed results (default `XiangShan.ini`)

| Branch | Image | Mode | Result |
|---|---|---|---|
| `kunminghu-v2` (`b9764a8139`) | `l2tlb_pf_pos.bin` | `--diff` `--stuck-check=50000 -C 120000` | **Deadlock**: `No instruction of core 0 commits for 15000 cycles`, `ABORT at pc = 0x80000a5c` (`instrCnt = 1,178`, `cycleCnt = 25,566`) |
| `kunminghu-v2` (`b9764a8139`) | `l2tlb_pf_pos.bin` | `--no-diff -C 120000` | **Deadlock**: `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000a5c` (`instrCnt = 1,178`, `cache.out_blocked = 110,294`) |
| `kunminghu-v2` (`b9764a8139`) | `l2tlb_pf_ctl_l1.bin` | `--diff` `--stuck-check=50000 -C 120000` | **Pass**: `HIT GOOD TRAP` (`instrCnt = 1,262`, `cycleCnt = 13,088`) |
| `kunminghu-v2` (`b9764a8139`) | `l2tlb_pf_ctl_39.bin` | `--diff` `--stuck-check=50000 -C 120000` | **Pass**: `HIT GOOD TRAP` (`instrCnt = 1,206`, `cycleCnt = 11,476`) |
| `kunminghu-v3` (`0028c75b86`) | `l2tlb_pf_pos.bin` | `--no-diff -C 120000` | **Deadlock**: `[CROB-STUCK]`, `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000a7c` (`instrCnt = 1,178`, `cache.out_blocked = 105,300`, `req_full_cycle = 105,303`) |
| `kunminghu-v3` (`0028c75b86`) | `l2tlb_pf_ctl_l1.bin` | `--no-diff -C 120000` | **Pass**: `HIT GOOD TRAP` (`instrCnt = 1,262`, `cycleCnt = 17,523`) |
| `kunminghu-v3` (`0028c75b86`) | `l2tlb_pf_ctl_39.bin` | `--no-diff -C 120000` | **Pass**: `HIT GOOD TRAP` (`instrCnt = 1,206`, `cycleCnt = 17,364`) |


### Additional context

_No response_
