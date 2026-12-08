# PR #3966: a CSR write whose address is not in csrRwMap still reaches the
#           distributed (shadow) PMP/PMA copy.
#
# bug RTL 547d96ac (NewCSR.scala):
#   private val noCSRIllegal =
#     (ren || wen) && Cat(csrRwMap.keys.toSeq.sorted.map(a => !(addr === a.U))).andR
#   ...
#   normalCSRValid -> (permitMod.io.out.EX_II || noCSRIllegal)   // exception only
#   io.distributedWenLegal := wenLegalReg                          // no noCSRIllegal
#
# wenLegalReg is permitMod.io.out.hasLegalWen (= wen && !(EX_II||EX_VI)) delayed
# one cycle.  The distributed write in wrapper/CSR.scala drives
# custom.distribute_csr.w.{valid,addr,data}, and the PMP/PMA shadow consumes it:
#   MaskedRegMap.generate(mapping, w.bits.addr, rdata, w.valid, w.bits.data)
# with mapping = pmpMapping ++ pmaMapping (PmacfgBase=0x7C0, PmaaddrBase=0x7C8).
# An illegal write to a PMA CSR (not in csrRwMap: it raises EX_II and has no
# architectural copy) therefore still modifies the live PMA used by the
# memory pipeline.  fix 2b1f9796:
#   private val noCSRIllegalReg = RegEnable(noCSRIllegal, ren || wen)
#   io.distributedWenLegal := wenLegalReg && !noCSRIllegalReg
#
# PMA layout used here (PMA.scala pma_init + pmp_gen_mapping):
#   the pma Vec is built from the reversed addPMA list, so Vec(0) is the last
#   entry (a filler A=OFF) and has the highest priority (ParallelPriorityMux);
#   CSR 0x7C0 covers Vec(0..7) (byte0 = Vec(0)), CSR 0x7C8 is Vec(0).addr.
#   The default DRAM range [0x8000_0000, 0x800_0000_0000) is Vec(14) and is
#   not touched.
#
# Test (same shape as the proven pr3703 fetch test):
#   M: PMP entry 0 = TOR [0, 2^46) RWX; medeleg=0.
#   M: sd 0x73 ("ecall") to the separately mapped page 0x80100000; fence.i.
#   M: two illegal CSR writes (each traps mcause=2, handler skips them):
#        csrrw zero, 0x7C0, 0x18        # Vec(0): A=NAPOT, x=w=r=0
#        csrrw zero, 0x7C8, 0x200401FF  # NAPOT base 0x80100000, 4KiB
#   M: fence; mret to S at 0x80100000.
#        buggy: shadow PMA covers 0x80100000 with x=0 -> instruction access
#               fault (mcause 1) before the ecall  -> BUG pr3966
#        fixed: no shadow write, default DRAM PMA -> ecall executes, traps
#               to M with mcause 9               -> PASS pr3966
#include "common.inc"
.option norvc

.equ STUB_PAGE, 0x80100000
.equ ECALL_INSN, 0x73

.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80080000              # keep the stack away from the stub page
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero
  csrw medeleg, zero

  # PMP entry 0: TOR [0, 2^46), R/W/X -- S-mode must be able to fetch
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # stub page: a single 4-byte ecall
  li t0, STUB_PAGE
  li t1, ECALL_INSN
  sd t1, 0(t0)
  fence.i
  lw s1, 0(t0)
  PRV msg_stub, s1
  li t2, ECALL_INSN
  bne s1, t2, v_err

  # illegal CSR write #1: PMA config CSR 0x7C0 (not in csrRwMap)
  # 0x18 -> byte0 (Vec(0)): a=NAPOT(3), l=c=atomic=0, x=w=r=0
  li t1, 0x18
  csrrw zero, 0x7c0, t1

  # illegal CSR write #2: PMA address CSR 0x7C8 (Vec(0))
  # NAPOT base 0x80100000, 4KiB: (0x80100000 + 0x7FF) >> 2
  li t1, 0x200401FF
  csrrw zero, 0x7c8, t1

  fence

  # enter S-mode at the stub page; the instruction fetch goes through PMA
  li t0, 0x1800
  csrc mstatus, t0               # MPP = 0
  li t0, (1 << 11)
  csrs mstatus, t0               # MPP = S
  li t0, STUB_PAGE
  csrw mepc, t0
  mret

# ---- trap handler --------------------------------------------------------
m_trap:
  csrr s2, mcause
  li t1, 2
  beq s2, t1, m_illegal          # illegal writes to 0x7C0/0x7C8: skip
  li t1, 9
  beq s2, t1, v_pass             # S ecall: stub executed -> fixed behaviour
  # anything else is the buggy shadow PMA rejecting the stub fetch/access
  la a0, msg_trap
  call puts
  mv a0, s2
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  la a0, msg_bug
  call puts
  j halt
m_illegal:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

v_pass:
  la a0, msg_pass
  call puts
  j halt
v_err:
  la a0, msg_err
  call puts
  j halt

.section .rodata
msg_stub: .asciz "STUB "
msg_trap: .asciz "TRAP mcause/mepc/mtval "
msg_pass: .asciz "PASS pr3966 illegal PMA CSR write did not reach the distributed PMA shadow\n"
msg_bug:  .asciz "BUG pr3966 illegal PMA CSR write modified the distributed PMA shadow\n"
msg_err:  .asciz "ERROR pr3966 setup failed\n"
