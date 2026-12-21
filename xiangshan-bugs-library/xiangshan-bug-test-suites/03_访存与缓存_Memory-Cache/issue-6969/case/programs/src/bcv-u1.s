# Lossless disassembly-derived RISC-V source; rebuilds the original raw image byte-for-byte.
# Base address: 0x80000000. Instruction comments are informational only.
  .section .text.init
  .globl _start
  .option norelax
_start:
  .4byte 0x00000297  # 80000000: auipc t0,0x0
  .4byte 0x20828293  # 80000004: addi t0,t0,520
  .4byte 0x30529073  # 80000008: csrw mtvec,t0
  .2byte 0x52fd  # 8000000c: li t0,-1
  .4byte 0x3b029073  # 8000000e: csrw pmpaddr0,t0
  .2byte 0x42fd  # 80000012: li t0,31
  .4byte 0x3a029073  # 80000014: csrw pmpcfg0,t0
  .4byte 0x74446073  # 80000018: csrsi mnstatus,8
  .4byte 0x4010029b  # 8000001c: addiw t0,zero,1025
  .2byte 0x02d6  # 80000020: slli t0,t0,0x15
  .4byte 0x00020337  # 80000022: lui t1,0x20
  .4byte 0x0813031b  # 80000026: addiw t1,t1,129
  .2byte 0x033a  # 8000002a: slli t1,t1,0xe
  .4byte 0x0002b023  # 8000002c: sd zero,0(t0)
  .2byte 0x02a1  # 80000030: addi t0,t0,8
  .4byte 0xfe62ede3  # 80000032: bltu t0,t1,0x8000002c
  .4byte 0x4010029b  # 80000036: addiw t0,zero,1025
  .2byte 0x02d6  # 8000003a: slli t0,t0,0x15
  .4byte 0x20080337  # 8000003c: lui t1,0x20080
  .4byte 0x4013031b  # 80000040: addiw t1,t1,1025
  .4byte 0x0062b423  # 80000044: sd t1,8(t0)
  .4byte 0x000802b7  # 80000048: lui t0,0x80
  .4byte 0x2012829b  # 8000004c: addiw t0,t0,513
  .2byte 0x02b2  # 80000050: slli t0,t0,0xc
  .4byte 0x20081337  # 80000052: lui t1,0x20081
  .4byte 0x8013031b  # 80000056: addiw t1,t1,-2047
  .4byte 0x0062b023  # 8000005a: sd t1,0(t0)
  .4byte 0x20081337  # 8000005e: lui t1,0x20081
  .4byte 0xc013031b  # 80000062: addiw t1,t1,-1023
  .4byte 0x0062b423  # 80000066: sd t1,8(t0)
  .4byte 0x000402b7  # 8000006a: lui t0,0x40
  .4byte 0x1012829b  # 8000006e: addiw t0,t0,257
  .2byte 0x02b6  # 80000072: slli t0,t0,0xd
  .4byte 0x20040337  # 80000074: lui t1,0x20040
  .4byte 0x0c73031b  # 80000078: addiw t1,t1,199
  .4byte 0x0062b023  # 8000007c: sd t1,0(t0)
  .4byte 0x000802b7  # 80000080: lui t0,0x80
  .4byte 0x2032829b  # 80000084: addiw t0,t0,515
  .2byte 0x02b2  # 80000088: slli t0,t0,0xc
  .4byte 0x20042337  # 8000008a: lui t1,0x20042
  .4byte 0x0c73031b  # 8000008e: addiw t1,t1,199
  .4byte 0x0062b023  # 80000092: sd t1,0(t0)
  .2byte 0x6285  # 80000096: lui t0,0x1
  .4byte 0x8012829b  # 80000098: addiw t0,t0,-2047
  .2byte 0x02d2  # 8000009c: slli t0,t0,0x14
  .2byte 0x6305  # 8000009e: lui t1,0x1
  .4byte 0x1113031b  # 800000a0: addiw t1,t1,273
  .4byte 0x0062b023  # 800000a4: sd t1,0(t0)
  .2byte 0x62c1  # 800000a8: lui t0,0x10
  .4byte 0x0212829b  # 800000aa: addiw t0,t0,33
  .2byte 0x02be  # 800000ae: slli t0,t0,0xf
  .2byte 0x6309  # 800000b0: lui t1,0x2
  .4byte 0x2223031b  # 800000b2: addiw t1,t1,546
  .4byte 0x0062b023  # 800000b6: sd t1,0(t0)
  .2byte 0x62c1  # 800000ba: lui t0,0x10
  .2byte 0x2285  # 800000bc: addiw t0,t0,1
  .2byte 0x02c2  # 800000be: slli t0,t0,0x10
  .4byte 0x02028293  # 800000c0: addi t0,t0,32
  .4byte 0x0002b023  # 800000c4: sd zero,0(t0)
  .4byte 0x0ff0000f  # 800000c8: fence
  .4byte 0x0010029b  # 800000cc: addiw t0,zero,1
  .2byte 0x1282  # 800000d0: slli t0,t0,0x20
  .2byte 0x0291  # 800000d2: addi t0,t0,4
  .4byte 0xbc229073  # 800000d4: csrw 0xbc2,t0
  .4byte 0xfff0029b  # 800000d8: addiw t0,zero,-1
  .2byte 0x12b2  # 800000dc: slli t0,t0,0x2c
  .2byte 0x0285  # 800000de: addi t0,t0,1
  .2byte 0x02ce  # 800000e0: slli t0,t0,0x13
  .4byte 0x20028293  # 800000e2: addi t0,t0,512
  .4byte 0x18029073  # 800000e6: csrw satp,t0
  .4byte 0x12000073  # 800000ea: sfence.vma
  .4byte 0x40000437  # 800000ee: lui s0,0x40000
  .4byte 0x402004b7  # 800000f2: lui s1,0x40200
  .2byte 0x6941  # 800000f6: lui s2,0x10
  .2byte 0x2905  # 800000f8: addiw s2,s2,1
  .2byte 0x0942  # 800000fa: slli s2,s2,0x10
  .4byte 0x02090913  # 800000fc: addi s2,s2,32
  .2byte 0x4981  # 80000100: li s3,0
  .4byte 0x28000a13  # 80000102: li s4,640
  .2byte 0x4a81  # 80000106: li s5,0
  .4byte 0x00020c37  # 80000108: lui s8,0x20
  .4byte 0x00093023  # 8000010c: sd zero,0(s2)
  .4byte 0x0330000f  # 80000110: fence rw,rw
  .4byte 0x0010029b  # 80000114: addiw t0,zero,1
  .2byte 0x1282  # 80000118: slli t0,t0,0x20
  .2byte 0x0299  # 8000011a: addi t0,t0,6
  .4byte 0xbc229073  # 8000011c: csrw 0xbc2,t0
  .4byte 0x12000073  # 80000120: sfence.vma
  .2byte 0x6289  # 80000124: lui t0,0x2
  .4byte 0x8002829b  # 80000126: addiw t0,t0,-2048
  .4byte 0x3002b073  # 8000012a: csrc mstatus,t0
  .4byte 0x000212b7  # 8000012e: lui t0,0x21
  .4byte 0x8002829b  # 80000132: addiw t0,t0,-2048
  .4byte 0x3002a073  # 80000136: csrs mstatus,t0
  .4byte 0x00043303  # 8000013a: ld t1,0(s0)
  .4byte 0x300c3073  # 8000013e: csrc mstatus,s8
  .2byte 0x6385  # 80000142: lui t2,0x1
  .4byte 0x1113839b  # 80000144: addiw t2,t2,273
  .4byte 0x0e731c63  # 80000148: bne t1,t2,0x80000240
  .2byte 0x4285  # 8000014c: li t0,1
  .4byte 0x00593023  # 8000014e: sd t0,0(s2)
  .4byte 0x0330000f  # 80000152: fence rw,rw
  .4byte 0x12000073  # 80000156: sfence.vma
  .4byte 0x22000073  # 8000015a: .insn 4, 0x22000073
  .4byte 0x62000073  # 8000015e: .insn 4, 0x62000073
  .4byte 0x0010029b  # 80000162: addiw t0,zero,1
  .2byte 0x1282  # 80000166: slli t0,t0,0x20
  .2byte 0x0299  # 80000168: addi t0,t0,6
  .4byte 0xbc229073  # 8000016a: csrw 0xbc2,t0
  .4byte 0x300c2073  # 8000016e: csrs mstatus,s8
  .4byte 0x0014e013  # 80000172: ori zero,s1,1
  .2byte 0x8e4e  # 80000176: mv t3,s3
  .4byte 0x000e0563  # 80000178: beqz t3,0x80000182
  .2byte 0x1e7d  # 8000017c: addi t3,t3,-1
  .4byte 0xfe0e1fe3  # 8000017e: bnez t3,0x8000017c
  .4byte 0x40400eb7  # 80000182: lui t4,0x40400
  .4byte 0x120e8073  # 80000186: sfence.vma t4
  .2byte 0x4b81  # 8000018a: li s7,0
  .4byte 0x00043303  # 8000018c: ld t1,0(s0)
  .4byte 0x300c3073  # 80000190: csrc mstatus,s8
  .4byte 0x000b9d63  # 80000194: bnez s7,0x800001ae
  .2byte 0x0a85  # 80000198: addi s5,s5,1
  .4byte 0x04800513  # 8000019a: li a0,72
  .4byte 0x030000ef  # 8000019e: jal 0x800001ce
  .2byte 0x854e  # 800001a2: mv a0,s3
  .4byte 0x036000ef  # 800001a4: jal 0x800001da
  .2byte 0x4529  # 800001a8: li a0,10
  .4byte 0x024000ef  # 800001aa: jal 0x800001ce
  .2byte 0x0985  # 800001ae: addi s3,s3,1
  .4byte 0xf549eee3  # 800001b0: bltu s3,s4,0x8000010c
  .4byte 0x04e00513  # 800001b4: li a0,78
  .4byte 0x016000ef  # 800001b8: jal 0x800001ce
  .2byte 0x8556  # 800001bc: mv a0,s5
  .4byte 0x01c000ef  # 800001be: jal 0x800001da
  .2byte 0x4529  # 800001c2: li a0,10
  .4byte 0x00a000ef  # 800001c4: jal 0x800001ce
  .4byte 0x060a9663  # 800001c8: bnez s5,0x80000234
  .2byte 0xa08d  # 800001cc: j 0x8000022e
  .4byte 0x40600f37  # 800001ce: lui t5,0x40600
  .2byte 0x2f11  # 800001d2: addiw t5,t5,4
  .4byte 0x00af0023  # 800001d4: sb a0,0(t5)
  .2byte 0x8082  # 800001d8: ret
  .2byte 0x8f86  # 800001da: mv t6,ra
  .2byte 0x8eaa  # 800001dc: mv t4,a0
  .4byte 0x03c00e13  # 800001de: li t3,60
  .4byte 0x01ced533  # 800001e2: srl a0,t4,t3
  .2byte 0x893d  # 800001e6: andi a0,a0,15
  .4byte 0x03050513  # 800001e8: addi a0,a0,48
  .4byte 0x03900f13  # 800001ec: li t5,57
  .4byte 0x00af5463  # 800001f0: bge t5,a0,0x800001f8
  .4byte 0x02750513  # 800001f4: addi a0,a0,39
  .4byte 0xfd7ff0ef  # 800001f8: jal 0x800001ce
  .2byte 0x1e71  # 800001fc: addi t3,t3,-4
  .4byte 0xfe0e52e3  # 800001fe: bgez t3,0x800001e2
  .2byte 0x80fe  # 80000202: mv ra,t6
  .2byte 0x8082  # 80000204: ret
  .2byte 0x0001  # 80000206: nop
  .4byte 0x342022f3  # 80000208: csrr t0,mcause
  .2byte 0x4315  # 8000020c: li t1,5
  .4byte 0x02629c63  # 8000020e: bne t0,t1,0x80000246
  .4byte 0x341022f3  # 80000212: csrr t0,mepc
  .4byte 0x00000317  # 80000216: auipc t1,0x0
  .4byte 0xf7630313  # 8000021a: addi t1,t1,-138
  .4byte 0x02629463  # 8000021e: bne t0,t1,0x80000246
  .2byte 0x4b85  # 80000222: li s7,1
  .2byte 0x0291  # 80000224: addi t0,t0,4
  .4byte 0x34129073  # 80000226: csrw mepc,t0
  .4byte 0x30200073  # 8000022a: mret
  .2byte 0x4501  # 8000022e: li a0,0
  .4byte 0x0005006b  # 80000230: .insn 4, 0x0005006b
  .2byte 0x4505  # 80000234: li a0,1
  .4byte 0x0005006b  # 80000236: .insn 4, 0x0005006b
  .2byte 0x4509  # 8000023a: li a0,2
  .4byte 0x0005006b  # 8000023c: .insn 4, 0x0005006b
  .2byte 0x450d  # 80000240: li a0,3
  .4byte 0x0005006b  # 80000242: .insn 4, 0x0005006b
  .2byte 0x4511  # 80000246: li a0,4
  .4byte 0x0005006b  # 80000248: .insn 4, 0x0005006b
