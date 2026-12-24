.option norvc
.section .text.init
.globl _start
_start:
    li t0, -1
    .4byte 0x3b029073 # csrw pmpaddr0, t0
    li t0, 0x1f
    .4byte 0x3a029073 # csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # 1. Legal baseline: miselect = 0x30
    li t0, 0x30
    csrw 0x350, t0
    csrr s0, 0x350

    # 2. Out-of-range with bit 8 == 1 (0x155): rejected in both DUT and NEMU -> stays 0x30
    li t0, 0x155
    csrw 0x350, t0
    csrr s1, 0x350

    # 3. Out-of-range with bit 8 == 0, bit 9 == 1 (0x255): DUT truncates to 0x55, NEMU keeps 0x30
    li t0, 0x255
    csrw 0x350, t0
    csrr s2, 0x350

    # 4. Out-of-range with bit 63 == 1 (0x8000000000000000): DUT truncates to 0x0, NEMU keeps 0x30
    li t0, 1
    slli t0, t0, 63
    csrw 0x350, t0
    csrr s3, 0x350

    # 5. Same pattern for siselect (0x150): 0x1055 rejected, 0x2055 truncated to 0x55 in DUT
    li t0, 0x30
    csrw 0x150, t0
    li t0, 0x1055
    csrw 0x150, t0
    csrr s4, 0x150
    li t0, 0x2055
    csrw 0x150, t0
    csrr s5, 0x150

    # 6. Same pattern for vsiselect (0x250): 0x1055 rejected, 0x2055 truncated to 0x55 in DUT
    li t0, 0x30
    csrw 0x250, t0
    li t0, 0x1055
    csrw 0x250, t0
    csrr s6, 0x250
    li t0, 0x2055
    csrw 0x250, t0
    csrr s7, 0x250

    # Verify DUT truncation signature in s0..s7
    li a0, 1
    li t1, 0x30
    bne s0, t1, done
    bne s1, t1, done
    bne s4, t1, done
    bne s6, t1, done
    li t2, 0x55
    bne s2, t2, done
    bne s5, t2, done
    bne s7, t2, done
    bnez s3, done
    li a0, 0
done:
    .4byte 0x0000006b
1:  j 1b

.align 2
trap_handler:
    li a0, 2
    .4byte 0x0000006b
2:  j 2b
