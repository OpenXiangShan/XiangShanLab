### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

In HS-mode (`V = 0`) with a static PMP entry denying reads to a 4 KB L0 page-table page (`0x80040000`, `pmp0cfg = 0x18`), when two `allStage` `hlv.d` misses to the same 8-page sector (`0x80000000` and `0x80001000`) allocate into `LLPTW` slots 0 and 1, `mem_arb` coalesces slot 1 into `state_mem_waiting` without cancelling its in-flight `HPTW` walk (`id = 1`). After slots 0 and 1 complete and return to `state_idle`, another `allStage` `hlv.d` (`0x80200000`) enters slot 0 and holds `state_hptw_resp`, keeping the global `hasHptwResp` signal high. When a subsequent normal HS-mode load (`0x82000000`, `noS2xlate`, whose L0 page table resides at PMP-denied `0x80040000`) enters slot 1 on the exact cycle the orphaned `HPTW(id = 1)` response returns, `io.pmp(1)` checks the orphaned G-stage address (`0x80200008`, allowed) and overwrites `io.pmp(0)`'s denial (`0x80040000`, `resp.ld = 1`) on slot 1 via Chisel last-connect semantics. The load silently bypasses the PMP check with zero assertions firing, reads `0xdeadbeefcafebabe` into `a2` instead of taking a Load Access Fault (`scause = 5`), and immediately fails NEMU difftest.

First, when `mem_arb.io.out.fire` coalesces same-sector `LLPTW` entries into `state_mem_waiting`, it does not exclude `state_hptw_req` or `state_hptw_resp`. Any in-flight `HPTW` request launched by slot `i` (`wait_id = i`) is left orphaned while slot `i` joins the memory wait and later frees back to `state_idle`:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:921-933
  when (mem_arb.io.out.fire) {
    for (i <- state.indices) {
      when (state(i) =/= state_idle && state(i) =/= state_mem_out && state(i) =/= state_last_hptw_req && state(i) =/= state_last_hptw_resp
      && (if (HasBitmapCheck) state(i) =/= state_bitmap_check && state(i) =/= state_bitmap_resp else true.B)
      && entries(i).req_info.s2xlate === mem_arb.io.out.bits.req_info.s2xlate
      && dup(entries(i).req_info.vpn, mem_arb.io.out.bits.req_info.vpn)) {
        // NOTE: "dup enq set state to mem_wait" -> "sending req set other dup entries to mem_wait"
        state(i) := state_mem_waiting
        entries(i).hptw_resp := entries(mem_arb.io.chosen).hptw_resp
        entries(i).wait_id := mem_arb.io.chosen
      }
    }
  }
```

Second, in `L2TLB.scala`, `llptw.io.hptw.req` routes through `hptw_req_arb` and `arb2(InArbHPTWPort)` into `PtwCache` rather than directly gating on `hptw.io.req.ready`. While the orphaned walk (`id = 1`) is still in flight inside `HPTW`, a newer `allStage` miss in slot 0 can issue through `hyper_arb1` and enter `state_hptw_resp`, asserting `hasHptwResp = 1`:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:170-174
  hptw_req_arb.io.in(InHptwArbLLPTWPort).valid := llptw.io.hptw.req.valid
  hptw_req_arb.io.in(InHptwArbLLPTWPort).bits.gvpn := llptw.io.hptw.req.bits.gvpn
  hptw_req_arb.io.in(InHptwArbLLPTWPort).bits.id := llptw.io.hptw.req.bits.id
  hptw_req_arb.io.in(InHptwArbLLPTWPort).bits.source := llptw.io.hptw.req.bits.source
  llptw.io.hptw.req.ready := hptw_req_arb.io.in(InHptwArbLLPTWPort).ready
```

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:278-285
  arb2.io.in(InArbHPTWPort).valid := hptw_req_arb.io.out.valid
  arb2.io.in(InArbHPTWPort).bits.req_info.vpn := hptw_req_arb.io.out.bits.gvpn
  arb2.io.in(InArbHPTWPort).bits.req_info.s2xlate := onlyStage2
  arb2.io.in(InArbHPTWPort).bits.req_info.source := hptw_req_arb.io.out.bits.source
  arb2.io.in(InArbHPTWPort).bits.isHptwReq := true.B
  arb2.io.in(InArbHPTWPort).bits.isLLptw := false.B
  arb2.io.in(InArbHPTWPort).bits.hptwId := hptw_req_arb.io.out.bits.id
  hptw_req_arb.io.out.ready := arb2.io.in(InArbHPTWPort).ready
```

Third, `hptw_need_addr_check` qualifies `io.hptw.resp.fire` only with the global OR `hasHptwResp` across all slots instead of verifying that `state(io.hptw.resp.bits.id) === state_hptw_resp`. On the cycle after the normal HS-mode load (`0x82000000`) allocates into freed slot 1 (`state(1) = state_addr_check`) concurrently with orphan `io.hptw.resp.fire` (`id = 1`), both `need_addr_check` (`enq_ptr_reg = 1`) and `hptw_need_addr_check` (`hptw_resp_ptr_reg = 1`) assert in the same cycle:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:877-883
  val enq_ptr_reg = RegNext(enq_ptr)
  val need_addr_check = GatedValidRegNext(enq_state === state_addr_check && io.in.fire && !flush && (if (HasBitmapCheck) !io.in.bits.bitmapCheck.get.jmp_bitmap_check else true.B))

  val hasHptwResp = ParallelOR(state.map(_ === state_hptw_resp)).asBool
  val hptw_resp_ptr_reg = RegNext(io.hptw.resp.bits.id)
  val hptw_need_addr_check = RegNext(hasHptwResp && io.hptw.resp.fire && !flush) && state(hptw_resp_ptr_reg) === state_addr_check
```

Finally, `io.pmp(1)` is connected after `io.pmp(0)` on the same `entries(ptr)` and `state(ptr)` registers. When `enq_ptr_reg === hptw_resp_ptr_reg === 1`, `io.pmp(0)` evaluates `0x80040000` (`accessFault = true`), and `io.pmp(1)` evaluates the orphaned `hpaddr` `0x80200008` (`accessFault = false`), overwriting `entries(1).af := false.B` and transitioning `state(1)` to `state_mem_req`:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:899-919
  io.pmp(0).req.valid := need_addr_check
  io.pmp(0).req.bits.addr := addr
  io.pmp(0).req.bits.cmd := TlbCmd.read
  io.pmp(0).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(0).req.valid) {  // same cycle
    val ptr = enq_ptr_reg
    val accessFault = io.pmp(0).resp.ld || io.pmp(0).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, state_mem_req)
  }

  io.pmp(1).req.valid := hptw_need_addr_check
  io.pmp(1).req.bits.addr := hpaddr
  io.pmp(1).req.bits.cmd := TlbCmd.read
  io.pmp(1).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(1).req.valid) {  // same cycle
    val ptr = hptw_resp_ptr_reg
    val accessFault = io.pmp(1).resp.ld || io.pmp(1).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, state_mem_req)
  }
```

Key cycles observed in `llptw-pmp-v2-1c.bin` (`kunminghu-v2`, 1 core):

| Cycle | Observation |
|---|---|
| 13983 – 13985 | `hlv.d` `0x80000000` enters slot 0, `hlv.d` `0x80001000` enters slot 1 (`state_1: 0 -> 1 -> 2`) |
| 13991 | Slot 0 `mem_arb` coalesces slot 1 (`state_1: 2 -> 5`) while `HPTW(id = 1)` remains in flight |
| 14024 | `hlv.d` `0x80200000` reuses slot 0 and enters `state_hptw_resp` (`state_0 = 2`, `hasHptwResp = 1`) |
| 14028 | Normal load `0x82000000` enters slot 1 on the exact cycle orphan `io_hptw_resp_valid = 1, id = 1` returns |
| 14029 | `io.pmp(0)` denies `0x80040000` (`resp_ld = 1`), overwritten by `io.pmp(1)` allowing `0x80200008` (`resp_ld = 0`); `state_1: 3 -> 4 -> 5` |
| 14034 | Uncorrupted L2TLB prefetch `0x82008` targeting the same denied table in slot 2 exits with `io_out_bits_af = 1` |
| 14043 | Victim load `0x82000000` in slot 1 completes with `io_out_bits_af = 0` and loads `0xdeadbeefcafebabe` into `a2` |


### Expected behavior


An in-flight `HPTW` request is never orphaned by `mem_arb` coalescing, and an `HPTW` response never drives `io.pmp(1)` for an entry that is not awaiting that `HPTW` response. The HS-mode load to `0x82000000` always raises a Load Access Fault (`scause = 5`, `stval = 0x82000000`), matching NEMU.

### Environment

- XiangShan `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- XiangShan `kunminghu-v3` `980935fd3c` (identical `LLPTW` and `L2TLB` logic at `0028c75b86` and current `kunminghu-v3` HEAD), `DefaultConfig`, 2 cores, Verilator emu (AXI4RAM), with and without NEMU difftest.
- Build commands:
  ```bash
  # kunminghu-v2 1-core
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # kunminghu-v2 2-core (default and STOP_COND=0)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0

  # kunminghu-v3 2-core (AXI4RAM)
  make emu CONFIG=DefaultConfig NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  ```

### To Reproduce

[mmu-llptw-orphan-hptw-pmp-bypass.zip](https://github.com/user-attachments/files/36628046/mmu-llptw-orphan-hptw-pmp-bypass.zip)

Attachment: `mmu-llptw-orphan-hptw-pmp-bypass.zip`. It contains `llptw-pmp-v2-1c.S`, `llptw-pmp-v2-2c.S`, `llptw-pmp-v3-2c.S`, `link.ld`, `build.sh` (rebuilds all six images and checks `SHA256SUMS`), the six prebuilt `.bin` images (three positive images and three 1-knob controls where `CTRL=1` shifts `Req B` from `S0+1` to `S0+8` in a separate sector), and a short README.

```bash
unzip mmu-llptw-orphan-hptw-pmp-bypass.zip -d repro && cd repro
sh build.sh

# kunminghu-v2 1-core
./build/emu -i llptw-pmp-v2-1c.bin --diff <nemu-so> -C 30000
./build/emu -i llptw-pmp-v2-1c.bin --no-diff        -C 30000
./build/emu -i control-v2-1c.bin   --diff <nemu-so> -C 30000

# kunminghu-v2 2-core (default and STOP_COND=0)
./build/emu -i llptw-pmp-v2-2c.bin --diff <nemu-dual-so> -C 30000
./build/emu -i llptw-pmp-v2-2c.bin --no-diff             -C 30000
./build/emu -i control-v2-2c.bin   --diff <nemu-dual-so> -C 30000

# kunminghu-v3 2-core (AXI4RAM)
./build/emu -i llptw-pmp-v3-2c.bin --diff <nemu-dual-so> -C 30000
./build/emu -i llptw-pmp-v3-2c.bin --no-diff             -C 30000
./build/emu -i control-v3-2c.bin   --diff <nemu-dual-so> -C 30000
```

| Image | Target / Mode | Result |
|---|---|---|
| `llptw-pmp-v2-1c.bin` | `kunminghu-v2` 1C, `--diff` | `a2 different ... right = 0x0, wrong = 0xdeadbeefcafebabe`, `stval right = 0x82000000, wrong = 0x82010000`; `Core 0: ABORT at pc = 0x800005cc`, `instrCnt = 12,116, cycleCnt = 14,123` |
| `llptw-pmp-v2-1c.bin` | `kunminghu-v2` 1C, `--no-diff` | Reaches `<bug_hit>` (`li a0, 1; .word 0x6b`) at `pc = 0x800007a2`, `instrCnt = 12,129, cycleCnt = 14,185`, zero assertions |
| `control-v2-1c.bin` | `kunminghu-v2` 1C, `--diff` & `--no-diff` | Reaches `<all_done>` (`li a0, 0; .word 0x6b`) at `pc = 0x800007b2`, `instrCnt = 12,130, cycleCnt = 14,226`, passes NEMU difftest |
| `llptw-pmp-v2-2c.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` | `sepc right = 0x8000089e, wrong = 0x800005ea`, `stval right = 0x82000000, wrong = 0x82010000`; `Core 0: ABORT at pc = 0x80000602`, `instrCnt = 12,312, cycleCnt = 14,490` |
| `llptw-pmp-v2-2c.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Reaches `<bug_hit>` at `pc = 0x800008d2`, `instrCnt = 12,325, cycleCnt = 14,552`, zero assertions |
| `control-v2-2c.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--diff` & `--no-diff` | Reaches `<all_done>` at `pc = 0x800008e2`, `instrCnt = 12,326, cycleCnt = 14,622`, passes NEMU difftest |
| `llptw-pmp-v3-2c.bin` | `kunminghu-v3` 2C, `--diff` | `sepc right = 0x800009ae, wrong = 0x8000074c`, `stval right = 0x82000000, wrong = 0x82018000`; `Core 0: ABORT at pc = 0x8000042c`, `instrCnt = 12,499, cycleCnt = 15,425` |
| `llptw-pmp-v3-2c.bin` | `kunminghu-v3` 2C, `--no-diff` | Reaches `<bug_hit>` at `pc = 0x800009e2`, `instrCnt = 12,510, cycleCnt = 15,480`, zero assertions |
| `control-v3-2c.bin` | `kunminghu-v3` 2C, `--diff` & `--no-diff` | Reaches `<all_done>` at `pc = 0x800009f4`, `instrCnt = 12,513, cycleCnt = 15,567`, passes NEMU difftest |

### Additional context

`kunminghu-v3` (`PageTableWalker.scala:1023-1100`) shares the exact same `hasHptwResp` / `hptw_need_addr_check` check, `io.pmp(1)` last-connect overwrite, and `mem_arb.io.out.fire` coalescing without excluding `state_hptw_req` or `state_hptw_resp`. In addition to coalescing an entry already in `state_hptw_resp`, a same-cycle `hyper_arb1.io.out.fire` and `mem_arb.io.out.fire` on an entry in `state_hptw_req` leaves the newly dispatched `HPTW` walk orphaned in the same way.
