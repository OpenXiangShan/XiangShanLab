/* Does a VS-stage page-table walk use the memory type that the G-stage PTE gives the guest's page table?
 *
 * The guest runs in VS mode with Sv39 over Sv39x4. Its last-level page table is the guest-physical page 0x80202000.
 * Cell k uses its own PTE in that table, PTE_k = 0x80202000 + 8 * (8 + 16 * k), so no two cells share a cache line.
 * PTE_k maps the virtual page X_k = 0x100000000 + 4096 * (8 + 16 * k). The guest reaches the table through the
 * virtual page T = 0x100180000. Every VS-stage PTE has PBMT = 0, so the guest's own loads and stores of the table take
 * the memory type of the table's G-stage PTE.
 *
 *   1. VS mode: load X_k                           PTE_k maps the page OLD
 *   2. VS mode: store to PTE_k, through T, a PTE that maps the page NEW; load it back through T; FENCE
 *   3. VS mode: SFENCE.VMA x0, x0; load X_k again  the walk must see the new PTE
 *
 *   cell  G-stage PBMT of the page tables  difference
 *   0     PMA                              none (control: cacheable tables)
 *   1     NC                               none
 *   2     IO                               none
 *   3     NC                               between 2 and 3, M mode executes CBO.FLUSH on PTE_k
 *   4     NC                               no step 1: the guest does not load X_k before the store
 *
 * The cells run in the order 4, 0, 1, 2, 3, to limit what cell 4 inherits from the other cells.
 *
 * For each cell M mode prints:
 *
 *   cell <k> <step 1> <PTE_k read back in step 2> <step 3> <PTE_k read in M mode> <the same after CBO.FLUSH>
 *
 * The page OLD holds 01d01d01d01d01d0 and the page NEW holds 4e4e4e4e4e4e4e4e; 5e5e5e5e5e5e5e5e means no load. Before
 * each cell M mode writes the page tables with cacheable stores and then executes the sequence that Svpbmt gives for a
 * change of cacheability: FENCE IORW,IORW, CBO.FLUSH on every line, FENCE IORW,IORW.
 */
    .option norvc
    .option norelax
#define VSROOT 0x80200000
#define VSL1   0x80201000
#define VSL0   0x80202000
#define GROOT  0x80210000
#define GL1    0x80214000
#define GL0    0x80215000
#define OLD_PA 0x80400000
#define NEW_PA 0x80401000
#define XBASE  0x100000000
#define TVA    0x100180000
#define NOLOAD 0x5e5e5e5e5e5e5e5e

    .section .text.init,"ax",@progbits
    .globl _start
_start:
    la sp, stack_top
    la t0, trap
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mideleg, zero
    csrw mie, zero
    csrci mstatus, 8
    jal ra, platform_init
    li t0, 1
    slli t0, t0, 42
    csrc mstatus, t0              /* mstatus.MDT = 0 */
    li t0, -1
    srli t0, t0, 10
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0
    li t0, 1
    slli t0, t0, 62
    csrs menvcfg, t0              /* menvcfg.PBMTE = 1: G-stage PTEs may use PBMT */
    csrr a0, menvcfg
    and a0, a0, t0
    beqz a0, no_pbmte
    csrw henvcfg, zero            /* henvcfg.PBMTE = 0: no VS-stage PTE uses PBMT */
    csrw hstatus, zero
    csrw hedeleg, zero
    csrw hideleg, zero
    csrw satp, zero
    li t0, OLD_PA
    li t1, 0x01d01d01d01d01d0
    sd t1, 0(t0)
    li t0, NEW_PA
    li t1, 0x4e4e4e4e4e4e4e4e
    sd t1, 0(t0)
    li t0, VSROOT                 /* clear the tables */
    li t1, VSL0 + 0x1000
1:  sd zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b
    li t0, GROOT
    li t1, GL0 + 0x1000
1:  sd zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b
    li s0, 4
    jal ra, run_cell
    li s0, 0
    jal ra, run_cell
    li s0, 1
    jal ra, run_cell
    li s0, 2
    jal ra, run_cell
    li s0, 3
    jal ra, run_cell
    la a0, text_done
    jal ra, puts
    li a0, 0
    j finish
no_pbmte:
    la a0, text_pbmte
    jal ra, puts
    li a0, 1
    j finish

/* s0 = cell; s1 = PTE_k's physical address; s2 = X_k; s3 = PTE_k through T; s4 = the G-stage PBMT bits;
 * s5 = first load; s6 = read back; s7 = second load; s8 = the PTE that maps NEW; s9 = return address. */
run_cell:
    mv s9, ra
    slli t0, s0, 4
    addi t0, t0, 8                /* the PTE index */
    slli t1, t0, 3
    li s1, VSL0
    add s1, s1, t1
    li s3, TVA
    add s3, s3, t1
    slli t1, t0, 12
    li s2, XBASE
    add s2, s2, t1
    la t0, cell_pbmt
    slli t1, s0, 3
    add t0, t0, t1
    ld s4, 0(t0)
    slli s4, s4, 61
    li s5, NOLOAD
    li s6, NOLOAD
    li s7, NOLOAD

    /* VS stage: root[2] = 1 GiB identity leaf; root[4] -> L1; L1[0] -> L0; L0[384] = the table page */
    li t0, VSROOT
    li t1, (0x80000000 >> 2) | 0xcf
    sd t1, 16(t0)
    li t1, (VSL1 >> 2) | 1
    sd t1, 32(t0)
    li t0, VSL1
    li t1, (VSL0 >> 2) | 1
    sd t1, 0(t0)
    li t0, VSL0 + 384 * 8
    li t1, (VSL0 >> 2) | 0xc7
    sd t1, 0(t0)
    li t1, (OLD_PA >> 2) | 0xc7
    sd t1, 0(s1)
    li s8, (NEW_PA >> 2) | 0xc7
    /* G stage: root[2] -> L1; L1[0] and L1[2] = 2 MiB identity leaves; L1[1] -> L0, 4 KiB identity leaves; the
     * three VS-stage tables' leaves carry the cell's PBMT */
    li t0, GROOT
    li t1, (GL1 >> 2) | 1
    sd t1, 16(t0)
    li t0, GL1
    li t1, (0x80000000 >> 2) | 0xdf
    sd t1, 0(t0)
    li t1, (0x80400000 >> 2) | 0xdf
    sd t1, 16(t0)
    li t1, (GL0 >> 2) | 1
    sd t1, 8(t0)
    li t0, GL0
    li t1, (VSROOT >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 0(t0)
    li t1, (VSL1 >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 8(t0)
    li t1, (VSL0 >> 2) | 0xd7
    or t1, t1, s4
    sd t1, 16(t0)
    fence iorw, iorw
    li t0, VSROOT
    li t1, VSL0 + 0x1000
2:  cbo.flush 0(t0)
    addi t0, t0, 64
    bltu t0, t1, 2b
    fence iorw, iorw

    li t0, (8 << 60) | (GROOT >> 12)
    csrw hgatp, t0
    li t0, (8 << 60) | (VSROOT >> 12)
    csrw vsatp, t0
    csrw vsstatus, zero
    hfence.gvma
    hfence.vvma
    sfence.vma

    la t0, cell_entry
    slli t1, s0, 3
    add t0, t0, t1
    ld t0, 0(t0)
    jal ra, enter_guest           /* returns at the guest's first ECALL: PTE_k is stored */
    li t0, 3
    bne s0, t0, 3f
    fence iorw, iorw
    cbo.flush 0(s1)
    fence iorw, iorw
3:  la t0, guest_again
    jal ra, enter_guest           /* returns at the guest's second ECALL */

    ld s10, 0(s1)
    fence iorw, iorw
    cbo.flush 0(s1)
    fence iorw, iorw
    ld s11, 0(s1)
    la a0, text_cell
    jal ra, puts
    addi a0, s0, 48
    jal ra, putc
    mv a0, s5
    jal ra, puthex
    mv a0, s6
    jal ra, puthex
    mv a0, s7
    jal ra, puthex
    mv a0, s10
    jal ra, puthex
    mv a0, s11
    jal ra, puthex
    li a0, 10
    jal ra, putc
    mv ra, s9
    ret

/* Enter VS mode at t0; the guest's ECALL comes back to ra in M mode. */
enter_guest:
    mv s11, ra
    li t1, 0x1880
    csrc mstatus, t1              /* MPP = U, MPIE = 0 */
    li t1, 0x800
    csrs mstatus, t1              /* MPP = S */
    li t1, 1
    slli t1, t1, 39
    csrs mstatus, t1              /* MPV = 1 */
    csrw mepc, t0
    mret

/* ---- VS mode ---- */
    .balign 64
guest:
    ld s5, 0(s2)                  /* step 1 */
    sd s8, 0(s3)                  /* step 2 */
    fence iorw, iorw
    ld s6, 0(s3)
    fence iorw, iorw
    ecall
1:  j 1b
    .balign 64
guest_no_load:                    /* cell 4: step 2 only */
    sd s8, 0(s3)
    fence iorw, iorw
    ld s6, 0(s3)
    fence iorw, iorw
    ecall
1:  j 1b
    .balign 64
guest_again:
    li t0, 500
2:  addi t0, t0, -1
    bnez t0, 2b
    sfence.vma zero, zero         /* step 3 */
    ld s7, 0(s2)
    ecall

/* ---- M mode ---- */
    .balign 64
trap:
    csrr t0, mcause
    li t1, 10                     /* environment call from VS mode */
    bne t0, t1, unexpected
    li t0, 0x1800
    csrs mstatus, t0              /* MPP = M */
    li t0, 1
    slli t0, t0, 39
    csrc mstatus, t0              /* MPV = 0 */
    li t0, 1
    slli t0, t0, 42
    csrc mstatus, t0              /* MDT = 0 */
    csrw mepc, s11
    mret
unexpected:
    la a0, text_trap
    jal ra, puts
    addi a0, s0, 48
    jal ra, putc
    csrr a0, mcause
    jal ra, puthex
    csrr a0, mepc
    jal ra, puthex
    csrr a0, mtval
    jal ra, puthex
    csrr a0, mtval2
    jal ra, puthex
    li a0, 10
    jal ra, putc
    li a0, 1
    j finish

puts:
    mv a2, ra
    mv a3, a0
1:  lbu a0, 0(a3)
    beqz a0, 2f
    jal ra, putc
    addi a3, a3, 1
    j 1b
2:  mv ra, a2
    ret
puthex:                           /* a space, then a0 as 16 hexadecimal digits */
    mv a2, ra
    mv a3, a0
    li a0, 32
    jal ra, putc
    li a4, 60
1:  srl a0, a3, a4
    andi a0, a0, 15
    li t1, 10
    bltu a0, t1, 2f
    addi a0, a0, 39
2:  addi a0, a0, 48
    jal ra, putc
    addi a4, a4, -4
    bgez a4, 1b
    mv ra, a2
    ret
    .weak platform_init, putc, finish
platform_init:
    csrsi 0x744, 8                /* mnstatus.NMIE = 1 */
    ret
putc:                             /* the UARTLite transmit register */
    li t0, 0x40600004
    sw a0, 0(t0)
    ret
finish:
    .word 0x0000006b              /* the emulator's trap instruction: a0 = 0 is a good trap */
    j finish

    .section .rodata,"a",@progbits
    .balign 8
cell_pbmt:  .dword 0, 1, 2, 1, 1
cell_entry: .dword guest, guest, guest, guest, guest_no_load
text_cell:  .asciz "cell "
text_done:  .asciz "done\n"
text_trap:  .asciz "unexpected trap in cell "
text_pbmte: .asciz "menvcfg.PBMTE is not writable\n"
    .section .bss,"aw",@nobits
    .balign 16
    .zero 1024
stack_top:
