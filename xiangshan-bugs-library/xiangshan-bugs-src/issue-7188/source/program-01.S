# B-042: vector load through a Svpbmt NC page (XiangShan kunminghu-v2). Bare metal, starts in M mode at 0x80000000.
# Expected: HIT GOOD TRAP (the vector load returns what the scalar store wrote). On ab00d4358: the vector load
# raises a load access fault (mcause 5) and the handler ends with a0 = 5 (HIT BAD TRAP).
  .globl _start
  .text
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0                # PMP: all memory RWX for S mode
  la t0, pt_root
  la t1, pt_l1
  srli t2, t1, 12
  slli t2, t2, 10
  ori t2, t2, 1
  sd t2, 16(t0)                   # root[2] -> pt_l1 (VA 0x80000000-0xbfffffff)
  li t3, 0x80000000
  srli t2, t3, 12
  slli t2, t2, 10
  ori t2, t2, 0xcf                # D A X W R V
  sd t2, 0(t1)                    # l1[0]: 2 MiB at 0x80000000, VA = PA, PBMT = PMA (code, data, tables)
  li t3, 0x80800000
  srli t2, t3, 12
  slli t2, t2, 10
  ori t2, t2, 0xcf
  li t4, 1
  slli t4, t4, 61
  or t2, t2, t4
  sd t2, 32(t1)                   # l1[4]: 2 MiB at 0x80800000, VA = PA, PBMT = NC (1)
  li t0, 1
  slli t0, t0, 62
  csrs menvcfg, t0                # menvcfg.PBMTE = 1
  la t0, pt_root
  srli t0, t0, 12
  li t1, 8
  slli t1, t1, 60
  or t0, t0, t1
  csrw satp, t0                   # Sv39
  sfence.vma
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 0x0a00
  csrs mstatus, t0                # MPP = S, VS = Initial
  la t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  li s0, 0x80800000               # NC page
  li t0, 0x1122334455667788
  sd t0, 0(s0)                    # scalar store to NC: completes
  ld a1, 0(s0)                    # scalar load from NC: completes, a1 = 0x1122334455667788
  vsetivli x0, 1, e64, m1, ta, ma
  vle64.v v1, (s0)                # vector load from NC: XiangShan raises load access fault (mcause 5, mtval 0x80800000)
  vmv.x.s a2, v1
  sub a0, a2, a1                  # 0 when the vector load returned the stored value
  ecall                           # to the M-mode handler, which ends the test with a0

  .align 2
handler:
  csrr t1, mcause
  li t2, 9                        # ecall from S mode: keep a0
  beq t1, t2, 1f
  mv a0, t1                       # any other trap: end with a0 = mcause
1:
  .word 0x0005006b                # XiangShan/NEMU trap: a0 = 0 is GOOD TRAP

  .align 12
pt_root: .zero 4096
pt_l1:   .zero 4096
