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

Under Sv39 (`vsatp`) + Sv39x4 (`hgatp`) two-stage translation, when a fault-only-first vector load (`vle8ff.v`) encounters a G-stage guest page fault on a non-zero element in page `0x40001000` (mapped to old GPA `0xC0003000`), `VMergeBuffer` truncates `vl` to `16` and retires the instruction without taking a trap or redirect. After software remaps `0x40001000` to a new faulting GPA `0x40005000` and executes `sfence.vma`, a subsequent scalar `ld` from `0x40001238` takes a Load Guest Page Fault (`mcause = 21`) with stale `mtval2 = 0x30000c8e` (`0xC0003238 >> 2`) instead of `0x1000148e` (`0x40005238 >> 2`).

In `VMergeBuffer.scala`, a fault-only-first load (`entry.fof`) faulting at `vstart =/= 0.U` only shrinks `entry.vl` without recording an exception or triggering a redirect:

```scala
// src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310
      when(!entry.fof || vstart === 0.U){
        // For fof loads, if element 0 raises an exception, vl is not modified, and the trap is taken.
        entry.vstart       := vstart
        entry.exceptionVec := ExceptionNO.selectByFu(selExceptionVec, fuCfg)
...
      }.otherwise{
        entry.vl           := Mux(entry.vl < vstart, entry.vl, vstart)
      }
```

During the faulting non-zero element lookup in `dtlb_ld`, `TLB.scala` enters the `need_gpa` state, fetches the old GPA (`0xc0003`) from PTW, and latches `resp_gpa_gvpn`, `resp_gpa_refill := true.B`, `need_gpa_vpn := 0x40001`, and `need_gpa_s2xlate := allStage`. When the replayed element consumes the response, only `need_gpa` is cleared—`resp_gpa_refill`, `resp_gpa_gvpn`, and `need_gpa_vpn` remain set. Furthermore, the state-clearing condition does not include `flush_mmu`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:69
  val flush_mmu = sfence.valid || csr.satp.changed || csr.vsatp.changed || csr.hgatp.changed || csr.priv.virt_changed
```

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:331-380
    val need_gpa_req_match = need_gpa_vpn === get_pn(req_out(i).vaddr) && need_gpa_s2xlate === req_out_s2xlate(i)
    val isitlb = TlbCmd.isExec(req_out(i).cmd)
...
    when (
      (!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) ||
      (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit
    ) {
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
      resp_gpa_refill := false.B
      need_gpa_vpn := 0.U
      need_gpa_robidx_valid := false.B
    }.elsewhen (
...
    }.elsewhen (ptw.resp.fire && need_gpa &&
      need_gpa_s2xlate === ptw.resp.bits.s2xlate &&
      need_gpa_vpn === ptw.resp.bits.getVpn(need_gpa_vpn)) {
      resp_gpa_gvpn := Mux(ptw.resp.bits.s2xlate === onlyStage2, ptw.resp.bits.s2.entry.tag, ptw.resp.bits.s1.genGVPN(need_gpa_vpn))
      resp_s1_level := ptw.resp.bits.s1.entry.level.get
      resp_s1_isLeaf := ptw.resp.bits.s1.isLeaf()
      resp_s1_isFakePte := ptw.resp.bits.s1.isFakePte()
      resp_gpa_refill := true.B
    }

    when (req_out_v(i) && hasGpf(i) && resp_gpa_refill && need_gpa_req_match){
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
    }
```

Because `vle8ff.v` commits without a redirect and `sfence.vma` only asserts `flush_mmu`, `resp_gpa_refill` and `resp_gpa_gvpn` survive the remap and `sfence.vma`. When the subsequent `ld` to `0x40001238` takes a G-stage fault without hitting the bypass (`!p_hit`), `need_gpa_req_match` matches on `(need_gpa_vpn, need_gpa_s2xlate)`, suppressing a new `getGpa` PTW request (`!(resp_gpa_refill && need_gpa_req_match)`) and assembling `gpaddr` from the stale `resp_gpa_gvpn`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:410-436
      gvpn(d) :=  Mux(p_hit, p_gvpn, resp_gpa_gvpn)
      level(d) := Mux(p_hit, p_s1_level, resp_s1_level)
      isLeaf(d) := Mux(p_hit, p_s1_isLeaf, resp_s1_isLeaf)
      isFakePte(d) := Mux(p_hit, p_s1_isFakePte, resp_s1_isFakePte)
...
      val crossPageVaddr = Mux(isitlb || req_out(i).fullva(12) =/= vaddr(12), req_out(i).vaddr, req_out(i).fullva)
      val gpaddr_offset = Mux(isLeaf(d), get_off(crossPageVaddr), Cat(getVpnn(get_pn(crossPageVaddr), vpn_idx), 0.U(log2Up(XLEN/8).W)))
      val gpaddr = Cat(gvpn(d), gpaddr_offset)
      resp(i).bits.paddr(d) := Mux(enable, paddr, notTranslatePaddr)
      resp(i).bits.gpaddr(d) := Mux(r_s2xlate(d) === onlyStage2, crossPageVaddr, gpaddr)
```

`dtlb_ld` thus reports `0xC0003238` instead of `0x40005238`, writing the stale value `0x30000c8e` into `mtval2`.

### Expected behavior

After remapping `0x40001000` to GPA `0x40005000` and executing `sfence.vma`, the subsequent `ld` to `0x40001238` reports the updated guest physical address (`mtval2 = 0x1000148e`), matching NEMU and exiting with `HIT GOOD TRAP`.

### Environment

- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[tlb-vleff-need-gpa-stale-mtval2.zip](https://github.com/user-attachments/files/36615105/tlb-vleff-need-gpa-stale-mtval2.zip)

Attachment: `tlb-vleff-need-gpa-stale-mtval2.zip`. It contains `vleff-need-gpa-stale-mtval2.S`, `link.ld`, `vleff-stale-mtval2.bin`, the control `control-no-vleff.bin` (built with `-DCONTROL_NO_VLEFF`, replacing `vle8ff.v` with `nop`), `build.sh` (rebuilds both images and checks `SHA256SUMS`), and a short README.

In VS-mode under Sv39 + Sv39x4, `vle8ff.v` loads 32 bytes starting at `0x40000ff0` so elements 16..31 cross into `0x40001000` (mapped to faulting GPA `0xC0003000`), truncating `vl` to `16`. The guest then overwrites the VS-stage PTE for `0x40001000` to point to faulting GPA `0x40005000`, executes `sfence.vma`, and runs `ld s11, 0(0x40001238)`. The M-mode trap handler prints `C=<mcause> V=<mtval> G=<mtval2> L=<vl>` and exits with `a0 = 0` (`HIT GOOD TRAP`) if `mtval2 == 0x1000148e`, or `a0 = 1` (`HIT BAD TRAP`) if `mtval2 == 0x30000c8e`.

```bash
./build/emu -i vleff-stale-mtval2.bin --diff <nemu-so> -C 30000
./build/emu -i vleff-stale-mtval2.bin --no-diff -C 30000
./build/emu -i control-no-vleff.bin   --diff <nemu-so> -C 30000
./build/emu -i control-no-vleff.bin   --no-diff -C 30000
```

| Image | Mode | Result |
|---|---|---|
| `vleff-stale-mtval2.bin` | NEMU difftest | `mtval2 different ..., right = 0x000000001000148e, wrong = 0x0000000030000c8e`; `Core 0: ABORT`, `instrCnt = 74, cycleCnt = 5,296` |
| `vleff-stale-mtval2.bin` | `--no-diff` | `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`; `Core 0: HIT BAD TRAP at pc = 0x800002d0`, `instrCnt = 801, cycleCnt = 10,331` |
| `control-no-vleff.bin` | `--no-diff` & NEMU difftest | `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000020`; `Core 0: HIT GOOD TRAP at pc = 0x800002c4`, `instrCnt = 797, cycleCnt = 10,219` |

### Additional context

_No response_
