# Rebuildable assembly source for case/programs/elf/test.elf
# Reconstructed from the retained ELF (symtab, section bytes) and disassembly.
# Layout: .text @ 0x80000000 (0xff8), .rodata @ 0x80000ff8 (0x268),
#         .eh_frame @ 0x80001260 (0x814), .bss @ 0x80001a80 (0x10118, NOBITS).
.option norelax
.option arch, rv64i2p1_m2p0_a2p1_f2p2_d2p2_c2p0_v1p0_zicbop1p0_zicsr2p0_zifencei2p0_zmmul1p0_zaamo1p0_zalrsc1p0_zve32f1p0_zve32x1p0_zve64d1p0_zve64f1p0_zve64x1p0_zvl128b1p0_zvl32b1p0_zvl64b1p0
.attribute 4, 16

.section .text, "ax", @progbits
.globl _start
.type _start, @function
_start:
    .option norvc
    li s0,0  # 80000000: 00000413
    .option rvc
    lui a0,0x6  # 80000004: 6519
    .option norvc
    addiw a0,a0,1536  # 80000006: 6005051b
    csrs mstatus,a0  # 8000000a: 30052073
    csrwi fcsr,0  # 8000000e: 00305073
    csrr a0,mhartid  # 80000012: f1402573
    auipc tp,0x12  # 80000016: 00012217
    addi tp,tp,-22  # 8000001a: fea20213
    addi sp,a0,1  # 8000001e: 00150113
    .option rvc
    slli sp,sp,0x11  # 80000022: 0146
    add sp,sp,tp  # 80000024: 9112
    .option norvc
    slli a2,a0,0x11  # 80000026: 01151613
    .option rvc
    add tp,tp,a2  # 8000002a: 9232
    .option norvc
    jal .L_80000f6e  # 8000002c: 743000ef
.L_80000030:
    .word 0x0005006b
    .option rvc
    j .L_80000030  # 80000034: bff5
.L_80000036:
.globl xsrt_init
.type xsrt_init, @function
xsrt_init:
.size xsrt_init, 36
    mv a3,a0  # 80000036: 86aa
    beqz a0,.L_80000058  # 80000038: c105
    mv a5,a0  # 8000003a: 87aa
    .option norvc
    addi a4,a0,72  # 8000003c: 04850713
.L_80000040:
    sd zero,0(a5)  # 80000040: 0007b023
    .option rvc
    addi a5,a5,8  # 80000044: 07a1
    .option norvc
    bne a5,a4,.L_80000040  # 80000046: fee79de3
    .option rvc
    mv a0,a3  # 8000004a: 8536
    .option norvc
    auipc a5,0x12  # 8000004c: 00012797
    sd a3,-1292(a5)  # 80000050: aed7ba23
    j .L_80000bf0  # 80000054: 39d0006f
.L_80000058:
    .option rvc
    ret  # 80000058: 8082
.L_8000005a:
.globl xsrt_finish_pass
.type xsrt_finish_pass, @function
xsrt_finish_pass:
.size xsrt_finish_pass, 24
    beqz a0,.L_80000070  # 8000005a: c919
    ld a4,32(a0)  # 8000005c: 7118
    .option norvc
    sd zero,40(a0)  # 8000005e: 02053423
    .option rvc
    li a1,0  # 80000062: 4581
    andi a4,a4,-3  # 80000064: 9b75
    .option norvc
    ori a4,a4,1  # 80000066: 00176713
    .option rvc
    sd a4,32(a0)  # 8000006a: f118
    .option norvc
    j .L_80000bfa  # 8000006c: 38f0006f
.L_80000070:
    .option rvc
    ret  # 80000070: 8082
.L_80000072:
.globl xsrt_finish_fail
.type xsrt_finish_fail, @function
xsrt_finish_fail:
.size xsrt_finish_fail, 18
    beqz a0,.L_80000082  # 80000072: c901
    ld a3,32(a0)  # 80000074: 7114
    sd a1,40(a0)  # 80000076: f50c
    .option norvc
    ori a4,a3,3  # 80000078: 0036e713
    .option rvc
    sd a4,32(a0)  # 8000007c: f118
    .option norvc
    j .L_80000bfa  # 8000007e: 37d0006f
.L_80000082:
    .option rvc
    ret  # 80000082: 8082
.L_80000084:
.globl xsrt_current_env
.type xsrt_current_env, @function
xsrt_current_env:
.size xsrt_current_env, 10
    .option norvc
    auipc a0,0x12  # 80000084: 00012517
    ld a0,-1348(a0)  # 80000088: abc53503
    .option rvc
    ret  # 8000008c: 8082
.L_8000008e:
.globl xsrt_csr_read
.type xsrt_csr_read, @function
xsrt_csr_read:
.size xsrt_csr_read, 32
    lui a5,0x1  # 8000008e: 6785
    .option norvc
    bgeu a0,a5,.L_800000aa  # 80000090: 00f57d63
    slli a5,a0,0x20  # 80000094: 02051793
    srli a0,a5,0x1d  # 80000098: 01d7d513
    auipc a5,0x2  # 8000009c: 00002797
    addi a5,a5,-1564  # 800000a0: 9e478793
    .option rvc
    add a5,a5,a0  # 800000a4: 97aa
    ld a0,0(a5)  # 800000a6: 6388
    ret  # 800000a8: 8082
.L_800000aa:
    li a0,0  # 800000aa: 4501
    ret  # 800000ac: 8082
.L_800000ae:
.globl xsrt_csr_write
.type xsrt_csr_write, @function
xsrt_csr_write:
.size xsrt_csr_write, 28
    lui a5,0x1  # 800000ae: 6785
    .option norvc
    bgeu a0,a5,.L_800000c8  # 800000b0: 00f57c63
    slli a5,a0,0x20  # 800000b4: 02051793
    srli a0,a5,0x1d  # 800000b8: 01d7d513
    auipc a5,0x2  # 800000bc: 00002797
    addi a5,a5,-1596  # 800000c0: 9c478793
    .option rvc
    add a5,a5,a0  # 800000c4: 97aa
    sd a1,0(a5)  # 800000c6: e38c
.L_800000c8:
    ret  # 800000c8: 8082
.L_800000ca:
.globl xsrt_reset_mscratch_for_sync_traps
.type xsrt_reset_mscratch_for_sync_traps, @function
xsrt_reset_mscratch_for_sync_traps:
.size xsrt_reset_mscratch_for_sync_traps, 42
    .option norvc
    auipc a5,0xa  # 800000ca: 0000a797
    addi a5,a5,-1610  # 800000ce: 9b678793
    sd zero,24(a5)  # 800000d2: 0007bc23
    sd zero,8(a5)  # 800000d6: 0007b423
    sd zero,32(a5)  # 800000da: 0207b023
    sd zero,40(a5)  # 800000de: 0207b423
    sd zero,48(a5)  # 800000e2: 0207b823
    sd zero,56(a5)  # 800000e6: 0207bc23
    sd zero,64(a5)  # 800000ea: 0407b023
    csrw mscratch,a5  # 800000ee: 34079073
    .option rvc
    ret  # 800000f2: 8082
.L_800000f4:
.globl xsrt_install_strap
.type xsrt_install_strap, @function
xsrt_install_strap:
.size xsrt_install_strap, 62
    .option norvc
    auipc a5,0xa  # 800000f4: 0000a797
    addi a5,a5,-1652  # 800000f8: 98c78793
    auipc a4,0x12  # 800000fc: 00012717
    sd a0,-1460(a4)  # 80000100: a4a73623
    sd zero,24(a5)  # 80000104: 0007bc23
    sd zero,8(a5)  # 80000108: 0007b423
    sd zero,32(a5)  # 8000010c: 0207b023
    sd zero,40(a5)  # 80000110: 0207b423
    sd zero,48(a5)  # 80000114: 0207b823
    sd zero,56(a5)  # 80000118: 0207bc23
    sd zero,64(a5)  # 8000011c: 0407b023
    csrw mscratch,a5  # 80000120: 34079073
    auipc a5,0x1  # 80000124: 00001797
    addi a5,a5,-724  # 80000128: d2c78793
    csrw mtvec,a5  # 8000012c: 30579073
    .option rvc
    ret  # 80000130: 8082
.L_80000132:
.globl xsrt_dispatch_strap
.type xsrt_dispatch_strap, @function
xsrt_dispatch_strap:
.size xsrt_dispatch_strap, 14
    .option norvc
    auipc a5,0x12  # 80000132: 00012797
    ld a5,-1514(a5)  # 80000136: a167b783
    .option rvc
    beqz a5,.L_8000013e  # 8000013a: c391
    jr a5  # 8000013c: 8782
.L_8000013e:
    ret  # 8000013e: 8082
.globl xsrt_enable_stimer
.type xsrt_enable_stimer, @function
xsrt_enable_stimer:
.size xsrt_enable_stimer, 80
    addi sp,sp,-16  # 80000140: 1141
    li a5,1  # 80000142: 4785
    sd ra,8(sp)  # 80000144: e406
    sd s0,0(sp)  # 80000146: e022
    .option norvc
    auipc a4,0x12  # 80000148: 00012717
    sw a5,-1520(a4)  # 8000014c: a0f72823
    auipc s0,0xa  # 80000150: 0000a417
    addi s0,s0,-1672  # 80000154: 97840413
    jal .L_800006aa  # 80000158: 552000ef
    .option rvc
    sd a0,8(s0)  # 8000015c: e408
    .option norvc
    jal .L_800006b2  # 8000015e: 554000ef
    .option rvc
    sd a0,0(s0)  # 80000162: e008
    .option norvc
    jal .L_80000084  # 80000164: f21ff0ef
    .option rvc
    sd a0,24(s0)  # 80000168: ec08
    .option norvc
    csrw mscratch,s0  # 8000016a: 34041073
    auipc a5,0x1  # 8000016e: 00001797
    addi a5,a5,-798  # 80000172: ce278793
    csrw mtvec,a5  # 80000176: 30579073
    li a5,128  # 8000017a: 08000793
    csrs mie,a5  # 8000017e: 3047a073
    .option rvc
    li a5,8  # 80000182: 47a1
    .option norvc
    csrs mstatus,a5  # 80000184: 3007a073
    .option rvc
    ld ra,8(sp)  # 80000188: 60a2
    ld s0,0(sp)  # 8000018a: 6402
    addi sp,sp,16  # 8000018c: 0141
    ret  # 8000018e: 8082
.globl xsrt_disable_stimer
.type xsrt_disable_stimer, @function
xsrt_disable_stimer:
.size xsrt_disable_stimer, 26
    .option norvc
    auipc a5,0x12  # 80000190: 00012797
    sw zero,-1592(a5)  # 80000194: 9c07a423
    auipc a5,0xa  # 80000198: 0000a797
    sd zero,-1712(a5)  # 8000019c: 9407b823
    li a5,128  # 800001a0: 08000793
    csrc mie,a5  # 800001a4: 3047b073
    .option rvc
    j .L_800000ca  # 800001a8: b70d
.globl xsrt_timer_arm_delta
.type xsrt_timer_arm_delta, @function
xsrt_timer_arm_delta:
.size xsrt_timer_arm_delta, 82
    .option norvc
    auipc a5,0x12  # 800001aa: 00012797
    lw a5,-1618(a5)  # 800001ae: 9ae7a783
    .option rvc
    bnez a5,.L_800001b6  # 800001b2: e391
    ret  # 800001b4: 8082
.L_800001b6:
    addi sp,sp,-32  # 800001b6: 1101
    sd ra,24(sp)  # 800001b8: ec06
    sd s0,16(sp)  # 800001ba: e822
    sd s1,8(sp)  # 800001bc: e426
    mv s0,a0  # 800001be: 842a
    .option norvc
    auipc s1,0xa  # 800001c0: 0000a497
    addi s1,s1,-1784  # 800001c4: 90848493
    jal .L_800006aa  # 800001c8: 4e2000ef
    .option rvc
    sd a0,8(s1)  # 800001cc: e488
    .option norvc
    jal .L_800006b2  # 800001ce: 4e4000ef
    .option rvc
    sd a0,0(s1)  # 800001d2: e088
    sd s0,16(s1)  # 800001d4: e880
    .option norvc
    auipc a5,0x12  # 800001d6: 00012797
    sd s0,-1670(a5)  # 800001da: 9687bd23
    jal .L_80000084  # 800001de: ea7ff0ef
    .option rvc
    sd a0,24(s1)  # 800001e2: ec88
    .option norvc
    auipc a5,0xa  # 800001e4: 0000a797
    sd zero,-1788(a5)  # 800001e8: 9007b223
    jal .L_800006b8  # 800001ec: 4cc000ef
    .option rvc
    add a0,a0,s0  # 800001f0: 9522
    ld s0,16(sp)  # 800001f2: 6442
    ld ra,24(sp)  # 800001f4: 60e2
    ld s1,8(sp)  # 800001f6: 64a2
    addi sp,sp,32  # 800001f8: 6105
    j .L_800006ca  # 800001fa: a9c1
.globl xsrt_timer_arm_periodic_delta
.type xsrt_timer_arm_periodic_delta, @function
xsrt_timer_arm_periodic_delta:
.size xsrt_timer_arm_periodic_delta, 78
    .option norvc
    auipc a5,0x12  # 800001fc: 00012797
    lw a5,-1700(a5)  # 80000200: 95c7a783
    .option rvc
    bnez a5,.L_80000208  # 80000204: e391
    ret  # 80000206: 8082
.L_80000208:
    addi sp,sp,-32  # 80000208: 1101
    sd ra,24(sp)  # 8000020a: ec06
    sd s0,16(sp)  # 8000020c: e822
    sd s1,8(sp)  # 8000020e: e426
    mv s0,a0  # 80000210: 842a
    .option norvc
    auipc s1,0xa  # 80000212: 0000a497
    addi s1,s1,-1866  # 80000216: 8b648493
    jal .L_800006aa  # 8000021a: 490000ef
    .option rvc
    sd a0,8(s1)  # 8000021e: e488
    .option norvc
    jal .L_800006b2  # 80000220: 492000ef
    .option rvc
    sd a0,0(s1)  # 80000224: e088
    .option norvc
    auipc a5,0x12  # 80000226: 00012797
    sd s0,-1750(a5)  # 8000022a: 9287b523
    .option rvc
    sd s0,16(s1)  # 8000022e: e880
    .option norvc
    jal .L_80000084  # 80000230: e55ff0ef
    .option rvc
    li a5,1  # 80000234: 4785
    sd a0,24(s1)  # 80000236: ec88
    sd a5,32(s1)  # 80000238: f09c
    .option norvc
    jal .L_800006b8  # 8000023a: 47e000ef
    .option rvc
    add a0,a0,s0  # 8000023e: 9522
    ld s0,16(sp)  # 80000240: 6442
    ld ra,24(sp)  # 80000242: 60e2
    ld s1,8(sp)  # 80000244: 64a2
    addi sp,sp,32  # 80000246: 6105
    j .L_800006ca  # 80000248: a149
.L_8000024a:
.globl xsrt_timer_set_cte_active
.type xsrt_timer_set_cte_active, @function
xsrt_timer_set_cte_active:
.size xsrt_timer_set_cte_active, 42
    .option norvc
    auipc a4,0x12  # 8000024a: 00012717
    lw a4,-1778(a4)  # 8000024e: 90e72703
    snez a0,a0  # 80000252: 00a03533
    auipc a5,0xa  # 80000256: 0000a797
    addi a5,a5,-1934  # 8000025a: 87278793
    .option rvc
    sd a0,40(a5)  # 8000025e: f788
    beqz a4,.L_80000272  # 80000260: cb09
    .option norvc
    csrw mscratch,a5  # 80000262: 34079073
    auipc a5,0x1  # 80000266: 00001797
    addi a5,a5,-1046  # 8000026a: bea78793
    csrw mtvec,a5  # 8000026e: 30579073
.L_80000272:
    .option rvc
    ret  # 80000272: 8082
.globl xsrt_timer_last_delta
.type xsrt_timer_last_delta, @function
xsrt_timer_last_delta:
.size xsrt_timer_last_delta, 10
    .option norvc
    auipc a0,0x12  # 80000274: 00012517
    ld a0,-1828(a0)  # 80000278: 8dc53503
    .option rvc
    ret  # 8000027c: 8082
.globl xsrt_timer_read_uptime
.type xsrt_timer_read_uptime, @function
xsrt_timer_read_uptime:
.size xsrt_timer_read_uptime, 2
    j .L_800006b8  # 8000027e: a92d
.globl xsrt_timer_read_compare
.type xsrt_timer_read_compare, @function
xsrt_timer_read_compare:
.size xsrt_timer_read_compare, 2
    j .L_800006c2  # 80000280: a189
.L_80000282:
.type xsrt_run_snippet_internal.constprop.0, @function
xsrt_run_snippet_internal.constprop.0:
.size xsrt_run_snippet_internal.constprop.0, 136
    addi sp,sp,-48  # 80000282: 7179
    sd ra,40(sp)  # 80000284: f406
    sd s0,32(sp)  # 80000286: f022
    beqz a0,.L_80000306  # 80000288: cd3d
    sd s1,24(sp)  # 8000028a: ec26
    mv s1,a1  # 8000028c: 84ae
    beqz a1,.L_80000300  # 8000028e: c9ad
    ld a5,8(a1)  # 80000290: 659c
    sd s2,16(sp)  # 80000292: e84a
    sd s3,8(sp)  # 80000294: e44e
    mv s2,a0  # 80000296: 892a
    mv s3,a2  # 80000298: 89b2
    beqz a5,.L_800002a2  # 8000029a: c781
    jalr a5  # 8000029c: 9782
    mv s0,a0  # 8000029e: 842a
    bnez a0,.L_800002d8  # 800002a0: ed05
.L_800002a2:
    ld a5,16(s1)  # 800002a2: 689c
    beqz a5,.L_800002ae  # 800002a4: c789
    mv a0,s2  # 800002a6: 854a
    jalr a5  # 800002a8: 9782
    mv s0,a0  # 800002aa: 842a
    bnez a0,.L_800002d8  # 800002ac: e515
.L_800002ae:
    .option norvc
    beqz s3,.L_800002be  # 800002ae: 00098863
    .option rvc
    ld a5,24(s1)  # 800002b2: 6c9c
    beqz a5,.L_800002be  # 800002b4: c789
    mv a0,s2  # 800002b6: 854a
    jalr a5  # 800002b8: 9782
    mv s0,a0  # 800002ba: 842a
    bnez a0,.L_800002d8  # 800002bc: ed11
.L_800002be:
    ld a5,32(s1)  # 800002be: 709c
    beqz a5,.L_800002c6  # 800002c0: c399
    mv a0,s2  # 800002c2: 854a
    jalr a5  # 800002c4: 9782
.L_800002c6:
    ld s1,24(sp)  # 800002c6: 64e2
    ld s2,16(sp)  # 800002c8: 6942
    ld s3,8(sp)  # 800002ca: 69a2
    li s0,0  # 800002cc: 4401
.L_800002ce:
    ld ra,40(sp)  # 800002ce: 70a2
    mv a0,s0  # 800002d0: 8522
    ld s0,32(sp)  # 800002d2: 7402
    addi sp,sp,48  # 800002d4: 6145
    ret  # 800002d6: 8082
.L_800002d8:
    ld a5,32(s1)  # 800002d8: 709c
    beqz a5,.L_800002f0  # 800002da: cb99
    mv a0,s2  # 800002dc: 854a
    jalr a5  # 800002de: 9782
    ld ra,40(sp)  # 800002e0: 70a2
    mv a0,s0  # 800002e2: 8522
    ld s0,32(sp)  # 800002e4: 7402
    ld s1,24(sp)  # 800002e6: 64e2
    ld s2,16(sp)  # 800002e8: 6942
    ld s3,8(sp)  # 800002ea: 69a2
    addi sp,sp,48  # 800002ec: 6145
    ret  # 800002ee: 8082
.L_800002f0:
    ld ra,40(sp)  # 800002f0: 70a2
    mv a0,s0  # 800002f2: 8522
    ld s0,32(sp)  # 800002f4: 7402
    ld s1,24(sp)  # 800002f6: 64e2
    ld s2,16(sp)  # 800002f8: 6942
    ld s3,8(sp)  # 800002fa: 69a2
    addi sp,sp,48  # 800002fc: 6145
    ret  # 800002fe: 8082
.L_80000300:
    ld s1,24(sp)  # 80000300: 64e2
    li s0,-1  # 80000302: 547d
    j .L_800002ce  # 80000304: b7e9
.L_80000306:
    li s0,-1  # 80000306: 547d
    j .L_800002ce  # 80000308: b7d9
.L_8000030a:
.globl xsrt_run_snippet
.type xsrt_run_snippet, @function
xsrt_run_snippet:
.size xsrt_run_snippet, 4
    li a2,1  # 8000030a: 4605
    j .L_80000282  # 8000030c: bf9d
.globl xsrt_run_snippet_no_check
.type xsrt_run_snippet_no_check, @function
xsrt_run_snippet_no_check:
.size xsrt_run_snippet_no_check, 4
    li a2,0  # 8000030e: 4601
    j .L_80000282  # 80000310: bf8d
.globl xsrt_run_snippet_check_only
.type xsrt_run_snippet_check_only, @function
xsrt_run_snippet_check_only:
.size xsrt_run_snippet_check_only, 18
    beqz a0,.L_80000320  # 80000312: c519
    beqz a1,.L_80000320  # 80000314: c591
    ld a5,24(a1)  # 80000316: 6d9c
    beqz a5,.L_8000031c  # 80000318: c391
    jr a5  # 8000031a: 8782
.L_8000031c:
    li a0,0  # 8000031c: 4501
    ret  # 8000031e: 8082
.L_80000320:
    li a0,-1  # 80000320: 557d
    ret  # 80000322: 8082
.globl xsam_putc
.type xsam_putc, @function
xsam_putc:
.size xsam_putc, 26
    addi sp,sp,-32  # 80000324: 1101
    mv a5,a0  # 80000326: 87aa
    addi a1,sp,8  # 80000328: 002c
    li a2,1  # 8000032a: 4605
    li a0,2  # 8000032c: 4509
    sd ra,24(sp)  # 8000032e: ec06
    .option norvc
    sb a5,8(sp)  # 80000330: 00f10423
    jal .L_8000072e  # 80000334: 3fa000ef
    .option rvc
    ld ra,24(sp)  # 80000338: 60e2
    addi sp,sp,32  # 8000033a: 6105
    ret  # 8000033c: 8082
.globl xsam_halt
.type xsam_halt, @function
xsam_halt:
.size xsam_halt, 8
    mv a5,a0  # 8000033e: 87aa
    mv a0,a5  # 80000340: 853e
    .word 0x0005006b
.globl xsam_mpe_init
.type xsam_mpe_init, @function
xsam_mpe_init:
.size xsam_mpe_init, 4
    li a0,0  # 80000346: 4501
    ret  # 80000348: 8082
.globl xsam_ncpu
.type xsam_ncpu, @function
xsam_ncpu:
.size xsam_ncpu, 4
    li a0,1  # 8000034a: 4505
    ret  # 8000034c: 8082
.globl xsam_cpu
.type xsam_cpu, @function
xsam_cpu:
.size xsam_cpu, 4
    li a0,0  # 8000034e: 4501
    ret  # 80000350: 8082
.globl xsam_atomic_xchg
.type xsam_atomic_xchg, @function
xsam_atomic_xchg:
.size xsam_atomic_xchg, 8
    .option norvc
    amoswap.d.aqrl a1,a1,(a0)  # 80000352: 0eb535af
    .option rvc
    mv a0,a1  # 80000356: 852e
    ret  # 80000358: 8082
.type xsam_cte_trap_handler, @function
xsam_cte_trap_handler:
.size xsam_cte_trap_handler, 206
    addi sp,sp,-384  # 8000035a: 7109
    sd s1,360(sp)  # 8000035c: f6a6
    sd ra,376(sp)  # 8000035e: fe86
    mv s1,a0  # 80000360: 84aa
    beqz a0,.L_800003ea  # 80000362: c541
    .option norvc
    auipc a6,0x12  # 80000364: 00012817
    ld a6,-2044(a6)  # 80000368: 80483803
    beqz a6,.L_800003ea  # 8000036c: 06080f63
    .option rvc
    sd s0,368(sp)  # 80000370: faa2
    .option norvc
    addi s0,a0,24  # 80000372: 01850413
    .option rvc
    mv a4,s0  # 80000376: 8722
    addi a5,sp,64  # 80000378: 009c
    addi a2,sp,320  # 8000037a: 0290
.L_8000037c:
    ld a3,0(a4)  # 8000037c: 6314
    addi a5,a5,8  # 8000037e: 07a1
    addi a4,a4,8  # 80000380: 0721
    .option norvc
    sd a3,-8(a5)  # 80000382: fed7bc23
    bne a5,a2,.L_8000037c  # 80000386: fec79be3
    .option rvc
    ld a5,8(s1)  # 8000038a: 649c
    ld a3,0(s1)  # 8000038c: 6094
    sd zero,328(sp)  # 8000038e: e682
    sd a5,320(sp)  # 80000390: e2be
    sd a3,336(sp)  # 80000392: eab6
    li a4,11  # 80000394: 472d
    ld a2,16(s1)  # 80000396: 6890
    .option norvc
    beq a5,a4,.L_8000040a  # 80000398: 06e78963
    .option rvc
    li a3,-1  # 8000039c: 56fd
    slli a3,a3,0x3f  # 8000039e: 16fe
    sd zero,344(sp)  # 800003a0: ee82
    addi a3,a3,7  # 800003a2: 069d
    li a4,3  # 800003a4: 470d
    .option norvc
    bne a5,a3,.L_800003f4  # 800003a6: 04d79763
.L_800003aa:
    .option rvc
    sd a5,40(sp)  # 800003aa: f43e
    sw a4,32(sp)  # 800003ac: d03a
    sd a2,48(sp)  # 800003ae: f832
    sd zero,56(sp)  # 800003b0: fc02
    .option norvc
    vsetivli zero,4,e64,m8,ta,ma  # 800003b2: cdb27057
    .option rvc
    addi a5,sp,32  # 800003b6: 101c
    .option norvc
    vle64.v v8,(a5)  # 800003b8: 0207f407
    .option rvc
    mv a0,sp  # 800003bc: 850a
    addi a1,sp,64  # 800003be: 008c
    .option norvc
    vse64.v v8,(sp)  # 800003c0: 02017427
    .option rvc
    jalr a6  # 800003c4: 9802
    beqz a0,.L_8000041c  # 800003c6: c939
    mv a5,a0  # 800003c8: 87aa
    .option norvc
    addi a3,a0,256  # 800003ca: 10050693
.L_800003ce:
    .option rvc
    ld a4,0(a5)  # 800003ce: 6398
    addi a5,a5,8  # 800003d0: 07a1
    addi s0,s0,8  # 800003d2: 0421
    .option norvc
    sd a4,-8(s0)  # 800003d4: fee43c23
    bne a5,a3,.L_800003ce  # 800003d8: fed79be3
    ld a4,256(a0)  # 800003dc: 10053703
    ld a5,272(a0)  # 800003e0: 11053783
    .option rvc
    ld s0,368(sp)  # 800003e4: 7456
    sd a4,8(s1)  # 800003e6: e498
    sd a5,0(s1)  # 800003e8: e09c
.L_800003ea:
    ld ra,376(sp)  # 800003ea: 70f6
    mv a0,s1  # 800003ec: 8526
    ld s1,360(sp)  # 800003ee: 74b6
    addi sp,sp,384  # 800003f0: 6119
    ret  # 800003f2: 8082
.L_800003f4:
    .option norvc
    addi a3,a5,-12  # 800003f4: ff478693
    .option rvc
    li a1,1  # 800003f8: 4585
    li a4,5  # 800003fa: 4715
    .option norvc
    bgeu a1,a3,.L_800003aa  # 800003fc: fad5f7e3
    .option rvc
    li a3,15  # 80000400: 46bd
    .option norvc
    beq a5,a3,.L_800003aa  # 80000402: fad784e3
    .option rvc
    mv a4,a1  # 80000406: 872e
    j .L_800003aa  # 80000408: b74d
.L_8000040a:
    ld a4,160(s1)  # 8000040a: 70d8
    addi a3,a3,4  # 8000040c: 0691
    sd a3,336(sp)  # 8000040e: eab6
    addi a4,a4,1  # 80000410: 0705
    .option norvc
    seqz a4,a4  # 80000412: 00173713
    .option rvc
    sd zero,344(sp)  # 80000416: ee82
    addi a4,a4,6  # 80000418: 0719
    j .L_800003aa  # 8000041a: bf41
.L_8000041c:
    ld s0,368(sp)  # 8000041c: 7456
    ld ra,376(sp)  # 8000041e: 70f6
    mv a0,s1  # 80000420: 8526
    ld s1,360(sp)  # 80000422: 74b6
    addi sp,sp,384  # 80000424: 6119
    ret  # 80000426: 8082
.globl xsam_cte_init
.type xsam_cte_init, @function
xsam_cte_init:
.size xsam_cte_init, 46
    addi sp,sp,-16  # 80000428: 1141
    sd s0,0(sp)  # 8000042a: e022
    mv s0,a0  # 8000042c: 842a
    .option norvc
    auipc a0,0x0  # 8000042e: 00000517
    addi a0,a0,-212  # 80000432: f2c50513
    .option rvc
    sd ra,8(sp)  # 80000436: e406
    .option norvc
    auipc a5,0x11  # 80000438: 00011797
    sd s0,1840(a5)  # 8000043c: 7287b823
    jal .L_800000f4  # 80000440: cb5ff0ef
    snez a0,s0  # 80000444: 00803533
    jal .L_8000024a  # 80000448: e03ff0ef
    .option rvc
    ld ra,8(sp)  # 8000044c: 60a2
    ld s0,0(sp)  # 8000044e: 6402
    li a0,0  # 80000450: 4501
    addi sp,sp,16  # 80000452: 0141
    ret  # 80000454: 8082
.globl xsam_yield
.type xsam_yield, @function
xsam_yield:
.size xsam_yield, 8
    li a7,-1  # 80000456: 58fd
    .option norvc
    ecall  # 80000458: 00000073
    .option rvc
    ret  # 8000045c: 8082
.globl xsam_intr_read
.type xsam_intr_read, @function
xsam_intr_read:
.size xsam_intr_read, 10
    .option norvc
    auipc a0,0x11  # 8000045e: 00011517
    lw a0,1794(a0)  # 80000462: 70252503
    .option rvc
    ret  # 80000466: 8082
.globl xsam_intr_write
.type xsam_intr_write, @function
xsam_intr_write:
.size xsam_intr_write, 14
    .option norvc
    snez a0,a0  # 80000468: 00a03533
    auipc a5,0x11  # 8000046c: 00011797
    sw a0,1780(a5)  # 80000470: 6ea7aa23
    .option rvc
    ret  # 80000474: 8082
.L_80000476:
.type xsam_vme_record, @function
xsam_vme_record:
.size xsam_vme_record, 118
    beqz a0,.L_800004e6  # 80000476: c925
    addi sp,sp,-64  # 80000478: 7139
    sd s0,48(sp)  # 8000047a: f822
    ld s0,24(a0)  # 8000047c: 6d00
    sd ra,56(sp)  # 8000047e: fc06
    beqz s0,.L_800004de  # 80000480: cc39
    sd s1,40(sp)  # 80000482: f426
    mv s1,a5  # 80000484: 84be
    .option norvc
    auipc a5,0x11  # 80000486: 00011797
    ld a5,1786(a5)  # 8000048a: 6fa7b783
    .option rvc
    beqz a5,.L_800004e8  # 8000048e: cfa9
    sd s2,32(sp)  # 80000490: f04a
    sd s3,24(sp)  # 80000492: ec4e
    sd s4,16(sp)  # 80000494: e852
    sd s5,8(sp)  # 80000496: e456
    lui a0,0x1  # 80000498: 6505
    mv s5,a1  # 8000049a: 8aae
    mv s4,a2  # 8000049c: 8a32
    mv s3,a3  # 8000049e: 89b6
    mv s2,a4  # 800004a0: 893a
    jalr a5  # 800004a2: 9782
    beqz a0,.L_800004d4  # 800004a4: c905
    lui a7,0x1  # 800004a6: 6885
    add a7,a7,a0  # 800004a8: 98aa
    mv a6,a0  # 800004aa: 882a
.L_800004ac:
    .option norvc
    sb zero,0(a6)  # 800004ac: 00080023
    .option rvc
    addi a6,a6,1  # 800004b0: 0805
    .option norvc
    bne a6,a7,.L_800004ac  # 800004b2: ff181de3
    .option rvc
    ld a5,0(s0)  # 800004b6: 601c
    ld a4,8(s0)  # 800004b8: 6418
    .option norvc
    sd s5,0(a0)  # 800004ba: 01553023
    sd s4,8(a0)  # 800004be: 01453423
    sw s3,16(a0)  # 800004c2: 01352823
    sw s2,20(a0)  # 800004c6: 01252a23
    .option rvc
    sw s1,24(a0)  # 800004ca: cd04
    sd a4,32(a0)  # 800004cc: f118
    addi a5,a5,1  # 800004ce: 0785
    sd a0,8(s0)  # 800004d0: e408
    sd a5,0(s0)  # 800004d2: e01c
.L_800004d4:
    ld s1,40(sp)  # 800004d4: 74a2
    ld s2,32(sp)  # 800004d6: 7902
    ld s3,24(sp)  # 800004d8: 69e2
    ld s4,16(sp)  # 800004da: 6a42
    ld s5,8(sp)  # 800004dc: 6aa2
.L_800004de:
    ld ra,56(sp)  # 800004de: 70e2
    ld s0,48(sp)  # 800004e0: 7442
    addi sp,sp,64  # 800004e2: 6121
    ret  # 800004e4: 8082
.L_800004e6:
    ret  # 800004e6: 8082
.L_800004e8:
    ld s1,40(sp)  # 800004e8: 74a2
    j .L_800004de  # 800004ea: bfd5
.globl xsam_vme_init
.type xsam_vme_init, @function
xsam_vme_init:
.size xsam_vme_init, 30
    li a5,1  # 800004ec: 4785
    .option norvc
    auipc a4,0x11  # 800004ee: 00011717
    sd a0,1682(a4)  # 800004f2: 68a73923
    auipc a4,0x11  # 800004f6: 00011717
    sd a1,1666(a4)  # 800004fa: 68b73123
    auipc a4,0x11  # 800004fe: 00011717
    sw a5,1650(a4)  # 80000502: 66f72923
    .option rvc
    li a0,0  # 80000506: 4501
    ret  # 80000508: 8082
.globl xsam_protect
.type xsam_protect, @function
xsam_protect:
.size xsam_protect, 96
    beqz a0,.L_80000568  # 8000050a: cd39
    addi sp,sp,-32  # 8000050c: 1101
    li a4,3  # 8000050e: 470d
    li a5,15  # 80000510: 47bd
    .option norvc
    auipc a3,0x11  # 80000512: 00011697
    lw a3,1630(a3)  # 80000516: 65e6a683
    .option rvc
    sd s0,16(sp)  # 8000051a: e822
    sd s1,8(sp)  # 8000051c: e426
    sd ra,24(sp)  # 8000051e: ec06
    slli a4,a4,0x1e  # 80000520: 077a
    slli a5,a5,0x1c  # 80000522: 07f2
    lui s1,0x1  # 80000524: 6485
    sd a4,8(a0)  # 80000526: e518
    sd a5,16(a0)  # 80000528: e91c
    sd s1,0(a0)  # 8000052a: e104
    mv s0,a0  # 8000052c: 842a
    bnez a3,.L_8000053e  # 8000052e: ea81
.L_80000530:
    li a0,0  # 80000530: 4501
    ld ra,24(sp)  # 80000532: 60e2
    sd a0,24(s0)  # 80000534: ec08
    ld s0,16(sp)  # 80000536: 6442
    ld s1,8(sp)  # 80000538: 64a2
    addi sp,sp,32  # 8000053a: 6105
    ret  # 8000053c: 8082
.L_8000053e:
    .option norvc
    auipc a5,0x11  # 8000053e: 00011797
    ld a5,1602(a5)  # 80000542: 6427b783
    .option rvc
    beqz a5,.L_80000530  # 80000546: d7ed
    mv a0,s1  # 80000548: 8526
    jalr a5  # 8000054a: 9782
    beqz a0,.L_80000530  # 8000054c: d175
    add s1,s1,a0  # 8000054e: 94aa
    mv a5,a0  # 80000550: 87aa
.L_80000552:
    .option norvc
    sb zero,0(a5)  # 80000552: 00078023
    .option rvc
    addi a5,a5,1  # 80000556: 0785
    .option norvc
    bne a5,s1,.L_80000552  # 80000558: fe979de3
    .option rvc
    ld ra,24(sp)  # 8000055c: 60e2
    sd a0,24(s0)  # 8000055e: ec08
    ld s0,16(sp)  # 80000560: 6442
    ld s1,8(sp)  # 80000562: 64a2
    addi sp,sp,32  # 80000564: 6105
    ret  # 80000566: 8082
.L_80000568:
    ret  # 80000568: 8082
.globl xsam_unprotect
.type xsam_unprotect, @function
xsam_unprotect:
.size xsam_unprotect, 78
    beqz a0,.L_800005ac  # 8000056a: c129
    addi sp,sp,-32  # 8000056c: 1101
    sd s1,8(sp)  # 8000056e: e426
    .option norvc
    auipc s1,0x11  # 80000570: 00011497
    addi s1,s1,1544  # 80000574: 60848493
    .option rvc
    ld a5,0(s1)  # 80000578: 609c
    sd ra,24(sp)  # 8000057a: ec06
    beqz a5,.L_800005a4  # 8000057c: c785
    sd s2,0(sp)  # 8000057e: e04a
    mv s2,a0  # 80000580: 892a
    ld a0,24(a0)  # 80000582: 6d08
    beqz a0,.L_800005ae  # 80000584: c50d
    sd s0,16(sp)  # 80000586: e822
    ld s0,8(a0)  # 80000588: 6500
    beqz s0,.L_8000059a  # 8000058a: c801
.L_8000058c:
    mv a0,s0  # 8000058c: 8522
    ld s0,32(s0)  # 8000058e: 7000
    jalr a5  # 80000590: 9782
    ld a5,0(s1)  # 80000592: 609c
    bnez s0,.L_8000058c  # 80000594: fc65
    .option norvc
    ld a0,24(s2)  # 80000596: 01893503
.L_8000059a:
    .option rvc
    jalr a5  # 8000059a: 9782
    .option norvc
    sd zero,24(s2)  # 8000059c: 00093c23
    .option rvc
    ld s0,16(sp)  # 800005a0: 6442
    ld s2,0(sp)  # 800005a2: 6902
.L_800005a4:
    ld ra,24(sp)  # 800005a4: 60e2
    ld s1,8(sp)  # 800005a6: 64a2
    addi sp,sp,32  # 800005a8: 6105
    ret  # 800005aa: 8082
.L_800005ac:
    ret  # 800005ac: 8082
.L_800005ae:
    ld ra,24(sp)  # 800005ae: 60e2
    ld s2,0(sp)  # 800005b0: 6902
    ld s1,8(sp)  # 800005b2: 64a2
    addi sp,sp,32  # 800005b4: 6105
    ret  # 800005b6: 8082
.globl xsam_map
.type xsam_map, @function
xsam_map:
.size xsam_map, 6
    li a5,0  # 800005b8: 4781
    li a4,0  # 800005ba: 4701
    j .L_80000476  # 800005bc: bd6d
.globl xsam_map_fault
.type xsam_map_fault, @function
xsam_map_fault:
.size xsam_map_fault, 6
    li a5,0  # 800005be: 4781
    li a4,1  # 800005c0: 4705
    j .L_80000476  # 800005c2: bd55
.globl xsam_map_rv_hugepage
.type xsam_map_rv_hugepage, @function
xsam_map_rv_hugepage:
.size xsam_map_rv_hugepage, 6
    mv a5,a4  # 800005c4: 87ba
    li a4,2  # 800005c6: 4709
    j .L_80000476  # 800005c8: b57d
.globl xsam_vme_mapping_count
.type xsam_vme_mapping_count, @function
xsam_vme_mapping_count:
.size xsam_vme_mapping_count, 14
    beqz a0,.L_800005d4  # 800005ca: c509
    ld a5,24(a0)  # 800005cc: 6d1c
    beqz a5,.L_800005d4  # 800005ce: c399
    ld a0,0(a5)  # 800005d0: 6388
    ret  # 800005d2: 8082
.L_800005d4:
    li a0,0  # 800005d4: 4501
    ret  # 800005d6: 8082
.globl xsam_vme_lookup
.type xsam_vme_lookup, @function
xsam_vme_lookup:
.size xsam_vme_lookup, 58
    beqz a0,.L_8000060e  # 800005d8: c91d
    ld a0,24(a0)  # 800005da: 6d08
    beqz a0,.L_8000060e  # 800005dc: c90d
    ld a0,8(a0)  # 800005de: 6508
    bnez a0,.L_800005e8  # 800005e0: e501
    j .L_8000060e  # 800005e2: a035
.L_800005e4:
    ld a0,32(a0)  # 800005e4: 7108
    beqz a0,.L_8000060c  # 800005e6: c11d
.L_800005e8:
    .option norvc
    ld a6,0(a0)  # 800005e8: 00053803
    bne a1,a6,.L_800005e4  # 800005ec: ff059ce3
    .option rvc
    beqz a2,.L_800005f6  # 800005f0: c219
    ld a1,8(a0)  # 800005f2: 650c
    sd a1,0(a2)  # 800005f4: e20c
.L_800005f6:
    beqz a3,.L_800005fc  # 800005f6: c299
    lw a2,16(a0)  # 800005f8: 4910
    sw a2,0(a3)  # 800005fa: c290
.L_800005fc:
    beqz a4,.L_80000602  # 800005fc: c319
    lw a3,20(a0)  # 800005fe: 4954
    sw a3,0(a4)  # 80000600: c314
.L_80000602:
    beqz a5,.L_80000608  # 80000602: c399
    lw a4,24(a0)  # 80000604: 4d18
    sw a4,0(a5)  # 80000606: c398
.L_80000608:
    li a0,1  # 80000608: 4505
    ret  # 8000060a: 8082
.L_8000060c:
    ret  # 8000060c: 8082
.L_8000060e:
    li a0,0  # 8000060e: 4501
    ret  # 80000610: 8082
.globl xsam_ioe_init
.type xsam_ioe_init, @function
xsam_ioe_init:
.size xsam_ioe_init, 28
    addi sp,sp,-16  # 80000612: 1141
    sd ra,8(sp)  # 80000614: e406
    .option norvc
    jal .L_800007a4  # 80000616: 18e000ef
    jal .L_800007a6  # 8000061a: 18c000ef
    jal .L_80000a74  # 8000061e: 456000ef
    jal .L_80000bee  # 80000622: 5cc000ef
    .option rvc
    ld ra,8(sp)  # 80000626: 60a2
    li a0,0  # 80000628: 4501
    addi sp,sp,16  # 8000062a: 0141
    ret  # 8000062c: 8082
.globl xsam_io_read
.type xsam_io_read, @function
xsam_io_read:
.size xsam_io_read, 48
    lui a4,0xb  # 8000062e: 672d
    mv a5,a0  # 80000630: 87aa
    .option norvc
    addi a4,a4,-1022  # 80000632: c0270713
    .option rvc
    mv a0,a1  # 80000636: 852e
    mv a1,a2  # 80000638: 85b2
    mv a2,a3  # 8000063a: 8636
    .option norvc
    beq a5,a4,.L_8000065a  # 8000063c: 00e78f63
    .option rvc
    lui a4,0xb  # 80000640: 672d
    .option norvc
    addi a4,a4,-1021  # 80000642: c0370713
    beq a5,a4,.L_80000658  # 80000646: 00e78963
    .option rvc
    lui a4,0xb  # 8000064a: 672d
    .option norvc
    addi a4,a4,-1023  # 8000064c: c0170713
    beq a5,a4,.L_8000065c  # 80000650: 00e78663
    .option rvc
    li a0,0  # 80000654: 4501
    ret  # 80000656: 8082
.L_80000658:
    j .L_800006d2  # 80000658: a8ad
.L_8000065a:
    j .L_80000750  # 8000065a: a8dd
.L_8000065c:
    j .L_80000788  # 8000065c: a235
.globl xsam_io_write
.type xsam_io_write, @function
xsam_io_write:
.size xsam_io_write, 24
    lui a5,0xb  # 8000065e: 67ad
    .option norvc
    addi a5,a5,-1019  # 80000660: c0578793
    .option rvc
    mv a4,a1  # 80000664: 872e
    mv a1,a2  # 80000666: 85b2
    .option norvc
    beq a0,a5,.L_80000670  # 80000668: 00f50463
    .option rvc
    li a0,0  # 8000066c: 4501
    ret  # 8000066e: 8082
.L_80000670:
    mv a2,a3  # 80000670: 8636
    mv a0,a4  # 80000672: 853a
    j .L_8000072e  # 80000674: a86d
.globl xsam_current_env
.type xsam_current_env, @function
xsam_current_env:
.size xsam_current_env, 10
    .option norvc
    auipc a0,0x11  # 80000676: 00011517
    ld a0,1298(a0)  # 8000067a: 51253503
    .option rvc
    ret  # 8000067e: 8082
.globl xsam_run_program_main
.type xsam_run_program_main, @function
xsam_run_program_main:
.size xsam_run_program_main, 42
    beqz a0,.L_800006a6  # 80000680: c11d
    beqz a1,.L_800006a6  # 80000682: c195
    addi sp,sp,-32  # 80000684: 1101
    sd s0,16(sp)  # 80000686: e822
    .option norvc
    auipc s0,0x11  # 80000688: 00011417
    addi s0,s0,1280  # 8000068c: 50040413
    .option rvc
    sd s1,8(sp)  # 80000690: e426
    sd ra,24(sp)  # 80000692: ec06
    ld s1,0(s0)  # 80000694: 6004
    sd a0,0(s0)  # 80000696: e008
    jalr a1  # 80000698: 9582
    ld ra,24(sp)  # 8000069a: 60e2
    sd s1,0(s0)  # 8000069c: e004
    ld s0,16(sp)  # 8000069e: 6442
    ld s1,8(sp)  # 800006a0: 64a2
    addi sp,sp,32  # 800006a2: 6105
    ret  # 800006a4: 8082
.L_800006a6:
    li a0,-1  # 800006a6: 557d
    ret  # 800006a8: 8082
.L_800006aa:
.globl xsam_xs_clint_mtime_addr
.type xsam_xs_clint_mtime_addr, @function
xsam_xs_clint_mtime_addr:
.size xsam_xs_clint_mtime_addr, 8
    .option norvc
    lui a0,0x3800c  # 800006aa: 3800c537
    .option rvc
    addi a0,a0,-8  # 800006ae: 1561
    ret  # 800006b0: 8082
.L_800006b2:
.globl xsam_xs_clint_mtimecmp_addr
.type xsam_xs_clint_mtimecmp_addr, @function
xsam_xs_clint_mtimecmp_addr:
.size xsam_xs_clint_mtimecmp_addr, 6
    .option norvc
    lui a0,0x38004  # 800006b2: 38004537
    .option rvc
    ret  # 800006b6: 8082
.L_800006b8:
.globl xsam_xs_clint_read_mtime
.type xsam_xs_clint_read_mtime, @function
xsam_xs_clint_read_mtime:
.size xsam_xs_clint_read_mtime, 10
    .option norvc
    lui a5,0x3800c  # 800006b8: 3800c7b7
    ld a0,-8(a5)  # 800006bc: ff87b503
    .option rvc
    ret  # 800006c0: 8082
.L_800006c2:
.globl xsam_xs_clint_read_mtimecmp
.type xsam_xs_clint_read_mtimecmp, @function
xsam_xs_clint_read_mtimecmp:
.size xsam_xs_clint_read_mtimecmp, 8
    .option norvc
    lui a5,0x38004  # 800006c2: 380047b7
    .option rvc
    ld a0,0(a5)  # 800006c6: 6388
    ret  # 800006c8: 8082
.L_800006ca:
.globl xsam_xs_clint_write_mtimecmp
.type xsam_xs_clint_write_mtimecmp, @function
xsam_xs_clint_write_mtimecmp:
.size xsam_xs_clint_write_mtimecmp, 8
    .option norvc
    lui a5,0x38004  # 800006ca: 380047b7
    .option rvc
    sd a0,0(a5)  # 800006ce: e388
    ret  # 800006d0: 8082
.L_800006d2:
.globl xsam_xs_clint_read_uptime
.type xsam_xs_clint_read_uptime, @function
xsam_xs_clint_read_uptime:
.size xsam_xs_clint_read_uptime, 92
    li a5,1  # 800006d2: 4785
    .option norvc
    bne a0,a5,.L_8000072a  # 800006d4: 04f51b63
    .option rvc
    beqz a1,.L_8000072a  # 800006d8: c9a9
    li a5,7  # 800006da: 479d
    li a0,0  # 800006dc: 4501
    .option norvc
    bgeu a5,a2,.L_8000072c  # 800006de: 04c7f763
    lui a5,0x3800c  # 800006e2: 3800c7b7
    .option rvc
    addi a5,a5,-8  # 800006e6: 17e1
    ld a5,0(a5)  # 800006e8: 639c
    li a0,8  # 800006ea: 4521
    .option norvc
    srli a4,a5,0x20  # 800006ec: 0207d713
    srliw t3,a4,0x8  # 800006f0: 00875e1b
    srliw t1,a4,0x10  # 800006f4: 0107531b
    srliw a7,a4,0x18  # 800006f8: 0187589b
    srliw a6,a5,0x8  # 800006fc: 0087d81b
    srliw a2,a5,0x10  # 80000700: 0107d61b
    srliw a3,a5,0x18  # 80000704: 0187d69b
    sb a5,4(a1)  # 80000708: 00f58223
    sb a4,0(a1)  # 8000070c: 00e58023
    sb t3,1(a1)  # 80000710: 01c580a3
    sb t1,2(a1)  # 80000714: 00658123
    sb a7,3(a1)  # 80000718: 011581a3
    sb a6,5(a1)  # 8000071c: 010582a3
    sb a2,6(a1)  # 80000720: 00c58323
    sb a3,7(a1)  # 80000724: 00d583a3
    .option rvc
    ret  # 80000728: 8082
.L_8000072a:
    li a0,0  # 8000072a: 4501
.L_8000072c:
    ret  # 8000072c: 8082
.L_8000072e:
.globl xsam_xs_serial_write
.type xsam_xs_serial_write, @function
xsam_xs_serial_write:
.size xsam_xs_serial_write, 34
    li a5,2  # 8000072e: 4789
    .option norvc
    bne a0,a5,.L_8000074c  # 80000730: 00f51e63
    .option rvc
    li a0,0  # 80000734: 4501
    beqz a1,.L_8000074a  # 80000736: c991
    beqz a2,.L_8000074a  # 80000738: ca09
    .option norvc
    lbu a4,0(a1)  # 8000073a: 0005c703
    lui a5,0x40600  # 8000073e: 406007b7
    .option rvc
    li a0,1  # 80000742: 4505
    .option norvc
    sb a4,0(a5)  # 80000744: 00e78023
    .option rvc
    ret  # 80000748: 8082
.L_8000074a:
    ret  # 8000074a: 8082
.L_8000074c:
    li a0,0  # 8000074c: 4501
    ret  # 8000074e: 8082
.L_80000750:
.globl xsam_xs_input_read
.type xsam_xs_input_read, @function
xsam_xs_input_read:
.size xsam_xs_input_read, 56
    li a5,1  # 80000750: 4785
    .option norvc
    bne a0,a5,.L_80000784  # 80000752: 02f51963
    .option rvc
    beqz a1,.L_80000784  # 80000756: c59d
    li a5,7  # 80000758: 479d
    li a0,0  # 8000075a: 4501
    .option norvc
    bgeu a5,a2,.L_80000786  # 8000075c: 02c7f563
    sb zero,0(a1)  # 80000760: 00058023
    sb zero,1(a1)  # 80000764: 000580a3
    sb zero,2(a1)  # 80000768: 00058123
    sb zero,3(a1)  # 8000076c: 000581a3
    sb zero,4(a1)  # 80000770: 00058223
    sb zero,5(a1)  # 80000774: 000582a3
    sb zero,6(a1)  # 80000778: 00058323
    sb zero,7(a1)  # 8000077c: 000583a3
    .option rvc
    li a0,8  # 80000780: 4521
    ret  # 80000782: 8082
.L_80000784:
    li a0,0  # 80000784: 4501
.L_80000786:
    ret  # 80000786: 8082
.L_80000788:
.globl xsam_xs_perf_read
.type xsam_xs_perf_read, @function
xsam_xs_perf_read:
.size xsam_xs_perf_read, 28
    li a5,1  # 80000788: 4785
    .option norvc
    bne a0,a5,.L_800007a0  # 8000078a: 00f51b63
    .option rvc
    beqz a1,.L_800007a0  # 8000078e: c989
    li a5,7  # 80000790: 479d
    li a0,0  # 80000792: 4501
    .option norvc
    bgeu a5,a2,.L_800007a2  # 80000794: 00c7f763
    sd zero,0(a1)  # 80000798: 0005b023
    .option rvc
    li a0,8  # 8000079c: 4521
    ret  # 8000079e: 8082
.L_800007a0:
    li a0,0  # 800007a0: 4501
.L_800007a2:
    ret  # 800007a2: 8082
.L_800007a4:
.globl xsam_xs_plic_init
.type xsam_xs_plic_init, @function
xsam_xs_plic_init:
.size xsam_xs_plic_init, 2
    ret  # 800007a4: 8082
.L_800007a6:
.globl xsam_xs_pma_init
.type xsam_xs_pma_init, @function
xsam_xs_pma_init:
.size xsam_xs_pma_init, 2
    ret  # 800007a6: 8082
.globl xsam_xs_pmp_read_num
.type xsam_xs_pmp_read_num, @function
xsam_xs_pmp_read_num:
.size xsam_xs_pmp_read_num, 230
    .option norvc
    addiw a0,a0,-928  # 800007a8: c605051b
    .option rvc
    li a5,31  # 800007ac: 47fd
    .option norvc
    bltu a5,a0,.L_8000088a  # 800007ae: 0ca7ee63
    slli a5,a0,0x20  # 800007b2: 02051793
    srli a0,a5,0x1e  # 800007b6: 01e7d513
    auipc a4,0x1  # 800007ba: 00001717
    addi a4,a4,-1986  # 800007be: 83e70713
    .option rvc
    add a0,a0,a4  # 800007c2: 953a
    lw a5,0(a0)  # 800007c4: 411c
    add a5,a5,a4  # 800007c6: 97ba
    jr a5  # 800007c8: 8782
    .option norvc
    csrr a0,pmpaddr14  # 800007ca: 3be02573
    .option rvc
    ret  # 800007ce: 8082
    .option norvc
    csrr a0,pmpaddr13  # 800007d0: 3bd02573
    .option rvc
    ret  # 800007d4: 8082
    .option norvc
    csrr a0,pmpaddr12  # 800007d6: 3bc02573
    .option rvc
    ret  # 800007da: 8082
    .option norvc
    csrr a0,pmpaddr11  # 800007dc: 3bb02573
    .option rvc
    ret  # 800007e0: 8082
    .option norvc
    csrr a0,pmpaddr10  # 800007e2: 3ba02573
    .option rvc
    ret  # 800007e6: 8082
    .option norvc
    csrr a0,pmpaddr9  # 800007e8: 3b902573
    .option rvc
    ret  # 800007ec: 8082
    .option norvc
    csrr a0,pmpaddr8  # 800007ee: 3b802573
    .option rvc
    ret  # 800007f2: 8082
    .option norvc
    csrr a0,pmpaddr7  # 800007f4: 3b702573
    .option rvc
    ret  # 800007f8: 8082
    .option norvc
    csrr a0,pmpaddr6  # 800007fa: 3b602573
    .option rvc
    ret  # 800007fe: 8082
    .option norvc
    csrr a0,pmpaddr5  # 80000800: 3b502573
    .option rvc
    ret  # 80000804: 8082
    .option norvc
    csrr a0,pmpaddr4  # 80000806: 3b402573
    .option rvc
    ret  # 8000080a: 8082
    .option norvc
    csrr a0,pmpaddr3  # 8000080c: 3b302573
    .option rvc
    ret  # 80000810: 8082
    .option norvc
    csrr a0,pmpaddr2  # 80000812: 3b202573
    .option rvc
    ret  # 80000816: 8082
    .option norvc
    csrr a0,pmpaddr1  # 80000818: 3b102573
    .option rvc
    ret  # 8000081c: 8082
    .option norvc
    csrr a0,pmpaddr0  # 8000081e: 3b002573
    .option rvc
    ret  # 80000822: 8082
    .option norvc
    csrr a0,0x3af  # 80000824: 3af02573
    .option rvc
    ret  # 80000828: 8082
    .option norvc
    csrr a0,0x3ae  # 8000082a: 3ae02573
    .option rvc
    ret  # 8000082e: 8082
    .option norvc
    csrr a0,0x3ad  # 80000830: 3ad02573
    .option rvc
    ret  # 80000834: 8082
    .option norvc
    csrr a0,0x3ac  # 80000836: 3ac02573
    .option rvc
    ret  # 8000083a: 8082
    .option norvc
    csrr a0,0x3ab  # 8000083c: 3ab02573
    .option rvc
    ret  # 80000840: 8082
    .option norvc
    csrr a0,0x3aa  # 80000842: 3aa02573
    .option rvc
    ret  # 80000846: 8082
    .option norvc
    csrr a0,0x3a9  # 80000848: 3a902573
    .option rvc
    ret  # 8000084c: 8082
    .option norvc
    csrr a0,0x3a8  # 8000084e: 3a802573
    .option rvc
    ret  # 80000852: 8082
    .option norvc
    csrr a0,0x3a7  # 80000854: 3a702573
    .option rvc
    ret  # 80000858: 8082
    .option norvc
    csrr a0,0x3a6  # 8000085a: 3a602573
    .option rvc
    ret  # 8000085e: 8082
    .option norvc
    csrr a0,0x3a5  # 80000860: 3a502573
    .option rvc
    ret  # 80000864: 8082
    .option norvc
    csrr a0,0x3a4  # 80000866: 3a402573
    .option rvc
    ret  # 8000086a: 8082
    .option norvc
    csrr a0,pmpcfg3  # 8000086c: 3a302573
    .option rvc
    ret  # 80000870: 8082
    .option norvc
    csrr a0,pmpcfg2  # 80000872: 3a202573
    .option rvc
    ret  # 80000876: 8082
    .option norvc
    csrr a0,pmpcfg1  # 80000878: 3a102573
    .option rvc
    ret  # 8000087c: 8082
    .option norvc
    csrr a0,pmpcfg0  # 8000087e: 3a002573
    .option rvc
    ret  # 80000882: 8082
    .option norvc
    csrr a0,pmpaddr15  # 80000884: 3bf02573
    .option rvc
    ret  # 80000888: 8082
.L_8000088a:
    li a0,0  # 8000088a: 4501
    ret  # 8000088c: 8082
.L_8000088e:
.globl xsam_xs_pmp_write_num
.type xsam_xs_pmp_write_num, @function
xsam_xs_pmp_write_num:
.size xsam_xs_pmp_write_num, 226
    .option norvc
    addiw a0,a0,-928  # 8000088e: c605051b
    .option rvc
    li a5,31  # 80000892: 47fd
    .option norvc
    bltu a5,a0,.L_800008b4  # 80000894: 02a7e063
    slli a5,a0,0x20  # 80000898: 02051793
    srli a0,a5,0x1e  # 8000089c: 01e7d513
    auipc a4,0x0  # 800008a0: 00000717
    addi a4,a4,2008  # 800008a4: 7d870713
    .option rvc
    add a0,a0,a4  # 800008a8: 953a
    lw a5,0(a0)  # 800008aa: 411c
    add a5,a5,a4  # 800008ac: 97ba
    jr a5  # 800008ae: 8782
    .option norvc
    csrw pmpaddr15,a1  # 800008b0: 3bf59073
.L_800008b4:
    .option rvc
    ret  # 800008b4: 8082
    .option norvc
    csrw pmpaddr14,a1  # 800008b6: 3be59073
    .option rvc
    ret  # 800008ba: 8082
    .option norvc
    csrw pmpaddr13,a1  # 800008bc: 3bd59073
    .option rvc
    ret  # 800008c0: 8082
    .option norvc
    csrw pmpaddr12,a1  # 800008c2: 3bc59073
    .option rvc
    ret  # 800008c6: 8082
    .option norvc
    csrw pmpaddr11,a1  # 800008c8: 3bb59073
    .option rvc
    ret  # 800008cc: 8082
    .option norvc
    csrw pmpaddr10,a1  # 800008ce: 3ba59073
    .option rvc
    ret  # 800008d2: 8082
    .option norvc
    csrw pmpaddr9,a1  # 800008d4: 3b959073
    .option rvc
    ret  # 800008d8: 8082
    .option norvc
    csrw pmpaddr8,a1  # 800008da: 3b859073
    .option rvc
    ret  # 800008de: 8082
    .option norvc
    csrw pmpaddr7,a1  # 800008e0: 3b759073
    .option rvc
    ret  # 800008e4: 8082
    .option norvc
    csrw pmpaddr6,a1  # 800008e6: 3b659073
    .option rvc
    ret  # 800008ea: 8082
    .option norvc
    csrw pmpaddr5,a1  # 800008ec: 3b559073
    .option rvc
    ret  # 800008f0: 8082
    .option norvc
    csrw pmpaddr4,a1  # 800008f2: 3b459073
    .option rvc
    ret  # 800008f6: 8082
    .option norvc
    csrw pmpaddr3,a1  # 800008f8: 3b359073
    .option rvc
    ret  # 800008fc: 8082
    .option norvc
    csrw pmpaddr2,a1  # 800008fe: 3b259073
    .option rvc
    ret  # 80000902: 8082
    .option norvc
    csrw pmpaddr1,a1  # 80000904: 3b159073
    .option rvc
    ret  # 80000908: 8082
    .option norvc
    csrw pmpaddr0,a1  # 8000090a: 3b059073
    .option rvc
    ret  # 8000090e: 8082
    .option norvc
    csrw 0x3af,a1  # 80000910: 3af59073
    .option rvc
    ret  # 80000914: 8082
    .option norvc
    csrw 0x3ae,a1  # 80000916: 3ae59073
    .option rvc
    ret  # 8000091a: 8082
    .option norvc
    csrw 0x3ad,a1  # 8000091c: 3ad59073
    .option rvc
    ret  # 80000920: 8082
    .option norvc
    csrw 0x3ac,a1  # 80000922: 3ac59073
    .option rvc
    ret  # 80000926: 8082
    .option norvc
    csrw 0x3ab,a1  # 80000928: 3ab59073
    .option rvc
    ret  # 8000092c: 8082
    .option norvc
    csrw 0x3aa,a1  # 8000092e: 3aa59073
    .option rvc
    ret  # 80000932: 8082
    .option norvc
    csrw 0x3a9,a1  # 80000934: 3a959073
    .option rvc
    ret  # 80000938: 8082
    .option norvc
    csrw 0x3a8,a1  # 8000093a: 3a859073
    .option rvc
    ret  # 8000093e: 8082
    .option norvc
    csrw 0x3a7,a1  # 80000940: 3a759073
    .option rvc
    ret  # 80000944: 8082
    .option norvc
    csrw 0x3a6,a1  # 80000946: 3a659073
    .option rvc
    ret  # 8000094a: 8082
    .option norvc
    csrw 0x3a5,a1  # 8000094c: 3a559073
    .option rvc
    ret  # 80000950: 8082
    .option norvc
    csrw 0x3a4,a1  # 80000952: 3a459073
    .option rvc
    ret  # 80000956: 8082
    .option norvc
    csrw pmpcfg3,a1  # 80000958: 3a359073
    .option rvc
    ret  # 8000095c: 8082
    .option norvc
    csrw pmpcfg2,a1  # 8000095e: 3a259073
    .option rvc
    ret  # 80000962: 8082
    .option norvc
    csrw pmpcfg1,a1  # 80000964: 3a159073
    .option rvc
    ret  # 80000968: 8082
    .option norvc
    csrw pmpcfg0,a1  # 8000096a: 3a059073
    .option rvc
    ret  # 8000096e: 8082
.L_80000970:
.globl xsam_xs_pmp_set_num
.type xsam_xs_pmp_set_num, @function
xsam_xs_pmp_set_num:
.size xsam_xs_pmp_set_num, 130
    .option norvc
    addiw a0,a0,-928  # 80000970: c605051b
    .option rvc
    li a5,15  # 80000974: 47bd
    .option norvc
    bltu a5,a0,.L_80000996  # 80000976: 02a7e063
    slli a5,a0,0x20  # 8000097a: 02051793
    srli a0,a5,0x1e  # 8000097e: 01e7d513
    auipc a4,0x0  # 80000982: 00000717
    addi a4,a4,1910  # 80000986: 77670713
    .option rvc
    add a0,a0,a4  # 8000098a: 953a
    lw a5,0(a0)  # 8000098c: 411c
    add a5,a5,a4  # 8000098e: 97ba
    jr a5  # 80000990: 8782
    .option norvc
    csrs 0x3af,a1  # 80000992: 3af5a073
.L_80000996:
    .option rvc
    ret  # 80000996: 8082
    .option norvc
    csrs 0x3ae,a1  # 80000998: 3ae5a073
    .option rvc
    ret  # 8000099c: 8082
    .option norvc
    csrs pmpcfg0,a1  # 8000099e: 3a05a073
    .option rvc
    ret  # 800009a2: 8082
    .option norvc
    csrs pmpcfg1,a1  # 800009a4: 3a15a073
    .option rvc
    ret  # 800009a8: 8082
    .option norvc
    csrs pmpcfg2,a1  # 800009aa: 3a25a073
    .option rvc
    ret  # 800009ae: 8082
    .option norvc
    csrs pmpcfg3,a1  # 800009b0: 3a35a073
    .option rvc
    ret  # 800009b4: 8082
    .option norvc
    csrs 0x3a4,a1  # 800009b6: 3a45a073
    .option rvc
    ret  # 800009ba: 8082
    .option norvc
    csrs 0x3a5,a1  # 800009bc: 3a55a073
    .option rvc
    ret  # 800009c0: 8082
    .option norvc
    csrs 0x3a6,a1  # 800009c2: 3a65a073
    .option rvc
    ret  # 800009c6: 8082
    .option norvc
    csrs 0x3a7,a1  # 800009c8: 3a75a073
    .option rvc
    ret  # 800009cc: 8082
    .option norvc
    csrs 0x3a8,a1  # 800009ce: 3a85a073
    .option rvc
    ret  # 800009d2: 8082
    .option norvc
    csrs 0x3a9,a1  # 800009d4: 3a95a073
    .option rvc
    ret  # 800009d8: 8082
    .option norvc
    csrs 0x3aa,a1  # 800009da: 3aa5a073
    .option rvc
    ret  # 800009de: 8082
    .option norvc
    csrs 0x3ab,a1  # 800009e0: 3ab5a073
    .option rvc
    ret  # 800009e4: 8082
    .option norvc
    csrs 0x3ac,a1  # 800009e6: 3ac5a073
    .option rvc
    ret  # 800009ea: 8082
    .option norvc
    csrs 0x3ad,a1  # 800009ec: 3ad5a073
    .option rvc
    ret  # 800009f0: 8082
.globl xsam_xs_pmp_clear_num
.type xsam_xs_pmp_clear_num, @function
xsam_xs_pmp_clear_num:
.size xsam_xs_pmp_clear_num, 130
    .option norvc
    addiw a0,a0,-928  # 800009f2: c605051b
    .option rvc
    li a5,15  # 800009f6: 47bd
    .option norvc
    bltu a5,a0,.L_80000a18  # 800009f8: 02a7e063
    slli a5,a0,0x20  # 800009fc: 02051793
    srli a0,a5,0x1e  # 80000a00: 01e7d513
    auipc a4,0x0  # 80000a04: 00000717
    addi a4,a4,1844  # 80000a08: 73470713
    .option rvc
    add a0,a0,a4  # 80000a0c: 953a
    lw a5,0(a0)  # 80000a0e: 411c
    add a5,a5,a4  # 80000a10: 97ba
    jr a5  # 80000a12: 8782
    .option norvc
    csrc 0x3af,a1  # 80000a14: 3af5b073
.L_80000a18:
    .option rvc
    ret  # 80000a18: 8082
    .option norvc
    csrc 0x3ae,a1  # 80000a1a: 3ae5b073
    .option rvc
    ret  # 80000a1e: 8082
    .option norvc
    csrc pmpcfg0,a1  # 80000a20: 3a05b073
    .option rvc
    ret  # 80000a24: 8082
    .option norvc
    csrc pmpcfg1,a1  # 80000a26: 3a15b073
    .option rvc
    ret  # 80000a2a: 8082
    .option norvc
    csrc pmpcfg2,a1  # 80000a2c: 3a25b073
    .option rvc
    ret  # 80000a30: 8082
    .option norvc
    csrc pmpcfg3,a1  # 80000a32: 3a35b073
    .option rvc
    ret  # 80000a36: 8082
    .option norvc
    csrc 0x3a4,a1  # 80000a38: 3a45b073
    .option rvc
    ret  # 80000a3c: 8082
    .option norvc
    csrc 0x3a5,a1  # 80000a3e: 3a55b073
    .option rvc
    ret  # 80000a42: 8082
    .option norvc
    csrc 0x3a6,a1  # 80000a44: 3a65b073
    .option rvc
    ret  # 80000a48: 8082
    .option norvc
    csrc 0x3a7,a1  # 80000a4a: 3a75b073
    .option rvc
    ret  # 80000a4e: 8082
    .option norvc
    csrc 0x3a8,a1  # 80000a50: 3a85b073
    .option rvc
    ret  # 80000a54: 8082
    .option norvc
    csrc 0x3a9,a1  # 80000a56: 3a95b073
    .option rvc
    ret  # 80000a5a: 8082
    .option norvc
    csrc 0x3aa,a1  # 80000a5c: 3aa5b073
    .option rvc
    ret  # 80000a60: 8082
    .option norvc
    csrc 0x3ab,a1  # 80000a62: 3ab5b073
    .option rvc
    ret  # 80000a66: 8082
    .option norvc
    csrc 0x3ac,a1  # 80000a68: 3ac5b073
    .option rvc
    ret  # 80000a6c: 8082
    .option norvc
    csrc 0x3ad,a1  # 80000a6e: 3ad5b073
    .option rvc
    ret  # 80000a72: 8082
.L_80000a74:
.globl xsam_xs_pmp_init
.type xsam_xs_pmp_init, @function
xsam_xs_pmp_init:
.size xsam_xs_pmp_init, 76
    addi sp,sp,-32  # 80000a74: 1101
    sd s0,16(sp)  # 80000a76: e822
    sd s1,8(sp)  # 80000a78: e426
    sd ra,24(sp)  # 80000a7a: ec06
    .option norvc
    li s0,944  # 80000a7c: 3b000413
    li s1,960  # 80000a80: 3c000493
.L_80000a84:
    .option rvc
    mv a0,s0  # 80000a84: 8522
    li a1,-1  # 80000a86: 55fd
    addiw s0,s0,1  # 80000a88: 2405
    .option norvc
    jal .L_8000088e  # 80000a8a: e05ff0ef
    bne s0,s1,.L_80000a84  # 80000a8e: fe941be3
    .option rvc
    li a1,0  # 80000a92: 4581
    .option norvc
    li a0,928  # 80000a94: 3a000513
    jal .L_8000088e  # 80000a98: df7ff0ef
    .option rvc
    li a1,0  # 80000a9c: 4581
    .option norvc
    li a0,930  # 80000a9e: 3a200513
    jal .L_8000088e  # 80000aa2: dedff0ef
    .option rvc
    li a1,31  # 80000aa6: 45fd
    slli a1,a1,0x38  # 80000aa8: 15e2
    .option norvc
    li a0,930  # 80000aaa: 3a200513
    jal .L_8000088e  # 80000aae: de1ff0ef
    sfence.vma  # 80000ab2: 12000073
    .option rvc
    ld ra,24(sp)  # 80000ab6: 60e2
    ld s0,16(sp)  # 80000ab8: 6442
    ld s1,8(sp)  # 80000aba: 64a2
    addi sp,sp,32  # 80000abc: 6105
    ret  # 80000abe: 8082
.globl xsam_xs_pmp_enable_napot
.type xsam_xs_pmp_enable_napot, @function
xsam_xs_pmp_enable_napot:
.size xsam_xs_pmp_enable_napot, 120
    li a5,15  # 80000ac0: 47bd
    .option norvc
    bltu a5,a0,.L_80000b2c  # 80000ac2: 06a7e563
    .option rvc
    beqz a2,.L_80000b2c  # 80000ac6: c23d
    .option norvc
    addi a5,a2,-1  # 80000ac8: fff60793
    .option rvc
    and a5,a5,a2  # 80000acc: 8ff1
    bnez a5,.L_80000b2c  # 80000ace: efb9
    addi sp,sp,-32  # 80000ad0: 1101
    .option norvc
    snez a3,a3  # 80000ad2: 00d036b3
    .option rvc
    sd s0,16(sp)  # 80000ad6: e822
    sd s1,8(sp)  # 80000ad8: e426
    sd ra,24(sp)  # 80000ada: ec06
    .option norvc
    slli s1,a3,0x7  # 80000adc: 00769493
    .option rvc
    li a5,4  # 80000ae0: 4791
    mv s0,a0  # 80000ae2: 842a
    or s1,s1,a4  # 80000ae4: 8cd9
    .option norvc
    addiw a0,a0,944  # 80000ae6: 3b05051b
    beq a2,a5,.L_80000b2e  # 80000aea: 04f60263
    .option rvc
    srli a2,a2,0x1  # 80000aee: 8205
    addi a2,a2,-1  # 80000af0: 167d
    or a1,a1,a2  # 80000af2: 8dd1
    srli a1,a1,0x2  # 80000af4: 8189
    .option norvc
    jal .L_8000088e  # 80000af6: d99ff0ef
    .option rvc
    li a5,24  # 80000afa: 47e1
.L_80000afc:
    .option norvc
    sltiu a0,s0,8  # 80000afc: 00843513
    seqz a0,a0  # 80000b00: 00153513
    .option rvc
    andi s0,s0,7  # 80000b04: 881d
    .option norvc
    or a1,s1,a5  # 80000b06: 00f4e5b3
    slliw s0,s0,0x3  # 80000b0a: 0034141b
    slliw a0,a0,0x1  # 80000b0e: 0015151b
    sll a1,a1,s0  # 80000b12: 008595b3
    addi a0,a0,928  # 80000b16: 3a050513
    jal .L_80000970  # 80000b1a: e57ff0ef
    sfence.vma  # 80000b1e: 12000073
    .option rvc
    ld ra,24(sp)  # 80000b22: 60e2
    ld s0,16(sp)  # 80000b24: 6442
    ld s1,8(sp)  # 80000b26: 64a2
    addi sp,sp,32  # 80000b28: 6105
    ret  # 80000b2a: 8082
.L_80000b2c:
    ret  # 80000b2c: 8082
.L_80000b2e:
    srli a1,a1,0x2  # 80000b2e: 8189
    .option norvc
    jal .L_8000088e  # 80000b30: d5fff0ef
    .option rvc
    li a5,16  # 80000b34: 47c1
    j .L_80000afc  # 80000b36: b7d9
.globl xsam_xs_pmp_enable_tor
.type xsam_xs_pmp_enable_tor, @function
xsam_xs_pmp_enable_tor:
.size xsam_xs_pmp_enable_tor, 150
    li a5,15  # 80000b38: 47bd
    .option norvc
    bltu a5,a0,.L_80000b40  # 80000b3a: 00a7e363
    .option rvc
    bnez a2,.L_80000b42  # 80000b3e: e211
.L_80000b40:
    ret  # 80000b40: 8082
.L_80000b42:
    addi sp,sp,-48  # 80000b42: 7179
    add a2,a2,a1  # 80000b44: 962e
    sd s0,32(sp)  # 80000b46: f022
    sd s3,8(sp)  # 80000b48: e44e
    mv s0,a0  # 80000b4a: 842a
    mv s3,a1  # 80000b4c: 89ae
    .option norvc
    addiw a0,a0,944  # 80000b4e: 3b05051b
    srli a1,a2,0x2  # 80000b52: 00265593
    .option rvc
    sd s1,24(sp)  # 80000b56: ec26
    sd s2,16(sp)  # 80000b58: e84a
    sd s4,0(sp)  # 80000b5a: e052
    sd ra,40(sp)  # 80000b5c: f406
    mv s2,a3  # 80000b5e: 8936
    mv s1,a4  # 80000b60: 84ba
    .option norvc
    sext.w s4,s0  # 80000b62: 00040a1b
    jal .L_8000088e  # 80000b66: d29ff0ef
    .option rvc
    bnez s0,.L_80000ba4  # 80000b6a: ec0d
    .option norvc
    bnez s2,.L_80000b9a  # 80000b6c: 02091763
    ori a1,s1,8  # 80000b70: 0084e593
    li a0,928  # 80000b74: 3a000513
.L_80000b78:
    .option rvc
    andi s0,s0,7  # 80000b78: 881d
    .option norvc
    slliw s0,s0,0x3  # 80000b7a: 0034141b
    sll a1,a1,s0  # 80000b7e: 008595b3
    jal .L_80000970  # 80000b82: defff0ef
    sfence.vma  # 80000b86: 12000073
    .option rvc
    ld ra,40(sp)  # 80000b8a: 70a2
    ld s0,32(sp)  # 80000b8c: 7402
    ld s1,24(sp)  # 80000b8e: 64e2
    ld s2,16(sp)  # 80000b90: 6942
    ld s3,8(sp)  # 80000b92: 69a2
    ld s4,0(sp)  # 80000b94: 6a02
    addi sp,sp,48  # 80000b96: 6145
    ret  # 80000b98: 8082
.L_80000b9a:
    .option norvc
    ori a1,s1,136  # 80000b9a: 0884e593
    li a0,928  # 80000b9e: 3a000513
    .option rvc
    j .L_80000b78  # 80000ba2: bfd9
.L_80000ba4:
    .option norvc
    srli a1,s3,0x2  # 80000ba4: 0029d593
    addiw a0,s4,943  # 80000ba8: 3afa051b
    jal .L_8000088e  # 80000bac: ce3ff0ef
    snez a3,s2  # 80000bb0: 012036b3
    sltiu a0,s0,8  # 80000bb4: 00843513
    .option rvc
    slli a3,a3,0x7  # 80000bb8: 069e
    .option norvc
    seqz a0,a0  # 80000bba: 00153513
    .option rvc
    or a3,a3,s1  # 80000bbe: 8ec5
    .option norvc
    slliw a0,a0,0x1  # 80000bc0: 0015151b
    ori a1,a3,8  # 80000bc4: 0086e593
    addiw a0,a0,928  # 80000bc8: 3a05051b
    .option rvc
    j .L_80000b78  # 80000bcc: b775
.globl xsam_xs_pmp_disable
.type xsam_xs_pmp_disable, @function
xsam_xs_pmp_disable:
.size xsam_xs_pmp_disable, 32
    li a5,15  # 80000bce: 47bd
    .option norvc
    bgeu a5,a0,.L_80000bd6  # 80000bd0: 00a7f363
    .option rvc
    ret  # 80000bd4: 8082
.L_80000bd6:
    addi sp,sp,-16  # 80000bd6: 1141
    .option norvc
    addiw a0,a0,944  # 80000bd8: 3b05051b
    .option rvc
    li a1,-1  # 80000bdc: 55fd
    sd ra,8(sp)  # 80000bde: e406
    .option norvc
    jal .L_8000088e  # 80000be0: cafff0ef
    sfence.vma  # 80000be4: 12000073
    .option rvc
    ld ra,8(sp)  # 80000be8: 60a2
    addi sp,sp,16  # 80000bea: 0141
    ret  # 80000bec: 8082
.L_80000bee:
.globl xsam_xs_cache_init
.type xsam_xs_cache_init, @function
xsam_xs_cache_init:
.size xsam_xs_cache_init, 2
    ret  # 80000bee: 8082
.L_80000bf0:
.globl xsrt_platform_init
.type xsrt_platform_init, @function
xsrt_platform_init:
.size xsrt_platform_init, 10
    .option norvc
    auipc a5,0x11  # 80000bf0: 00011797
    sd zero,-96(a5)  # 80000bf4: fa07b023
    .option rvc
    ret  # 80000bf8: 8082
.L_80000bfa:
.globl xsrt_platform_finish
.type xsrt_platform_finish, @function
xsrt_platform_finish:
.size xsrt_platform_finish, 10
    .option norvc
    auipc a5,0x11  # 80000bfa: 00011797
    sd a1,-106(a5)  # 80000bfe: f8b7bb23
    .option rvc
    ret  # 80000c02: 8082
.globl xsrt_platform_last_finish_code
.type xsrt_platform_last_finish_code, @function
xsrt_platform_last_finish_code:
.size xsrt_platform_last_finish_code, 10
    .option norvc
    auipc a0,0x11  # 80000c04: 00011517
    ld a0,-116(a0)  # 80000c08: f8c53503
    .option rvc
    ret  # 80000c0c: 8082
.type init_basic_env_run, @function
init_basic_env_run:
.size init_basic_env_run, 38
    beqz a0,.L_80000c30  # 80000c0e: c10d
    lui a5,0x5  # 80000c10: 6795
    ld a4,24(a0)  # 80000c12: 6d18
    .option norvc
    addi a5,a5,839  # 80000c14: 34778793
    sd zero,0(a0)  # 80000c18: 00053023
    .option rvc
    sd a5,8(a0)  # 80000c1c: e51c
    bnez a4,.L_80000c28  # 80000c1e: e709
    lui a5,0x1  # 80000c20: 6785
    .option norvc
    addi a5,a5,564  # 80000c22: 23478793
    .option rvc
    sd a5,24(a0)  # 80000c26: ed1c
.L_80000c28:
    .option norvc
    sd zero,32(a0)  # 80000c28: 02053023
    .option rvc
    li a0,0  # 80000c2c: 4501
    ret  # 80000c2e: 8082
.L_80000c30:
    li a0,-1  # 80000c30: 557d
    ret  # 80000c32: 8082
.type replay_probe_run, @function
replay_probe_run:
.size replay_probe_run, 442
    .option norvc
    beqz a0,.L_80000dea  # 80000c34: 1a050b63
    .option rvc
    addi sp,sp,-48  # 80000c38: 7179
    sd s1,24(sp)  # 80000c3a: ec26
    li a1,0  # 80000c3c: 4581
    mv s1,a0  # 80000c3e: 84aa
    .option norvc
    li a0,41  # 80000c40: 02900513
    .option rvc
    sd ra,40(sp)  # 80000c44: f406
    sd s0,32(sp)  # 80000c46: f022
    sd s2,16(sp)  # 80000c48: e84a
    sd s3,8(sp)  # 80000c4a: e44e
    .option norvc
    jal .L_800000ae  # 80000c4c: c62ff0ef
    .option rvc
    li a1,0  # 80000c50: 4581
    .option norvc
    li a0,48  # 80000c52: 03000513
    jal .L_800000ae  # 80000c56: c58ff0ef
    .option rvc
    li a1,0  # 80000c5a: 4581
    .option norvc
    li a0,49  # 80000c5c: 03100513
    jal .L_800000ae  # 80000c60: c4eff0ef
    .option rvc
    li a1,0  # 80000c64: 4581
    .option norvc
    li a0,50  # 80000c66: 03200513
    jal .L_800000ae  # 80000c6a: c44ff0ef
    .option rvc
    li a1,0  # 80000c6e: 4581
    .option norvc
    li a0,51  # 80000c70: 03300513
    jal .L_800000ae  # 80000c74: c3aff0ef
    .option rvc
    li a1,0  # 80000c78: 4581
    .option norvc
    li a0,58  # 80000c7a: 03a00513
    jal .L_800000ae  # 80000c7e: c30ff0ef
    .option rvc
    ld a4,24(s1)  # 80000c82: 6c98
    .option norvc
    lui t5,0x11223  # 80000c84: 11223f37
    lui a0,0x22334  # 80000c88: 22334537
    srli a1,a4,0x10  # 80000c8c: 01075593
    addi t5,t5,836  # 80000c90: 344f0f13
    lui a2,0x55667  # 80000c94: 55667637
    addi a0,a0,1109  # 80000c98: 45550513
    lui a3,0x66779  # 80000c9c: 667796b7
    .option rvc
    andi a1,a1,3  # 80000ca0: 898d
    slli t5,t5,0x20  # 80000ca2: 1f02
    .option norvc
    addi a2,a2,1928  # 80000ca4: 78860613
    .option rvc
    slli a0,a0,0x20  # 80000ca8: 1502
    .option norvc
    addi a3,a3,-1895  # 80000caa: 89968693
    .option rvc
    addi a1,a1,4  # 80000cae: 0591
    .option norvc
    ori a5,a4,1  # 80000cb0: 00176793
    .option rvc
    add t5,t5,a2  # 80000cb4: 9f32
    add a0,a0,a3  # 80000cb6: 9536
    li s0,0  # 80000cb8: 4401
    .option norvc
    auipc t6,0x9  # 80000cba: 00009f97
    addi t6,t6,-378  # 80000cbe: e86f8f93
    .option rvc
    lui a7,0x1  # 80000cc2: 6885
    lui a6,0x10  # 80000cc4: 6841
.L_80000cc6:
    .option norvc
    srli a3,a4,0x18  # 80000cc6: 01875693
    .option rvc
    add a3,a3,s0  # 80000cca: 96a2
    andi a3,a3,15  # 80000ccc: 8abd
    slli a3,a3,0xb  # 80000cce: 06ae
    add a3,a3,t6  # 80000cd0: 96fe
    .option norvc
    sd zero,56(a3)  # 80000cd2: 0206bc23
    sd zero,64(a3)  # 80000cd6: 0406b023
    addi t4,a3,63  # 80000cda: 03f68e93
    addi a2,a3,128  # 80000cde: 08068613
    slli t3,s0,0x20  # 80000ce2: 02041e13
    .option rvc
    li a4,0  # 80000ce6: 4701
.L_80000ce8:
    .option norvc
    xor t1,a4,t3  # 80000ce8: 01c74333
    sd t1,0(a2)  # 80000cec: 00663023
    .option rvc
    add a4,a4,a7  # 80000cf0: 9746
    .option norvc
    addi a2,a2,64  # 80000cf2: 04060613
    bne a4,a6,.L_80000ce8  # 80000cf6: ff0719e3
    .option rvc
    ld a2,24(s1)  # 80000cfa: 6c90
    .option norvc
    andi a4,s0,3  # 80000cfc: 00347713
    .option rvc
    andi a2,a2,7  # 80000d00: 8a1d
    add a2,a2,a4  # 80000d02: 963a
    beqz a2,.L_80000d18  # 80000d04: ca11
    li a4,0  # 80000d06: 4701
.L_80000d08:
    addi a5,a5,5  # 80000d08: 0795
    .option norvc
    xori a5,a5,7  # 80000d0a: 0077c793
    zext.b a5,a5  # 80000d0e: 0ff7f793
    .option rvc
    addi a4,a4,1  # 80000d12: 0705
    .option norvc
    bne a2,a4,.L_80000d08  # 80000d14: fee61ae3
.L_80000d18:
    xor t3,s0,t5  # 80000d18: 01e44e33
    sd t3,0(t4)  # 80000d1c: 01ceb023
    ld s3,0(t4)  # 80000d20: 000eb983
    ld t1,24(s1)  # 80000d24: 0184b303
    .option rvc
    li a4,0  # 80000d28: 4701
    .option norvc
    srli t1,t1,0x3  # 80000d2a: 00335313
    andi t1,t1,7  # 80000d2e: 00737313
.L_80000d32:
    .option rvc
    addi a5,a5,5  # 80000d32: 0795
    .option norvc
    xori a5,a5,7  # 80000d34: 0077c793
    zext.b a5,a5  # 80000d38: 0ff7f793
    .option rvc
    mv a2,a4  # 80000d3c: 863a
    addi a4,a4,1  # 80000d3e: 0705
    .option norvc
    bne t1,a2,.L_80000d32  # 80000d40: fec319e3
    slli t1,a5,0x20  # 80000d44: 02079313
    addi a3,a3,1152  # 80000d48: 48068693
    xor t1,t1,s0  # 80000d4c: 00834333
    .option rvc
    li a4,0  # 80000d50: 4701
.L_80000d52:
    .option norvc
    xor a2,t1,a4  # 80000d52: 00e34633
    .option rvc
    sd a2,0(a3)  # 80000d56: e290
    add a4,a4,a7  # 80000d58: 9746
    .option norvc
    addi a3,a3,64  # 80000d5a: 04068693
    bne a4,a6,.L_80000d52  # 80000d5e: ff071ae3
    xor a4,s0,a0  # 80000d62: 00a44733
    sd a4,0(t4)  # 80000d66: 00eeb023
    ld s2,0(t4)  # 80000d6a: 000eb903
    bne t3,s3,.L_80000d80  # 80000d6e: 013e1963
    bne a4,s2,.L_80000d80  # 80000d72: 01271763
    .option rvc
    addi s0,s0,1  # 80000d76: 0405
    .option norvc
    beq a1,s0,.L_80000dbc  # 80000d78: 04858263
    .option rvc
    ld a4,24(s1)  # 80000d7c: 6c98
    j .L_80000cc6  # 80000d7e: b7a1
.L_80000d80:
    .option norvc
    addi a1,s0,361  # 80000d80: 16940593
    li a0,41  # 80000d84: 02900513
    jal .L_800000ae  # 80000d88: b26ff0ef
    .option rvc
    mv a1,s3  # 80000d8c: 85ce
    .option norvc
    li a0,49  # 80000d8e: 03100513
    jal .L_800000ae  # 80000d92: b1cff0ef
    .option rvc
    mv a1,s2  # 80000d96: 85ca
    .option norvc
    li a0,50  # 80000d98: 03200513
    jal .L_800000ae  # 80000d9c: b12ff0ef
    .option rvc
    mv a1,s0  # 80000da0: 85a2
    .option norvc
    li a0,51  # 80000da2: 03300513
    jal .L_800000ae  # 80000da6: b08ff0ef
    .option rvc
    ld ra,40(sp)  # 80000daa: 70a2
    .option norvc
    addiw a0,s0,361  # 80000dac: 1694051b
    .option rvc
    ld s0,32(sp)  # 80000db0: 7402
    ld s1,24(sp)  # 80000db2: 64e2
    ld s2,16(sp)  # 80000db4: 6942
    ld s3,8(sp)  # 80000db6: 69a2
    addi sp,sp,48  # 80000db8: 6145
    ret  # 80000dba: 8082
.L_80000dbc:
    .option norvc
    lui s0,0x4d535  # 80000dbc: 4d535437
    addi s0,s0,592  # 80000dc0: 25040413
    .option rvc
    xor s0,s0,a1  # 80000dc4: 8c2d
    sd s0,16(s1)  # 80000dc6: e880
    .option norvc
    li a0,48  # 80000dc8: 03000513
    jal .L_800000ae  # 80000dcc: ae2ff0ef
    .option rvc
    mv a1,s0  # 80000dd0: 85a2
    .option norvc
    li a0,58  # 80000dd2: 03a00513
    jal .L_800000ae  # 80000dd6: ad8ff0ef
    .option rvc
    ld ra,40(sp)  # 80000dda: 70a2
    ld s0,32(sp)  # 80000ddc: 7402
    ld s1,24(sp)  # 80000dde: 64e2
    ld s2,16(sp)  # 80000de0: 6942
    ld s3,8(sp)  # 80000de2: 69a2
    li a0,0  # 80000de4: 4501
    addi sp,sp,48  # 80000de6: 6145
    ret  # 80000de8: 8082
.L_80000dea:
    li a0,-1  # 80000dea: 557d
    ret  # 80000dec: 8082
.type check_replay_probe_check, @function
check_replay_probe_check:
.size check_replay_probe_check, 80
    beqz a0,.L_80000e3a  # 80000dee: c531
    addi sp,sp,-16  # 80000df0: 1141
    .option norvc
    li a0,58  # 80000df2: 03a00513
    .option rvc
    sd ra,8(sp)  # 80000df6: e406
    .option norvc
    jal .L_8000008e  # 80000df8: a96ff0ef
    lui a5,0xffff  # 80000dfc: 0ffff7b7
    .option rvc
    slli a5,a5,0x4  # 80000e00: 0792
    and a5,a5,a0  # 80000e02: 8fe9
    .option norvc
    lui a4,0x4d530  # 80000e04: 4d530737
    li a0,461  # 80000e08: 1cd00513
    beq a5,a4,.L_80000e16  # 80000e0c: 00e78563
.L_80000e10:
    .option rvc
    ld ra,8(sp)  # 80000e10: 60a2
    addi sp,sp,16  # 80000e12: 0141
    ret  # 80000e14: 8082
.L_80000e16:
    .option norvc
    li a0,58  # 80000e16: 03a00513
    jal .L_8000008e  # 80000e1a: a74ff0ef
    lui a5,0x4d535  # 80000e1e: 4d5357b7
    addi a5,a5,592  # 80000e22: 25078793
    .option rvc
    xor a5,a5,a0  # 80000e26: 8fa9
    li a4,3  # 80000e28: 470d
    .option norvc
    li a0,462  # 80000e2a: 1ce00513
    bgeu a4,a5,.L_80000e10  # 80000e2e: fef771e3
    .option rvc
    ld ra,8(sp)  # 80000e32: 60a2
    li a0,0  # 80000e34: 4501
    addi sp,sp,16  # 80000e36: 0141
    ret  # 80000e38: 8082
.L_80000e3a:
    li a0,-1  # 80000e3a: 557d
    ret  # 80000e3c: 8082
.type finish_check_check, @function
finish_check_check:
.size finish_check_check, 18
    beqz a0,.L_80000e4c  # 80000e3e: c519
    ld a5,32(a0)  # 80000e40: 711c
    li a0,31  # 80000e42: 457d
    andi a5,a5,2  # 80000e44: 8b89
    bnez a5,.L_80000e4e  # 80000e46: e781
    li a0,0  # 80000e48: 4501
    ret  # 80000e4a: 8082
.L_80000e4c:
    li a0,-1  # 80000e4c: 557d
.L_80000e4e:
    ret  # 80000e4e: 8082
.globl xsrt_trap_entry
.type xsrt_trap_entry, @function
xsrt_trap_entry:
    .option norvc
    csrrw a0,mscratch,a0  # 80000e50: 34051573
    .option rvc
    sd a1,48(a0)  # 80000e54: f90c
    sd a2,56(a0)  # 80000e56: fd10
    sd a3,64(a0)  # 80000e58: e134
    .option norvc
    csrr a1,mcause  # 80000e5a: 342025f3
    addiw a2,zero,-1  # 80000e5e: fff0061b
    .option rvc
    slli a2,a2,0x3f  # 80000e62: 167e
    addi a2,a2,7  # 80000e64: 061d
    .option norvc
    bne a1,a2,.L_80000eb0  # 80000e66: 04c59563
    .option rvc
    ld a2,24(a0)  # 80000e6a: 6d10
    beqz a2,.L_80000e84  # 80000e6c: ce01
    ld a3,40(a2)  # 80000e6e: 7614
    addi a3,a3,1  # 80000e70: 0685
    sd a3,40(a2)  # 80000e72: f614
    sd a1,48(a2)  # 80000e74: fa0c
    .option norvc
    csrr a3,mepc  # 80000e76: 341026f3
    .option rvc
    sd a3,56(a2)  # 80000e7a: fe14
    ld a3,32(a2)  # 80000e7c: 7214
    .option norvc
    ori a3,a3,32  # 80000e7e: 0206e693
    .option rvc
    sd a3,32(a2)  # 80000e82: f214
.L_80000e84:
.type xsrt_trap_entry_timer_done, @notype
xsrt_trap_entry_timer_done:
    ld a1,32(a0)  # 80000e84: 710c
    beqz a1,.L_80000e96  # 80000e86: c981
    ld a1,8(a0)  # 80000e88: 650c
    ld a2,0(a1)  # 80000e8a: 6190
    ld a1,16(a0)  # 80000e8c: 690c
    add a2,a2,a1  # 80000e8e: 962e
    ld a1,0(a0)  # 80000e90: 610c
    sd a2,0(a1)  # 80000e92: e190
    j .L_80000ea2  # 80000e94: a039
.L_80000e96:
.type xsrt_trap_entry_timer_disable, @notype
xsrt_trap_entry_timer_disable:
    .option norvc
    li a3,128  # 80000e96: 08000693
    csrc mie,a3  # 80000e9a: 3046b073
    .option rvc
    ld a1,40(a0)  # 80000e9e: 750c
    bnez a1,.L_80000eb0  # 80000ea0: e981
.L_80000ea2:
.type xsrt_trap_entry_timer_restore, @notype
xsrt_trap_entry_timer_restore:
    ld a3,64(a0)  # 80000ea2: 6134
    ld a2,56(a0)  # 80000ea4: 7d10
    ld a1,48(a0)  # 80000ea6: 790c
    .option norvc
    csrrw a0,mscratch,a0  # 80000ea8: 34051573
    mret  # 80000eac: 30200073
.L_80000eb0:
.type xsrt_trap_entry_generic_restore, @notype
xsrt_trap_entry_generic_restore:
    .option rvc
    ld a3,64(a0)  # 80000eb0: 6134
    ld a2,56(a0)  # 80000eb2: 7d10
    ld a1,48(a0)  # 80000eb4: 790c
    .option norvc
    csrrw a0,mscratch,a0  # 80000eb6: 34051573
.type xsrt_trap_entry_generic, @notype
xsrt_trap_entry_generic:
    .option rvc
    addi sp,sp,-288  # 80000eba: 712d
    sd ra,32(sp)  # 80000ebc: f006
    sd gp,48(sp)  # 80000ebe: f80e
    sd tp,56(sp)  # 80000ec0: fc12
    sd t0,64(sp)  # 80000ec2: e096
    sd t1,72(sp)  # 80000ec4: e49a
    sd t2,80(sp)  # 80000ec6: e89e
    sd s0,88(sp)  # 80000ec8: eca2
    sd s1,96(sp)  # 80000eca: f0a6
    sd a0,104(sp)  # 80000ecc: f4aa
    sd a1,112(sp)  # 80000ece: f8ae
    sd a2,120(sp)  # 80000ed0: fcb2
    sd a3,128(sp)  # 80000ed2: e136
    sd a4,136(sp)  # 80000ed4: e53a
    sd a5,144(sp)  # 80000ed6: e93e
    sd a6,152(sp)  # 80000ed8: ed42
    sd a7,160(sp)  # 80000eda: f146
    sd s2,168(sp)  # 80000edc: f54a
    sd s3,176(sp)  # 80000ede: f94e
    sd s4,184(sp)  # 80000ee0: fd52
    sd s5,192(sp)  # 80000ee2: e1d6
    sd s6,200(sp)  # 80000ee4: e5da
    sd s7,208(sp)  # 80000ee6: e9de
    sd s8,216(sp)  # 80000ee8: ede2
    sd s9,224(sp)  # 80000eea: f1e6
    sd s10,232(sp)  # 80000eec: f5ea
    sd s11,240(sp)  # 80000eee: f9ee
    sd t3,248(sp)  # 80000ef0: fdf2
    sd t4,256(sp)  # 80000ef2: e276
    sd t5,264(sp)  # 80000ef4: e67a
    sd t6,272(sp)  # 80000ef6: ea7e
    .option norvc
    addi t0,sp,288  # 80000ef8: 12010293
    .option rvc
    sd t0,40(sp)  # 80000efc: f416
    .option norvc
    csrr t0,mepc  # 80000efe: 341022f3
    .option rvc
    sd t0,0(sp)  # 80000f02: e016
    .option norvc
    csrr t0,mcause  # 80000f04: 342022f3
    .option rvc
    sd t0,8(sp)  # 80000f08: e416
    .option norvc
    csrr t0,mtval  # 80000f0a: 343022f3
    .option rvc
    sd t0,16(sp)  # 80000f0e: e816
    mv a0,sp  # 80000f10: 850a
    .option norvc
    jal .L_80000132  # 80000f12: a20ff0ef
    .option rvc
    mv sp,a0  # 80000f16: 812a
    ld t0,0(sp)  # 80000f18: 6282
    .option norvc
    csrw mepc,t0  # 80000f1a: 34129073
    .option rvc
    ld ra,32(sp)  # 80000f1e: 7082
    ld gp,48(sp)  # 80000f20: 71c2
    ld tp,56(sp)  # 80000f22: 7262
    ld t0,64(sp)  # 80000f24: 6286
    ld t1,72(sp)  # 80000f26: 6326
    ld t2,80(sp)  # 80000f28: 63c6
    ld s0,88(sp)  # 80000f2a: 6466
    ld s1,96(sp)  # 80000f2c: 7486
    ld a0,104(sp)  # 80000f2e: 7526
    ld a1,112(sp)  # 80000f30: 75c6
    ld a2,120(sp)  # 80000f32: 7666
    ld a3,128(sp)  # 80000f34: 668a
    ld a4,136(sp)  # 80000f36: 672a
    ld a5,144(sp)  # 80000f38: 67ca
    ld a6,152(sp)  # 80000f3a: 686a
    ld a7,160(sp)  # 80000f3c: 788a
    ld s2,168(sp)  # 80000f3e: 792a
    ld s3,176(sp)  # 80000f40: 79ca
    ld s4,184(sp)  # 80000f42: 7a6a
    ld s5,192(sp)  # 80000f44: 6a8e
    ld s6,200(sp)  # 80000f46: 6b2e
    ld s7,208(sp)  # 80000f48: 6bce
    ld s8,216(sp)  # 80000f4a: 6c6e
    ld s9,224(sp)  # 80000f4c: 7c8e
    ld s10,232(sp)  # 80000f4e: 7d2e
    ld s11,240(sp)  # 80000f50: 7dce
    ld t3,248(sp)  # 80000f52: 7e6e
    ld t4,256(sp)  # 80000f54: 6e92
    ld t5,264(sp)  # 80000f56: 6f32
    ld t6,272(sp)  # 80000f58: 6fd2
    ld t1,40(sp)  # 80000f5a: 7322
    mv sp,t1  # 80000f5c: 811a
    .option norvc
    mret  # 80000f5e: 30200073
    # zero alignment padding (12 bytes)
    .word 0x00000000  # 80000f62
    .word 0x00000000  # 80000f66
    .word 0x00000000  # 80000f6a
.L_80000f6e:
.globl main
.type main, @function
main:
.size main, 138
    .option rvc
    addi sp,sp,-96  # 80000f6e: 711d
    addi a0,sp,8  # 80000f70: 0028
    sd ra,88(sp)  # 80000f72: ec86
    sd s0,80(sp)  # 80000f74: e8a2
    .option norvc
    jal .L_80000036  # 80000f76: 8c0ff0ef
    lui a5,0x1352  # 80000f7a: 013527b7
    addi a5,a5,1605  # 80000f7e: 64578793
    .option rvc
    addi a0,sp,8  # 80000f82: 0028
    .option norvc
    auipc a1,0x0  # 80000f84: 00000597
    addi a1,a1,572  # 80000f88: 23c58593
    .option rvc
    sd a5,32(sp)  # 80000f8c: f03e
    .option norvc
    jal .L_8000030a  # 80000f8e: b7cff0ef
    .option rvc
    bnez a0,.L_80000fe4  # 80000f92: e929
    .option norvc
    auipc a1,0x0  # 80000f94: 00000597
    addi a1,a1,596  # 80000f98: 25458593
    .option rvc
    addi a0,sp,8  # 80000f9c: 0028
    .option norvc
    jal .L_8000030a  # 80000f9e: b6cff0ef
    .option rvc
    mv s0,a0  # 80000fa2: 842a
    bnez a0,.L_80000fd2  # 80000fa4: e51d
    .option norvc
    auipc a1,0x0  # 80000fa6: 00000597
    addi a1,a1,618  # 80000faa: 26a58593
    .option rvc
    addi a0,sp,8  # 80000fae: 0028
    .option norvc
    jal .L_8000030a  # 80000fb0: b5aff0ef
    .option rvc
    mv s0,a0  # 80000fb4: 842a
    bnez a0,.L_80000fd2  # 80000fb6: ed11
    .option norvc
    auipc a1,0x0  # 80000fb8: 00000597
    addi a1,a1,640  # 80000fbc: 28058593
    .option rvc
    addi a0,sp,8  # 80000fc0: 0028
    .option norvc
    jal .L_8000030a  # 80000fc2: b48ff0ef
    .option rvc
    mv s0,a0  # 80000fc6: 842a
    addi a0,sp,8  # 80000fc8: 0028
    bnez s0,.L_80000ff0  # 80000fca: e01d
    .option norvc
    jal .L_8000005a  # 80000fcc: 88eff0ef
    .option rvc
    j .L_80000fda  # 80000fd0: a029
.L_80000fd2:
    addi a0,sp,8  # 80000fd2: 0028
    mv a1,s0  # 80000fd4: 85a2
    .option norvc
    jal .L_80000072  # 80000fd6: 89cff0ef
.L_80000fda:
    .option rvc
    ld ra,88(sp)  # 80000fda: 60e6
    mv a0,s0  # 80000fdc: 8522
    ld s0,80(sp)  # 80000fde: 6446
    addi sp,sp,96  # 80000fe0: 6125
    ret  # 80000fe2: 8082
.L_80000fe4:
    mv s0,a0  # 80000fe4: 842a
    mv a1,s0  # 80000fe6: 85a2
    addi a0,sp,8  # 80000fe8: 0028
    .option norvc
    jal .L_80000072  # 80000fea: 888ff0ef
    .option rvc
    j .L_80000fda  # 80000fee: b7f5
.L_80000ff0:
    mv a1,s0  # 80000ff0: 85a2
    .option norvc
    jal .L_80000072  # 80000ff2: 880ff0ef
    .option rvc
    j .L_80000fda  # 80000ff6: b7d5
.globl _etext
.type _etext, @notype
_etext:
.globl etext
.type etext, @notype
etext:

.section .rodata, "a", @progbits
.align 3
    .byte 0x86, 0xf8, 0xff, 0xff, 0x80, 0xf8, 0xff, 0xff  # 80000ff8
    .byte 0x7a, 0xf8, 0xff, 0xff, 0x74, 0xf8, 0xff, 0xff  # 80001000
    .byte 0x6e, 0xf8, 0xff, 0xff, 0x68, 0xf8, 0xff, 0xff  # 80001008
    .byte 0x62, 0xf8, 0xff, 0xff, 0x5c, 0xf8, 0xff, 0xff  # 80001010
    .byte 0x56, 0xf8, 0xff, 0xff, 0x50, 0xf8, 0xff, 0xff  # 80001018
    .byte 0x4a, 0xf8, 0xff, 0xff, 0x44, 0xf8, 0xff, 0xff  # 80001020
    .byte 0x3e, 0xf8, 0xff, 0xff, 0x38, 0xf8, 0xff, 0xff  # 80001028
    .byte 0x32, 0xf8, 0xff, 0xff, 0x2c, 0xf8, 0xff, 0xff  # 80001030
    .byte 0x26, 0xf8, 0xff, 0xff, 0x20, 0xf8, 0xff, 0xff  # 80001038
    .byte 0x1a, 0xf8, 0xff, 0xff, 0x14, 0xf8, 0xff, 0xff  # 80001040
    .byte 0x0e, 0xf8, 0xff, 0xff, 0x08, 0xf8, 0xff, 0xff  # 80001048
    .byte 0x02, 0xf8, 0xff, 0xff, 0xfc, 0xf7, 0xff, 0xff  # 80001050
    .byte 0xf6, 0xf7, 0xff, 0xff, 0xf0, 0xf7, 0xff, 0xff  # 80001058
    .byte 0xea, 0xf7, 0xff, 0xff, 0xe4, 0xf7, 0xff, 0xff  # 80001060
    .byte 0xde, 0xf7, 0xff, 0xff, 0xd8, 0xf7, 0xff, 0xff  # 80001068
    .byte 0xd2, 0xf7, 0xff, 0xff, 0x8c, 0xf8, 0xff, 0xff  # 80001070
    .byte 0xf2, 0xf8, 0xff, 0xff, 0xec, 0xf8, 0xff, 0xff  # 80001078
    .byte 0xe6, 0xf8, 0xff, 0xff, 0xe0, 0xf8, 0xff, 0xff  # 80001080
    .byte 0xda, 0xf8, 0xff, 0xff, 0xd4, 0xf8, 0xff, 0xff  # 80001088
    .byte 0xce, 0xf8, 0xff, 0xff, 0xc8, 0xf8, 0xff, 0xff  # 80001090
    .byte 0xc2, 0xf8, 0xff, 0xff, 0xbc, 0xf8, 0xff, 0xff  # 80001098
    .byte 0xb6, 0xf8, 0xff, 0xff, 0xb0, 0xf8, 0xff, 0xff  # 800010a0
    .byte 0xaa, 0xf8, 0xff, 0xff, 0xa4, 0xf8, 0xff, 0xff  # 800010a8
    .byte 0x9e, 0xf8, 0xff, 0xff, 0x98, 0xf8, 0xff, 0xff  # 800010b0
    .byte 0x92, 0xf8, 0xff, 0xff, 0x8c, 0xf8, 0xff, 0xff  # 800010b8
    .byte 0x86, 0xf8, 0xff, 0xff, 0x80, 0xf8, 0xff, 0xff  # 800010c0
    .byte 0x7a, 0xf8, 0xff, 0xff, 0x74, 0xf8, 0xff, 0xff  # 800010c8
    .byte 0x6e, 0xf8, 0xff, 0xff, 0x68, 0xf8, 0xff, 0xff  # 800010d0
    .byte 0x62, 0xf8, 0xff, 0xff, 0x5c, 0xf8, 0xff, 0xff  # 800010d8
    .byte 0x56, 0xf8, 0xff, 0xff, 0x50, 0xf8, 0xff, 0xff  # 800010e0
    .byte 0x4a, 0xf8, 0xff, 0xff, 0x44, 0xf8, 0xff, 0xff  # 800010e8
    .byte 0x3e, 0xf8, 0xff, 0xff, 0x38, 0xf8, 0xff, 0xff  # 800010f0
    .byte 0xa6, 0xf8, 0xff, 0xff, 0xac, 0xf8, 0xff, 0xff  # 800010f8
    .byte 0xb2, 0xf8, 0xff, 0xff, 0xb8, 0xf8, 0xff, 0xff  # 80001100
    .byte 0xbe, 0xf8, 0xff, 0xff, 0xc4, 0xf8, 0xff, 0xff  # 80001108
    .byte 0xca, 0xf8, 0xff, 0xff, 0xd0, 0xf8, 0xff, 0xff  # 80001110
    .byte 0xd6, 0xf8, 0xff, 0xff, 0xdc, 0xf8, 0xff, 0xff  # 80001118
    .byte 0xe2, 0xf8, 0xff, 0xff, 0xe8, 0xf8, 0xff, 0xff  # 80001120
    .byte 0xee, 0xf8, 0xff, 0xff, 0xf4, 0xf8, 0xff, 0xff  # 80001128
    .byte 0xa0, 0xf8, 0xff, 0xff, 0x9a, 0xf8, 0xff, 0xff  # 80001130
    .byte 0xe8, 0xf8, 0xff, 0xff, 0xee, 0xf8, 0xff, 0xff  # 80001138
    .byte 0xf4, 0xf8, 0xff, 0xff, 0xfa, 0xf8, 0xff, 0xff  # 80001140
    .byte 0x00, 0xf9, 0xff, 0xff, 0x06, 0xf9, 0xff, 0xff  # 80001148
    .byte 0x0c, 0xf9, 0xff, 0xff, 0x12, 0xf9, 0xff, 0xff  # 80001150
    .byte 0x18, 0xf9, 0xff, 0xff, 0x1e, 0xf9, 0xff, 0xff  # 80001158
    .byte 0x24, 0xf9, 0xff, 0xff, 0x2a, 0xf9, 0xff, 0xff  # 80001160
    .byte 0x30, 0xf9, 0xff, 0xff, 0x36, 0xf9, 0xff, 0xff  # 80001168
    .byte 0xe2, 0xf8, 0xff, 0xff, 0xdc, 0xf8, 0xff, 0xff  # 80001170
    .byte 0x69, 0x6e, 0x69, 0x74, 0x5f, 0x62, 0x61, 0x73  # 80001178
    .byte 0x69, 0x63, 0x5f, 0x65, 0x6e, 0x76, 0x00, 0x00  # 80001180
    .byte 0x72, 0x65, 0x70, 0x6c, 0x61, 0x79, 0x5f, 0x70  # 80001188
    .byte 0x72, 0x6f, 0x62, 0x65, 0x00, 0x00, 0x00, 0x00  # 80001190
    .byte 0x63, 0x68, 0x65, 0x63, 0x6b, 0x5f, 0x72, 0x65  # 80001198
    .byte 0x70, 0x6c, 0x61, 0x79, 0x5f, 0x70, 0x72, 0x6f  # 800011a0
    .byte 0x62, 0x65, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800011a8
    .byte 0x66, 0x69, 0x6e, 0x69, 0x73, 0x68, 0x5f, 0x63  # 800011b0
    .byte 0x68, 0x65, 0x63, 0x6b, 0x00, 0x00, 0x00, 0x00  # 800011b8
.globl snippet_init_basic_env
.type snippet_init_basic_env, @object
snippet_init_basic_env:
.size snippet_init_basic_env, 40
    .byte 0x78, 0x11, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 800011c0
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800011c8
    .byte 0x0e, 0x0c, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 800011d0
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800011d8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800011e0
.globl snippet_replay_probe
.type snippet_replay_probe, @object
snippet_replay_probe:
.size snippet_replay_probe, 40
    .byte 0x88, 0x11, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 800011e8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800011f0
    .byte 0x34, 0x0c, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 800011f8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001200
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001208
.globl snippet_check_replay_probe
.type snippet_check_replay_probe, @object
snippet_check_replay_probe:
.size snippet_check_replay_probe, 40
    .byte 0x98, 0x11, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 80001210
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001218
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001220
    .byte 0xee, 0x0d, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 80001228
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001230
.globl snippet_finish_check
.type snippet_finish_check, @object
snippet_finish_check:
.size snippet_finish_check, 40
    .byte 0xb0, 0x11, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 80001238
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001240
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001248
    .byte 0x3e, 0x0e, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00  # 80001250
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001258

.section .eh_frame, "a", @progbits
.align 3
    .byte 0x10, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001260
    .byte 0x03, 0x7a, 0x52, 0x00, 0x01, 0x7c, 0x01, 0x01  # 80001268
    .byte 0x1b, 0x0c, 0x02, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001270
    .byte 0x18, 0x00, 0x00, 0x00, 0xba, 0xed, 0xff, 0xff  # 80001278
    .byte 0x24, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001280
    .byte 0x10, 0x00, 0x00, 0x00, 0x2c, 0x00, 0x00, 0x00  # 80001288
    .byte 0xca, 0xed, 0xff, 0xff, 0x18, 0x00, 0x00, 0x00  # 80001290
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001298
    .byte 0x40, 0x00, 0x00, 0x00, 0xce, 0xed, 0xff, 0xff  # 800012a0
    .byte 0x12, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800012a8
    .byte 0x14, 0x00, 0x00, 0x00, 0x54, 0x00, 0x00, 0x00  # 800012b0
    .byte 0xcc, 0xed, 0xff, 0xff, 0x0a, 0x00, 0x00, 0x00  # 800012b8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800012c0
    .byte 0x10, 0x00, 0x00, 0x00, 0x6c, 0x00, 0x00, 0x00  # 800012c8
    .byte 0xbe, 0xed, 0xff, 0xff, 0x20, 0x00, 0x00, 0x00  # 800012d0
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800012d8
    .byte 0x80, 0x00, 0x00, 0x00, 0xca, 0xed, 0xff, 0xff  # 800012e0
    .byte 0x1c, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800012e8
    .byte 0x10, 0x00, 0x00, 0x00, 0x94, 0x00, 0x00, 0x00  # 800012f0
    .byte 0xd2, 0xed, 0xff, 0xff, 0x2a, 0x00, 0x00, 0x00  # 800012f8
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001300
    .byte 0xa8, 0x00, 0x00, 0x00, 0xe8, 0xed, 0xff, 0xff  # 80001308
    .byte 0x3e, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001310
    .byte 0x14, 0x00, 0x00, 0x00, 0xbc, 0x00, 0x00, 0x00  # 80001318
    .byte 0x12, 0xee, 0xff, 0xff, 0x0e, 0x00, 0x00, 0x00  # 80001320
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001328
    .byte 0x20, 0x00, 0x00, 0x00, 0xd4, 0x00, 0x00, 0x00  # 80001330
    .byte 0x08, 0xee, 0xff, 0xff, 0x50, 0x00, 0x00, 0x00  # 80001338
    .byte 0x00, 0x42, 0x0e, 0x10, 0x46, 0x81, 0x02, 0x88  # 80001340
    .byte 0x04, 0x02, 0x42, 0xc1, 0x42, 0xc8, 0x42, 0x0e  # 80001348
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001350
    .byte 0xf8, 0x00, 0x00, 0x00, 0x34, 0xee, 0xff, 0xff  # 80001358
    .byte 0x1a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001360
    .byte 0x24, 0x00, 0x00, 0x00, 0x0c, 0x01, 0x00, 0x00  # 80001368
    .byte 0x3a, 0xee, 0xff, 0xff, 0x52, 0x00, 0x00, 0x00  # 80001370
    .byte 0x00, 0x4e, 0x0e, 0x20, 0x46, 0x81, 0x02, 0x88  # 80001378
    .byte 0x04, 0x89, 0x06, 0x02, 0x36, 0xc8, 0x42, 0xc1  # 80001380
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x00, 0x00, 0x00  # 80001388
    .byte 0x24, 0x00, 0x00, 0x00, 0x34, 0x01, 0x00, 0x00  # 80001390
    .byte 0x64, 0xee, 0xff, 0xff, 0x4e, 0x00, 0x00, 0x00  # 80001398
    .byte 0x00, 0x4e, 0x0e, 0x20, 0x46, 0x81, 0x02, 0x88  # 800013a0
    .byte 0x04, 0x89, 0x06, 0x02, 0x32, 0xc8, 0x42, 0xc1  # 800013a8
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x00, 0x00, 0x00  # 800013b0
    .byte 0x10, 0x00, 0x00, 0x00, 0x5c, 0x01, 0x00, 0x00  # 800013b8
    .byte 0x8a, 0xee, 0xff, 0xff, 0x2a, 0x00, 0x00, 0x00  # 800013c0
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800013c8
    .byte 0x70, 0x01, 0x00, 0x00, 0xa0, 0xee, 0xff, 0xff  # 800013d0
    .byte 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800013d8
    .byte 0x10, 0x00, 0x00, 0x00, 0x84, 0x01, 0x00, 0x00  # 800013e0
    .byte 0x96, 0xee, 0xff, 0xff, 0x02, 0x00, 0x00, 0x00  # 800013e8
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800013f0
    .byte 0x98, 0x01, 0x00, 0x00, 0x84, 0xee, 0xff, 0xff  # 800013f8
    .byte 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001400
    .byte 0x60, 0x00, 0x00, 0x00, 0xac, 0x01, 0x00, 0x00  # 80001408
    .byte 0x72, 0xee, 0xff, 0xff, 0x88, 0x00, 0x00, 0x00  # 80001410
    .byte 0x00, 0x42, 0x0e, 0x30, 0x44, 0x81, 0x02, 0x88  # 80001418
    .byte 0x04, 0x44, 0x89, 0x06, 0x4a, 0x92, 0x08, 0x93  # 80001420
    .byte 0x0a, 0x72, 0xc9, 0x42, 0xd2, 0x42, 0xd3, 0x44  # 80001428
    .byte 0xc1, 0x44, 0xc8, 0x42, 0x0e, 0x00, 0x42, 0x0e  # 80001430
    .byte 0x30, 0x81, 0x02, 0x88, 0x04, 0x89, 0x06, 0x92  # 80001438
    .byte 0x08, 0x93, 0x0a, 0x4a, 0x0a, 0xc1, 0x44, 0xc8  # 80001440
    .byte 0x42, 0xc9, 0x42, 0xd2, 0x42, 0xd3, 0x42, 0x0e  # 80001448
    .byte 0x00, 0x42, 0x0b, 0x42, 0xc1, 0x44, 0xc8, 0x42  # 80001450
    .byte 0xc9, 0x42, 0xd2, 0x42, 0xd3, 0x42, 0x0e, 0x00  # 80001458
    .byte 0x42, 0x0e, 0x30, 0x81, 0x02, 0x88, 0x04, 0x89  # 80001460
    .byte 0x06, 0x42, 0xc9, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001468
    .byte 0x10, 0x02, 0x00, 0x00, 0x96, 0xee, 0xff, 0xff  # 80001470
    .byte 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001478
    .byte 0x10, 0x00, 0x00, 0x00, 0x24, 0x02, 0x00, 0x00  # 80001480
    .byte 0x86, 0xee, 0xff, 0xff, 0x04, 0x00, 0x00, 0x00  # 80001488
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001490
    .byte 0x38, 0x02, 0x00, 0x00, 0x76, 0xee, 0xff, 0xff  # 80001498
    .byte 0x12, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800014a0
    .byte 0x18, 0x00, 0x00, 0x00, 0x4c, 0x02, 0x00, 0x00  # 800014a8
    .byte 0x74, 0xee, 0xff, 0xff, 0x1a, 0x00, 0x00, 0x00  # 800014b0
    .byte 0x00, 0x42, 0x0e, 0x20, 0x4a, 0x81, 0x02, 0x4a  # 800014b8
    .byte 0xc1, 0x42, 0x0e, 0x00, 0x10, 0x00, 0x00, 0x00  # 800014c0
    .byte 0x68, 0x02, 0x00, 0x00, 0x72, 0xee, 0xff, 0xff  # 800014c8
    .byte 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800014d0
    .byte 0x10, 0x00, 0x00, 0x00, 0x7c, 0x02, 0x00, 0x00  # 800014d8
    .byte 0x66, 0xee, 0xff, 0xff, 0x04, 0x00, 0x00, 0x00  # 800014e0
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800014e8
    .byte 0x90, 0x02, 0x00, 0x00, 0x56, 0xee, 0xff, 0xff  # 800014f0
    .byte 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800014f8
    .byte 0x10, 0x00, 0x00, 0x00, 0xa4, 0x02, 0x00, 0x00  # 80001500
    .byte 0x46, 0xee, 0xff, 0xff, 0x04, 0x00, 0x00, 0x00  # 80001508
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001510
    .byte 0xb8, 0x02, 0x00, 0x00, 0x36, 0xee, 0xff, 0xff  # 80001518
    .byte 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001520
    .byte 0x38, 0x00, 0x00, 0x00, 0xcc, 0x02, 0x00, 0x00  # 80001528
    .byte 0x2a, 0xee, 0xff, 0xff, 0xce, 0x00, 0x00, 0x00  # 80001530
    .byte 0x00, 0x42, 0x0e, 0x80, 0x03, 0x44, 0x89, 0x06  # 80001538
    .byte 0x81, 0x02, 0x52, 0x88, 0x04, 0x02, 0x74, 0xc8  # 80001540
    .byte 0x46, 0xc1, 0x44, 0xc9, 0x42, 0x0e, 0x00, 0x42  # 80001548
    .byte 0x0e, 0x80, 0x03, 0x81, 0x02, 0x88, 0x04, 0x89  # 80001550
    .byte 0x06, 0x6a, 0xc8, 0x42, 0xc1, 0x44, 0xc9, 0x42  # 80001558
    .byte 0x0e, 0x00, 0x00, 0x00, 0x20, 0x00, 0x00, 0x00  # 80001560
    .byte 0x08, 0x03, 0x00, 0x00, 0xbc, 0xee, 0xff, 0xff  # 80001568
    .byte 0x2e, 0x00, 0x00, 0x00, 0x00, 0x42, 0x0e, 0x10  # 80001570
    .byte 0x42, 0x88, 0x04, 0x4c, 0x81, 0x02, 0x56, 0xc1  # 80001578
    .byte 0x42, 0xc8, 0x44, 0x0e, 0x00, 0x00, 0x00, 0x00  # 80001580
    .byte 0x10, 0x00, 0x00, 0x00, 0x2c, 0x03, 0x00, 0x00  # 80001588
    .byte 0xc6, 0xee, 0xff, 0xff, 0x08, 0x00, 0x00, 0x00  # 80001590
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001598
    .byte 0x40, 0x03, 0x00, 0x00, 0xba, 0xee, 0xff, 0xff  # 800015a0
    .byte 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800015a8
    .byte 0x14, 0x00, 0x00, 0x00, 0x54, 0x03, 0x00, 0x00  # 800015b0
    .byte 0xb0, 0xee, 0xff, 0xff, 0x0e, 0x00, 0x00, 0x00  # 800015b8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800015c0
    .byte 0x40, 0x00, 0x00, 0x00, 0x6c, 0x03, 0x00, 0x00  # 800015c8
    .byte 0xa6, 0xee, 0xff, 0xff, 0x76, 0x00, 0x00, 0x00  # 800015d0
    .byte 0x00, 0x44, 0x0e, 0x40, 0x42, 0x88, 0x04, 0x44  # 800015d8
    .byte 0x81, 0x02, 0x44, 0x89, 0x06, 0x54, 0x92, 0x08  # 800015e0
    .byte 0x93, 0x0a, 0x94, 0x0c, 0x95, 0x0e, 0x7e, 0xc9  # 800015e8
    .byte 0x42, 0xd2, 0x42, 0xd3, 0x42, 0xd4, 0x42, 0xd5  # 800015f0
    .byte 0x42, 0xc1, 0x42, 0xc8, 0x42, 0x0e, 0x00, 0x44  # 800015f8
    .byte 0x0e, 0x40, 0x81, 0x02, 0x88, 0x04, 0x89, 0x06  # 80001600
    .byte 0x42, 0xc9, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001608
    .byte 0xb0, 0x03, 0x00, 0x00, 0xd8, 0xee, 0xff, 0xff  # 80001610
    .byte 0x1e, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001618
    .byte 0x2c, 0x00, 0x00, 0x00, 0xc4, 0x03, 0x00, 0x00  # 80001620
    .byte 0xe2, 0xee, 0xff, 0xff, 0x60, 0x00, 0x00, 0x00  # 80001628
    .byte 0x00, 0x44, 0x0e, 0x20, 0x52, 0x88, 0x04, 0x89  # 80001630
    .byte 0x06, 0x81, 0x02, 0x54, 0x0a, 0xc1, 0x44, 0xc8  # 80001638
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x42, 0x0b, 0x60  # 80001640
    .byte 0xc1, 0x44, 0xc8, 0x42, 0xc9, 0x42, 0x0e, 0x00  # 80001648
    .byte 0x3c, 0x00, 0x00, 0x00, 0xf4, 0x03, 0x00, 0x00  # 80001650
    .byte 0x12, 0xef, 0xff, 0xff, 0x4e, 0x00, 0x00, 0x00  # 80001658
    .byte 0x00, 0x44, 0x0e, 0x20, 0x42, 0x89, 0x06, 0x4c  # 80001660
    .byte 0x81, 0x02, 0x44, 0x92, 0x08, 0x48, 0x88, 0x04  # 80001668
    .byte 0x5a, 0xc8, 0x42, 0xd2, 0x42, 0xc1, 0x42, 0xc9  # 80001670
    .byte 0x42, 0x0e, 0x00, 0x44, 0x0e, 0x20, 0x81, 0x02  # 80001678
    .byte 0x89, 0x06, 0x92, 0x08, 0x42, 0xc1, 0x42, 0xd2  # 80001680
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x00, 0x00, 0x00  # 80001688
    .byte 0x10, 0x00, 0x00, 0x00, 0x34, 0x04, 0x00, 0x00  # 80001690
    .byte 0x20, 0xef, 0xff, 0xff, 0x06, 0x00, 0x00, 0x00  # 80001698
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800016a0
    .byte 0x48, 0x04, 0x00, 0x00, 0x12, 0xef, 0xff, 0xff  # 800016a8
    .byte 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800016b0
    .byte 0x10, 0x00, 0x00, 0x00, 0x5c, 0x04, 0x00, 0x00  # 800016b8
    .byte 0x04, 0xef, 0xff, 0xff, 0x06, 0x00, 0x00, 0x00  # 800016c0
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800016c8
    .byte 0x70, 0x04, 0x00, 0x00, 0xf6, 0xee, 0xff, 0xff  # 800016d0
    .byte 0x0e, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800016d8
    .byte 0x14, 0x00, 0x00, 0x00, 0x84, 0x04, 0x00, 0x00  # 800016e0
    .byte 0xf0, 0xee, 0xff, 0xff, 0x3a, 0x00, 0x00, 0x00  # 800016e8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800016f0
    .byte 0x18, 0x00, 0x00, 0x00, 0x9c, 0x04, 0x00, 0x00  # 800016f8
    .byte 0x12, 0xef, 0xff, 0xff, 0x1c, 0x00, 0x00, 0x00  # 80001700
    .byte 0x00, 0x42, 0x0e, 0x10, 0x42, 0x81, 0x02, 0x52  # 80001708
    .byte 0xc1, 0x44, 0x0e, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001710
    .byte 0xb8, 0x04, 0x00, 0x00, 0x12, 0xef, 0xff, 0xff  # 80001718
    .byte 0x30, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001720
    .byte 0x14, 0x00, 0x00, 0x00, 0xcc, 0x04, 0x00, 0x00  # 80001728
    .byte 0x2e, 0xef, 0xff, 0xff, 0x18, 0x00, 0x00, 0x00  # 80001730
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001738
    .byte 0x10, 0x00, 0x00, 0x00, 0xe4, 0x04, 0x00, 0x00  # 80001740
    .byte 0x2e, 0xef, 0xff, 0xff, 0x0a, 0x00, 0x00, 0x00  # 80001748
    .byte 0x00, 0x00, 0x00, 0x00, 0x28, 0x00, 0x00, 0x00  # 80001750
    .byte 0xf8, 0x04, 0x00, 0x00, 0x24, 0xef, 0xff, 0xff  # 80001758
    .byte 0x2a, 0x00, 0x00, 0x00, 0x00, 0x46, 0x0e, 0x20  # 80001760
    .byte 0x42, 0x88, 0x04, 0x4c, 0x89, 0x06, 0x81, 0x02  # 80001768
    .byte 0x48, 0xc1, 0x44, 0xc8, 0x42, 0xc9, 0x42, 0x0e  # 80001770
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001778
    .byte 0x10, 0x00, 0x00, 0x00, 0x24, 0x05, 0x00, 0x00  # 80001780
    .byte 0x22, 0xef, 0xff, 0xff, 0x08, 0x00, 0x00, 0x00  # 80001788
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001790
    .byte 0x38, 0x05, 0x00, 0x00, 0x16, 0xef, 0xff, 0xff  # 80001798
    .byte 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800017a0
    .byte 0x10, 0x00, 0x00, 0x00, 0x4c, 0x05, 0x00, 0x00  # 800017a8
    .byte 0x08, 0xef, 0xff, 0xff, 0x0a, 0x00, 0x00, 0x00  # 800017b0
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800017b8
    .byte 0x60, 0x05, 0x00, 0x00, 0xfe, 0xee, 0xff, 0xff  # 800017c0
    .byte 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800017c8
    .byte 0x10, 0x00, 0x00, 0x00, 0x74, 0x05, 0x00, 0x00  # 800017d0
    .byte 0xf2, 0xee, 0xff, 0xff, 0x08, 0x00, 0x00, 0x00  # 800017d8
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800017e0
    .byte 0x88, 0x05, 0x00, 0x00, 0xe6, 0xee, 0xff, 0xff  # 800017e8
    .byte 0x5c, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800017f0
    .byte 0x10, 0x00, 0x00, 0x00, 0x9c, 0x05, 0x00, 0x00  # 800017f8
    .byte 0x2e, 0xef, 0xff, 0xff, 0x22, 0x00, 0x00, 0x00  # 80001800
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001808
    .byte 0xb0, 0x05, 0x00, 0x00, 0x3c, 0xef, 0xff, 0xff  # 80001810
    .byte 0x38, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001818
    .byte 0x14, 0x00, 0x00, 0x00, 0xc4, 0x05, 0x00, 0x00  # 80001820
    .byte 0x60, 0xef, 0xff, 0xff, 0x1c, 0x00, 0x00, 0x00  # 80001828
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001830
    .byte 0x14, 0x00, 0x00, 0x00, 0xdc, 0x05, 0x00, 0x00  # 80001838
    .byte 0x64, 0xef, 0xff, 0xff, 0x02, 0x00, 0x00, 0x00  # 80001840
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001848
    .byte 0x14, 0x00, 0x00, 0x00, 0xf4, 0x05, 0x00, 0x00  # 80001850
    .byte 0x4e, 0xef, 0xff, 0xff, 0x02, 0x00, 0x00, 0x00  # 80001858
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001860
    .byte 0x10, 0x00, 0x00, 0x00, 0x0c, 0x06, 0x00, 0x00  # 80001868
    .byte 0x38, 0xef, 0xff, 0xff, 0xe6, 0x00, 0x00, 0x00  # 80001870
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001878
    .byte 0x20, 0x06, 0x00, 0x00, 0x0a, 0xf0, 0xff, 0xff  # 80001880
    .byte 0xe2, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001888
    .byte 0x10, 0x00, 0x00, 0x00, 0x34, 0x06, 0x00, 0x00  # 80001890
    .byte 0xd8, 0xf0, 0xff, 0xff, 0x82, 0x00, 0x00, 0x00  # 80001898
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 800018a0
    .byte 0x48, 0x06, 0x00, 0x00, 0x46, 0xf1, 0xff, 0xff  # 800018a8
    .byte 0x82, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800018b0
    .byte 0x24, 0x00, 0x00, 0x00, 0x5c, 0x06, 0x00, 0x00  # 800018b8
    .byte 0xb4, 0xf1, 0xff, 0xff, 0x4c, 0x00, 0x00, 0x00  # 800018c0
    .byte 0x00, 0x42, 0x0e, 0x20, 0x46, 0x88, 0x04, 0x89  # 800018c8
    .byte 0x06, 0x81, 0x02, 0x02, 0x3c, 0xc1, 0x42, 0xc8  # 800018d0
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x00, 0x00, 0x00  # 800018d8
    .byte 0x2c, 0x00, 0x00, 0x00, 0x84, 0x06, 0x00, 0x00  # 800018e0
    .byte 0xd8, 0xf1, 0xff, 0xff, 0x78, 0x00, 0x00, 0x00  # 800018e8
    .byte 0x00, 0x52, 0x0e, 0x20, 0x4a, 0x88, 0x04, 0x89  # 800018f0
    .byte 0x06, 0x81, 0x02, 0x02, 0x48, 0xc1, 0x42, 0xc8  # 800018f8
    .byte 0x42, 0xc9, 0x42, 0x0e, 0x00, 0x44, 0x0e, 0x20  # 80001900
    .byte 0x81, 0x02, 0x88, 0x04, 0x89, 0x06, 0x00, 0x00  # 80001908
    .byte 0x30, 0x00, 0x00, 0x00, 0xb4, 0x06, 0x00, 0x00  # 80001910
    .byte 0x20, 0xf2, 0xff, 0xff, 0x96, 0x00, 0x00, 0x00  # 80001918
    .byte 0x00, 0x4c, 0x0e, 0x30, 0x46, 0x88, 0x04, 0x93  # 80001920
    .byte 0x0a, 0x54, 0x89, 0x06, 0x92, 0x08, 0x94, 0x0c  # 80001928
    .byte 0x81, 0x02, 0x6e, 0x0a, 0xc1, 0x42, 0xc8, 0x42  # 80001930
    .byte 0xc9, 0x42, 0xd2, 0x42, 0xd3, 0x42, 0xd4, 0x42  # 80001938
    .byte 0x0e, 0x00, 0x42, 0x0b, 0x18, 0x00, 0x00, 0x00  # 80001940
    .byte 0xe8, 0x06, 0x00, 0x00, 0x82, 0xf2, 0xff, 0xff  # 80001948
    .byte 0x20, 0x00, 0x00, 0x00, 0x00, 0x4a, 0x0e, 0x10  # 80001950
    .byte 0x48, 0x81, 0x02, 0x4a, 0xc1, 0x42, 0x0e, 0x00  # 80001958
    .byte 0x14, 0x00, 0x00, 0x00, 0x04, 0x07, 0x00, 0x00  # 80001960
    .byte 0x86, 0xf2, 0xff, 0xff, 0x02, 0x00, 0x00, 0x00  # 80001968
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001970
    .byte 0x10, 0x00, 0x00, 0x00, 0x1c, 0x07, 0x00, 0x00  # 80001978
    .byte 0x70, 0xf2, 0xff, 0xff, 0x0a, 0x00, 0x00, 0x00  # 80001980
    .byte 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00  # 80001988
    .byte 0x30, 0x07, 0x00, 0x00, 0x66, 0xf2, 0xff, 0xff  # 80001990
    .byte 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001998
    .byte 0x14, 0x00, 0x00, 0x00, 0x44, 0x07, 0x00, 0x00  # 800019a0
    .byte 0x5c, 0xf2, 0xff, 0xff, 0x0a, 0x00, 0x00, 0x00  # 800019a8
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800019b0
    .byte 0x14, 0x00, 0x00, 0x00, 0x5c, 0x07, 0x00, 0x00  # 800019b8
    .byte 0x4e, 0xf2, 0xff, 0xff, 0x26, 0x00, 0x00, 0x00  # 800019c0
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800019c8
    .byte 0x3c, 0x00, 0x00, 0x00, 0x74, 0x07, 0x00, 0x00  # 800019d0
    .byte 0x5c, 0xf2, 0xff, 0xff, 0xba, 0x01, 0x00, 0x00  # 800019d8
    .byte 0x00, 0x46, 0x0e, 0x30, 0x44, 0x89, 0x06, 0x4e  # 800019e0
    .byte 0x81, 0x02, 0x88, 0x04, 0x92, 0x08, 0x93, 0x0a  # 800019e8
    .byte 0x03, 0x60, 0x01, 0x0a, 0xc1, 0x46, 0xc8, 0x42  # 800019f0
    .byte 0xc9, 0x42, 0xd2, 0x42, 0xd3, 0x42, 0x0e, 0x00  # 800019f8
    .byte 0x42, 0x0b, 0x60, 0xc1, 0x42, 0xc8, 0x42, 0xc9  # 80001a00
    .byte 0x42, 0xd2, 0x42, 0xd3, 0x44, 0x0e, 0x00, 0x00  # 80001a08
    .byte 0x24, 0x00, 0x00, 0x00, 0xb4, 0x07, 0x00, 0x00  # 80001a10
    .byte 0xd6, 0xf3, 0xff, 0xff, 0x50, 0x00, 0x00, 0x00  # 80001a18
    .byte 0x00, 0x44, 0x0e, 0x10, 0x46, 0x81, 0x02, 0x5a  # 80001a20
    .byte 0x0a, 0xc1, 0x42, 0x0e, 0x00, 0x42, 0x0b, 0x5e  # 80001a28
    .byte 0xc1, 0x44, 0x0e, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001a30
    .byte 0x14, 0x00, 0x00, 0x00, 0xdc, 0x07, 0x00, 0x00  # 80001a38
    .byte 0xfe, 0xf3, 0xff, 0xff, 0x12, 0x00, 0x00, 0x00  # 80001a40
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001a48
    .byte 0x20, 0x00, 0x00, 0x00, 0xf4, 0x07, 0x00, 0x00  # 80001a50
    .byte 0x16, 0xf5, 0xff, 0xff, 0x8a, 0x00, 0x00, 0x00  # 80001a58
    .byte 0x00, 0x42, 0x0e, 0x60, 0x46, 0x81, 0x02, 0x88  # 80001a60
    .byte 0x04, 0x02, 0x66, 0x0a, 0xc1, 0x44, 0xc8, 0x42  # 80001a68
    .byte 0x0e, 0x00, 0x42, 0x0b  # 80001a70
.globl edata
.type edata, @notype
edata:
.globl _data
.type _data, @notype
_data:

.section .bss, "aw", @nobits
.align 6
.type g_csr_shadow, @object
g_csr_shadow:
.size g_csr_shadow, 32768
.globl _bss_start
.type _bss_start, @notype
_bss_start:
    .space 32768  # pad 80001a80..80009a80
.type g_sync_trap_scratch, @object
g_sync_trap_scratch:
.size g_sync_trap_scratch, 72
    .space 72  # pad 80009a80..80009ac8
.type g_timer_state, @object
g_timer_state:
.size g_timer_state, 72
    .space 72  # pad 80009ac8..80009b10
.globl xsam_heap
.type xsam_heap, @object
xsam_heap:
.size xsam_heap, 16
    .space 48  # pad 80009b10..80009b40
.type xs_scalar_misalign_replay_arena, @object
xs_scalar_misalign_replay_arena:
.size xs_scalar_misalign_replay_arena, 32768
    .space 32768  # pad 80009b40..80011b40
.type g_current_env, @object
g_current_env:
.size g_current_env, 8
    .space 8  # pad 80011b40..80011b48
.type g_s_trap_handler, @object
g_s_trap_handler:
.size g_s_trap_handler, 8
    .space 8  # pad 80011b48..80011b50
.type g_timer_delta, @object
g_timer_delta:
.size g_timer_delta, 8
    .space 8  # pad 80011b50..80011b58
.type g_stimer_enabled, @object
g_stimer_enabled:
.size g_stimer_enabled, 4
    .space 8  # pad 80011b58..80011b60
.type g_interrupt_enabled, @object
g_interrupt_enabled:
.size g_interrupt_enabled, 4
    .space 8  # pad 80011b60..80011b68
.type g_event_handler, @object
g_event_handler:
.size g_event_handler, 8
    .space 8  # pad 80011b68..80011b70
.type g_vme_enabled, @object
g_vme_enabled:
.size g_vme_enabled, 4
    .space 8  # pad 80011b70..80011b78
.type g_pgfree, @object
g_pgfree:
.size g_pgfree, 8
    .space 8  # pad 80011b78..80011b80
.type g_pgalloc, @object
g_pgalloc:
.size g_pgalloc, 8
    .space 8  # pad 80011b80..80011b88
.type g_program_env, @object
g_program_env:
.size g_program_env, 8
    .space 8  # pad 80011b88..80011b90
.type g_last_finish_code, @object
g_last_finish_code:
.size g_last_finish_code, 8
    .space 8
# .bss size = 0x10118


.section .comment, "MS", @progbits, 1
    .asciz "GCC: (g04696df0963) 14.2.0"
# Symbols outside section contents (absolute or linker-defined in original ELF)
.globl _bss_end
.set _bss_end, 0x80011b98
.globl _end
.set _end, 0x80052000
.globl _heap_start
.set _heap_start, 0x80052000
.globl _pmem_end
.set _pmem_end, 0xc0000000
.globl _pmem_start
.set _pmem_start, 0x80000000
.globl _stack_pointer
.set _stack_pointer, 0x80052000
.globl _stack_top
.set _stack_top, 0x80012000
.globl _tbss_end
.set _tbss_end, 0x80052000
.globl _tdata_begin
.set _tdata_begin, 0x80052000
.globl _tdata_end
.set _tdata_end, 0x80052000
.globl end
.set end, 0x80052000
.globl pmem_base
.set pmem_base, 0x80000000
