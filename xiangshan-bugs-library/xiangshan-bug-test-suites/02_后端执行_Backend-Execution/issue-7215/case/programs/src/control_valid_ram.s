.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP rule
    li t0, -1
    .4byte 0x3b029073 # csrw pmpaddr0, t0
    li t0, 0x1f
    .4byte 0x3a029073 # csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0
    la t0, strap_handler
    csrw stvec, t0
payload:
    li x1, 0x80010100
    li x31, 0x2fc
payload_start:
    lh x31, -0xf0(x1)     # aligned unmapped address 0x024689de -> loadAccessFault
    mul x30, x31, x0
    subw x29, x31, x30
    .4byte 0x0000006b     # GOODTRAP
1:  j 1b
.align 2
trap_handler:
    csrr t0, mepc
    csrr t2, mcause
    la t1, payload_start
    bltu t0, t1, 2f
3:  .4byte 0x0000006b     # GOODTRAP on payload trap
2:  j 2b
.align 2
strap_handler:
    csrr t0, sepc
    csrr t2, scause
    la t1, payload_start
    bltu t0, t1, 4f
5:  .4byte 0x0000006b
4:  j 4b
