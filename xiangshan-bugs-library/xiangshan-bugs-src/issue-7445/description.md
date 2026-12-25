### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `Uncache.scala:151-156`, `UncacheEntryState` classifies valid buffer entries into two forwarding classes (`isFwdOld()` and `isFwdNew()`), leaving the `can2Bus()` state completely uncovered:

```scala
def can2Bus(): Bool  = valid && !inflight && !waitSame && !waitReturn
def isFwdOld(): Bool = valid && (inflight || waitReturn)
def isFwdNew(): Bool = valid && !inflight && !waitReturn && waitSame
```

When a committed `PBMT=NC` store enters `Uncache` (`e0_fire`) without an overlapping same-block store already in flight, its state is `can2Bus()` (`valid = 1, inflight = 0, waitSame = 0, waitReturn = 0`). That state satisfies **neither `isFwdOld()` nor `isFwdNew()`**:

1. **Forwarding match vectors drop the store (`Uncache.scala:532-558`):**
   - When a younger `PBMT=NC` load performs its `isNCReplay` through `NewLoadUnit` (`NewLoadUnit.scala:360`) and probes `Uncache.io.forward`, `f0_vtagMatches(w)` and `f0_validMask(w)` are both `1`, and `f1_ptagMatches(w)` matches (`matchInvalid == 0`), yet both `f0_flyTagMatches(w)` (`isFwdOld()`) and `f0_idleTagMatches(w)` (`isFwdNew()`) evaluate to `0`.
   - `Uncache` consequently returns `forwardMask == 0x0000` and `matchInvalid == 0` for a valid, address-matching, older committed `PBMT=NC` store!
2. **Stale-read hazard window across SQ dequeue under TileLink A backpressure (`LoadQueueUncache.scala:126`, `NewStoreQueue.scala:1061-1069, 1364, 1733-1787`, `NewLoadUnit.scala:1129`):**
   - A younger `PBMT=NC` load may speculatively issue `Get` via `LoadQueueUncache` before reaching ROB head, fetching the pre-store value from memory.
   - Once the older `PBMT=NC` store commits and enters `Uncache`, `Uncache` immediately returns `idResp`, causing `NewStoreQueue` to set `handleFinish` and dequeue the store (NC stores never enter Sbuffer).
   - Under TileLink A backpressure (`mem_acquire.ready == 0`), the store remains in `can2Bus()` after SQ dequeue; on the load's `isNCReplay`, SQ and Sbuffer have no copy while `Uncache` returns `forwardMask == 0`, and `NewLoadUnit.scala:1129` does not force a replay on a zero forwarding mask, allowing the load to complete with the stale pre-store `Get` value (violating Svpbmt / RVWMO's load-value axiom).

In our full-core bare-metal reproducer (`poc/poc.S`, running with **100% default CSRs, `UNCACHE_WRITE_OUTSTANDING_ENABLE = smblockctl[7] = 0`**), we sweep an older dependent ALU chain in 1-cycle steps (`12 * mul + 0..24 * xor`) ahead of `Store A` (`VA_NC = 0xC0000000`, `NEW_VAL = 0xAAAABBBBCCCCDDDD`, `PBMT=NC`) and `Load A` (`VA_NC`, `PBMT=NC`) so `Store A`'s `can2Bus()` cycle sweeps directly across `Load A`'s `isNCReplay` `Uncache.io.forward` probe cycle:
- **Control (17 trials, `Store A` in `inflight`, `isFwdOld = 1`)**: at `cyc = 9137`, `state = (v=1, inf=1, ws=0, wr=0)`, `vtag = 1` -> `s2Resp(cyc=9138)` returns `forwardMask = 0x00ff`, `forwardData = 0xaaaabbbbccccdddd`, `matchInvalid = 0`.
- **Witness (`Store A` in `can2Bus()`, `isFwdOld = 0, isFwdNew = 0`)**: at `cyc = 15258`, `entry = 0`, `enOut = 0`, `state = (v=1, inf=0, ws=0, wr=0)`, `vtag = 1`, `kill = 0`, `va = 0xc0000000`, `pa = 0x80005000`, `data = 0xaaaabbbbccccdddd`, `mask = 0xff` -> `s2Resp(cyc=15259)` returns **`valid = 1, forwardMask = 0x0000, matchInvalid = 0`**!

Verbatim observed output from running `./poc/run_poc.sh` on `./build/emu --no-diff -C 25000 -b 8900 -e 16500 --dump-wave`:

```text
BUG-11 SWEEP_WIN=8956..15577 OK
Core 0: HIT GOOD TRAP at pc = 0x80000e8c
Core-0 instrCnt = 8,390, cycleCnt = 17,929, IPC = 0.467957

=== [FST MONITOR] Uncache.io.forward Live Full-Core Trace (Default CSRs) ===

  [CONTROL: Store A in inflight (isFwdOld=1)] cyc=9137 port=1 entry=0 enOut=0 state=(v=1,inf=1,ws=0,wr=0) vtag=1 isFwdOld=1 isFwdNew=0
    -> entry data=0xaaaabbbbccccdddd mask=0xff | s2Resp(cyc=9138): valid=1 forwardMask=0x00ff forwardData=0xaaaabbbbccccdddd matchInvalid=0

  [WITNESS #1: Store A in can2Bus() OMITTED!] cyc=15258 port=1 entry=0 enOut=0 state=(v=1,inf=0,ws=0,wr=0) vtag=1 isFwdOld=0 isFwdNew=0 kill=0
    -> entry va=0xc0000000 pa=0x80005000 data=0xaaaabbbbccccdddd mask=0xff
    -> s2Resp(cyc=15259): valid=1 forwardMask=0x0000 matchInvalid=0  <-- BUG: matching valid NC store omitted!

=== VERIFICATION SUMMARY (Full-Core ./build/emu FST) ===
control_inflight_nc_store_forwarded      = true (count=17)
witness_can2bus_nc_store_omitted_mask0   = true (count=1)
predicate_result = uncache_can2bus_store_omitted_from_nc_load_forwarding_reproduced
BUG_REPRODUCED=true
```

### Expected behavior

Per Svpbmt (non-cacheable `PBMT=NC` main memory follows RVWMO) and the RVWMO load-value axiom, every valid committed `PBMT=NC` store held in `Uncache` — including one in `can2Bus()` waiting to be issued on TileLink A — must participate in `Uncache.io.forward` matching:
- At `cyc = 15258`, because `entries[0]` holds a valid matching `PBMT=NC` store (`vtag == 1`, `mask == 0xff`, `data == 0xaaaabbbbccccdddd`), `s2Resp` must return `forwardMask == 0x00ff` and `forwardData == 0xaaaabbbbccccdddd` (matching the `inflight` control).

Expected (fixed) invariant predicate:

```text
// Every valid store entry in Uncache must belong to exactly one forwarding class:
forall w: states(w).isValid() -> (states(w).isFwdOld() ^ states(w).isFwdNew())

// A non-killed matching forward probe against a valid 8B NC store must never yield mask == 0:
(f0_fwdValid && !f0_kill && f0_validMask(w) && f0_vtagMatches(w) && !matchInvalid) -> (forwardMask != 0)
```

### Environment

- Branch: `kunminghu-v3`
- XiangShan HEAD: `015c647a026c519a437c7c20937458a62647c5a0`
- Emulator configuration: `top.DefaultConfig` (`NUM_CORES=1`, `UNCACHE_WRITE_OUTSTANDING_ENABLE = smblockctl[7] = 0` at reset, `Svpbmt` enabled via `menvcfg.PBMTE = 1`).

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839517/poc.zip):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly test (`_start` at `0x80000000`) mapping `VA_NC = 0xC0000000` with `PBMT=NC` under Sv39 and default CSRs (`smblockctl[7] = 0`), sweeping a 1-cycle-step ALU chain (`12 * mul + 0..24 * xor`) ahead of `Store A` + `Load A` (avoiding `fence rw, rw` after multiple NC stores).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_bug11.py` — `pywellen` FST waveform monitor inspecting `inner_uncache.states_*`, `entries_*`, `f0_vtagMatches_*`, and `io_forward_*_s2Resp_*` to verify both the `inflight` forwarding control and the `can2Bus()` `forwardMask == 0x0000` omission witness.
4. `poc/run_poc.sh` — One-shot build, run, FST verification, and temporary `.fst` cleanup script.
5. `poc/reproduced.log` — Verbatim output captured from running `./run_poc.sh` on this machine.

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL source locations & excerpts

1. **`src/main/scala/xiangshan/cache/dcache/Uncache.scala:151-156`** (`can2Bus()` satisfies neither `isFwdOld()` nor `isFwdNew()`):
```scala
  def can2Bus(): Bool = valid && !inflight && !waitSame && !waitReturn
  def can2Lsq(): Bool = valid && waitReturn
  def canMerge(): Bool = valid && !inflight
  def isFwdOld(): Bool = valid && (inflight || waitReturn)
  def isFwdNew(): Bool = valid && !inflight && !waitReturn && waitSame
```

2. **`src/main/scala/xiangshan/cache/dcache/Uncache.scala:532-534`** (forwarding tag-match vectors gate exclusively on `isFwdOld()` and `isFwdNew()`):
```scala
    val f0_vtagMatches = sizeMap(w => addrMatch(entries(w).vaddr, f0_req.vaddr))
    val f0_flyTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && states(w).isFwdOld())
    val f0_idleTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && states(w).isFwdNew())
```

#### Recommended RTL fix

Include all non-inflight, non-waitReturn valid entries in `isFwdNew()` (while retaining PR `#5630`'s `mem_acquire.fire` guard in `canMergeSecondary` so at most one matching store can occupy each of `isFwdOld()` and `isFwdNew()`):

```diff
-  def isFwdNew(): Bool = valid && !inflight && !waitReturn && waitSame
+  def isFwdNew(): Bool = valid && !inflight && !waitReturn
```
