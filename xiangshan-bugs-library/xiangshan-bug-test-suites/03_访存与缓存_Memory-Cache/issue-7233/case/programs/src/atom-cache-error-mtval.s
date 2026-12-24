# Reproducer for issue 7233: AtomicsUnit omits atom_override_xtval on DCache
# tl_denied/tl_corrupt faults, so mtval/stval is taken from a stale
# LoadExceptionBuffer address instead of the faulting AMO vaddr.
#
# Stage 0: take a load access fault at 0x20000000 (uncached illegal peripheral),
#          which leaves 0x20000000 in lsq.io.exceptionAddr.vaddr.
# Stage 1: fill all 4 ways of L1D set 0 with dirty lines A0..A3.
#          Arm L1D data pseudo-error injection (CtrlUnit at 0x38022000), then
#          load B in the same set to evict one A_i and send a corrupt
#          ReleaseData to L2, setting L2 dataErr on that line.
# Stage 2: AMO each A_i. The evicted A_i misses; L2 returns a corrupt GrantData,
#          so AtomicsUnit raises hardwareError (cause 19) with tl_corrupt.
#          The trap handler checks mtval == faulting AMO vaddr (current s1).
#          Buggy RTL reports stale 0x20000000 -> HIT BAD TRAP.
#          Fixed RTL reports the AMO address -> HIT GOOD TRAP.
  .section .text.init
  .option norvc
  .globl _start
_start:
  la t0, trap_handler
  csrw mtvec, t0
  # Lock a TOR PMP entry denying M-mode access to [0x20000000, 0x20001000).
  # M-mode bypasses unlocked entries, but a locked entry (L=1) is enforced.
  # Entry 0 supplies the TOR lower bound, entry 1 the locked upper bound.
  li t0, 0x08000000          # 0x20000000 >> 2
  csrw pmpaddr0, t0
  li t0, 0x08000400          # 0x20001000 >> 2
  csrw pmpaddr1, t0
  li t0, 0x8800              # entry1: L=1, A=TOR, R=W=X=0; entry0: off
  csrw pmpcfg0, t0
  # Ensure Smblockctl.CACHE_ERROR_ENABLE (bit 6) is set.
  csrr t0, 0x5c3
  ori t0, t0, 0x40
  csrw 0x5c3, t0

  li s10, 0                 # trap stage: 0 = load access fault, 1 = AMO hardwareError
  li s1, 0                  # expected faulting vaddr for stage 1

  # Stage 0: PMP-denied load from 0x20000000. This raises a genuine
  # loadAccessFault with vaddr 0x20000000, and on v2 leaves 0x20000000 in the
  # stale LoadExceptionBuffer req.fullva used as lsq.io.exceptionAddr.vaddr.
  li t0, 0x20000000
  ld t1, 0(t0)

  # Stage 1: fill all four ways of one L1D set. DefaultConfig L1D is
  # 4-way 16KB (256 sets). kunminghu-v2 indexes by bits[13:6]; v3 hashes
  # bits[47:12] in 2-bit XOR pairs into the upper two index bits. All
  # addresses below keep bits[13:6]=0 and the same 2-bit hash (v3 set 0x40)
  # while using distinct tags: the 0x4000/0x40000 stride pairs cancel in
  # the hash, and B uses a 0x100000/0x400000 cancelling pair.
  li t0, 0x80010000
  li t1, 0x1111111111111111
  sd t1, 0(t0)
  li t0, 0x80054000
  li t1, 0x2222222222222222
  sd t1, 0(t0)
  li t0, 0x80098000
  li t1, 0x3333333333333333
  sd t1, 0(t0)
  li t0, 0x800dc000
  li t1, 0x4444444444444444
  sd t1, 0(t0)
  fence rw, rw

  # Program nonzero toggle masks for all 8 data banks.
  li t0, 0x38022010
  li t1, -1
  sd t1, 0(t0)
  sd t1, 8(t0)
  sd t1, 16(t0)
  sd t1, 24(t0)
  sd t1, 32(t0)
  sd t1, 40(t0)
  sd t1, 48(t0)
  sd t1, 56(t0)
  # ctrl: bank=0xff, comp=1 (data), ede=0, persist=0, ese=1 -> 0xff9
  li t0, 0x38022000
  li t1, 0xff9
  sd t1, 0(t0)
  fence rw, rw

  # Load B from the same set; replacement evicts one dirty A_i. The victim
  # data read is corrupted by the pseudo error, so the voluntary ReleaseData
  # sent to L2 carries corrupt=1 and L2 records dataErr on A_i.
  li t0, 0x80510000
  ld t1, 0(t0)
  fence rw, rw

  # Give the writeback queue / L2 time to process the corrupt ReleaseData.
  # Keep the loop short so the ROB can fetch past the AMOs into the younger
  # PMP-denied accesses before the faulting AMO commits.
  li t2, 64
1:
  addi t2, t2, -1
  bnez t2, 1b

  # Stop the injector (best effort; the pipeline valid may stay until a hit).
  li t0, 0x38022000
  sd zero, 0(t0)
  fence rw, rw

  # Stage 2: AMO the evicted line A0 first, then put younger PMP-denied
  # accesses immediately after it. A0 is the way-0 victim of the B load in
  # both v2 and v3, so this first AMO misses and receives corrupt GrantData.
  # The younger accesses give v3 ExceptionInfoGen a valid exception with
  # vaddr 0x20000000 before the AMO trap commits; because AtomicsUnit omits
  # atom_override_xtval, the AMO's hardwareError trap then captures this
  # younger/stale 0x20000000 as mtval instead of the faulting AMO vaddr.
  # If no AMO faulted, the first younger access traps with cause 5/7 and is
  # reported as unexpected.
  li t0, 0x20000000
  li s1, 0x80010000
  amoadd.d t1, t2, (s1)
  ld a2, 0(t0)
  ld a3, 0(t0)
  sd zero, 0(t0)
  ld a4, 0(t0)

  # Remaining A_i AMOs (flushed when the A0 AMO traps).
  li s1, 0x80054000
  amoadd.d t1, t2, (s1)
  li s1, 0x80098000
  amoadd.d t1, t2, (s1)
  li s1, 0x800dc000
  amoadd.d t1, t2, (s1)

  # No trap means no cache-error was observed: report good trap.
  li a0, 0
  .insn r 0x6b, 0, 0, x0, a0, x0
2:
  j 2b

trap_handler:
  csrr t5, mcause
  csrr t6, mtval
  beqz s10, first_trap
  # Stage 1: expect hardwareError (cause 19) with mtval == faulting AMO vaddr.
  li t4, 19
  bne t5, t4, unexpected
  bne t6, s1, stale_mtval
  # mtval matches faulting vaddr: fixed behavior.
  li a0, 0
  .insn r 0x6b, 0, 0, x0, a0, x0
3:
  j 3b

first_trap:
  # Stage 0: expect loadAccessFault (cause 5) at 0x20000000.
  li t4, 5
  bne t5, t4, unexpected
  li t4, 0x20000000
  bne t6, t4, unexpected
  li s10, 1
  csrr t4, mepc
  addi t4, t4, 4
  csrw mepc, t4
  mret

stale_mtval:
  # Bug reproduced: print mcause and the stale mtval via UART, then bad trap.
  mv s2, t5
  mv s3, t6
  mv a1, s2
  jal ra, puthex
  mv a1, s3
  jal ra, puthex
  li a0, 0xBAD
  .insn r 0x6b, 0, 0, x0, a0, x0
4:
  j 4b

unexpected:
  mv s2, t5
  mv s3, t6
  mv a1, s2
  jal ra, puthex
  mv a1, s3
  jal ra, puthex
  li a0, 0xBAD
  .insn r 0x6b, 0, 0, x0, a0, x0
5:
  j 5b

puthex:
  li t3, 60
6:
  srl t4, a1, t3
  andi t4, t4, 15
  li t5, 10
  blt t4, t5, 7f
  addi t4, t4, 87
  j 8f
7:
  addi t4, t4, '0'
8:
  li t6, 0x40600004
  sb t4, 0(t6)
  addi t3, t3, -4
  bgez t3, 6b
  li t4, '\n'
  sb t4, 0(t6)
  ret
