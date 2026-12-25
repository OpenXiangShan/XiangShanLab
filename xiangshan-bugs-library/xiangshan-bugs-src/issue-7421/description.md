### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

On `kunminghu-v3`, executing **as few as 3 standard RV64I instructions from unprivileged U-mode (or S/HS-mode)** — two stores to a non-cacheable (`Svpbmt = NC`) page followed by any fence/serializing instruction (`fence`, `fence.i`, `sfence.vma`, `hfence.gvma`, or `sfence.inval.ir`) — **permanently deadlocks the processor core** (`[CROB-STUCK]`, no forward progress forever).

The bug reproduces 100% deterministically **standalone without DiffTest (`--no-diff`)**, uses zero custom CSRs, zero mixed-PBMT cacheability aliases, and zero H-extension instructions, and **passes cleanly (`HIT GOOD TRAP`) on `kunminghu-v2`** (`f2145ad`).

### Deadlock Mechanism (Circular 4-Module Wait)

1. **`Fence` (`src/main/scala/xiangshan/backend/fu/Fence.scala:64, 82-86` + `MemBlock.scala:1190-1200`)**:
   When `fence` / `fence.i` / `sfence.vma` / `hfence.gvma` / `sfence.inval.ir` enters `Fence.s_wait`, it asserts `flushSb := true.B` -> **`sbuffer.io.flush.valid := true.B`** and **`uncache.io.flush.valid := true.B`**, and waits indefinitely for `sbEmpty = sbuffer.io.flush.empty && uncache.io.flush.empty`.
2. **`Sbuffer` (`src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala:550, 565` + `MemBlock.scala:1160`)**:
   `all_empty = cmo_empty && io.sqempty`, and `io.flush.empty := GatedValidRegNext(all_empty)`. Thus `sbuffer.io.flush.empty` **cannot** assert until `NewStoreQueue` is completely empty (`io.sqempty == true`).
3. **`NewStoreQueue` (`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala:1051-1092`)**:
   After the 1st committed NC store enters `UncacheBuffer`, the 2nd committed NC store sits at `NewStoreQueue` head (`uncacheState === UncacheState.sendReq`, `mmioBusy = true`, **`io.sqempty = false`**), driving `io.toUncacheBuffer.req.valid := true.B` and waiting for `io.toUncacheBuffer.req.ready`.
4. **`Uncache` (`src/main/scala/xiangshan/cache/dcache/Uncache.scala:258-264` + `MemCommon.scala:271`)**:
   ```scala
   // src/main/scala/xiangshan/cache/dcache/Uncache.scala:258-264
   val skidOccupied = skidBuffer(
     io.lsq.req,
     req,
     false.B,
     "UncacheSkidBuffer",
     !(io.flush.valid || do_uarch_drain)   // <-- blocks io.lsq.req.ready while io.flush.valid is true!
   )
   ```
   In `skidBuffer.connect` (`MemCommon.scala:271`), `in.ready := state === empty && enqEnable`.
   Because `enqEnable` is gated by `!io.flush.valid`, **even after the 1st NC store finishes draining out of `UncacheBuffer` (`empty == true`, `do_uarch_drain == false`), `io.lsq.req.ready` stays permanently `false` while `io.flush.valid` is held high by `Fence`**.

This closes a permanent 4-module circular dependency:
`Fence (holds io.flush.valid=1 waiting for sbuffer.flush.empty)` → `UncacheSkidBuffer (blocks io.lsq.req.ready=0 because io.flush.valid=1)` → `NewStoreQueue (cannot send 2nd NC store, holds io.sqempty=0)` → `Sbuffer (holds io.flush.empty=0 because io.sqempty=0)` → `Fence`.

In `kunminghu-v2`, `Uncache.scala` did not have `UncacheSkidBuffer` and only gated acceptance on `do_uarch_drain` (which clears as soon as `empty` becomes `true`), allowing the 2nd NC store to enter and drain while `io.flush.valid` is high.

### Expected behavior

All committed NC stores in `NewStoreQueue` should drain into `UncacheBuffer` and complete on the bus, allowing `io.sqempty`, `sbuffer.io.flush.empty`, `uncache.io.flush.empty`, and the subsequent `fence` (or `fence.i` / `sfence.vma` / `hfence.gvma` / `sfence.inval.ir`) to retire cleanly without deadlocking — matching `kunminghu-v2` and the RISC-V ISA specification.

### Environment

- Hardware
  - Memory (GB): 121Gi total
  - Storage (GB): 1007G total
- Software
  - Operating system: Ubuntu 24.04.5 LTS (Linux `7.0.0-28-generic` x86_64)
  - gcc version: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`
  - java version: `openjdk version "17.0.21.0.3" 2026-10-24`
  - mill version: `0.12.17`
  - verilator version: `Verilator 5.055 devel rev v5.054-573-g822dc1e5a (mod)`
- Repo
  - XiangShan commit id: `206f5c4dfee1c3b14eae5285952a686af4b2d1ef` (`kunminghu-v3`; verified `Uncache.scala:258-264` is identical on latest upstream `kunminghu-v3` HEAD `015c647a026c519a437c7c20937458a62647c5a0`)
  - NEMU commit id (if difftest failed with NEMU): Reproduces **standalone with `--no-diff`** (also triggers DiffTest timeout/abort with bundled `ready-to-run/riscv64-nemu-interpreter-so`, SHA-256 `dda75984fa4ad0116b9e8bc7f012c7fe98ec1383449f91f2f3e15f71de2967ff`)
- Build & Run
  - Build command: `make emu EMU_THREADS=8 NO_ZSTD_COMPRESSION=1` (`DefaultConfig`, `NUM_CORES=1`)
  - Run command (if applicable): `./build/emu -i poc_umode_2sd_fence.bin -F preset_flash.bin --no-diff --ram-size=256MB -C 28000`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

### 1. Minimal Workload (3 standard RV64I instructions in unprivileged U-mode)

Setup (standard Sv39 + Svpbmt boot):
- Enable `menvcfg.PBMTE = 1` (bit 62).
- Map a 4KB data page pointed to by `x29` (`VA = PA = 0x8000c000`) with Sv39 leaf PTE `PBMT = 1 (NC)` (`(1 << 61) | 0xDF`, `V|R|W|X|U|A|D`).
- Drop to U-mode via `mret` (also reproduces identically in S-mode with `U=0` PTE `(1 << 61) | 0xCF`, or with `hsv.*` + `hfence.gvma` / `fence.i` / `sfence.vma` / `sfence.inval.ir`).

Payload executed in U-mode (`0x80002000`):
```asm
_umode_body:
    sd    t0, 0(x29)          # 0x005eb023 : 1st Svpbmt=NC store (enters UncacheBuffer)
    sd    t1, 8(x29)          # 0x006eb423 : 2nd Svpbmt=NC store (queued in NewStoreQueue)
    fence iorw, iorw          # 0x0ff0000f : enters Fence.s_wait -> permanent [CROB-STUCK] deadlock!
    ecall                     # exit via M-mode trap handler -> HIT GOOD TRAP (never reached on V3)
```

*(Attach `poc_umode_2sd_fence.bin` and control `poc_umode_1sd_fence.bin` from `triage_pocs/`.)*

### 2. Observed Results (5/5 deterministic)

| Workload | `kunminghu-v3` (`--no-diff`) | `kunminghu-v3` (`--diff`) | `kunminghu-v2` (`f2145ad`, `--diff`) |
| --- | --- | --- | --- |
| **Control**: 1× NC `sd` + `fence` (`poc_umode_1sd_fence.bin`) | `HIT GOOD TRAP` | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| **PoC**: 2× NC `sd` + `fence` in U-mode (`poc_umode_2sd_fence.bin`) | **`[CROB-STUCK]` + `EXCEEDING CYCLE/INSTR LIMIT`** (5/5) | **`[CROB-STUCK]` + `ABORT`** | `HIT GOOD TRAP` |
| **PoC (S-mode)**: 2× NC `sd` + `fence` (`poc_smode_2sd_fence.bin`) | **`[CROB-STUCK]` + `EXCEEDING CYCLE/INSTR LIMIT`** | **`[CROB-STUCK]` + `ABORT`** | `HIT GOOD TRAP` |
| **PoC (H-ext)**: `hsv.d` + `hsv.b` + `hfence.gvma` / `fence.i` / `sfence.vma` / `fence` on NC page | **`[CROB-STUCK]` + `EXCEEDING CYCLE/INSTR LIMIT`** | **`[CROB-STUCK]` + `ABORT`** | `HIT GOOD TRAP` |

Observed log excerpt (`--no-diff`):
```text
Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = ...
[CROB-STUCK] deq=6c valid=1 realDest= 0 ctype=00 slotNeedFlush=01 formerCnt= 1 latterCnt= 0 formerNumWb= 1 latterNumWb=0 headPC=0000080002008 tailPC=...
```

Observed RTL performance counters directly confirming the circular stall (comparing 1-store PASS vs 2-store FAIL over 28,000 cycles):
```text
skid_enqueue                      : PASS=    1   FAIL=     1   (2nd NC store never accepted by UncacheSkidBuffer)
uncache_nc_store                  : PASS=    1   FAIL=     1
q0_acquire_store                  : PASS=    1   FAIL=     1
mmioCycle                         : PASS=    3   FAIL= 18218   (NewStoreQueue stuck in UncacheState.sendReq)
storeQueue_head_stall_by_sbuffer  : PASS=   12   FAIL= 18221   (NewStoreQueue head blocked -> io.sqempty=0)
waitFenCycle                      : PASS=   50   FAIL= 18237   (Fence stuck in s_wait holding io.flush.valid=1)
```

[poc_umode_2sd_fence.zip](https://github.com/user-attachments/files/36828059/poc_umode_2sd_fence.zip)

### Additional context

### Security / Reliability Impact
**High / Critical**: Any unprivileged U-mode task with access to an `Svpbmt = NC` mapping (e.g., framebuffers, DMA coherent buffers, non-cacheable shared memory) can permanently hang a hart using three standard RV64I instructions (`sd`, `sd`, `fence`).

### Suggested Fix
In `src/main/scala/xiangshan/cache/dcache/Uncache.scala:258-264`, do not permanently gate `UncacheSkidBuffer` `enqEnable` on `!io.flush.valid`. Using `!do_uarch_drain` (matching `kunminghu-v2`'s `e0_reject` policy, where `do_uarch_drain` clears once `empty` becomes `true`) allows committed NC stores queued in `NewStoreQueue` to enter and drain through `UncacheBuffer` while `Fence` holds `io.flush.valid` high:

```scala
  val skidOccupied = skidBuffer(
    io.lsq.req,
    req,
    false.B,
    "UncacheSkidBuffer",
    !do_uarch_drain
  )
```
*(Alternatively, only assert `do_uarch_drain` on `f1_needDrain` rather than `io.flush.valid`, since during a fence flush all older committed NC stores in `NewStoreQueue` must drain through `UncacheBuffer` before `io.sqempty` and `sbuffer.io.flush.empty` can assert.)*
