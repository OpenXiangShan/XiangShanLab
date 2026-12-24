### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v2

### Describe the bug

When a vector store traps on one element, its later elements can stay in the store queue for a while. They have no fault of their own, so nothing stops a load in the trap handler from taking their data. They are then dropped and never reach memory. Two loads of the same address in the handler return the new value first and the old value second.

This is related to #7341, but it is a different case. #7341 is about a scalar store whose own `hasException` is set, and #7342 adds `!hasException(j)` to `allValidVec`. Here `hasException` is 0 for the entry that is forwarded: the fault is on an earlier element. With the condition of #7342 added to all three load ports of the generated Verilog, our programs for the scalar case pass and the programs for this case still fail.

The dequeue side already handles both cases. It drops an entry when its own `hasException` is set, or when an earlier element of the same instruction trapped. The forwarding side has no such check:

```scala
// StoreQueue.scala:675 (forwarding)
val allValidVec  = WireInit(VecInit((0 until StoreQueueSize).map(j => addrvalid(j) && datavalid(j) && allocated(j))))
```

```scala
// StoreQueue.scala:1219-1221, 1225 (dequeue)
val exceptionValid = if(i == 0) hasException(rdataPtrExt(0).value) else {
  hasException(rdataPtrExt(i).value) || (isVec(ptr) && isVec(rdataPtrExt(i-1).value) && !previousVecLastFlow &&
    hasException(rdataPtrExt(i-1).value) && uop(rdataPtrExt(i).value).robIdx === uop(rdataPtrExt(i-1).value).robIdx)
}
val vecHasExceptionFlagValid = vecExceptionFlag.valid && isVec(ptr) && vecExceptionFlag.bits.robIdx === uop(ptr).robIdx && !previousVecLastFlow
```

### Expected behavior

The two loads must agree. A vector store may have updated elements past the one that trapped, in idempotent memory ("Precise vector traps" in the ISA manual), so the new value alone would be fine. The old value after the new one is not:

- If the element was written, the second load must return the new value.
- If it was not written, there is no store that the first load could have read the new value from (load value axiom, RVWMO).

### Environment

- Hardware
  - Memory (GB): 376
- Software
  - Operating system: Ubuntu 24.04.4 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3
  - verilator version: Verilator 5.054 2026-11-01
- Repo
  - XiangShan commit id: `f2145ad6d` (latest, `MinimalConfig`); also `ab00d4358` (`MinimalConfig` and `DefaultConfig`)
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig -j16`, and the same with `CONFIG=DefaultConfig`
  - Run command: `./build/emu --no-diff -i vfwd.bin -C 200000`

### To Reproduce

`vfwd.S` below is complete. Elements 0 and 1 of the vector store are in a page that a locked PMP entry closes, and elements 2 and 3 are in the next page, which is open. The handler loads element 2 twice. The 17 older stores keep the store queue busy.

```
riscv64-unknown-elf-gcc -march=rv64gcv_zicsr -mabi=lp64d -static -mcmodel=medany -nostdlib -nostartfiles -Wl,-n -Ttext=0x80000000 vfwd.S -o vfwd.elf
riscv64-unknown-elf-objcopy -O binary vfwd.elf vfwd.bin
```

Results on the unmodified simulator:

| Program | `f2145ad6d`, MinimalConfig | `ab00d4358`, MinimalConfig and DefaultConfig |
|---|---|---|
| `vfwd` | `HIT BAD TRAP at pc = 0x80000154` | `HIT BAD TRAP at pc = 0x80000154` |
| `vfwd_ctl` (built with `-DCONTROL`: no older stores) | `HIT GOOD TRAP at pc = 0x800000d4` | `HIT GOOD TRAP at pc = 0x800000d4` |

In `vfwd` the first load returns `0x0000000077777777` (the data of the vector store) and the second load returns `0x1111111111111111` (the memory).

<details><summary>vfwd.S</summary>

```asm
# A vector store traps on its first element (PMP). A later element lies in the next page, which is allowed.
# The trap handler loads the later element's address twice, with a fence between the loads.
# a0 at the end: 0 = both loads give the same value; 1 = new value, then old value (wrong).
# -DCONTROL: without the older stores that keep the store queue busy.
.section .text.init,"ax",@progbits
.globl _start
.option norvc
.option norelax
_start:
    csrsi 0x744, 8                      # mnstatus.NMIE
    li    t0, 0x6600                    # mstatus.VS, FS
    csrs  mstatus, t0
    li    t0, 1 << 42                   # mstatus.MDT is 1 after reset
    csrc  mstatus, t0
    la    t0, handler
    csrw  mtvec, t0
    la    s0, page
    srli  t0, s0, 2
    ori   t0, t0, 0x1ff
    csrw  pmpaddr0, t0                  # entry 0: `page`, 4 KiB, locked, no access
    li    t0, -1
    csrw  pmpaddr1, t0                  # entry 1: everything else, RWX
    li    s2, 4096
    add   s2, s0, s2                    # address of element 2: the first word after `page`
    li    t0, 0x1111111111111111
    sd    t0, 0(s2)
    ld    t1, 0(s2)
    li    t0, 0x1f98
    csrw  pmpcfg0, t0
    vsetivli zero, 4, e64, m2, ta, ma
    li    t0, 0x77777777
    vmv.v.x v8, t0
    addi  a1, s2, -16                   # elements 0 and 1 in `page`, elements 2 and 3 after it
    li    t1, 0x80400000
    li    t2, 4096 + 64
    fence rw, rw
#ifndef CONTROL
    .rept 17
    sd    t1, 0(t1)                     # older stores, each to a cold line
    add   t1, t1, t2
    .endr
#endif
    vse64.v v8, (a1)                    # store access fault at element 0
    li    a0, 2                         # not reached
    j     end
.balign 64
handler:
    ld    a2, 0(s2)
    fence rw, rw
    ld    a3, 0(s2)
    xor   a0, a2, a3
    snez  a0, a0
end:
#ifdef TOHOST
    slli  t0, a0, 1
    ori   t0, t0, 1
    la    t1, tohost
    sd    t0, 0(t1)
#else
    .word 0x0005006b                    # end of simulation, a0 = 0: good trap
#endif
1:  j     1b
.section .tohost,"aw",@progbits
.balign 64
.globl tohost
tohost: .dword 0
.balign 64
.globl fromhost
fromhost: .dword 0
.data
.balign 4096
page: .zero 8192
```

</details>

### Additional context

- A possible fix is to let the forwarding side use the same condition as the dequeue side: an entry of a vector store must not be forwarded when an earlier element of the same instruction has trapped. We tried this in the generated Verilog together with the condition of #7342, and all our programs for both cases pass. We did not run your regression tests, and we did not write the Chisel change.
- We also saw the scalar case of #7341 with `DefaultConfig`.
