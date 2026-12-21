/*
 * Lossless disassembly of the test program inside testcase.zip.
 * Source     : /nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-repro/2026_issue/have_case_issue/kmhv2/issue-5943/source/testcase.zip :: seeds_894_.elf
 * ELF SHA256 : b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7
 * ISA        : rv64gcv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh
 * Notes      : Unrecognized opcodes are emitted as .word so every
 *              original instruction byte is preserved.
 *
 * Build:
 *   riscv64-unknown-elf-gcc \
 *     -march=rv64gcv_zicsr_zifencei_zfh_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh -mabi=lp64d \
 *     -nostdlib -static -no-pie -mno-relax -Wl,--no-relax \
 *     -Wl,--build-id=none -T seeds_894_.ld seeds_894_.s \
 *     -o seeds_894_rebuilt.elf
 */

    .section .text, "ax", @progbits
    .option norvc
    .globl _start
_start:
    addiw x13,x0,-1  # raw 0xfff0069b
    .option rvc
    c.slli x13,0x27  # raw 0x169e
    .option norvc
    .option rvc
    c.addi x13,1  # raw 0x0685
    .option norvc
    .option rvc
    c.slli x13,0xc  # raw 0x06b2
    .option norvc
    addi x13,x13,-1983  # raw 0x84168693
    .option rvc
    c.slli x13,0xc  # raw 0x06b2
    .option norvc
    addi x13,x13,301  # raw 0x12d68693
    csrrw x0,misa,x13  # raw 0x30169073
trap_vec_init:
    auipc x13,0x1  # raw 0x00001697
    addi x13,x13,-24  # raw 0xfe868693
    csrrw x0,mtvec,x13  # raw 0x30569073
    auipc x13,0x1  # raw 0x00001697
    addi x13,x13,-20  # raw 0xfec68693
    csrrw x0,stvec,x13  # raw 0x10569073
mepc_setup:
    auipc x13,0x0  # raw 0x00000697
    addi x13,x13,94  # raw 0x05e68693
    csrrw x0,mepc,x13  # raw 0x34169073
init_env:
    lui x26,0xa80  # raw 0x00a80d37
    addiw x26,x26,349  # raw 0x15dd0d1b
    .option rvc
    c.slli x26,0xe  # raw 0x0d3a
    .option norvc
    addi x26,x26,-664  # raw 0xd68d0d13
    csrrw x0,mstatus,x26  # raw 0x300d1073
    .option rvc
    c.li x16,-1  # raw 0x587d
    .option norvc
    csrrw x0,pmpaddr0,x16  # raw 0x3b081073
    .option rvc
    c.li x16,31  # raw 0x487d
    .option norvc
    csrrw x0,pmpcfg0,x16  # raw 0x3a081073
    .option rvc
    c.li x16,0  # raw 0x4801
    .option norvc
    csrrw x0,pmpcfg2,x16  # raw 0x3a281073
    .option rvc
    c.li x26,0  # raw 0x4d01
    .option norvc
    csrrw x0,medeleg,x26  # raw 0x302d1073
    csrrw x0,mideleg,x26  # raw 0x303d1073
    csrrw x0,mie,x26  # raw 0x304d1073
    csrrw x0,mscratch,x26  # raw 0x340d1073
    csrrw x0,mtval,x26  # raw 0x343d1073
    csrrw x0,mcause,x26  # raw 0x342d1073
    csrrw x0,sscratch,x26  # raw 0x140d1073
    csrrw x0,stval,x26  # raw 0x143d1073
    csrrw x0,scause,x26  # raw 0x142d1073
    csrrw x0,sepc,x26  # raw 0x141d1073
    mret  # raw 0x30200073
init:
    csrrwi x0,frm,0  # raw 0x00205073
    csrrwi x0,fflags,0  # raw 0x00105073
    lui x1,0xff047  # raw 0xff0470b7
    .option rvc
    c.addiw x1,15  # raw 0x20bd
    .option norvc
    .option rvc
    c.slli x1,0xd  # raw 0x00b6
    .option norvc
    addi x1,x1,-1551  # raw 0x9f108093
    .option rvc
    c.slli x1,0xe  # raw 0x00ba
    .option norvc
    addi x1,x1,-827  # raw 0xcc508093
    .option rvc
    c.slli x1,0xc  # raw 0x00b2
    .option norvc
    addi x1,x1,-1176  # raw 0xb6808093
    lui x2,0x19b7  # raw 0x019b7137
    addiw x2,x2,609  # raw 0x2611011b
    .option rvc
    c.slli x2,0xc  # raw 0x0132
    .option norvc
    addi x2,x2,-1607  # raw 0x9b910113
    .option rvc
    c.slli x2,0xe  # raw 0x013a
    .option norvc
    addi x2,x2,1739  # raw 0x6cb10113
    .option rvc
    c.slli x2,0xc  # raw 0x0132
    .option norvc
    .option rvc
    c.addi16sp x2,336  # raw 0x6171
    .option norvc
    lui x3,0x528  # raw 0x005281b7
    addiw x3,x3,-1617  # raw 0x9af1819b
    .option rvc
    c.slli x3,0xf  # raw 0x01be
    .option norvc
    addi x3,x3,759  # raw 0x2f718193
    .option rvc
    c.slli x3,0xd  # raw 0x01b6
    .option norvc
    addi x3,x3,-1097  # raw 0xbb718193
    .option rvc
    c.slli x3,0xc  # raw 0x01b2
    .option norvc
    addi x3,x3,1551  # raw 0x60f18193
    lui x4,0x698  # raw 0x00698237
    addiw x4,x4,-415  # raw 0xe612021b
    .option rvc
    c.slli x4,0xd  # raw 0x0236
    .option norvc
    addi x4,x4,-1917  # raw 0x88320213
    .option rvc
    c.slli x4,0xd  # raw 0x0236
    .option norvc
    addi x4,x4,2001  # raw 0x7d120213
    .option rvc
    c.slli x4,0xd  # raw 0x0236
    .option norvc
    addi x4,x4,-1421  # raw 0xa7320213
    lui x5,0xfcb7a  # raw 0xfcb7a2b7
    addiw x5,x5,-531  # raw 0xded2829b
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,1097  # raw 0x44928293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,-1989  # raw 0x83b28293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-1857  # raw 0x8bf28293
    lui x6,0xb96fc  # raw 0xb96fc337
    addiw x6,x6,1707  # raw 0x6ab3031b
    .option rvc
    c.slli x6,0xd  # raw 0x0336
    .option norvc
    addi x6,x6,1159  # raw 0x48730313
    .option rvc
    c.slli x6,0xc  # raw 0x0332
    .option norvc
    addi x6,x6,1070  # raw 0x42e30313
    lui x7,0xfbd6b  # raw 0xfbd6b3b7
    addiw x7,x7,1305  # raw 0x5193839b
    .option rvc
    c.slli x7,0xc  # raw 0x03b2
    .option norvc
    addi x7,x7,287  # raw 0x11f38393
    .option rvc
    c.slli x7,0xc  # raw 0x03b2
    .option norvc
    addi x7,x7,1847  # raw 0x73738393
    .option rvc
    c.slli x7,0xc  # raw 0x03b2
    .option norvc
    addi x7,x7,1322  # raw 0x52a38393
    lui x8,0xff3d6  # raw 0xff3d6437
    addiw x8,x8,-1485  # raw 0xa334041b
    .option rvc
    c.slli x8,0xc  # raw 0x0432
    .option norvc
    addi x8,x8,1003  # raw 0x3eb40413
    .option rvc
    c.slli x8,0xd  # raw 0x0436
    .option norvc
    addi x8,x8,287  # raw 0x11f40413
    .option rvc
    c.slli x8,0xe  # raw 0x043a
    .option norvc
    addi x8,x8,809  # raw 0x32940413
    lui x9,0x23  # raw 0x000234b7
    addiw x9,x9,-1387  # raw 0xa954849b
    .option rvc
    c.slli x9,0x10  # raw 0x04c2
    .option norvc
    addi x9,x9,-443  # raw 0xe4548493
    .option rvc
    c.slli x9,0x10  # raw 0x04c2
    .option norvc
    addi x9,x9,1677  # raw 0x68d48493
    .option rvc
    c.slli x9,0xd  # raw 0x04b6
    .option norvc
    addi x9,x9,1996  # raw 0x7cc48493
    lui x10,0xffe4d  # raw 0xffe4d537
    addiw x10,x10,885  # raw 0x3755051b
    .option rvc
    c.slli x10,0xc  # raw 0x0532
    .option norvc
    addi x10,x10,-1773  # raw 0x91350513
    .option rvc
    c.slli x10,0xd  # raw 0x0536
    .option norvc
    addi x10,x10,2037  # raw 0x7f550513
    .option rvc
    c.slli x10,0xd  # raw 0x0536
    .option norvc
    .option rvc
    c.addi x10,23  # raw 0x055d
    .option norvc
    lui x11,0xff11a  # raw 0xff11a5b7
    addiw x11,x11,101  # raw 0x0655859b
    .option rvc
    c.slli x11,0xc  # raw 0x05b2
    .option norvc
    addi x11,x11,-1463  # raw 0xa4958593
    .option rvc
    c.slli x11,0xf  # raw 0x05be
    .option norvc
    addi x11,x11,1099  # raw 0x44b58593
    .option rvc
    c.slli x11,0xc  # raw 0x05b2
    .option norvc
    addi x11,x11,-583  # raw 0xdb958593
    lui x12,0xfdaad  # raw 0xfdaad637
    addiw x12,x12,-1047  # raw 0xbe96061b
    .option rvc
    c.slli x12,0xc  # raw 0x0632
    .option norvc
    addi x12,x12,-381  # raw 0xe8360613
    .option rvc
    c.slli x12,0xd  # raw 0x0636
    .option norvc
    addi x12,x12,-1079  # raw 0xbc960613
    .option rvc
    c.slli x12,0xc  # raw 0x0632
    .option norvc
    addi x12,x12,-1879  # raw 0x8a960613
    lui x13,0x2ed7  # raw 0x02ed76b7
    addiw x13,x13,1263  # raw 0x4ef6869b
    .option rvc
    c.slli x13,0xc  # raw 0x06b2
    .option norvc
    addi x13,x13,-1815  # raw 0x8e968693
    .option rvc
    c.slli x13,0xd  # raw 0x06b6
    .option norvc
    addi x13,x13,1503  # raw 0x5df68693
    .option rvc
    c.slli x13,0xc  # raw 0x06b2
    .option norvc
    addi x13,x13,847  # raw 0x34f68693
    lui x14,0xf963c  # raw 0xf963c737
    addiw x14,x14,1709  # raw 0x6ad7071b
    .option rvc
    c.slli x14,0xc  # raw 0x0732
    .option norvc
    addi x14,x14,-619  # raw 0xd9570713
    .option rvc
    c.slli x14,0xc  # raw 0x0732
    .option norvc
    addi x14,x14,-1143  # raw 0xb8970713
    .option rvc
    c.slli x14,0xc  # raw 0x0732
    .option norvc
    addi x14,x14,751  # raw 0x2ef70713
    lui x15,0xf9dbc  # raw 0xf9dbc7b7
    addiw x15,x15,1449  # raw 0x5a97879b
    .option rvc
    c.slli x15,0xc  # raw 0x07b2
    .option norvc
    addi x15,x15,1311  # raw 0x51f78793
    .option rvc
    c.slli x15,0xc  # raw 0x07b2
    .option norvc
    addi x15,x15,-1201  # raw 0xb4f78793
    .option rvc
    c.slli x15,0xc  # raw 0x07b2
    .option norvc
    addi x15,x15,822  # raw 0x33678793
    lui x5,0x43  # raw 0x000432b7
    addiw x5,x5,-807  # raw 0xcd92829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1791  # raw 0x6ff28293
    .option rvc
    c.slli x5,0xf  # raw 0x02be
    .option norvc
    addi x5,x5,-1629  # raw 0x9a328293
    .option rvc
    c.slli x5,0x10  # raw 0x02c2
    .option norvc
    addi x5,x5,-305  # raw 0xecf28293
    fmv.d.x f0,x5  # raw 0xf2028053
    lui x5,0xffa07  # raw 0xffa072b7
    addiw x5,x5,93  # raw 0x05d2829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,827  # raw 0x33b28293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-1229  # raw 0xb3328293
    .option rvc
    c.slli x5,0xe  # raw 0x02ba
    .option norvc
    addi x5,x5,1210  # raw 0x4ba28293
    fmv.w.x f1,x5  # raw 0xf00280d3
    lui x5,0x466  # raw 0x004662b7
    addiw x5,x5,-1503  # raw 0xa212829b
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,563  # raw 0x23328293
    .option rvc
    c.slli x5,0xe  # raw 0x02ba
    .option norvc
    addi x5,x5,1703  # raw 0x6a728293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1021  # raw 0x3fd28293
    fmv.h.x f2,x5  # raw 0xf4028153
    lui x5,0x13c  # raw 0x0013c2b7
    addiw x5,x5,2041  # raw 0x7f92829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,-287  # raw 0xee128293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1897  # raw 0x76928293
    .option rvc
    c.slli x5,0xf  # raw 0x02be
    .option norvc
    addi x5,x5,-1708  # raw 0x95428293
    fmv.d.x f3,x5  # raw 0xf20281d3
    lui x5,0xe7c  # raw 0x00e7c2b7
    addiw x5,x5,1955  # raw 0x7a32829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,-909  # raw 0xc7328293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-1309  # raw 0xae328293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,1413  # raw 0x58528293
    fmv.d.x f4,x5  # raw 0xf2028253
    lui x5,0xff4a3  # raw 0xff4a32b7
    addiw x5,x5,-1197  # raw 0xb532829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,609  # raw 0x26128293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1953  # raw 0x7a128293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,662  # raw 0x29628293
    fmv.w.x f5,x5  # raw 0xf00282d3
    lui x5,0xff9fc  # raw 0xff9fc2b7
    addiw x5,x5,-597  # raw 0xdab2829b
    .option rvc
    c.slli x5,0xe  # raw 0x02ba
    .option norvc
    addi x5,x5,1651  # raw 0x67328293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,183  # raw 0x0b728293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-1204  # raw 0xb4c28293
    fmv.d.x f6,x5  # raw 0xf2028353
    lui x5,0xfd54a  # raw 0xfd54a2b7
    addiw x5,x5,169  # raw 0x0a92829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,-1891  # raw 0x89d28293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,1799  # raw 0x70728293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-331  # raw 0xeb528293
    fmv.h.x f7,x5  # raw 0xf40283d3
    lui x5,0xffa3a  # raw 0xffa3a2b7
    addiw x5,x5,-1267  # raw 0xb0d2829b
    .option rvc
    c.slli x5,0xe  # raw 0x02ba
    .option norvc
    addi x5,x5,-879  # raw 0xc9128293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-1143  # raw 0xb8928293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,-1206  # raw 0xb4a28293
    fmv.w.x f8,x5  # raw 0xf0028453
    lui x5,0x1fe9  # raw 0x01fe92b7
    addiw x5,x5,-705  # raw 0xd3f2829b
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,1015  # raw 0x3f728293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,1071  # raw 0x42f28293
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,438  # raw 0x1b628293
    fmv.d.x f9,x5  # raw 0xf20284d3
    lui x5,0x2f7  # raw 0x002f72b7
    addiw x5,x5,-2031  # raw 0x8112829b
    .option rvc
    c.slli x5,0xc  # raw 0x02b2
    .option norvc
    addi x5,x5,-251  # raw 0xf0528293
    .option rvc
    c.slli x5,0xe  # raw 0x02ba
    .option norvc
    addi x5,x5,-651  # raw 0xd7528293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1954  # raw 0x7a228293
    fmv.w.x f10,x5  # raw 0xf0028553
    lui x5,0xa2  # raw 0x000a22b7
    addiw x5,x5,-209  # raw 0xf2f2829b
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,945  # raw 0x3b128293
    .option rvc
    c.slli x5,0x10  # raw 0x02c2
    .option norvc
    addi x5,x5,1799  # raw 0x70728293
    .option rvc
    c.slli x5,0xd  # raw 0x02b6
    .option norvc
    addi x5,x5,1896  # raw 0x76828293
    fmv.d.x f11,x5  # raw 0xf20285d3
    auipc x31,0x100  # raw 0x00100f97
    addi x31,x31,-888  # raw 0xc88f8f93
    .option rvc
    c.lui x30,0x1  # raw 0x6f05
    .option norvc
    .option rvc
    c.add x31,x30  # raw 0x9ffa
    .option norvc
    jal x0,main  # -> 0x80001020; raw 0x49d0006f
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
other_exp:
    csrrs x13,mepc,x0  # raw 0x341026f3
    addi x13,x13,4  # raw 0x00468693
    csrrw x0,mepc,x13  # raw 0x34169073
    mret  # raw 0x30200073
other_exp_s:
    csrrs x13,sepc,x0  # raw 0x141026f3
    addi x13,x13,4  # raw 0x00468693
    csrrw x0,sepc,x13  # raw 0x14169073
    sret  # raw 0x10200073
main:
    vsetivli x0,4,e32,m1,ta,ma  # raw 0xcd027057
    vmv.v.i v0,0  # raw 0x5e003057
    vmv.v.i v1,0  # raw 0x5e0030d7
    vmv.v.i v2,0  # raw 0x5e003157
    vmv.v.i v3,0  # raw 0x5e0031d7
    remu x13,x13,x13  # raw 0x02d6f6b3
    csrrw x10,fflags,x10  # raw 0x00151573
    sha512sum0 x6,x6  # raw 0x10431313
    xperm4 x16,x6,x18  # raw 0x29232833
    .word 0xfcca52ff  # .word 0xfcca52ff
    sltiu x7,x16,-1  # raw 0xfff83393
    fmv.d.x f12,x6  # raw 0xf2030653
    bclr x26,x7,x6  # raw 0x48639d33
    divuw x3,x1,x7  # raw 0x0270d1bb
    sc.d.aq x19,x4,(x31)  # raw 0x1c4fb9af
    .word 0xfc347783  # .word 0xfc347783
    divw x6,x11,x9  # raw 0x0295c33b
    vfwsub.vf v6,v4,f12  # raw 0xca465357
    fsw f12,1220(x31)  # raw 0x4ccfa227
    fmv.d.x f2,x5  # raw 0xf2028153
    fcvt.d.lu f5,x5  # raw 0xd232f2d3
    fmv.x.d x8,f10  # raw 0xe2050453
    fcvt.wu.d x11,f9  # raw 0xc214f5d3
    clmul x16,x1,x17  # raw 0x0b109833
    mulhu x12,x1,x11  # raw 0x02b0b633
    amoswap.d x21,x8,(x31)  # raw 0x088fbaaf
    ori x13,x8,691  # raw 0x2b346693
    amoswap.d x9,x4,(x31)  # raw 0x084fb4af
    fcvt.l.s x6,f5  # raw 0xc022f353
    mulw x0,x20,x13  # raw 0x02da003b
    rori x8,x8,0x11  # raw 0x61145413
    sha512sum1 x6,x14  # raw 0x10571313
    srli x1,x6,0x3f  # raw 0x03f35093
    vmsltu.vv v11,v13,v3  # raw 0x6ad185d7
    fcvt.l.d x13,f5  # raw 0xc222f6d3
    amoor.w.aqrl x17,x6,(x31)  # raw 0x466fa8af
    sllw x6,x6,x23  # raw 0x0173133b
    amoxor.d.rl x15,x15,(x31)  # raw 0x22ffb7af
    xperm8 x9,x15,x20  # raw 0x2947c4b3
    xperm4 x17,x6,x13  # raw 0x28d328b3
    fcvt.d.lu f2,x13  # raw 0xd236f153
    fcvt.d.l f26,x6  # raw 0xd2237d53
    div x22,x0,x6  # raw 0x02604b33
    xperm4 x13,x9,x24  # raw 0x2984a6b3
    clmul x5,x5,x17  # raw 0x0b1292b3
    clmulh x8,x5,x11  # raw 0x0ab2b433
    or x10,x27,x5  # raw 0x005de533
    fmv.d.x f27,x10  # raw 0xf2050dd3
    xperm4 x27,x15,x16  # raw 0x2907adb3
    amoxor.w.aqrl x9,x9,(x31)  # raw 0x269fa4af
    clmul x23,x11,x9  # raw 0x0a959bb3
    clmul x0,x5,x0  # raw 0x0a029033
    vfncvt.x.f.w v9,v4,v0.t  # raw 0x484894d7
    fsw f27,1048(x31)  # raw 0x41bfac27
    beq x24,x17,fwd_0  # -> 0x80001114; raw 0x011c0e63
    sha256sig0 x0,x19  # raw 0x10299013
    bclr x8,x19,x23  # raw 0x49799433
    sha256sig1 x13,x0  # raw 0x10301693
    fence.i  # raw 0x0000100f
    fsgnjx.d f8,f22,f27  # raw 0x23bb2453
    rem x10,x1,x13  # raw 0x02d0e533
fwd_0:
    csrrw x18,fcsr,x15  # raw 0x00379973
    fsw f27,-740(x31)  # raw 0xd1bfae27
    vwaddu.wv v5,v16,v14  # raw 0xd30722d7
    xperm4 x23,x23,x2  # raw 0x282babb3
    sc.d x14,x14,(x31)  # raw 0x18efb72f
    .word 0x004a95fb  # .word 0x004a95fb
    clmul x7,x15,x14  # raw 0x0ae793b3
    xperm4 x17,x6,x4  # raw 0x284328b3
    amomin.w.aq x24,x6,(x31)  # raw 0x846fac2f
    mulhsu x24,x24,x25  # raw 0x039c2c33
    blt x28,x25,fwd_1  # -> 0x80001148; raw 0x019e4663
    bext x13,x0,x25  # raw 0x499056b3
    amoswap.d.aq x16,x22,(x31)  # raw 0x0d6fb82f
fwd_1:
    packh x21,x22,x15  # raw 0x08fb7ab3
    xperm4 x5,x5,x7  # raw 0x2872a2b3
    clmulh x25,x16,x9  # raw 0x0a983cb3
    vfmadd.vf v24,f2,v27,v0.t  # raw 0xa1b15c57
    fsw f0,-940(x31)  # raw 0xc40faa27
    clmulh x15,x21,x21  # raw 0x0b5ab7b3
    fsgnjx.d f11,f11,f30  # raw 0x23e5a5d3
    csrrw x14,fflags,x4  # raw 0x00121773
    xperm4 x6,x6,x2  # raw 0x28232333
    lui x4,0x6854  # raw 0x06854237
    addiw x4,x4,1977  # raw 0x7b92021b
    slli x4,x4,0xc  # raw 0x00c21213
    addi x4,x4,1502  # raw 0x5de20213
    packh x9,x9,x26  # raw 0x09a4f4b3
    srlw x29,x13,x22  # raw 0x0166debb
    sb x6,-444(x31)  # raw 0xe46f8223
    bclr x14,x6,x9  # raw 0x48931733
    rolw x3,x22,x9  # raw 0x609b11bb
    sha256sum0 x22,x7  # raw 0x10039b13
    amomin.w.aq x11,x6,(x31)  # raw 0x846fa5af
    xperm8 x3,x22,x15  # raw 0x28fb41b3
    srlw x10,x15,x3  # raw 0x0037d53b
    rori x28,x5,0x29  # raw 0x6292de13
    srliw x20,x5,0x14  # raw 0x0142da1b
    andn x7,x5,x7  # raw 0x4072f3b3
    fmv.d.x f21,x29  # raw 0xf20e8ad3
    amomin.w.aq x15,x7,(x31)  # raw 0x847fa7af
    .word 0xfd8c3c1f  # .word 0xfd8c3c1f
    divu x17,x17,x28  # raw 0x03c8d8b3
    sha256sig0 x8,x15  # raw 0x10279413
    amoand.d.rl x12,x7,(x31)  # raw 0x627fb62f
    amoor.d x19,x15,(x31)  # raw 0x40ffb9af
    xperm4 x28,x17,x28  # raw 0x29c8ae33
    aes64im x5,x5  # raw 0x30029293
    bset x26,x19,x28  # raw 0x29c99d33
    fmv.x.d x3,f3  # raw 0xe20181d3
    orn x11,x3,x11  # raw 0x40b1e5b3
    rori x25,x25,0x3f  # raw 0x63fcdc93
    .word 0x000b4af3  # .word 0x000b4af3
    rol x24,x29,x27  # raw 0x61be9c33
    divu x12,x12,x8  # raw 0x02865633
    binv x28,x24,x12  # raw 0x68cc1e33
    packw x3,x28,x24  # raw 0x098e41bb
    bext x14,x23,x6  # raw 0x486bd733
    sha256sig0 x10,x19  # raw 0x10299513
    fsw f1,-696(x31)  # raw 0xd41fa427
    roriw x7,x25,0x3  # raw 0x603cd39b
    csrrw x21,mhpmcounter17,x4  # raw 0xb1121af3
    mulhu x11,x18,x7  # raw 0x027935b3
    fsw f11,16(x31)  # raw 0x00bfa827
    .word 0x01b9ad73  # .word 0x01b9ad73
    bext x1,x25,x7  # raw 0x487cd0b3
    rem x7,x11,x8  # raw 0x0285e3b3
    mulhu x4,x4,x6  # raw 0x02623233
    aes64es x7,x2,x10  # raw 0x32a103b3
    binv x17,x25,x7  # raw 0x687c98b3
    sha256sum0 x20,x7  # raw 0x10039a13
    clmul x4,x14,x16  # raw 0x0b071233
    .word 0x020d92bf  # .word 0x020d92bf
    divuw x15,x4,x13  # raw 0x02d257bb
    fmv.d.x f5,x13  # raw 0xf20682d3
    fsgnjn.d f7,f7,f20  # raw 0x234393d3
    divw x20,x20,x16  # raw 0x030a4a3b
    bset x2,x16,x16  # raw 0x29081133
    remw x3,x2,x4  # raw 0x024161bb
    bset x22,x3,x20  # raw 0x29419b33
    srlw x0,x3,x13  # raw 0x00d1d03b
    remu x7,x22,x0  # raw 0x020b73b3
    aes64es x25,x25,x7  # raw 0x327c8cb3
    .word 0xffddbaf3  # .word 0xffddbaf3
    vmsleu.vv v18,v2,v14  # raw 0x72270957
    fmv.d.x f25,x2  # raw 0xf2010cd3
    sh x7,-932(x31)  # raw 0xc47f9e23
    .word 0x01f9df73  # .word 0x01f9df73
    remw x20,x7,x3  # raw 0x0233ea3b
    clmul x6,x5,x6  # raw 0x0a629333
    srliw x22,x4,0x1f  # raw 0x01f25b1b
    fsw f25,-1448(x31)  # raw 0xa59fac27
    xnor x29,x20,x7  # raw 0x407a4eb3
    rol x23,x11,x6  # raw 0x60659bb3
    vmsne.vv v29,v2,v17,v0.t  # raw 0x64288ed7
    rolw x0,x7,x11  # raw 0x60b3903b
    bclr x12,x6,x22  # raw 0x49631633
    binv x8,x12,x29  # raw 0x69d61433
    rorw x8,x5,x13  # raw 0x60d2d43b
    div x18,x27,x8  # raw 0x028dc933
    amominu.w x25,x13,(x31)  # raw 0xc0dfacaf
    bext x19,x21,x13  # raw 0x48dad9b3
    .word 0xfcb49ff3  # .word 0xfcb49ff3
    clmulh x11,x22,x19  # raw 0x0b3b35b3
    sc.w x13,x13,(x31)  # raw 0x18dfa6af
    amoswap.w x22,x6,(x31)  # raw 0x086fab2f
    divuw x12,x25,x13  # raw 0x02dcd63b
    rori x16,x19,0x3f  # raw 0x63f9d813
    vmsif.m v15,v15,v0.t  # raw 0x50f1a7d7
    bclr x23,x20,x12  # raw 0x48ca1bb3
    roriw x21,x10,0x1  # raw 0x60155a9b
    mul x2,x16,x24  # raw 0x03880133
    bclr x14,x14,x2  # raw 0x48271733
    divu x25,x10,x0  # raw 0x02055cb3
    amoxor.w x7,x7,(x31)  # raw 0x207fa3af
    rol x13,x13,x18  # raw 0x612696b3
    .word 0xfb125973  # .word 0xfb125973
    bext x11,x10,x20  # raw 0x494555b3
    aes64im x26,x18  # raw 0x30091d13
    amominu.d.aqrl x27,x26,(x31)  # raw 0xc7afbdaf
    mulhu x6,x14,x27  # raw 0x03b73333
    xnor x3,x6,x19  # raw 0x413341b3
    sha256sum1 x17,x4  # raw 0x10121893
    vfwadd.wv v11,v2,v28  # raw 0xd22e15d7
    aes64es x0,x27,x17  # raw 0x331d8033
    remu x29,x29,x6  # raw 0x026efeb3
    sc.d.rl x16,x16,(x31)  # raw 0x1b0fb82f
    clmul x24,x27,x10  # raw 0x0aad9c33
    vsetivli x17,4,997  # raw 0xfe5278d7
    fsw f4,-1856(x31)  # raw 0x8c4fa027
    sha512sig1 x28,x19  # raw 0x10799e13
    fsw f2,-1868(x31)  # raw 0x8a2faa27
    vmin.vv v6,v22,v27  # raw 0x176d8357
    sha256sig0 x17,x17  # raw 0x10289893
    xperm4 x13,x3,x24  # raw 0x2981a6b3
    rorw x0,x7,x6  # raw 0x6063d03b
    clmul x10,x10,x13  # raw 0x0ad51533
    .word 0xfe9c8773  # .word 0xfe9c8773
    mulw x26,x26,x0  # raw 0x020d0d3b
    aes64ks1i x7,x9,0x9  # raw 0x31949393
    sd x10,-1408(x31)  # raw 0xa8afb023
    sha256sig1 x19,x19  # raw 0x10399993
    ori x20,x11,656  # raw 0x2905ea13
    vnmsac.vv v10,v16,v19,v0.t  # raw 0xbd382557
    fsw f5,208(x31)  # raw 0x0c5fa827
    lui x0,0x9c58e  # raw 0x9c58e037
    xperm4 x21,x20,x21  # raw 0x295a2ab3
    .word 0xff594b73  # .word 0xff594b73
    rorw x29,x20,x20  # raw 0x614a5ebb
    bext x13,x8,x12  # raw 0x48c456b3
    roriw x27,x27,0x1f  # raw 0x61fddd9b
    amominu.w.aqrl x21,x9,(x31)  # raw 0xc69faaaf
    andn x2,x12,x18  # raw 0x41267133
    clmulh x7,x7,x21  # raw 0x0b53b3b3
    sha512sig1 x11,x12  # raw 0x10761593
    amoadd.d x22,x21,(x31)  # raw 0x015fbb2f
    vredmin.vs v16,v30,v4,v0.t  # raw 0x15e22857
    amomin.d.rl x13,x11,(x31)  # raw 0x82bfb6af
    slli x12,x12,0x3f  # raw 0x03f61613
    vsadd.vx v19,v13,x12  # raw 0x86d649d7
    clmulh x18,x24,x13  # raw 0x0adc3933
    remw x4,x4,x13  # raw 0x02d2623b
    amomin.w.aqrl x15,x18,(x31)  # raw 0x872fa7af
    fsw f9,540(x31)  # raw 0x209fae27
    .word 0x004c817f  # .word 0x004c817f
    divw x10,x20,x15  # raw 0x02fa453b
    vsse8.v v13,(x18),x25  # raw 0x0b9906a7
    rol x6,x15,x24  # raw 0x61879333
    xperm8 x3,x22,x3  # raw 0x283b41b3
    clmul x23,x10,x20  # raw 0x0b451bb3
    xperm8 x13,x7,x23  # raw 0x2973c6b3
    rorw x6,x10,x18  # raw 0x6125533b
    .word 0xffcaf58b  # .word 0xffcaf58b
    csrrw x1,frm,x17  # raw 0x002890f3
    xperm8 x27,x11,x11  # raw 0x28b5cdb3
    vloxei8.v v21,(x23),v11  # raw 0x0ebb8a87
    clmulh x10,x10,x21  # raw 0x0b553533
    subw x25,x11,x27  # raw 0x41b58cbb
    amomaxu.d x12,x25,(x31)  # raw 0xe19fb62f
    mulhu x17,x25,x10  # raw 0x02acb8b3
    clmul x20,x10,x25  # raw 0x0b951a33
    binv x19,x20,x5  # raw 0x685a19b3
    divw x28,x17,x28  # raw 0x03c8ce3b
    ror x26,x8,x19  # raw 0x61345d33
    rori x9,x8,0x10  # raw 0x61045493
    fsw f6,52(x31)  # raw 0x026faa27
    sha512sum1 x17,x12  # raw 0x10561893
    aes64ks2 x1,x28,x17  # raw 0x7f1e00b3
    divuw x12,x14,x1  # raw 0x0217563b
    .word 0xfb637173  # .word 0xfb637173
    sha512sig0 x15,x9  # raw 0x10649793
    vfwnmacc.vf v28,f1,v18  # raw 0xf720de57
    rori x13,x19,0x0  # raw 0x6009d693
    xperm8 x17,x17,x19  # raw 0x2938c8b3
    bclr x21,x13,x12  # raw 0x48c69ab3
    sha256sig0 x9,x5  # raw 0x10229493
    rolw x16,x9,x16  # raw 0x6104983b
    xperm4 x3,x21,x16  # raw 0x290aa1b3
    clmul x17,x1,x7  # raw 0x0a7098b3
    xperm8 x12,x12,x17  # raw 0x29164633
    mul x14,x14,x16  # raw 0x03070733
    aes64im x9,x16  # raw 0x30081493
    rorw x2,x17,x14  # raw 0x60e8d13b
    fsw f2,1640(x31)  # raw 0x662fa427
    sha256sig0 x29,x2  # raw 0x10211e93
    .word 0x00fa5dab  # .word 0x00fa5dab
    mulhsu x25,x2,x14  # raw 0x02e12cb3
    fmv.d.x f19,x13  # raw 0xf20689d3
    amoxor.w.aq x10,x5,(x31)  # raw 0x245fa52f
    clmulh x11,x13,x3  # raw 0x0a36b5b3
    clmul x22,x11,x9  # raw 0x0a959b33
    amomaxu.d.aq x25,x13,(x31)  # raw 0xe4dfbcaf
    fmv.x.d x28,f2  # raw 0xe2010e53
    clmulh x6,x25,x10  # raw 0x0aacb333
    bltu x12,x10,fwd_2  # -> 0x8000147c; raw 0x00a66a63
    xperm4 x15,x26,x21  # raw 0x295d27b3
    vfsgnjn.vv v6,v6,v17,v0.t  # raw 0x24689357
    xperm8 x7,x21,x16  # raw 0x290ac3b3
    fmv.d.x f16,x7  # raw 0xf2038853
fwd_2:
    rol x3,x10,x3  # raw 0x603511b3
    roriw x4,x15,0x1f  # raw 0x61f7d21b
    remu x19,x13,x19  # raw 0x0336f9b3
    bclr x5,x3,x29  # raw 0x49d192b3
    sllw x20,x9,x24  # raw 0x01849a3b
    amomin.d x0,x24,(x31)  # raw 0x818fb02f
    mulw x28,x9,x24  # raw 0x03848e3b
    amoand.d.aq x19,x26,(x31)  # raw 0x65afb9af
    vmsltu.vv v7,v29,v3,v0.t  # raw 0x69d183d7
    rorw x1,x28,x10  # raw 0x60ae50bb
    clmulh x5,x19,x1  # raw 0x0a19b2b3
    packw x20,x20,x5  # raw 0x085a4a3b
    .word 0x01f4c9d7  # .word 0x01f4c9d7
    addi x27,x0,6  # raw 0x00600d93
bwd_0:
    sha256sum0 x29,x22  # raw 0x100b1e93
    .word 0x0062cbfb  # .word 0x0062cbfb
    addi x27,x27,-1  # raw 0xfffd8d93
    bne x27,x0,bwd_0  # -> 0x800014b4; raw 0xfe0d9ae3
    packw x6,x1,x24  # raw 0x0980c33b
    slliw x15,x24,0x0  # raw 0x000c179b
    xperm4 x28,x29,x24  # raw 0x298eae33
    vnmsub.vx v30,x29,v22,v0.t  # raw 0xad6eef57
    remw x15,x8,x9  # raw 0x029467bb
    packw x18,x6,x28  # raw 0x09c3493b
    packh x12,x6,x18  # raw 0x09237633
    amomaxu.w.aqrl x20,x20,(x31)  # raw 0xe74faa2f
    vssra.vx v11,v25,x8,v0.t  # raw 0xad9445d7
    xperm8 x25,x2,x24  # raw 0x29814cb3
    roriw x10,x10,0x10  # raw 0x6105551b
    slliw x9,x9,0x19  # raw 0x0194949b
    sha512sum0 x12,x1  # raw 0x10409613
    rori x5,x9,0x33  # raw 0x6334d293
    sha512sig0 x7,x10  # raw 0x10651393
    fmv.d.x f11,x3  # raw 0xf20185d3
    mulw x5,x5,x10  # raw 0x02a282bb
    vmadc.vxm v19,v16,x9,v0  # raw 0x4504c9d7
    sltiu x8,x12,0  # raw 0x00063413
    vfnmsub.vf v11,f0,v7  # raw 0xae7055d7
    packw x29,x2,x8  # raw 0x08814ebb
    sub x23,x12,x21  # raw 0x41560bb3
    aes64esm x24,x20,x21  # raw 0x375a0c33
    xperm8 x28,x23,x12  # raw 0x28cbce33
    fsgnj.d f14,f7,f23  # raw 0x23738753
    vwmaccu.vx v24,x12,v9,v0.t  # raw 0xf0966c57
    srliw x19,x23,0x11  # raw 0x011bd99b
    .word 0xfc1c3273  # .word 0xfc1c3273
    rori x17,x12,0x11  # raw 0x61165893
    remuw x9,x17,x19  # raw 0x0338f4bb
    feq.d x13,f22,f21  # raw 0xa35b26d3
    vlse64.v v20,(x24),x24  # raw 0x0b8c7a07
    xperm8 x26,x28,x9  # raw 0x289e4d33
    srliw x6,x17,0x0  # raw 0x0008d31b
    sha256sig1 x15,x15  # raw 0x10379793
    amomaxu.w.aqrl x24,x6,(x31)  # raw 0xe66fac2f
    clmul x19,x24,x15  # raw 0x0afc19b3
    csrrw x25,mhpmcounter28,x3  # raw 0xb1c19cf3
    fsgnjx.d f14,f12,f10  # raw 0x22a62753
    sha256sum1 x21,x23  # raw 0x101b9a93
    xperm4 x24,x1,x13  # raw 0x28d0ac33
    div x16,x18,x21  # raw 0x03594833
    orn x5,x9,x5  # raw 0x4054e2b3
    amoor.w.aqrl x29,x24,(x31)  # raw 0x478faeaf
    sc.w.aq x17,x9,(x31)  # raw 0x1c9fa8af
    remuw x25,x0,x21  # raw 0x03507cbb
    remu x6,x9,x21  # raw 0x0354f333
    pack x7,x17,x15  # raw 0x08f8c3b3
    addw x16,x7,x6  # raw 0x0063883b
    ror x21,x17,x21  # raw 0x6158dab3
    amomin.d.rl x28,x9,(x31)  # raw 0x829fbe2f
    sltiu x12,x11,-2048  # raw 0x8005b613
    fsw f0,248(x31)  # raw 0x0e0fac27
    remu x22,x11,x16  # raw 0x0305fb33
    sha512sum1 x16,x22  # raw 0x105b1813
    aes64im x13,x16  # raw 0x30081693
    packh x15,x15,x28  # raw 0x09c7f7b3
    ror x1,x15,x16  # raw 0x6107d0b3
    bext x29,x22,x22  # raw 0x496b5eb3
    sha256sig0 x13,x13  # raw 0x10269693
    .word 0x014de773  # .word 0x014de773
    sha256sig1 x6,x1  # raw 0x10309313
    packw x19,x25,x6  # raw 0x086cc9bb
    rori x0,x19,0x24  # raw 0x6249d013
    vnsra.wv v6,v2,v28,v0.t  # raw 0xb42e0357
    bext x18,x9,x0  # raw 0x4804d933
    amoor.d x10,x29,(x31)  # raw 0x41dfb52f
    aes64ds x12,x29,x20  # raw 0x3b4e8633
    orn x13,x8,x18  # raw 0x412466b3
    bset x1,x18,x10  # raw 0x28a910b3
    slli x15,x15,0x0  # raw 0x00079793
    bext x14,x15,x10  # raw 0x48a7d733
    aes64esm x25,x7,x15  # raw 0x36f38cb3
    csrrs x22,vstval,x14  # raw 0x24372b73
    sha256sum0 x6,x1  # raw 0x10009313
    bclr x17,x3,x9  # raw 0x489198b3
    fsw f3,-916(x31)  # raw 0xc63fa627
    clmulh x0,x14,x17  # raw 0x0b173033
    bext x21,x6,x0  # raw 0x48035ab3
    binv x4,x22,x25  # raw 0x699b1233
    vsaddu.vv v17,v7,v10,v0.t  # raw 0x807508d7
    vfwnmsac.vf v25,f30,v12,v0.t  # raw 0xfccf5cd7
    clmulh x25,x15,x16  # raw 0x0b07bcb3
    amomax.w x20,x2,(x31)  # raw 0xa02faa2f
    sha256sig0 x5,x25  # raw 0x102c9293
    sha256sig1 x23,x23  # raw 0x103b9b93
    clmul x26,x10,x29  # raw 0x0bd51d33
    clmul x17,x25,x6  # raw 0x0a6c98b3
    fsw f25,-1332(x31)  # raw 0xad9fa627
    csrrw x9,fflags,x6  # raw 0x001314f3
    sha256sig1 x18,x13  # raw 0x10369913
    rem x2,x18,x2  # raw 0x02296133
    div x6,x8,x23  # raw 0x03744333
    roriw x20,x14,0x0  # raw 0x60075a1b
    mulhu x26,x20,x26  # raw 0x03aa3d33
    fle.d x29,f12,f16  # raw 0xa3060ed3
    clmulh x12,x19,x18  # raw 0x0b29b633
    divu x22,x17,x26  # raw 0x03a8db33
    divuw x2,x12,x27  # raw 0x03b6513b
    andn x26,x17,x28  # raw 0x41c8fd33
    amoand.d.aqrl x6,x4,(x31)  # raw 0x664fb32f
    vfnmsub.vf v19,f19,v15,v0.t  # raw 0xacf9d9d7
    sllw x2,x26,x8  # raw 0x008d113b
    amoand.d x13,x4,(x31)  # raw 0x604fb6af
    amoxor.d.aqrl x28,x28,(x31)  # raw 0x27cfbe2f
    aes64dsm x22,x24,x2  # raw 0x3e2c0b33
    xperm8 x0,x22,x22  # raw 0x296b4033
    binv x28,x13,x28  # raw 0x69c69e33
    bext x11,x22,x13  # raw 0x48db55b3
    xperm8 x16,x13,x0  # raw 0x2806c833
    amominu.d.rl x21,x28,(x31)  # raw 0xc3cfbaaf
    fsw f4,1740(x31)  # raw 0x6c4fa627
    vfrec7.v v19,v6,v0.t  # raw 0x4c6299d7
    bext x13,x11,x28  # raw 0x49c5d6b3
    rori x27,x11,0x0  # raw 0x6005dd93
    mulw x11,x23,x23  # raw 0x037b85bb
    .word 0xfb715ff3  # .word 0xfb715ff3
    sha512sig0 x19,x15  # raw 0x10679993
    .word 0xfc20b473  # .word 0xfc20b473
    .word 0xff9acda3  # .word 0xff9acda3
    sha512sum1 x2,x2  # raw 0x10511113
    rem x16,x16,x1  # raw 0x02186833
    .word 0xfe36f3f3  # .word 0xfe36f3f3
    sha512sig0 x22,x18  # raw 0x10691b13
    amoand.d.rl x0,x12,(x31)  # raw 0x62cfb02f
    sha512sum1 x9,x13  # raw 0x10569493
    divuw x17,x17,x27  # raw 0x03b8d8bb
    amomin.w x29,x14,(x31)  # raw 0x80efaeaf
    clmulh x4,x14,x14  # raw 0x0ae73233
    aes64ks1i x15,x9,0x0  # raw 0x31049793
    .word 0xfc635d73  # .word 0xfc635d73
    sha256sum0 x18,x10  # raw 0x10051913
    csrrw x7,fflags,x25  # raw 0x001c93f3
    amoor.w x27,x4,(x31)  # raw 0x404fadaf
    csrrc x26,mhpmcounter29,x25  # raw 0xb1dcbd73
    amoxor.w.aq x6,x16,(x31)  # raw 0x250fa32f
    divu x5,x7,x12  # raw 0x02c3d2b3
    mul x10,x4,x26  # raw 0x03a20533
    xperm4 x28,x12,x29  # raw 0x29d62e33
    sha256sig1 x26,x28  # raw 0x103e1d13
    slli x14,x1,0x1  # raw 0x00109713
    mulhu x16,x26,x3  # raw 0x023d3833
    fmv.d.x f26,x12  # raw 0xf2060d53
    and x22,x0,x16  # raw 0x01007b33
    xperm4 x9,x16,x22  # raw 0x296824b3
    .word 0xfbe2b3f3  # .word 0xfbe2b3f3
    bge x23,x6,fwd_3  # -> 0x8000172c; raw 0x026bd063
    fmv.x.d x10,f14  # raw 0xe2070553
    amoxor.d.aq x11,x22,(x31)  # raw 0x256fb5af
    andn x28,x9,x9  # raw 0x4094fe33
    fmv.x.d x8,f26  # raw 0xe20d0453
    xperm8 x25,x11,x11  # raw 0x28b5ccb3
    aes64ds x14,x8,x5  # raw 0x3a540733
    packh x15,x11,x11  # raw 0x08b5f7b3
fwd_3:
    .word 0x00c5869f  # .word 0x00c5869f
    mul x9,x3,x11  # raw 0x02b184b3
    sraiw x23,x9,0x10  # raw 0x4104db9b
    roriw x25,x3,0x13  # raw 0x6131dc9b
    xperm4 x7,x0,x12  # raw 0x28c023b3
    binv x28,x0,x12  # raw 0x68c01e33
    amoor.w x25,x25,(x31)  # raw 0x419facaf
    csrrw x18,fflags,x25  # raw 0x001c9973
    xperm4 x20,x11,x20  # raw 0x2945aa33
    rorw x16,x11,x11  # raw 0x60b5d83b
    clmulh x26,x16,x11  # raw 0x0ab83d33
    rori x16,x20,0x0  # raw 0x600a5813
    sha512sum0 x13,x20  # raw 0x104a1693
    ror x15,x15,x29  # raw 0x61d7d7b3
    div x5,x29,x13  # raw 0x02dec2b3
    roriw x18,x16,0x3  # raw 0x6038591b
    remuw x5,x25,x11  # raw 0x02bcf2bb
    bclr x29,x14,x24  # raw 0x49871eb3
    divuw x21,x21,x5  # raw 0x025adabb
    xperm4 x2,x18,x6  # raw 0x28692133
    amoor.w.rl x26,x18,(x31)  # raw 0x432fad2f
    xperm8 x0,x23,x6  # raw 0x286bc033
    vfslide1up.vf v16,v12,f11,v0.t  # raw 0x38c5d857
    blt x19,x5,fwd_4  # -> 0x800017a0; raw 0x0059cc63
    clmul x21,x2,x2  # raw 0x0a211ab3
    subw x23,x21,x23  # raw 0x417a8bbb
    xperm4 x5,x29,x21  # raw 0x295ea2b3
    remuw x9,x14,x9  # raw 0x029774bb
    sha256sum1 x24,x5  # raw 0x10129c13
fwd_4:
    vnclip.wi v17,v11,0  # raw 0xbeb038d7
    fmv.x.d x20,f25  # raw 0xe20c8a53
    .word 0x0204ebd7  # .word 0x0204ebd7
    fsw f10,196(x31)  # raw 0x0cafa227
    rorw x28,x15,x24  # raw 0x6187de3b
    xperm8 x24,x5,x5  # raw 0x2852cc33
    ror x5,x23,x8  # raw 0x608bd2b3
    sh x9,1896(x31)  # raw 0x769f9423
    sha256sum1 x29,x5  # raw 0x10129e93
    sub x14,x20,x29  # raw 0x41da0733
    .word 0x01a4095f  # .word 0x01a4095f
    fmv.x.d x7,f6  # raw 0xe20303d3
    bext x19,x26,x14  # raw 0x48ed59b3
    divu x16,x19,x8  # raw 0x0289d833
    divuw x6,x16,x5  # raw 0x0258533b
    binv x29,x5,x22  # raw 0x69629eb3
    clmulh x14,x6,x14  # raw 0x0ae33733
    csrrs x0,0x34a,x16  # raw 0x34a82073
    clmul x19,x29,x5  # raw 0x0a5e99b3
    xperm4 x29,x14,x27  # raw 0x29b72eb3
    rolw x10,x14,x9  # raw 0x6097153b
    andn x27,x10,x10  # raw 0x40a57db3
    mulhu x23,x23,x14  # raw 0x02ebbbb3
    .word 0xff25baf7  # .word 0xff25baf7
    srlw x9,x10,x27  # raw 0x01b554bb
    vdiv.vv v15,v29,v3,v0.t  # raw 0x85d1a7d7
    sha256sum1 x2,x29  # raw 0x101e9113
    bltu x25,x0,fwd_5  # -> 0x80001820; raw 0x000cea63
    fmv.d.x f10,x21  # raw 0xf20a8553
    pack x7,x10,x2  # raw 0x082543b3
    .word 0xfe2ecde7  # .word 0xfe2ecde7
    amomin.w.rl x21,x16,(x31)  # raw 0x830faaaf
fwd_5:
    rori x0,x9,0xd  # raw 0x60d4d013
    vs1r.v v21,(x24)  # raw 0x028c0aa7
    mul x29,x2,x21  # raw 0x03510eb3
    blt x24,x23,fwd_6  # -> 0x80001838; raw 0x017c4663
    lbu x6,607(x31)  # raw 0x25ffc303
    xperm8 x25,x0,x25  # raw 0x29904cb3
fwd_6:
    ror x4,x2,x2  # raw 0x60215233
    slti x7,x2,2047  # raw 0x7ff12393
    csrrw x15,fflags,x3  # raw 0x001197f3
    mulw x0,x5,x2  # raw 0x0222803b
    sha256sig0 x2,x12  # raw 0x10261113
    slli x6,x12,0x1a  # raw 0x01a61313
    aes64dsm x22,x0,x1  # raw 0x3e100b33
    vfirst.m x18,v24,v0.t  # raw 0x4188a957
    aes64esm x5,x19,x24  # raw 0x378982b3
    subw x24,x4,x13  # raw 0x40d20c3b
    clmulh x27,x29,x5  # raw 0x0a5ebdb3
    rem x21,x21,x15  # raw 0x02faeab3
    roriw x17,x24,0x0  # raw 0x600c589b
    sha256sum0 x8,x18  # raw 0x10091413
    srliw x22,x8,0x1  # raw 0x00145b1b
    rem x4,x17,x18  # raw 0x0328e233
    bclr x27,x22,x18  # raw 0x492b1db3
    .word 0xfd0a5467  # .word 0xfd0a5467
    bext x20,x27,x4  # raw 0x484dda33
    .word 0x0164379f  # .word 0x0164379f
    fsw f7,-1308(x31)  # raw 0xae7fa227
    divu x29,x29,x29  # raw 0x03dedeb3
    csrrs x9,vstval,x27  # raw 0x243da4f3
    .word 0xfbbb31df  # .word 0xfbbb31df
    packw x6,x4,x28  # raw 0x09c2433b
    bclr x8,x9,x6  # raw 0x48649433
    amomaxu.d.aqrl x1,x9,(x31)  # raw 0xe69fb0af
    .word 0x002c4e77  # .word 0x002c4e77
    fsw f1,-76(x31)  # raw 0xfa1faa27
    xperm8 x0,x8,x0  # raw 0x28044033
    sha512sig1 x19,x6  # raw 0x10731993
    amoswap.w.aqrl x23,x12,(x31)  # raw 0x0ecfabaf
    remw x28,x23,x23  # raw 0x037bee3b
    amomin.w.aq x8,x17,(x31)  # raw 0x851fa42f
    divuw x3,x19,x5  # raw 0x0259d1bb
    sha256sum0 x26,x11  # raw 0x10059d13
    packw x15,x4,x4  # raw 0x084247bb
    amoadd.w x7,x5,(x31)  # raw 0x005fa3af
    amomaxu.d x4,x15,(x31)  # raw 0xe0ffb22f
    clmul x6,x7,x26  # raw 0x0ba39333
    sraw x11,x8,x8  # raw 0x408455bb
    remu x11,x8,x10  # raw 0x02a475b3
    mul x24,x8,x28  # raw 0x03c40c33
    sraiw x21,x1,0x1  # raw 0x4010da9b
    xperm8 x15,x24,x1  # raw 0x281c47b3
    flt.d x9,f6,f12  # raw 0xa2c314d3
    packw x28,x28,x21  # raw 0x095e4e3b
    orn x17,x24,x19  # raw 0x413c68b3
    divuw x28,x29,x8  # raw 0x028ede3b
    clmul x16,x28,x6  # raw 0x0a6e1833
    xperm8 x17,x26,x17  # raw 0x291d48b3
    bset x23,x24,x2  # raw 0x282c1bb3
    xperm4 x20,x3,x2  # raw 0x2821aa33
    roriw x18,x19,0x1f  # raw 0x61f9d91b
    .word 0x00f67283  # .word 0x00f67283
    vmandn.mm v26,v1,v6  # raw 0x62132d57
    binv x28,x20,x19  # raw 0x693a1e33
    sha256sum1 x15,x2  # raw 0x10111793
    mul x14,x21,x4  # raw 0x024a8733
    sha256sig0 x3,x14  # raw 0x10271193
    xperm8 x6,x6,x2  # raw 0x28234333
    bext x7,x26,x29  # raw 0x49dd53b3
    rem x23,x7,x18  # raw 0x0323ebb3
    sll x18,x7,x6  # raw 0x00639933
    amoadd.w.aqrl x19,x19,(x31)  # raw 0x073fa9af
    bext x12,x9,x10  # raw 0x48a4d633
    rem x27,x11,x7  # raw 0x0275edb3
    clmul x5,x23,x12  # raw 0x0acb92b3
    .word 0x0141c9e7  # .word 0x0141c9e7
    mulw x10,x5,x11  # raw 0x02b2853b
    vid.v v13  # raw 0x5208a6d7
    sltiu x6,x5,551  # raw 0x2272b313
    bext x25,x6,x19  # raw 0x49335cb3
    divu x23,x27,x10  # raw 0x02addbb3
    remu x12,x23,x12  # raw 0x02cbf633
    csrrw x23,frm,x18  # raw 0x00291bf3
    mulhu x25,x5,x23  # raw 0x0372bcb3
    fcvt.l.s x28,f9  # raw 0xc024fe53
    clmulh x17,x29,x8  # raw 0x0a8eb8b3
    slliw x3,x27,0xf  # raw 0x00fd919b
    fcvt.lu.d x10,f9  # raw 0xc234f553
    bext x11,x10,x26  # raw 0x49a555b3
    ror x20,x27,x3  # raw 0x603dda33
    fmv.x.d x22,f25  # raw 0xe20c8b53
    csrrw x3,fflags,x22  # raw 0x001b11f3
    amoor.d.aqrl x28,x21,(x31)  # raw 0x475fbe2f
    amoswap.w x10,x28,(x31)  # raw 0x09cfa52f
    clmulh x15,x16,x19  # raw 0x0b3837b3
    aes64es x12,x8,x8  # raw 0x32840633
    fsw f19,568(x31)  # raw 0x233fac27
    fcvt.l.s x23,f5  # raw 0xc022fbd3
    amomaxu.w.aqrl x17,x26,(x31)  # raw 0xe7afa8af
    remuw x17,x23,x14  # raw 0x02ebf8bb
    fsub.d f14,f8,f3  # raw 0x0a347753
    mulhu x6,x18,x17  # raw 0x03193333
    fcvt.s.lu f24,x26  # raw 0xd03d7c53
    xperm4 x8,x23,x21  # raw 0x295ba433
    amoor.w x12,x6,(x31)  # raw 0x406fa62f
    aes64ds x3,x12,x11  # raw 0x3ab601b3
    fcvt.s.lu f20,x6  # raw 0xd0337a53
    ror x5,x19,x5  # raw 0x6059d2b3
    fcvt.s.l f11,x12  # raw 0xd02675d3
    sha256sig0 x25,x8  # raw 0x10241c93
    divuw x14,x14,x5  # raw 0x0257573b
    sh x5,-508(x31)  # raw 0xe05f9223
    mulhu x11,x3,x14  # raw 0x02e1b5b3
    fcvt.l.s x29,f6  # raw 0xc0237ed3
    fsw f3,-1136(x31)  # raw 0xb83fa827
    csrrw x20,mhpmcounter7,x1  # raw 0xb0709a73
    sraiw x8,x2,0x1f  # raw 0x41f1541b
    vdivu.vx v28,v27,x26  # raw 0x83bd6e57
    fsqrt.d f21,f19  # raw 0x5a09fad3
    amominu.d.aq x7,x26,(x31)  # raw 0xc5afb3af
    csrrs x11,vsie,x10  # raw 0x204525f3
    csrrw x7,fflags,x7  # raw 0x001393f3
    binv x24,x13,x5  # raw 0x68569c33
    bset x1,x5,x11  # raw 0x28b290b3
    rem x5,x1,x1  # raw 0x0210e2b3
    fmv.x.d x0,f21  # raw 0xe20a8053
    fcvt.d.l f30,x13  # raw 0xd226ff53
    fsw f11,784(x31)  # raw 0x30bfa827
    xperm4 x10,x1,x11  # raw 0x28b0a533
    amoadd.d.rl x6,x6,(x31)  # raw 0x026fb32f
    clmulh x3,x10,x6  # raw 0x0a6531b3
    fcvt.l.s x8,f26  # raw 0xc02d7453
    fsw f21,-608(x31)  # raw 0xdb5fa027
    xperm4 x14,x3,x14  # raw 0x28e1a733
    sd x3,-848(x31)  # raw 0xca3fb823
    rori x2,x22,0x18  # raw 0x618b5113
    divu x7,x22,x23  # raw 0x037b53b3
    aes64im x6,x2  # raw 0x30011313
    sc.d.aqrl x29,x2,(x31)  # raw 0x1e2fbeaf
    clmul x3,x21,x7  # raw 0x0a7a91b3
    .word 0x0175f123  # .word 0x0175f123
    fcvt.lu.s x22,f26  # raw 0xc03d7b53
    sha512sig1 x23,x21  # raw 0x107a9b93
    packh x11,x5,x27  # raw 0x09b2f5b3
    rorw x19,x11,x23  # raw 0x6175d9bb
    mulhu x24,x11,x11  # raw 0x02b5bc33
    sha512sig0 x4,x4  # raw 0x10621213
    vsra.vv v25,v1,v17,v0.t  # raw 0xa4188cd7
    rorw x13,x13,x13  # raw 0x60d6d6bb
    mulw x8,x18,x13  # raw 0x02d9043b
    vfwmacc.vf v11,f30,v27,v0.t  # raw 0xf1bf55d7
    clmulh x17,x16,x13  # raw 0x0ad838b3
    divuw x9,x4,x8  # raw 0x028254bb
    sd x4,352(x31)  # raw 0x164fb023
    packw x26,x8,x26  # raw 0x09a44d3b
    sha512sum0 x22,x26  # raw 0x104d1b13
    bset x19,x22,x8  # raw 0x288b19b3
    fmv.x.d x25,f12  # raw 0xe2060cd3
    .word 0xfbfef7f3  # .word 0xfbfef7f3
    clmulh x19,x0,x19  # raw 0x0b3039b3
    amoand.d.aqrl x24,x13,(x31)  # raw 0x66dfbc2f
    aes64ks2 x3,x24,x4  # raw 0x7e4c01b3
    clmul x23,x23,x7  # raw 0x0a7b9bb3
    amoxor.d.aq x11,x13,(x31)  # raw 0x24dfb5af
    mul x27,x29,x27  # raw 0x03be8db3
    xperm8 x16,x16,x11  # raw 0x28b84833
    xperm4 x13,x12,x12  # raw 0x28c626b3
    roriw x11,x25,0x19  # raw 0x619cd59b
    vdiv.vv v16,v22,v6  # raw 0x87632857
    sha512sig1 x6,x24  # raw 0x107c1313
    remuw x9,x23,x6  # raw 0x026bf4bb
    divu x20,x20,x8  # raw 0x028a5a33
    fcvt.lu.s x3,f11  # raw 0xc035f1d3
    pack x29,x11,x29  # raw 0x09d5ceb3
    bset x12,x29,x3  # raw 0x283e9633
    bext x6,x29,x12  # raw 0x48ced333
    clmul x16,x29,x6  # raw 0x0a6e9833
    packw x6,x20,x29  # raw 0x09da433b
    csrrw x17,frm,x12  # raw 0x002618f3
    sha512sum0 x27,x6  # raw 0x10431d93
    slliw x0,x12,0x0  # raw 0x0006101b
    divu x21,x2,x0  # raw 0x02015ab3
    sc.d.aq x26,x2,(x31)  # raw 0x1c2fbd2f
    clmul x11,x11,x10  # raw 0x0aa595b3
    .word 0x01b7f48b  # .word 0x01b7f48b
    sllw x10,x24,x24  # raw 0x018c153b
    amoadd.w.rl x0,x16,(x31)  # raw 0x030fa02f
    fsgnj.d f0,f30,f29  # raw 0x23df0053
    sraw x24,x2,x0  # raw 0x40015c3b
    sha256sig1 x11,x24  # raw 0x103c1593
    vloxei16.v v28,(x0),v9,v0.t  # raw 0x0c905e07
    bclr x29,x24,x28  # raw 0x49cc1eb3
    mulhu x0,x28,x25  # raw 0x039e3033
    fsw f21,-1156(x31)  # raw 0xb75fae27
    rorw x10,x21,x29  # raw 0x61dad53b
    andn x23,x6,x12  # raw 0x40c37bb3
    amoxor.w.rl x23,x13,(x31)  # raw 0x22dfabaf
    orn x23,x6,x14  # raw 0x40e36bb3
    vmax.vv v1,v15,v23,v0.t  # raw 0x1cfb80d7
    packw x5,x8,x9  # raw 0x089442bb
    remw x29,x7,x24  # raw 0x0383eebb
    fsw f26,-804(x31)  # raw 0xcdafae27
    amoswap.w.aq x17,x24,(x31)  # raw 0x0d8fa8af
    .word 0x00c893f7  # .word 0x00c893f7
    fmv.x.d x9,f1  # raw 0xe20084d3
    csrrs x2,vsie,x4  # raw 0x20422173
    .word 0xfe89ce5f  # .word 0xfe89ce5f
    remuw x20,x4,x20  # raw 0x03427a3b
    divw x20,x26,x20  # raw 0x034d4a3b
    rori x29,x2,0x0  # raw 0x60015e93
    .word 0xfde869f3  # .word 0xfde869f3
    vmxnor.mm v27,v24,v24  # raw 0x7f8c2dd7
    srl x29,x29,x8  # raw 0x008edeb3
    vxor.vv v16,v19,v27  # raw 0x2f3d8857
    sra x23,x2,x22  # raw 0x41615bb3
    vsrl.vi v14,v7,31,v0.t  # raw 0xa07fb757
    clmulh x7,x23,x21  # raw 0x0b5bb3b3
    bext x15,x22,x13  # raw 0x48db57b3
    fmv.x.d x16,f9  # raw 0xe2048853
    sc.d.aqrl x25,x7,(x31)  # raw 0x1e7fbcaf
    remw x15,x5,x6  # raw 0x0262e7bb
    sha256sum1 x16,x7  # raw 0x10139813
    fsw f3,-800(x31)  # raw 0xce3fa027
    amomax.w x12,x17,(x31)  # raw 0xa11fa62f
    amoand.w.aqrl x1,x17,(x31)  # raw 0x671fa0af
    xperm8 x28,x26,x18  # raw 0x292d4e33
    xperm8 x9,x16,x9  # raw 0x289844b3
    sraw x0,x28,x2  # raw 0x402e503b
    andn x0,x0,x2  # raw 0x40207033
    vadd.vi v27,v6,-1  # raw 0x026fbdd7
    xperm8 x11,x7,x15  # raw 0x28f3c5b3
    xnor x13,x8,x24  # raw 0x418446b3
    addi x27,x0,6  # raw 0x00600d93
bwd_1:
    sha256sum1 x7,x7  # raw 0x10139393
    pack x18,x18,x11  # raw 0x08b94933
    amoadd.d.aqrl x2,x18,(x31)  # raw 0x072fb12f
    xnor x29,x5,x15  # raw 0x40f2ceb3
    addiw x17,x0,1  # raw 0x0010089b
    slli x17,x17,0x27  # raw 0x02789893
    addi x17,x17,-1  # raw 0xfff88893
    addi x27,x27,-1  # raw 0xfffd8d93
    bne x27,x0,bwd_1  # -> 0x80001bc0; raw 0xfe0d90e3
    sha256sum1 x18,x2  # raw 0x10111913
    beq x18,x2,fwd_7  # -> 0x80001c04; raw 0x00290e63
    xperm8 x25,x18,x17  # raw 0x29194cb3
    lbu x22,1921(x31)  # raw 0x781fcb03
    amoxor.d.aqrl x19,x27,(x31)  # raw 0x27bfb9af
    srai x10,x23,0x0  # raw 0x400bd513
    bext x6,x8,x25  # raw 0x49945333
    mulw x16,x25,x6  # raw 0x026c883b
fwd_7:
    .word 0xfb9459f3  # .word 0xfb9459f3
    rol x8,x6,x19  # raw 0x61331433
    xperm8 x23,x21,x2  # raw 0x282acbb3
    packh x12,x23,x6  # raw 0x086bf633
    remuw x6,x21,x6  # raw 0x026af33b
    bset x17,x8,x21  # raw 0x295418b3
    rori x4,x2,0x3  # raw 0x60315213
    xperm4 x12,x27,x6  # raw 0x286da633
    xperm8 x16,x28,x10  # raw 0x28ae4833
    fmv.x.d x10,f0  # raw 0xe2000553
    xperm8 x29,x1,x22  # raw 0x2960ceb3
    bext x15,x22,x11  # raw 0x48bb57b3
    amomin.d.rl x16,x11,(x31)  # raw 0x82bfb82f
    xperm4 x27,x16,x16  # raw 0x29082db3
    sd x11,-976(x31)  # raw 0xc2bfb823
    bset x21,x4,x29  # raw 0x29d21ab3
    rolw x20,x16,x21  # raw 0x61581a3b
    .word 0xfd76c59f  # .word 0xfd76c59f
    rorw x14,x27,x14  # raw 0x60edd73b
    binv x9,x26,x14  # raw 0x68ed14b3
    sha256sig0 x1,x19  # raw 0x10299093
    feq.d x18,f10,f2  # raw 0xa2252953
    vasub.vv v31,v29,v6  # raw 0x2fd32fd7
    lui x9,0x8e42a  # raw 0x8e42a4b7
    aes64esm x14,x13,x25  # raw 0x37968733
    csrrw x25,fflags,x14  # raw 0x00171cf3
    divuw x26,x3,x9  # raw 0x0291dd3b
    xperm8 x4,x14,x20  # raw 0x29474233
    amomaxu.w.aq x16,x16,(x31)  # raw 0xe50fa82f
    fsw f24,752(x31)  # raw 0x2f8fa827
    sha256sum1 x10,x8  # raw 0x10141513
    aes64dsm x27,x4,x4  # raw 0x3e420db3
    vfsub.vv v27,v16,v15  # raw 0x0b079dd7
    clmulh x12,x16,x16  # raw 0x0b083633
    packw x14,x16,x27  # raw 0x09b8473b
    csrrw x21,frm,x10  # raw 0x00251af3
    sha512sig1 x24,x24  # raw 0x107c1c13
    packw x16,x24,x9  # raw 0x089c483b
    fcvt.l.s x29,f0  # raw 0xc0207ed3
    fmul.d f24,f3,f30  # raw 0x13e1fc53
    ror x13,x21,x16  # raw 0x610ad6b3
    fcvt.s.l f23,x24  # raw 0xd02c7bd3
    fle.d x14,f15,f23  # raw 0xa3778753
    sha256sum1 x11,x16  # raw 0x10181593
    fcvt.s.l f22,x11  # raw 0xd025fb53
    .word 0xfc146873  # .word 0xfc146873
    fcvt.s.d f4,f26  # raw 0x401d7253
    clmul x1,x16,x11  # raw 0x0ab810b3
    sc.w x16,x11,(x31)  # raw 0x18bfa82f
    fcvt.lu.s x22,f12  # raw 0xc0367b53
    packw x8,x27,x4  # raw 0x084dc43b
    fcvt.l.d x3,f2  # raw 0xc22171d3
    amoswap.w.aq x6,x6,(x31)  # raw 0x0c6fa32f
    vl1re16.v v13,(x18)  # raw 0x02895687
    remuw x27,x12,x5  # raw 0x02567dbb
    amoor.d.rl x27,x9,(x31)  # raw 0x429fbdaf
    remuw x20,x20,x20  # raw 0x034a7a3b
    fcvt.l.s x16,f26  # raw 0xc02d7853
    fcvt.lu.s x19,f21  # raw 0xc03af9d3
    sc.d.rl x15,x27,(x31)  # raw 0x1bbfb7af
    rori x28,x28,0x12  # raw 0x612e5e13
    binv x21,x27,x7  # raw 0x687d9ab3
    fcvt.lu.d x2,f0  # raw 0xc2307153
    packw x6,x10,x27  # raw 0x09b5433b
    fcvt.d.lu f3,x2  # raw 0xd23171d3
    .word 0xfbe84be7  # .word 0xfbe84be7
    andn x24,x29,x24  # raw 0x418efc33
    addw x13,x13,x29  # raw 0x01d686bb
    fcvt.lu.d x7,f11  # raw 0xc235f3d3
    clmulh x3,x13,x7  # raw 0x0a76b1b3
    .word 0xfcecb5bf  # .word 0xfcecb5bf
    rori x4,x13,0x19  # raw 0x6196d213
    vmslt.vx v23,v16,x4,v0.t  # raw 0x6d024bd7
    vmsne.vx v19,v28,x27  # raw 0x67cdc9d7
    sha512sig1 x14,x4  # raw 0x10721713
    clmulh x2,x11,x4  # raw 0x0a45b133
    csrrw x23,frm,x2  # raw 0x00211bf3
    fcvt.s.lu f21,x24  # raw 0xd03c7ad3
    xperm8 x9,x23,x13  # raw 0x28dbc4b3
    rori x22,x24,0x0  # raw 0x600c5b13
    divw x2,x2,x9  # raw 0x0291413b
    subw x29,x22,x4  # raw 0x404b0ebb
    packw x0,x29,x2  # raw 0x082ec03b
    sd x29,-152(x31)  # raw 0xf7dfb423
    amomaxu.w.aqrl x17,x27,(x31)  # raw 0xe7bfa8af
    fsd f30,-1456(x31)  # raw 0xa5efb827
    amoxor.d.aq x16,x11,(x31)  # raw 0x24bfb82f
    fmv.d.x f20,x16  # raw 0xf2080a53
    rorw x27,x0,x13  # raw 0x60d05dbb
    bset x4,x27,x8  # raw 0x288d9233
    rori x8,x8,0x1  # raw 0x60145413
    amomin.w.aqrl x2,x16,(x31)  # raw 0x870fa12f
    fcvt.lu.s x13,f30  # raw 0xc03f76d3
    aes64im x26,x17  # raw 0x30089d13
    fmv.d.x f0,x8  # raw 0xf2040053
    binv x17,x19,x26  # raw 0x69a998b3
    csrrw x21,frm,x13  # raw 0x00269af3
    clmulh x20,x26,x21  # raw 0x0b5d3a33
    rol x24,x29,x24  # raw 0x618e9c33
    andn x5,x24,x24  # raw 0x418c72b3
    feq.d x12,f8,f20  # raw 0xa3442653
    vwadd.vx v8,v30,x21,v0.t  # raw 0xc5eae457
    amominu.d x23,x2,(x31)  # raw 0xc02fbbaf
    bext x16,x24,x23  # raw 0x497c5833
    remw x14,x3,x16  # raw 0x0301e73b
    vsll.vi v26,v22,11  # raw 0x9765bd57
    amomaxu.d x25,x2,(x31)  # raw 0xe02fbcaf
    aes64ks2 x8,x2,x8  # raw 0x7e810433
    sha512sum1 x22,x16  # raw 0x10581b13
    csrrs x21,mhpmcounter8,x29  # raw 0xb08eaaf3
    fcvt.s.l f25,x22  # raw 0xd02b7cd3
    aes64esm x8,x21,x22  # raw 0x376a8433
    roriw x3,x14,0x0  # raw 0x6007519b
    sha256sum1 x25,x14  # raw 0x10171c93
    fcvt.d.l f17,x8  # raw 0xd22478d3
    rorw x2,x21,x22  # raw 0x616ad13b
    fcvt.d.lu f1,x3  # raw 0xd231f0d3
    rorw x23,x18,x25  # raw 0x61995bbb
    divw x9,x2,x8  # raw 0x028144bb
    and x19,x19,x26  # raw 0x01a9f9b3
    csrrs x16,htinst,x3  # raw 0x64a1a873
    div x19,x19,x3  # raw 0x0239c9b3
    fcvt.d.lu f5,x16  # raw 0xd23872d3
    aes64esm x13,x15,x16  # raw 0x370786b3
    amomaxu.w.aqrl x3,x16,(x31)  # raw 0xe70fa1af
    binv x26,x13,x13  # raw 0x68d69d33
    rol x18,x23,x13  # raw 0x60db9933
    amomin.d.rl x25,x25,(x31)  # raw 0x839fbcaf
    remu x1,x3,x26  # raw 0x03a1f0b3
    fcvt.s.lu f15,x3  # raw 0xd031f7d3
    fcvt.d.lu f19,x3  # raw 0xd231f9d3
    csrrc x26,vstart,x8  # raw 0x00843d73
    fnmadd.d f13,f15,f20,f3  # raw 0x1b47f6cf
    vmor.mm v2,v4,v2  # raw 0x6a412157
    orn x16,x16,x15  # raw 0x40f86833
    csrrc x13,mhpmcounter4,x13  # raw 0xb046b6f3
    subw x11,x11,x24  # raw 0x418585bb
    xperm8 x20,x0,x11  # raw 0x28b04a33
    xperm4 x22,x0,x11  # raw 0x28b02b33
    binv x15,x6,x0  # raw 0x680317b3
    roriw x28,x11,0x1f  # raw 0x61f5de1b
    amoand.w.rl x1,x1,(x31)  # raw 0x621fa0af
    mulhu x19,x7,x11  # raw 0x02b3b9b3
    amoxor.w.aq x25,x4,(x31)  # raw 0x244facaf
    sha256sum0 x17,x17  # raw 0x10089893
    rolw x27,x6,x7  # raw 0x60731dbb
    sllw x0,x13,x0  # raw 0x0006903b
    divu x22,x3,x27  # raw 0x03b1db33
    fcvt.l.s x4,f19  # raw 0xc029f253
    sha512sum0 x2,x22  # raw 0x104b1113
    sha256sig1 x25,x25  # raw 0x103c9c93
    mulw x9,x25,x9  # raw 0x029c84bb
    sha256sum0 x16,x11  # raw 0x10059813
    remw x15,x9,x2  # raw 0x0224e7bb
    .word 0x00094567  # .word 0x00094567
    vmsne.vv v21,v31,v20,v0.t  # raw 0x65fa0ad7
    amoor.w.aqrl x6,x6,(x31)  # raw 0x466fa32f
    sha256sum0 x7,x2  # raw 0x10011393
    sha512sum0 x8,x6  # raw 0x10431413
    rem x14,x2,x14  # raw 0x02e16733
    srai x6,x6,0x1  # raw 0x40135313
    .word 0xff7e5cf7  # .word 0xff7e5cf7
    divw x13,x2,x13  # raw 0x02d146bb
    bext x24,x26,x2  # raw 0x482d5c33
    clmul x29,x2,x20  # raw 0x0b411eb3
    remw x12,x24,x24  # raw 0x038c663b
    amoadd.d.rl x2,x24,(x31)  # raw 0x038fb12f
    xperm8 x8,x14,x13  # raw 0x28d74433
    fcvt.lu.s x23,f10  # raw 0xc0357bd3
    packw x13,x13,x18  # raw 0x0926c6bb
    csrrw x1,frm,x25  # raw 0x002c90f3
    srliw x7,x26,0x19  # raw 0x019d539b
    fnmsub.d f26,f13,f10,f15  # raw 0x7aa6fd4b
    bext x10,x8,x18  # raw 0x49245533
    mulw x25,x6,x25  # raw 0x03930cbb
    rem x20,x10,x20  # raw 0x03456a33
    .word 0xff81f3a3  # .word 0xff81f3a3
    fcvt.d.lu f12,x8  # raw 0xd2347653
    sha512sig0 x14,x28  # raw 0x106e1713
    amoadd.w x25,x17,(x31)  # raw 0x011facaf
    bclr x16,x17,x2  # raw 0x48289833
    vsra.vx v27,v3,x20,v0.t  # raw 0xa43a4dd7
    divw x8,x10,x16  # raw 0x0305443b
    mulhu x5,x8,x14  # raw 0x02e432b3
    xperm8 x17,x25,x8  # raw 0x288cc8b3
    amomin.d x14,x17,(x31)  # raw 0x811fb72f
    vse32.v v12,(x5),v0.t  # raw 0x0002e627
    ror x0,x16,x8  # raw 0x60885033
    xperm8 x4,x4,x22  # raw 0x29624233
    packw x10,x13,x10  # raw 0x08a6c53b
    fsw f19,292(x31)  # raw 0x133fa227
    xperm8 x7,x24,x29  # raw 0x29dc43b3
    xperm4 x3,x3,x28  # raw 0x29c1a1b3
    fcvt.d.w f31,x10  # raw 0xd2050fd3
    fcvt.s.l f22,x28  # raw 0xd02e7b53
    fcvt.s.l f23,x3  # raw 0xd021fbd3
    fsw f22,160(x31)  # raw 0x0b6fa027
    bext x0,x28,x9  # raw 0x489e5033
    slliw x19,x17,0x6  # raw 0x0068999b
    aes64ks2 x21,x11,x17  # raw 0x7f158ab3
    mulhsu x14,x21,x19  # raw 0x033aa733
    fsw f25,1616(x31)  # raw 0x659fa827
    rol x5,x0,x19  # raw 0x613012b3
    remw x29,x28,x29  # raw 0x03de6ebb
    amoor.d.aq x7,x29,(x31)  # raw 0x45dfb3af
    fcvt.d.s f10,f10  # raw 0x42050553
    div x28,x2,x25  # raw 0x03914e33
    clmulh x15,x16,x10  # raw 0x0aa837b3
    clmul x4,x28,x7  # raw 0x0a7e1233
    vle32ff.v v30,(x10)  # raw 0x03056f07
    roriw x22,x15,0x0  # raw 0x6007db1b
    fcvt.d.l f1,x15  # raw 0xd227f0d3
    clmul x16,x8,x15  # raw 0x0af41833
    amoswap.d.rl x13,x22,(x31)  # raw 0x0b6fb6af
    sraw x6,x15,x16  # raw 0x4107d33b
    bext x13,x7,x3  # raw 0x4833d6b3
    fcvt.lu.s x14,f23  # raw 0xc03bf753
    fcvt.wu.d x9,f17  # raw 0xc218f4d3
    csrrw x11,frm,x13  # raw 0x002695f3
    aes64im x20,x25  # raw 0x300c9a13
    vnmsac.vx v22,x5,v10  # raw 0xbea2eb57
    add x0,x7,x20  # raw 0x01438033
    amomax.d.aqrl x11,x6,(x31)  # raw 0xa66fb5af
    mul x21,x11,x21  # raw 0x03558ab3
    flt.d x21,f17,f18  # raw 0xa3289ad3
    aes64ds x10,x26,x17  # raw 0x3b1d0533
    sha512sum1 x16,x15  # raw 0x10579813
    amoxor.d.rl x24,x10,(x31)  # raw 0x22afbc2f
    xperm8 x18,x26,x22  # raw 0x296d4933
    rem x17,x17,x17  # raw 0x0318e8b3
    amoswap.d.aqrl x11,x13,(x31)  # raw 0x0edfb5af
    binv x24,x11,x23  # raw 0x69759c33
    xperm8 x19,x8,x16  # raw 0x290449b3
    sha512sig0 x15,x15  # raw 0x10679793
    xori x2,x15,135  # raw 0x0877c113
    amoswap.d.aqrl x1,x15,(x31)  # raw 0x0effb0af
    xperm8 x24,x18,x24  # raw 0x29894c33
    clmulh x22,x24,x27  # raw 0x0bbc3b33
    bset x26,x24,x16  # raw 0x290c1d33
    amomaxu.w x14,x26,(x31)  # raw 0xe1afa72f
    xperm4 x7,x26,x22  # raw 0x296d23b3
    amoand.d.aqrl x18,x20,(x31)  # raw 0x674fb92f
    bext x13,x21,x26  # raw 0x49aad6b3
    .word 0xfb909b7b  # .word 0xfb909b7b
    aes64im x12,x16  # raw 0x30081613
    aes64esm x1,x16,x16  # raw 0x370800b3
    sha512sum0 x2,x1  # raw 0x10409113
    bclr x14,x18,x12  # raw 0x48c91733
    vwsub.vv v2,v1,v20  # raw 0xce1a2157
    vmfeq.vv v23,v16,v16  # raw 0x63081bd7
    .word 0x01d736f3  # .word 0x01d736f3
    xperm4 x15,x15,x20  # raw 0x2947a7b3
    vwmacc.vv v19,v12,v6  # raw 0xf66629d7
    csrrs x20,mcause,x15  # raw 0x3427aa73
    packh x14,x19,x14  # raw 0x08e9f733
    rolw x15,x6,x8  # raw 0x608317bb
    amoxor.d.rl x7,x15,(x31)  # raw 0x22ffb3af
    sha256sum1 x10,x10  # raw 0x10151513
    fmul.d f20,f31,f0  # raw 0x120ffa53
    rem x18,x4,x7  # raw 0x02726933
    fcvt.wu.d x13,f5  # raw 0xc212f6d3
    andn x28,x13,x10  # raw 0x40a6fe33
    sll x11,x14,x11  # raw 0x00b715b3
    xperm4 x2,x2,x11  # raw 0x28b12133
    fsw f12,-432(x31)  # raw 0xe4cfa827
    binv x6,x7,x23  # raw 0x69739333
    sha256sum1 x14,x14  # raw 0x10171713
    remw x21,x14,x9  # raw 0x02976abb
    clmulh x13,x5,x21  # raw 0x0b52b6b3
    vwsubu.vv v16,v17,v2  # raw 0xcb112857
    fcvt.d.lu f17,x27  # raw 0xd23df8d3
    addi x27,x0,3  # raw 0x00300d93
bwd_2:
    fcvt.w.d x16,f17  # raw 0xc208f853
    remw x14,x14,x16  # raw 0x0307673b
    sha512sum0 x11,x11  # raw 0x10459593
    aes64ks1i x24,x16,0x1  # raw 0x31181c13
    fcvt.s.l f24,x11  # raw 0xd025fc53
    rorw x15,x11,x15  # raw 0x60f5d7bb
    addi x27,x27,-1  # raw 0xfffd8d93
    bne x27,x0,bwd_2  # -> 0x80002044; raw 0xfe0d92e3
    fcvt.l.s x25,f22  # raw 0xc02b7cd3
    remw x2,x2,x12  # raw 0x02c1613b
    csrrw x17,mhpmcounter13,x1  # raw 0xb0d098f3
    .word 0xfef5aaf3  # .word 0xfef5aaf3
    slti x24,x15,1  # raw 0x0017ac13
    .word 0xff45d4bf  # .word 0xff45d4bf
    vfwnmacc.vf v21,f3,v11  # raw 0xf6b1dad7
    amomax.w.rl x29,x15,(x31)  # raw 0xa2ffaeaf
    sha256sig0 x14,x21  # raw 0x102a9713
    fcvt.l.d x24,f11  # raw 0xc225fc53
    xperm8 x21,x21,x11  # raw 0x28bacab3
    sc.d.aq x23,x14,(x31)  # raw 0x1cefbbaf
    remuw x20,x8,x7  # raw 0x02747a3b
    fsgnjn.d f10,f0,f14  # raw 0x22e01553
    fcvt.l.d x27,f10  # raw 0xc2257dd3
    sha512sum0 x6,x6  # raw 0x10431313
    div x12,x6,x18  # raw 0x03234633
    amomax.w.rl x3,x26,(x31)  # raw 0xa3afa1af
    fcvt.l.d x24,f21  # raw 0xc22afc53
    clmul x28,x3,x3  # raw 0x0a319e33
    .word 0xfd54e273  # .word 0xfd54e273
    slliw x25,x11,0xd  # raw 0x00d59c9b
    amominu.w.aq x9,x25,(x31)  # raw 0xc59fa4af
    .word 0x01d85273  # .word 0x01d85273
    fdiv.d f16,f23,f28  # raw 0x1bcbf853
    bext x4,x28,x0  # raw 0x480e5233
    csrrw x14,fflags,x3  # raw 0x00119773
    .word 0xfeea7f57  # .word 0xfeea7f57
    bclr x23,x14,x7  # raw 0x48771bb3
    csrrw x18,uscratch,x28  # raw 0x040e1973
    sha512sum1 x24,x15  # raw 0x10579c13
    bclr x6,x18,x13  # raw 0x48d91333
    .word 0xfc008d1f  # .word 0xfc008d1f
    bset x9,x3,x13  # raw 0x28d194b3
    sha256sig0 x29,x6  # raw 0x10231e93
    remu x12,x24,x6  # raw 0x026c7633
    aes64es x26,x7,x23  # raw 0x33738d33
    fsd f23,8(x31)  # raw 0x017fb427
    fcvt.s.l f3,x12  # raw 0xd02671d3
    xperm8 x11,x11,x26  # raw 0x29a5c5b3
    fmv.d.x f18,x6  # raw 0xf2030953
    bset x24,x29,x26  # raw 0x29ae9c33
    sb x15,-538(x31)  # raw 0xdeff8323
    vwmulsu.vv v2,v19,v4,v0.t  # raw 0xe9322157
    rori x18,x24,0x0  # raw 0x600c5913
    rolw x23,x17,x18  # raw 0x61289bbb
    bclr x12,x23,x28  # raw 0x49cb9633
    fcvt.s.lu f26,x28  # raw 0xd03e7d53
    vfwcvt.xu.f.v v29,v26  # raw 0x4ba41ed7
    bset x3,x23,x18  # raw 0x292b91b3
    sc.w.rl x8,x10,(x31)  # raw 0x1aafa42f
    div x26,x18,x21  # raw 0x03594d33
    .word 0xfe73fd57  # .word 0xfe73fd57
    .word 0xffef06ab  # .word 0xffef06ab
    orn x24,x25,x25  # raw 0x419cec33
    sha256sig1 x3,x3  # raw 0x10319193
    xperm4 x26,x18,x26  # raw 0x29a92d33
    sd x18,-1512(x31)  # raw 0xa12fbc23
    fclass.d x29,f23  # raw 0xe20b9ed3
    remw x6,x3,x3  # raw 0x0231e33b
    orn x19,x1,x6  # raw 0x4060e9b3
    clmulh x25,x19,x15  # raw 0x0af9bcb3
    divw x12,x19,x12  # raw 0x02c9c63b
    rol x14,x19,x14  # raw 0x60e99733
    fcvt.lu.s x11,f3  # raw 0xc031f5d3
    sha256sig1 x0,x25  # raw 0x103c9013
    vsra.vv v2,v30,v21,v0.t  # raw 0xa5ea8157
    xor x20,x11,x25  # raw 0x0195ca33
    amoswap.w x4,x28,(x31)  # raw 0x09cfa22f
    amoswap.w.aq x26,x1,(x31)  # raw 0x0c1fad2f
    clmul x27,x26,x26  # raw 0x0bad1db3
    amoor.d.aqrl x6,x28,(x31)  # raw 0x47cfb32f
    ror x3,x26,x27  # raw 0x61bd51b3
    clmul x25,x27,x28  # raw 0x0bcd9cb3
    divw x5,x25,x6  # raw 0x026cc2bb
    blt x20,x5,fwd_8  # -> 0x800021a4; raw 0x005a4a63
    subw x17,x21,x25  # raw 0x419a88bb
    rorw x17,x6,x11  # raw 0x60b358bb
    aes64ks2 x26,x3,x25  # raw 0x7f918d33
    fcvt.d.lu f21,x3  # raw 0xd231fad3
fwd_8:
    clmulh x3,x26,x3  # raw 0x0a3d31b3
    bset x8,x5,x25  # raw 0x29929433
    .word 0xffddc6bf  # .word 0xffddc6bf
    .word 0xfdaf278b  # .word 0xfdaf278b
    vand.vx v14,v1,x5,v0.t  # raw 0x2412c757
    andi x29,x16,-469  # raw 0xe2b87e93
    amominu.d.aq x10,x16,(x31)  # raw 0xc50fb52f
    .word 0xff7ac9f7  # .word 0xff7ac9f7
    divw x27,x19,x27  # raw 0x03b9cdbb
    sc.d.aqrl x21,x28,(x31)  # raw 0x1fcfbaaf
    fsgnjn.d f10,f3,f21  # raw 0x23519553
    orn x16,x15,x29  # raw 0x41d7e833
    mulw x20,x20,x22  # raw 0x036a0a3b
    pack x19,x22,x25  # raw 0x099b49b3
    fcvt.s.lu f18,x16  # raw 0xd0387953
    fcvt.l.d x1,f10  # raw 0xc22570d3
    pack x2,x20,x29  # raw 0x09da4133
    divu x12,x2,x25  # raw 0x03915633
    vfwadd.wf v31,v24,f21,v0.t  # raw 0xd18adfd7
    andn x3,x3,x3  # raw 0x4031f1b3
    amoxor.w.rl x19,x7,(x31)  # raw 0x227fa9af
    vsll.vi v8,v16,31  # raw 0x970fb457
    vmv.s.x v29,x28  # raw 0x420e6ed7
    fcvt.l.s x4,f10  # raw 0xc0257253
    clmul x0,x15,x15  # raw 0x0af79033
    fcvt.l.s x11,f26  # raw 0xc02d75d3
    xperm4 x10,x2,x10  # raw 0x28a12533
    ror x17,x6,x6  # raw 0x606358b3
    clmulh x18,x2,x6  # raw 0x0a613933
    amoor.d.aqrl x21,x17,(x31)  # raw 0x471fbaaf
    mulw x28,x10,x17  # raw 0x03150e3b
    fsgnjn.d f16,f26,f25  # raw 0x239d1853
    pack x20,x10,x27  # raw 0x09b54a33
    sllw x11,x28,x13  # raw 0x00de15bb
    sha512sig0 x22,x13  # raw 0x10669b13
    csrrw x27,frm,x18  # raw 0x00291df3
    fnmsub.d f11,f5,f29,f15  # raw 0x7bd2f5cb
    .word 0xfd3b2373  # .word 0xfd3b2373
    amomax.w x19,x19,(x31)  # raw 0xa13fa9af
    fcvt.s.l f2,x22  # raw 0xd02b7153
    csrrc x26,mhpmcounter22,x7  # raw 0xb163bd73
    binv x10,x27,x7  # raw 0x687d9533
    fmv.d.x f14,x7  # raw 0xf2038753
    xperm8 x0,x10,x5  # raw 0x28554033
    fcvt.lu.s x19,f14  # raw 0xc03779d3
    divu x24,x5,x13  # raw 0x02d2dc33
    fsw f14,228(x31)  # raw 0x0eefa227
    ror x22,x24,x13  # raw 0x60dc5b33
    sha256sig1 x12,x25  # raw 0x103c9613
    remw x2,x12,x12  # raw 0x02c6613b
    rem x21,x21,x21  # raw 0x035aeab3
    .word 0xfc6b2d73  # .word 0xfc6b2d73
    vslidedown.vi v10,v29,8  # raw 0x3fd43557
    rolw x0,x2,x12  # raw 0x60c1103b
    vfredusum.vs v3,v12,v11,v0.t  # raw 0x04c591d7
    .word 0x010a5f73  # .word 0x010a5f73
    amoor.w.aq x10,x9,(x31)  # raw 0x449fa52f
    fcvt.l.s x19,f14  # raw 0xc02779d3
    orn x16,x11,x16  # raw 0x4105e833
    fmul.d f27,f27,f27  # raw 0x13bdfdd3
    sha256sum0 x15,x17  # raw 0x10089793
    lui x25,0x29f  # raw 0x0029fcb7
    addiw x25,x25,-341  # raw 0xeabc8c9b
    slli x25,x25,0x10  # raw 0x010c9c93
    addi x25,x25,1808  # raw 0x710c8c93
    aes64dsm x8,x16,x8  # raw 0x3e880433
    fmax.d f13,f27,f13  # raw 0x2add96d3
    amoand.d x14,x15,(x31)  # raw 0x60ffb72f
    vor.vx v1,v6,x17  # raw 0x2a68c0d7
    fmv.x.d x14,f13  # raw 0xe2068753
    aes64im x11,x28  # raw 0x300e1593
    roriw x21,x11,0x15  # raw 0x6155da9b
    amoand.w x2,x9,(x31)  # raw 0x609fa12f
    clmulh x23,x0,x9  # raw 0x0a903bb3
    xperm8 x12,x15,x17  # raw 0x2917c633
    bclr x7,x2,x20  # raw 0x494113b3
    fsw f27,-1092(x31)  # raw 0xbbbfae27
    sha256sig1 x10,x17  # raw 0x10389513
    xnor x18,x7,x11  # raw 0x40b3c933
    fcvt.s.lu f30,x2  # raw 0xd0317f53
    amoor.d x9,x7,(x31)  # raw 0x407fb4af
    xperm4 x4,x18,x7  # raw 0x28792233
    amominu.d.aq x12,x10,(x31)  # raw 0xc4afb62f
    amoand.w.aq x20,x9,(x31)  # raw 0x649faa2f
    xnor x14,x1,x20  # raw 0x4140c733
    remu x22,x12,x18  # raw 0x03267b33
    srlw x13,x13,x25  # raw 0x0196d6bb
    rorw x6,x19,x6  # raw 0x6069d33b
    amoor.d.aq x11,x11,(x31)  # raw 0x44bfb5af
    clmul x0,x1,x13  # raw 0x0ad09033
    remu x1,x11,x25  # raw 0x0395f0b3
    bclr x1,x1,x0  # raw 0x480090b3
    sha256sig1 x20,x16  # raw 0x10381a13
    bset x18,x17,x16  # raw 0x29089933
    csrrc x25,htinst,x25  # raw 0x64acbcf3
    amoadd.d.aq x24,x25,(x31)  # raw 0x059fbc2f
    .word 0xfe1d6a73  # .word 0xfe1d6a73
    amomin.w.aq x26,x24,(x31)  # raw 0x858fad2f
    fcvt.lu.d x8,f19  # raw 0xc239f453
    fsw f26,816(x31)  # raw 0x33afa827
    binv x12,x26,x11  # raw 0x68bd1633
    fcvt.s.l f30,x8  # raw 0xd0247f53
    add x7,x7,x24  # raw 0x018383b3
    sha256sig1 x25,x25  # raw 0x103c9c93
    aes64esm x18,x8,x8  # raw 0x36840933
    aes64es x28,x28,x18  # raw 0x332e0e33
    sha256sig1 x20,x2  # raw 0x10311a13
    amoand.d x5,x9,(x31)  # raw 0x609fb2af
    amoswap.d.aq x21,x21,(x31)  # raw 0x0d5fbaaf
    sha512sum0 x23,x5  # raw 0x10429b93
    sc.d x29,x5,(x31)  # raw 0x185fbeaf
    andn x25,x26,x29  # raw 0x41dd7cb3
    mulhsu x9,x9,x5  # raw 0x0254a4b3
    clmulh x18,x5,x21  # raw 0x0b52b933
    divuw x26,x9,x25  # raw 0x0394dd3b
    binv x19,x25,x27  # raw 0x69bc99b3
    vl8re8.v v30,(x6)  # raw 0xe2830f07
    fsgnj.d f0,f10,f5  # raw 0x22550053
    fsw f23,100(x31)  # raw 0x077fa227
    remuw x10,x10,x6  # raw 0x0265753b
    xperm8 x23,x15,x24  # raw 0x2987cbb3
    vsetivli x19,25,e8,m2,tu,mu  # raw 0xc01cf9d7
    amoand.w.rl x18,x15,(x31)  # raw 0x62ffa92f
    srai x7,x7,0x36  # raw 0x4363d393
    amomaxu.d x24,x12,(x31)  # raw 0xe0cfbc2f
    fcvt.d.l f24,x24  # raw 0xd22c7c53
    srai x0,x18,0x3e  # raw 0x43e95013
    sraw x27,x8,x27  # raw 0x41b45dbb
    amoadd.d.rl x4,x25,(x31)  # raw 0x039fb22f
    srl x16,x4,x23  # raw 0x01725833
    binv x5,x13,x20  # raw 0x694692b3
    aes64ks1i x26,x13,0x4  # raw 0x31469d13
    fmul.d f24,f5,f27  # raw 0x13b2fc53
    amoxor.w x21,x5,(x31)  # raw 0x205faaaf
    fcvt.l.s x22,f6  # raw 0xc0237b53
    csrrw x25,frm,x25  # raw 0x002c9cf3
    .word 0x01345457  # .word 0x01345457
    add x8,x10,x8  # raw 0x00850433
    feq.d x24,f1,f24  # raw 0xa380ac53
    sha256sum0 x15,x4  # raw 0x10021793
    flt.d x15,f13,f25  # raw 0xa39697d3
    vl8re16.v v11,(x26)  # raw 0xe28d5587
    vsse16.v v20,(x19),x29  # raw 0x0bd9da27
    mul x9,x15,x9  # raw 0x029784b3
    div x20,x28,x21  # raw 0x035e4a33
    vwmacc.vv v4,v30,v26  # raw 0xf7af2257
    fmv.x.d x4,f6  # raw 0xe2030253
    .word 0xfb3cff73  # .word 0xfb3cff73
    vloxei32.v v27,(x27),v1  # raw 0x0e1ded87
    .word 0x00eb857f  # .word 0x00eb857f
    vsoxei32.v v17,(x23),v14,v0.t  # raw 0x0cebe8a7
    sha256sig1 x6,x21  # raw 0x103a9313
    mulw x1,x12,x12  # raw 0x02c600bb
    divuw x28,x6,x3  # raw 0x02335e3b
    .word 0x00f2b9f3  # .word 0x00f2b9f3
    sha256sig0 x11,x11  # raw 0x10259593
    vfwnmsac.vv v24,v5,v8,v0.t  # raw 0xfc829c57
    vnclip.wx v6,v15,x11,v0.t  # raw 0xbcf5c357
    divu x2,x8,x8  # raw 0x02845133
    divu x5,x1,x28  # raw 0x03c0d2b3
    .word 0x0198ca67  # .word 0x0198ca67
    rol x24,x16,x11  # raw 0x60b81c33
    mulhu x14,x5,x14  # raw 0x02e2b733
    amoand.d x3,x24,(x31)  # raw 0x618fb1af
    amominu.w.aqrl x20,x3,(x31)  # raw 0xc63faa2f
    orn x1,x15,x20  # raw 0x4147e0b3
    pack x23,x1,x20  # raw 0x0940cbb3
    xnor x24,x1,x24  # raw 0x4180cc33
    aes64ks2 x5,x23,x14  # raw 0x7eeb82b3
    clmul x4,x23,x12  # raw 0x0acb9233
    rolw x24,x19,x24  # raw 0x61899c3b
    remuw x13,x13,x19  # raw 0x0336f6bb
    clmul x4,x13,x1  # raw 0x0a169233
    fsw f26,-1996(x31)  # raw 0x83afaa27
    auipc x3,0xe9dc8  # raw 0xe9dc8197
    bge x22,x3,fwd_9  # -> 0x80002470; raw 0x003b5863
    fence.i  # raw 0x0000100f
    csrrsi x25,vsip,31  # raw 0x244fecf3
    csrrw x17,frm,x18  # raw 0x002918f3
fwd_9:
    clmul x13,x16,x4  # raw 0x0a4816b3
    vcompress.vm v18,v15,v15  # raw 0x5ef7a957
    sw x18,348(x31)  # raw 0x152fae23
    .word 0xfb2602f3  # .word 0xfb2602f3
    fmv.x.d x12,f26  # raw 0xe20d0653
    remw x5,x12,x5  # raw 0x025662bb
    rol x2,x12,x14  # raw 0x60e61133
    sc.d.aq x20,x18,(x31)  # raw 0x1d2fba2f
    .word 0xff0670e7  # .word 0xff0670e7
    clmulh x10,x10,x18  # raw 0x0b253533
    fsw f23,1684(x31)  # raw 0x697faa27
    .word 0xfba9f683  # .word 0xfba9f683
    or x24,x8,x5  # raw 0x00546c33
    amoor.w.rl x6,x8,(x31)  # raw 0x428fa32f
    divuw x29,x5,x29  # raw 0x03d2debb
    sd x5,-1096(x31)  # raw 0xba5fbc23
    amoor.d.rl x2,x6,(x31)  # raw 0x426fb12f
    sc.d.aqrl x23,x23,(x31)  # raw 0x1f7fbbaf
    aes64ks1i x10,x2,0x4  # raw 0x31411513
    xperm8 x5,x17,x8  # raw 0x2888c2b3
    remw x21,x21,x17  # raw 0x031aeabb
    pack x11,x13,x24  # raw 0x0986c5b3
    or x9,x9,x1  # raw 0x0014e4b3
    xnor x13,x1,x6  # raw 0x4060c6b3
    sha256sum0 x5,x9  # raw 0x10049293
    csrrw x6,frm,x29  # raw 0x002e9373
    ror x15,x15,x5  # raw 0x6057d7b3
    amoand.d.rl x1,x1,(x31)  # raw 0x621fb0af
    bne x1,x24,fwd_10  # -> 0x800024f4; raw 0x01809a63
    rem x29,x29,x12  # raw 0x02ceeeb3
    fcvt.s.l f22,x29  # raw 0xd02efb53
    fsgnjx.d f14,f5,f22  # raw 0x2362a753
    .word 0x0203cd67  # .word 0x0203cd67
fwd_10:
    csrrs x3,utvec,x8  # raw 0x005421f3
    packh x4,x24,x4  # raw 0x084c7233
    clmulh x7,x28,x29  # raw 0x0bde33b3
    amoadd.w.aq x18,x3,(x31)  # raw 0x043fa92f
    orn x26,x4,x29  # raw 0x41d26d33
    addw x13,x3,x3  # raw 0x003186bb
    amomax.d.rl x11,x4,(x31)  # raw 0xa24fb5af
    mul x2,x7,x13  # raw 0x02d38133
    clmulh x6,x2,x9  # raw 0x0a913333
    vs1r.v v12,(x26)  # raw 0x028d0627
    bclr x29,x26,x18  # raw 0x492d1eb3
    fcvt.s.l f11,x13  # raw 0xd026f5d3
    xperm8 x23,x29,x6  # raw 0x286ecbb3
    xperm8 x11,x23,x3  # raw 0x283bc5b3
    remu x28,x28,x29  # raw 0x03de7e33
    remu x19,x21,x28  # raw 0x03caf9b3
    xperm8 x11,x23,x4  # raw 0x284bc5b3
    vse64.v v15,(x28),v0.t  # raw 0x000e77a7
    amominu.w.aq x16,x7,(x31)  # raw 0xc47fa82f
    rori x20,x5,0x1  # raw 0x6012da13
    vfmax.vv v16,v9,v30  # raw 0x1a9f1857
    .word 0xfd9ba4f3  # .word 0xfd9ba4f3
    xperm8 x26,x15,x17  # raw 0x2917cd33
    amomax.d.aqrl x1,x1,(x31)  # raw 0xa61fb0af
    lui x16,0x786f  # raw 0x0786f837
    addiw x16,x16,43  # raw 0x02b8081b
    slli x16,x16,0xc  # raw 0x00c81813
    addi x16,x16,-702  # raw 0xd4280813
    packw x22,x16,x11  # raw 0x08b84b3b
    fcvt.l.s x2,f23  # raw 0xc02bf153
    divw x24,x23,x8  # raw 0x028bcc3b
    amomin.w x15,x6,(x31)  # raw 0x806fa7af
    amoadd.w.aq x9,x15,(x31)  # raw 0x04ffa4af
    orn x29,x9,x15  # raw 0x40f4eeb3
    xnor x5,x9,x5  # raw 0x4054c2b3
    fsw f1,1320(x31)  # raw 0x521fa427
    vfwadd.vv v16,v25,v12,v0.t  # raw 0xc1961857
    orn x21,x21,x5  # raw 0x405aeab3
    remw x2,x21,x9  # raw 0x029ae13b
    fsw f6,956(x31)  # raw 0x3a6fae27
    clmulh x6,x28,x9  # raw 0x0a9e3333
    fcvt.l.d x19,f14  # raw 0xc22779d3
    vfwcvt.x.f.v v27,v8,v0.t  # raw 0x48849dd7
    fmadd.d f27,f14,f8,f21  # raw 0xaa877dc3
    fcvt.d.l f30,x5  # raw 0xd222ff53
    divw x27,x21,x21  # raw 0x035acdbb
    aes64es x16,x19,x7  # raw 0x32798833
    pack x5,x16,x19  # raw 0x093842b3
    csrrw x18,fflags,x5  # raw 0x00129973
    aes64esm x0,x22,x22  # raw 0x376b0033
    bclr x7,x2,x18  # raw 0x492113b3
    packw x27,x27,x20  # raw 0x094dcdbb
    fsw f13,-720(x31)  # raw 0xd2dfa827
    .word 0x003f726b  # .word 0x003f726b
    vwadd.vv v22,v9,v17,v0.t  # raw 0xc498ab57
    aes64dsm x6,x12,x12  # raw 0x3ec60333
    slliw x18,x29,0x0  # raw 0x000e991b
    sha512sig1 x17,x6  # raw 0x10731893
    subw x28,x18,x14  # raw 0x40e90e3b
    roriw x24,x17,0x0  # raw 0x6008dc1b
    bclr x13,x28,x14  # raw 0x48ee16b3
    fsw f0,1596(x31)  # raw 0x620fae27
    andn x11,x17,x13  # raw 0x40d8f5b3
    fsw f23,-1796(x31)  # raw 0x8f7fae27
    rorw x10,x13,x28  # raw 0x61c6d53b
    addi x19,x9,-209  # raw 0xf2f48993
    fmul.d f16,f31,f23  # raw 0x137ff853
    rori x22,x10,0x0  # raw 0x60055b13
    fsub.d f31,f4,f31  # raw 0x0bf27fd3
    pack x6,x12,x4  # raw 0x08464333
    clmul x17,x22,x13  # raw 0x0adb18b3
    sraw x20,x17,x6  # raw 0x4068da3b
    amoswap.w.rl x8,x12,(x31)  # raw 0x0acfa42f
    fcvt.s.lu f1,x12  # raw 0xd03670d3
    xperm4 x20,x20,x8  # raw 0x288a2a33
    fmax.d f11,f0,f26  # raw 0x2ba015d3
    csrrc x0,vstval,x28  # raw 0x243e3073
    xperm8 x8,x28,x21  # raw 0x295e4433
    aes64esm x25,x25,x13  # raw 0x36dc8cb3
    amoand.w.aqrl x20,x13,(x31)  # raw 0x66dfaa2f
    amomaxu.w.aq x18,x3,(x31)  # raw 0xe43fa92f
    fsqrt.d f3,f5  # raw 0x5a02f1d3
    divw x24,x1,x25  # raw 0x0390cc3b
    fcvt.l.s x5,f5  # raw 0xc022f2d3
    bext x14,x3,x22  # raw 0x4961d733
    divuw x0,x7,x0  # raw 0x0203d03b
    sha512sig0 x28,x22  # raw 0x106b1e13
    divu x15,x29,x29  # raw 0x03ded7b3
    rori x13,x13,0x24  # raw 0x6246d693
    sha512sum0 x1,x1  # raw 0x10409093
    sha512sig1 x0,x22  # raw 0x107b1013
    amoswap.d.rl x3,x29,(x31)  # raw 0x0bdfb1af
    rolw x5,x3,x11  # raw 0x60b192bb
    aes64ds x24,x3,x24  # raw 0x3b818c33
    packh x6,x20,x16  # raw 0x090a7333
    fnmsub.d f26,f3,f6,f4  # raw 0x2261fd4b
    pack x9,x9,x15  # raw 0x08f4c4b3
    xperm8 x20,x20,x9  # raw 0x289a4a33
    .word 0xfc22fc73  # .word 0xfc22fc73
    amoswap.w.aqrl x16,x16,(x31)  # raw 0x0f0fa82f
    rem x28,x9,x6  # raw 0x0264ee33
    fcvt.s.l f8,x16  # raw 0xd0287453
    fcvt.d.lu f23,x16  # raw 0xd2387bd3
    srl x2,x28,x20  # raw 0x014e5133
    clmulh x17,x16,x13  # raw 0x0ad838b3
    vse8.v v7,(x15),v0.t  # raw 0x000783a7
    .word 0x018b955b  # .word 0x018b955b
    roriw x3,x3,0x4  # raw 0x6041d19b
    amoor.d.aq x25,x2,(x31)  # raw 0x442fbcaf
    sha256sum0 x20,x2  # raw 0x10011a13
    fcvt.l.s x25,f20  # raw 0xc02a7cd3
    rori x11,x20,0x15  # raw 0x615a5593
    fsqrt.d f10,f23  # raw 0x5a0bf553
    rori x21,x17,0x0  # raw 0x6008da93
    fcvt.d.lu f13,x19  # raw 0xd239f6d3
    aes64es x17,x16,x29  # raw 0x33d808b3
    vwadd.wv v5,v28,v14  # raw 0xd7c722d7
    sh x17,308(x31)  # raw 0x131f9a23
    sha512sum1 x22,x12  # raw 0x10561b13
    sha512sig0 x29,x12  # raw 0x10661e93
    andn x11,x12,x12  # raw 0x40c675b3
    clmul x21,x12,x29  # raw 0x0bd61ab3
    vmsif.m v17,v25,v0.t  # raw 0x5191a8d7
    clmul x16,x21,x22  # raw 0x0b6a9833
    .word 0xff2ba7df  # .word 0xff2ba7df
    clmul x15,x21,x20  # raw 0x0b4a97b3
    fcvt.lu.s x14,f8  # raw 0xc0347753
    fclass.d x27,f8  # raw 0xe2041dd3
    sha256sum0 x26,x22  # raw 0x100b1d13
    mulhsu x15,x7,x15  # raw 0x02f3a7b3
    div x10,x3,x2  # raw 0x0221c533
    vle64.v v20,(x27)  # raw 0x020dfa07
    fcvt.s.lu f25,x26  # raw 0xd03d7cd3
    fcvt.lu.s x10,f2  # raw 0xc0317553
    clmulh x29,x21,x25  # raw 0x0b9abeb3
    feq.d x22,f13,f29  # raw 0xa3d6ab53
    csrrc x5,hedeleg,x21  # raw 0x602ab2f3
    bclr x1,x0,x5  # raw 0x485010b3
    mulhu x15,x29,x22  # raw 0x036eb7b3
    fcvt.l.s x9,f24  # raw 0xc02c74d3
    vxor.vv v22,v29,v12,v0.t  # raw 0x2dd60b57
    fadd.d f20,f13,f8  # raw 0x0286fa53
    mulhsu x11,x3,x15  # raw 0x02f1a5b3
    divuw x26,x26,x11  # raw 0x02bd5d3b
    packh x28,x4,x28  # raw 0x09c27e33
    mulw x13,x14,x28  # raw 0x03c706bb
    fsgnjn.d f11,f29,f13  # raw 0x22de95d3
    ror x17,x25,x17  # raw 0x611cd8b3
    .word 0xfba1fc5b  # .word 0xfba1fc5b
    sha512sig1 x8,x12  # raw 0x10761413
    packh x18,x17,x17  # raw 0x0918f933
    packh x27,x4,x25  # raw 0x09927db3
    fcvt.s.lu f5,x4  # raw 0xd03272d3
    .word 0xfcf8df0f  # .word 0xfcf8df0f
    xperm8 x25,x24,x8  # raw 0x288c4cb3
    clmul x29,x27,x25  # raw 0x0b9d9eb3
    fadd.d f1,f13,f11  # raw 0x02b6f0d3
    vsra.vx v11,v27,x15  # raw 0xa7b7c5d7
    fsw f5,-1512(x31)  # raw 0xa05fac27
    fcvt.w.d x21,f0  # raw 0xc2007ad3
    remuw x0,x25,x27  # raw 0x03bcf03b
    remw x8,x25,x24  # raw 0x038ce43b
    div x14,x29,x24  # raw 0x038ec733
    clmulh x2,x2,x14  # raw 0x0ae13133
    fcvt.d.lu f15,x24  # raw 0xd23c77d3
    div x22,x7,x10  # raw 0x02a3cb33
    sh x7,642(x31)  # raw 0x287f9123
    fcvt.lu.s x21,f12  # raw 0xc0367ad3
    fcvt.l.d x1,f9  # raw 0xc224f0d3
    remuw x15,x28,x25  # raw 0x039e77bb
    clmul x23,x21,x15  # raw 0x0afa9bb3
    xnor x6,x1,x15  # raw 0x40f0c333
    sha256sig0 x26,x6  # raw 0x10231d13
    sraw x22,x15,x6  # raw 0x4067db3b
    fmv.x.d x5,f2  # raw 0xe20102d3
    csrrw x15,frm,x15  # raw 0x002797f3
    mulhsu x3,x3,x26  # raw 0x03a1a1b3
    bge x22,x1,fwd_11  # -> 0x800027dc; raw 0x021b5263
    srlw x13,x3,x5  # raw 0x0051d6bb
    pack x20,x13,x3  # raw 0x0836ca33
    rorw x8,x20,x20  # raw 0x614a543b
    xperm4 x11,x5,x13  # raw 0x28d2a5b3
    clmul x2,x9,x23  # raw 0x0b749133
    orn x7,x18,x13  # raw 0x40d963b3
    aes64ks1i x10,x7,0x7  # raw 0x31739513
    fnmsub.d f24,f21,f15,f13  # raw 0x6afafc4b
fwd_11:
    mulhu x12,x7,x22  # raw 0x0363b633
    vl8re32.v v5,(x14)  # raw 0xe2876287
    xperm4 x6,x12,x23  # raw 0x29762333
    slliw x11,x4,0x0  # raw 0x0002159b
    amomaxu.d x20,x27,(x31)  # raw 0xe1bfba2f
    sh x27,-280(x31)  # raw 0xefbf9423
    vnsra.wx v12,v21,x16  # raw 0xb7584657
    slliw x15,x27,0x7  # raw 0x007d979b
    fsub.d f11,f6,f26  # raw 0x0ba375d3
    sraiw x4,x20,0x1c  # raw 0x41ca521b
    xnor x6,x23,x18  # raw 0x412bc333
    .word 0xfc42dbf3  # .word 0xfc42dbf3
    vsrl.vi v20,v1,30,v0.t  # raw 0xa01f3a57
    fsgnjx.d f17,f26,f0  # raw 0x220d28d3
    clmulh x25,x25,x6  # raw 0x0a6cbcb3
    sha256sig1 x29,x25  # raw 0x103c9e93
    csrrc x27,hgeip,x29  # raw 0xe12ebdf3
    fsqrt.d f31,f22  # raw 0x5a0b7fd3
    divuw x25,x23,x18  # raw 0x032bdcbb
    fcvt.d.l f19,x20  # raw 0xd22a79d3
    remw x19,x1,x27  # raw 0x03b0e9bb
    csrrs x24,mhpmcounter13,x13  # raw 0xb0d6ac73
    sd x3,408(x31)  # raw 0x183fbc23
    rolw x14,x23,x7  # raw 0x607b973b
    fcvt.lu.s x3,f22  # raw 0xc03b71d3
    amoadd.w.aq x17,x14,(x31)  # raw 0x04efa8af
    fmv.d.x f8,x17  # raw 0xf2088453
    fmv.d.x f11,x14  # raw 0xf20705d3
    fcvt.s.lu f7,x17  # raw 0xd038f3d3
    sha256sig0 x9,x11  # raw 0x10259493
    mul x8,x9,x24  # raw 0x03848433
    fcvt.lu.s x11,f8  # raw 0xc03475d3
    fcvt.s.d f7,f8  # raw 0x401473d3
    bclr x29,x11,x13  # raw 0x48d59eb3
    clmul x21,x4,x29  # raw 0x0bd21ab3
    sllw x5,x20,x14  # raw 0x00ea12bb
    csrrw x17,mie,x5  # raw 0x304298f3
    rori x24,x5,0x8  # raw 0x6082dc13
    fsw f19,-1804(x31)  # raw 0x8f3faa27
    fcvt.s.lu f8,x16  # raw 0xd0387453
    csrrw x16,fflags,x16  # raw 0x00181873
    rolw x20,x24,x16  # raw 0x610c1a3b
    packw x14,x14,x12  # raw 0x08c7473b
    srai x25,x14,0x26  # raw 0x42675c93
    vmsltu.vx v4,v10,x17  # raw 0x6aa8c257
    rorw x26,x18,x12  # raw 0x60c95d3b
    xperm4 x4,x19,x21  # raw 0x2959a233
    binv x3,x19,x14  # raw 0x68e991b3
    bset x11,x24,x19  # raw 0x293c15b3
    vwadd.vv v11,v5,v4,v0.t  # raw 0xc45225d7
    aes64ds x3,x3,x14  # raw 0x3ae181b3
    sha256sum1 x2,x6  # raw 0x10131113
    clmul x21,x17,x2  # raw 0x0a289ab3
    amoxor.d.rl x10,x2,(x31)  # raw 0x222fb52f
    rol x15,x21,x15  # raw 0x60fa97b3
    fle.d x6,f11,f24  # raw 0xa3858353
    fcvt.l.s x26,f11  # raw 0xc025fd53
    clmul x11,x6,x10  # raw 0x0aa315b3
    packh x9,x11,x23  # raw 0x0975f4b3
    aes64im x20,x2  # raw 0x30011a13
    bext x4,x9,x20  # raw 0x4944d233
    binv x0,x4,x20  # raw 0x69421033
    clmul x1,x20,x0  # raw 0x0a0a10b3
    bclr x6,x2,x2  # raw 0x48211333
    amomax.d x26,x23,(x31)  # raw 0xa17fbd2f
    xor x27,x26,x19  # raw 0x013d4db3
    xperm8 x20,x20,x21  # raw 0x295a4a33
    clmul x13,x27,x23  # raw 0x0b7d96b3
    sha256sum1 x11,x26  # raw 0x101d1593
    vfncvt.x.f.w v2,v31,v0.t  # raw 0x49f89157
    clmul x26,x9,x14  # raw 0x0ae49d33
    .word 0x004e7a67  # .word 0x004e7a67
    bext x22,x26,x0  # raw 0x480d5b33
    clmulh x24,x26,x24  # raw 0x0b8d3c33
    sh x26,-1946(x31)  # raw 0x87af9323
    .word 0xffb105f3  # .word 0xffb105f3
    clmulh x20,x26,x20  # raw 0x0b4d3a33
    sraiw x14,x11,0x6  # raw 0x4065d71b
    vmslt.vx v18,v7,x24,v0.t  # raw 0x6c7c4957
    bext x10,x20,x3  # raw 0x483a5533
    sha256sum1 x25,x10  # raw 0x10151c93
    mul x5,x10,x14  # raw 0x02e502b3
    sha512sig1 x20,x10  # raw 0x10751a13
    pack x23,x28,x5  # raw 0x085e4bb3
    .word 0xffcf540b  # .word 0xffcf540b
    divuw x11,x23,x25  # raw 0x039bd5bb
    addw x8,x18,x11  # raw 0x00b9043b
    .word 0xffaee073  # .word 0xffaee073
    vle64ff.v v30,(x11),v0.t  # raw 0x0105ff07
    clmulh x10,x23,x1  # raw 0x0a1bb533
    clmulh x6,x26,x22  # raw 0x0b6d3333
    rorw x25,x21,x26  # raw 0x61aadcbb
    sha256sig0 x27,x27  # raw 0x102d9d93
    div x8,x9,x27  # raw 0x03b4c433
    amomin.w.aq x23,x26,(x31)  # raw 0x85afabaf
    csrrc x16,0x34b,x20  # raw 0x34ba3873
    fcvt.l.s x17,f12  # raw 0xc02678d3
    fcvt.lu.s x8,f6  # raw 0xc0337453
    csrrw x9,frm,x9  # raw 0x002494f3
    divuw x19,x19,x29  # raw 0x03d9d9bb
    bgeu x11,x25,fwd_12  # -> 0x80002980; raw 0x0195fa63
    sha256sum0 x1,x9  # raw 0x10049093
    sllw x10,x10,x9  # raw 0x0095153b
    fence.i  # raw 0x0000100f
    clmul x6,x29,x8  # raw 0x0a8e9333
fwd_12:
    amomaxu.w.rl x13,x7,(x31)  # raw 0xe27fa6af
    aes64ks1i x25,x3,0x4  # raw 0x31419c93
    vminu.vx v23,v4,x8  # raw 0x12444bd7
    vor.vx v12,v27,x11,v0.t  # raw 0x29b5c657
    csrrw x21,frm,x14  # raw 0x00271af3
    .word 0xff0d6c73  # .word 0xff0d6c73
    bext x29,x12,x13  # raw 0x48d65eb3
    clmulh x3,x24,x29  # raw 0x0bdc31b3
    aes64es x27,x18,x27  # raw 0x33b90db3
    amomaxu.w x8,x26,(x31)  # raw 0xe1afa42f
    rori x4,x18,0x17  # raw 0x61795213
    roriw x22,x2,0xe  # raw 0x60e15b1b
    csrrw x7,fflags,x7  # raw 0x001393f3
    fsgnjx.d f13,f9,f6  # raw 0x2264a6d3
    clmul x12,x7,x29  # raw 0x0bd39633
    binv x5,x7,x12  # raw 0x68c392b3
    rolw x29,x3,x5  # raw 0x60519ebb
    remuw x25,x5,x25  # raw 0x0392fcbb
    clmulh x24,x5,x29  # raw 0x0bd2bc33
    amomin.d.rl x5,x5,(x31)  # raw 0x825fb2af
    sha512sum1 x15,x14  # raw 0x10571793
    rori x20,x15,0x21  # raw 0x6217da13
    clmulh x13,x18,x15  # raw 0x0af936b3
    amoswap.w.rl x18,x20,(x31)  # raw 0x0b4fa92f
    amomin.d.aq x25,x20,(x31)  # raw 0x854fbcaf
    feq.d x16,f13,f14  # raw 0xa2e6a853
    roriw x2,x23,0x0  # raw 0x600bd11b
    amominu.d.aqrl x6,x23,(x31)  # raw 0xc77fb32f
    bset x21,x6,x23  # raw 0x29731ab3
    remw x25,x25,x11  # raw 0x02bcecbb
    sh x6,-128(x31)  # raw 0xf86f9023
    .word 0x016f19f3  # .word 0x016f19f3
    slliw x16,x5,0x5  # raw 0x0052981b
    fcvt.l.d x14,f6  # raw 0xc2237753
    clmul x12,x10,x16  # raw 0x0b051633
    sha256sum0 x23,x26  # raw 0x100d1b93
    vmadc.vxm v14,v17,x17,v0  # raw 0x4518c757
    amoxor.d.aqrl x4,x23,(x31)  # raw 0x277fb22f
    divu x25,x27,x21  # raw 0x035ddcb3
    fsw f5,-1996(x31)  # raw 0x825faa27
    roriw x22,x8,0x1f  # raw 0x61f45b1b
    fcvt.lu.s x11,f24  # raw 0xc03c75d3
    bset x4,x6,x22  # raw 0x29631233
    aes64esm x24,x9,x22  # raw 0x37648c33
    fmv.d.x f25,x26  # raw 0xf20d0cd3
    auipc x6,0x0  # raw 0x00000317
    addi x6,x6,40  # raw 0x02830313
    jalr x13,0(x6)  # raw 0x000306e7
    rori x1,x11,0x35  # raw 0x6355d093
    sllw x23,x1,x24  # raw 0x01809bbb
    packw x27,x27,x6  # raw 0x086dcdbb
    rem x4,x27,x4  # raw 0x024de233
    sha256sum1 x22,x22  # raw 0x101b1b13
    .word 0xfbbca4ff  # .word 0xfbbca4ff
    sha512sig0 x29,x27  # raw 0x106d9e93
fwd_13:
    csrrs x9,mhpmcounter19,x20  # raw 0xb13a24f3
    vmulhu.vx v30,v15,x21,v0.t  # raw 0x90faef57
    csrrw x2,fflags,x18  # raw 0x00191173
    fcvt.lu.s x5,f2  # raw 0xc03172d3
    .word 0x011af1d7  # .word 0x011af1d7
    vaaddu.vv v15,v21,v17  # raw 0x2358a7d7
    mulhsu x8,x8,x24  # raw 0x03842433
    xperm8 x4,x6,x24  # raw 0x29834233
    vmsbc.vvm v5,v19,v5,v0  # raw 0x4d3282d7
    fmv.d.x f19,x23  # raw 0xf20b89d3
    fcvt.d.l f18,x27  # raw 0xd22df953
    fcvt.l.d x13,f18  # raw 0xc22976d3
    csrrw x9,frm,x8  # raw 0x002414f3
    vfcvt.xu.f.v v15,v8,v0.t  # raw 0x488017d7
    fcvt.s.lu f26,x8  # raw 0xd0347d53
    rolw x26,x15,x17  # raw 0x61179d3b
    binv x10,x13,x16  # raw 0x69069533
    orn x11,x5,x26  # raw 0x41a2e5b3
    roriw x2,x16,0x1  # raw 0x6018511b
    sha512sum1 x19,x6  # raw 0x10531993
    amomax.w.rl x23,x2,(x31)  # raw 0xa22fabaf
    rem x7,x2,x23  # raw 0x037163b3
    amomin.w.aqrl x27,x23,(x31)  # raw 0x877fadaf
    xperm4 x11,x21,x27  # raw 0x29baa5b3
    addw x24,x11,x23  # raw 0x01758c3b
    remu x13,x27,x27  # raw 0x03bdf6b3
    fsw f14,-1004(x31)  # raw 0xc0efaa27
    aes64ks1i x18,x24,0x7  # raw 0x317c1913
    sha256sum1 x28,x24  # raw 0x101c1e13
    clmulh x6,x6,x18  # raw 0x0b233333
    fsw f30,-1500(x31)  # raw 0xa3efa227
    fmv.d.x f19,x24  # raw 0xf20c09d3
    xperm4 x28,x28,x21  # raw 0x295e2e33
    remuw x8,x25,x6  # raw 0x026cf43b
    fcvt.d.s f12,f26  # raw 0x420d0653
    fcvt.l.s x9,f19  # raw 0xc029f4d3
    sha256sum1 x24,x6  # raw 0x10131c13
    fsw f13,48(x31)  # raw 0x02dfa827
    mulhu x11,x8,x11  # raw 0x02b435b3
    fcvt.s.l f2,x9  # raw 0xd024f153
    amoxor.w.rl x4,x24,(x31)  # raw 0x238fa22f
    sha256sig1 x29,x24  # raw 0x103c1e93
    srai x18,x29,0x0  # raw 0x400ed913
    divuw x28,x4,x13  # raw 0x02d25e3b
    andn x26,x8,x28  # raw 0x41c47d33
    sha512sig0 x1,x15  # raw 0x10679093
    .word 0xfb321e73  # .word 0xfb321e73
    rorw x13,x26,x18  # raw 0x612d56bb
    vand.vx v26,v13,x28  # raw 0x26de4d57
    fcvt.lu.d x25,f3  # raw 0xc231fcd3
    csrrw x19,frm,x1  # raw 0x002099f3
    amoswap.w.aqrl x21,x1,(x31)  # raw 0x0e1faaaf
    fcvt.s.lu f30,x1  # raw 0xd030ff53
    clmulh x18,x29,x18  # raw 0x0b2eb933
    clmulh x15,x21,x28  # raw 0x0bcab7b3
    bset x11,x15,x14  # raw 0x28e795b3
    bclr x26,x15,x15  # raw 0x48f79d33
    roriw x8,x8,0x17  # raw 0x6174541b
    sb x9,-1242(x31)  # raw 0xb29f8323
    amomax.w x10,x22,(x31)  # raw 0xa16fa52f
    sha256sum0 x20,x10  # raw 0x10051a13
    csrrs x2,mscratch,x2  # raw 0x34012173
    divu x19,x18,x10  # raw 0x02a959b3
    sha256sum1 x9,x29  # raw 0x101e9493
    bltu x19,x7,fwd_14  # -> 0x80002b70; raw 0x0079ea63
    srai x0,x9,0x2f  # raw 0x42f4d013
    srli x5,x5,0x23  # raw 0x0232d293
    div x18,x5,x9  # raw 0x0292c933
    bext x26,x25,x18  # raw 0x492cdd33
fwd_14:
    fsw f19,-424(x31)  # raw 0xe53fac27
    csrrs x22,fcsr,x7  # raw 0x0033ab73
    xperm8 x29,x7,x10  # raw 0x28a3ceb3
    amomin.d.aq x7,x22,(x31)  # raw 0x856fb3af
    .word 0xff70b773  # .word 0xff70b773
    vnmsac.vv v19,v15,v17,v0.t  # raw 0xbd17a9d7
    amomin.d.rl x29,x7,(x31)  # raw 0x827fbeaf
    bclr x4,x7,x0  # raw 0x48039233
    binv x23,x7,x29  # raw 0x69d39bb3
    ror x12,x12,x29  # raw 0x61d65633
    divu x19,x15,x18  # raw 0x0327d9b3
    .word 0xfe0e0bf7  # .word 0xfe0e0bf7
    clmul x12,x0,x24  # raw 0x0b801633
    amomaxu.w.aq x7,x4,(x31)  # raw 0xe44fa3af
    .word 0x01eab5f3  # .word 0x01eab5f3
    xperm4 x3,x18,x7  # raw 0x287921b3
    amomaxu.w.aq x0,x9,(x31)  # raw 0xe49fa02f
    clmul x10,x10,x0  # raw 0x0a051533
    vsbc.vvm v9,v28,v7,v0  # raw 0x49c384d7
    rem x15,x20,x0  # raw 0x020a67b3
    aes64esm x10,x1,x0  # raw 0x36008533
    .word 0xfd351773  # .word 0xfd351773
    sllw x2,x9,x2  # raw 0x0024913b
    packh x19,x15,x15  # raw 0x08f7f9b3
    sha256sum1 x28,x19  # raw 0x10199e13
    div x27,x10,x9  # raw 0x02954db3
    bset x16,x27,x11  # raw 0x28bd9833
    fsw f0,1916(x31)  # raw 0x760fae27
    srlw x24,x24,x5  # raw 0x005c5c3b
    rolw x21,x8,x5  # raw 0x60541abb
    remw x0,x16,x24  # raw 0x0388603b
    xperm8 x14,x21,x21  # raw 0x295ac733
    div x22,x1,x14  # raw 0x02e0cb33
    binv x28,x1,x1  # raw 0x68109e33
    xperm8 x4,x12,x15  # raw 0x28f64233
    div x10,x27,x28  # raw 0x03cdc533
    csrrw x8,frm,x2  # raw 0x00211473
    fcvt.l.s x9,f15  # raw 0xc027f4d3
    divw x7,x9,x23  # raw 0x0374c3bb
    .word 0xfe71e473  # .word 0xfe71e473
    .word 0xfb9ecd23  # .word 0xfb9ecd23
    fcvt.s.lu f17,x29  # raw 0xd03ef8d3
    roriw x6,x23,0xb  # raw 0x60bbd31b
    rorw x27,x10,x27  # raw 0x61b55dbb
    sha256sum0 x11,x28  # raw 0x100e1593
    sha512sig1 x23,x16  # raw 0x10781b93
    xperm4 x24,x20,x4  # raw 0x284a2c33
    mulhu x25,x25,x2  # raw 0x022cbcb3
    aes64ks1i x22,x2,0x1  # raw 0x31111b13
    rol x4,x3,x22  # raw 0x61619233
    divuw x2,x2,x3  # raw 0x0231513b
    .word 0xfc67f69f  # .word 0xfc67f69f
    fcvt.l.s x12,f10  # raw 0xc0257653
    clmul x27,x18,x27  # raw 0x0bb91db3
    binv x24,x21,x5  # raw 0x685a9c33
    ror x7,x18,x21  # raw 0x615953b3
    remu x18,x29,x7  # raw 0x027ef933
    andn x6,x3,x18  # raw 0x4121f333
    fcvt.lu.d x5,f5  # raw 0xc232f2d3
    ror x10,x29,x28  # raw 0x61ced533
    slliw x22,x13,0x1  # raw 0x00169b1b
    amoand.w.rl x3,x6,(x31)  # raw 0x626fa1af
    fcvt.lu.s x6,f9  # raw 0xc034f353
    amoxor.w.rl x12,x22,(x31)  # raw 0x236fa62f
    amoadd.w.aq x20,x12,(x31)  # raw 0x04cfaa2f
    csrrs x5,hedeleg,x27  # raw 0x602da2f3
    rem x23,x20,x20  # raw 0x034a6bb3
    bclr x2,x3,x3  # raw 0x48319133
    vcpop.m x1,v21,v0.t  # raw 0x415820d7
    vfcvt.f.x.v v14,v20  # raw 0x4b419757
    slliw x19,x1,0xe  # raw 0x00e0999b
    amominu.d.rl x27,x19,(x31)  # raw 0xc33fbdaf
    clmul x3,x27,x1  # raw 0x0a1d91b3
    aes64es x18,x18,x17  # raw 0x33190933
    mulhu x21,x21,x4  # raw 0x024abab3
    sha512sum0 x5,x3  # raw 0x10419293
    amoor.w x24,x3,(x31)  # raw 0x403fac2f
    amoadd.d x4,x1,(x31)  # raw 0x001fb22f
    orn x21,x28,x21  # raw 0x415e6ab3
    fnmsub.d f13,f12,f21,f17  # raw 0x8b5676cb
    csrrc x2,mhpmcounter31,x21  # raw 0xb1fab173
    xperm8 x6,x29,x16  # raw 0x290ec333
    mulhsu x6,x29,x16  # raw 0x030ea333
    sha512sig0 x24,x5  # raw 0x10629c13
    csrrc x29,hgatp,x11  # raw 0x6805bef3
    slti x15,x27,1  # raw 0x001da793
    xperm8 x4,x15,x29  # raw 0x29d7c233
    fcvt.d.lu f24,x22  # raw 0xd23b7c53
    mulw x11,x27,x29  # raw 0x03dd85bb
    amominu.d.aq x18,x22,(x31)  # raw 0xc56fb92f
    divw x13,x22,x18  # raw 0x032b46bb
    clmul x1,x26,x22  # raw 0x0b6d10b3
    sha512sig1 x21,x12  # raw 0x10761a93
    clmulh x24,x2,x22  # raw 0x0b613c33
    fcvt.d.l f29,x21  # raw 0xd22afed3
    sltu x18,x21,x18  # raw 0x012ab933
    csrrw x17,pmpcfg2,x27  # raw 0x3a2d98f3
    blt x17,x27,fwd_15  # -> 0x80002d04; raw 0x01b8c863
    .word 0xfda599f3  # .word 0xfda599f3
    roriw x4,x18,0x1f  # raw 0x61f9521b
    sha256sum1 x5,x6  # raw 0x10131293
fwd_15:
    amomaxu.w.rl x9,x3,(x31)  # raw 0xe23fa4af
    amoor.d.aqrl x16,x16,(x31)  # raw 0x470fb82f
    pack x23,x16,x4  # raw 0x08484bb3
    bext x19,x5,x3  # raw 0x4832d9b3
    fcvt.s.lu f3,x27  # raw 0xd03df1d3
    .word 0xfd997b8b  # .word 0xfd997b8b
    clmulh x28,x7,x23  # raw 0x0b73be33
    flt.d x11,f12,f6  # raw 0xa26615d3
    sha256sum0 x14,x23  # raw 0x100b9713
    fcvt.s.lu f25,x16  # raw 0xd0387cd3
    fsw f29,1824(x31)  # raw 0x73dfa027
    bne x12,x3,fwd_16  # -> 0x80002d40; raw 0x00361863
    fence.i  # raw 0x0000100f
    csrrs x27,vsstatus,x25  # raw 0x200cadf3
    fence.i  # raw 0x0000100f
fwd_16:
    fsw f25,-1336(x31)  # raw 0xad9fa427
    clmul x6,x3,x8  # raw 0x0a819333
    vslidedown.vi v9,v6,14,v0.t  # raw 0x3c6734d7
    clmulh x15,x3,x15  # raw 0x0af1b7b3
    fcvt.lu.s x8,f29  # raw 0xc03ef453
    divw x2,x20,x2  # raw 0x022a413b
    aes64im x5,x6  # raw 0x30031293
    mulhu x28,x5,x0  # raw 0x0202be33
    sha256sum1 x1,x14  # raw 0x10171093
    vl2re8.v v17,(x2)  # raw 0x22810887
    roriw x3,x3,0x0  # raw 0x6001d19b
    vfwnmsac.vv v20,v5,v16,v0.t  # raw 0xfd029a57
    fmadd.d f4,f26,f26,f5  # raw 0x2bad7243
    mul x4,x5,x1  # raw 0x02128233
    sha512sig0 x8,x3  # raw 0x10619413
    bge x4,x3,fwd_17  # -> 0x80002d94; raw 0x00325c63
    addi x2,x26,-267  # raw 0xef5d0113
    .word 0x01bf8857  # .word 0x01bf8857
    amoor.w.rl x9,x9,(x31)  # raw 0x429fa4af
    flw f29,576(x31)  # raw 0x240fae87
    clmul x19,x2,x2  # raw 0x0a2119b3
fwd_17:
    fmv.x.d x2,f22  # raw 0xe20b0153
    rem x3,x3,x28  # raw 0x03c1e1b3
    mulhsu x5,x4,x5  # raw 0x025222b3
    ori x10,x3,2047  # raw 0x7ff1e513
    csrrw x24,fflags,x2  # raw 0x00111c73
    ror x7,x12,x5  # raw 0x605653b3
    remu x15,x21,x10  # raw 0x02aaf7b3
    pack x8,x29,x12  # raw 0x08cec433
    vfsgnjx.vv v7,v1,v7  # raw 0x2a1393d7
    sha512sig1 x19,x9  # raw 0x10749993
    xperm8 x29,x29,x23  # raw 0x297eceb3
    xperm4 x15,x23,x23  # raw 0x297ba7b3
    slt x16,x29,x16  # raw 0x010ea833
    fcvt.l.s x22,f5  # raw 0xc022fb53
    divw x13,x7,x16  # raw 0x0303c6bb
    bext x29,x0,x22  # raw 0x49605eb3
    bclr x5,x16,x22  # raw 0x496812b3
    binv x23,x13,x22  # raw 0x69669bb3
    bge x25,x20,fwd_18  # -> 0x80002df0; raw 0x014cda63
    .word 0x000a7fe7  # .word 0x000a7fe7
    sha256sum1 x13,x13  # raw 0x10169693
    fcvt.l.s x17,f19  # raw 0xc029f8d3
    rolw x27,x20,x4  # raw 0x604a1dbb
fwd_18:
    sha256sig0 x15,x15  # raw 0x10279793
    aes64es x12,x22,x4  # raw 0x324b0633
    amoor.w x21,x13,(x31)  # raw 0x40dfaaaf
    .word 0xfd2ee6f3  # .word 0xfd2ee6f3
    bclr x15,x12,x13  # raw 0x48d617b3
    remw x7,x14,x20  # raw 0x034763bb
    pack x1,x17,x7  # raw 0x0878c0b3
    pack x21,x1,x5  # raw 0x0850cab3
    amoadd.w.aq x27,x23,(x31)  # raw 0x057fadaf
    fsw f19,-1604(x31)  # raw 0x9b3fae27
    packh x25,x11,x2  # raw 0x0825fcb3
    fcvt.lu.s x29,f19  # raw 0xc039fed3
    clmulh x3,x25,x27  # raw 0x0bbcb1b3
    sha256sig1 x16,x15  # raw 0x10379813
    divuw x13,x9,x15  # raw 0x02f4d6bb
    ror x9,x19,x17  # raw 0x6119d4b3
    fsd f7,1088(x31)  # raw 0x447fb027
    sh x8,842(x31)  # raw 0x348f9523
    sha256sum0 x5,x22  # raw 0x100b1293
    sha512sig1 x4,x22  # raw 0x107b1213
    .word 0x0203a173  # .word 0x0203a173
    .word 0x0203cd67  # .word 0x0203cd67
    bset x12,x27,x26  # raw 0x29ad9633
    clmulh x17,x17,x22  # raw 0x0b68b8b3
    mulhsu x26,x3,x29  # raw 0x03d1ad33
    rol x15,x12,x3  # raw 0x603617b3
    vaadd.vv v8,v13,v5,v0.t  # raw 0x24d2a457
    xperm4 x19,x19,x3  # raw 0x2839a9b3
    xperm4 x10,x15,x19  # raw 0x2937a533
    rorw x1,x10,x10  # raw 0x60a550bb
    fsub.d f26,f6,f6  # raw 0x0a637d53
    xnor x11,x28,x8  # raw 0x408e45b3
    sha256sum1 x0,x4  # raw 0x10121013
    fmv.x.d x17,f6  # raw 0xe20308d3
    xnor x25,x23,x13  # raw 0x40dbccb3
    sha256sig0 x17,x15  # raw 0x10279893
    fsgnj.d f20,f17,f7  # raw 0x22788a53
    clmulh x28,x28,x13  # raw 0x0ade3e33
    divw x7,x10,x7  # raw 0x027543bb
    sha256sig0 x1,x25  # raw 0x102c9093
    rolw x10,x10,x1  # raw 0x6015153b
    orn x0,x17,x0  # raw 0x4008e033
    rol x2,x2,x12  # raw 0x60c11133
    sha256sig0 x16,x16  # raw 0x10281813
    amoxor.d.aq x22,x2,(x31)  # raw 0x242fbb2f
    mulhsu x4,x16,x1  # raw 0x02182233
    remw x20,x20,x29  # raw 0x03da6a3b
    sha256sig1 x12,x5  # raw 0x10329613
    bset x21,x16,x2  # raw 0x28281ab3
    amoadd.w.rl x27,x20,(x31)  # raw 0x034fadaf
    amomin.w.aqrl x2,x20,(x31)  # raw 0x874fa12f
    feq.d x9,f10,f20  # raw 0xa34524d3
    remw x23,x15,x13  # raw 0x02d7ebbb
    rorw x16,x18,x13  # raw 0x60d9583b
    fsqrt.d f12,f7  # raw 0x5a03f653
    bclr x2,x20,x27  # raw 0x49ba1133
    bclr x0,x9,x2  # raw 0x48249033
    orn x7,x2,x7  # raw 0x407163b3
    aes64dsm x24,x7,x23  # raw 0x3f738c33
    fsw f18,-1372(x31)  # raw 0xab2fa227
    fmadd.d f1,f17,f10,f8  # raw 0x42a8f0c3
    div x9,x2,x7  # raw 0x027144b3
    .word 0xfbe93973  # .word 0xfbe93973
    clmulh x8,x24,x0  # raw 0x0a0c3433
    xnor x5,x5,x17  # raw 0x4112c2b3
    amomin.w.rl x27,x24,(x31)  # raw 0x838fadaf
    fsub.d f23,f9,f9  # raw 0x0a94fbd3
    sha512sig1 x15,x5  # raw 0x10729793
    sha512sum1 x7,x5  # raw 0x10529393
    amoswap.w x22,x27,(x31)  # raw 0x09bfab2f
    fsw f30,1124(x31)  # raw 0x47efa227
    sltu x12,x21,x13  # raw 0x00dab633
    amoor.d.aq x6,x13,(x31)  # raw 0x44dfb32f
    vsadd.vx v26,v11,x12,v0.t  # raw 0x84b64d57
    rem x17,x22,x12  # raw 0x02cb68b3
    bext x21,x18,x10  # raw 0x48a95ab3
    vmsle.vi v20,v3,-16,v0.t  # raw 0x74383a57
    amoand.d.aqrl x16,x14,(x31)  # raw 0x66efb82f
    divu x5,x5,x18  # raw 0x0322d2b3
    aes64ks2 x3,x3,x4  # raw 0x7e4181b3
    or x11,x11,x4  # raw 0x0045e5b3
    amoxor.d.aqrl x26,x4,(x31)  # raw 0x264fbd2f
    .word 0xfde278f3  # .word 0xfde278f3
    slliw x6,x1,0x0  # raw 0x0000931b
    clmulh x18,x6,x1  # raw 0x0a133933
    amominu.w x4,x16,(x31)  # raw 0xc10fa22f
    amominu.d.aq x19,x6,(x31)  # raw 0xc46fb9af
    amomaxu.d x7,x11,(x31)  # raw 0xe0bfb3af
    orn x16,x4,x19  # raw 0x41326833
    amoor.d.aqrl x28,x19,(x31)  # raw 0x473fbe2f
    clmul x6,x19,x28  # raw 0x0bc99333
    amoxor.d.aq x3,x16,(x31)  # raw 0x250fb1af
    sha256sum1 x10,x7  # raw 0x10139513
    fcvt.s.lu f1,x28  # raw 0xd03e70d3
    fcvt.l.s x4,f1  # raw 0xc020f253
    amomax.d.aq x6,x19,(x31)  # raw 0xa53fb32f
    fcvt.s.lu f0,x16  # raw 0xd0387053
    amoadd.w x24,x7,(x31)  # raw 0x007fac2f
    amoswap.d.aqrl x17,x17,(x31)  # raw 0x0f1fb8af
    sd x7,832(x31)  # raw 0x347fb023
    fsw f5,-820(x31)  # raw 0xcc5fa627
    clmul x14,x24,x14  # raw 0x0aec1733
    rol x23,x17,x5  # raw 0x60589bb3
    subw x1,x2,x5  # raw 0x405100bb
    fcvt.w.d x22,f1  # raw 0xc200fb53
    fsw f1,-564(x31)  # raw 0xdc1fa627
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    addi x0,x0,0  # raw 0x00000013
    .word 0x0000006b  # .word 0x0000006b
write_tohost:
    auipc x6,0x1  # raw 0x00001317
    addi x6,x6,72  # raw 0x04830313
    .option rvc
    c.li x7,1  # raw 0x4385
    .option norvc
    sw x7,0(x6)  # raw 0x00732023
_exit:
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .option rvc
    c.j _exit  # -> 0x80002fc6; raw 0xb7c5
    .option norvc
debug_rom:
    dret  # raw 0x7b200073
debug_exception:
    dret  # raw 0x7b200073
instr_end:
    .option rvc
    c.addi x0,0  # raw 0x0001
    .option norvc
    .zero 3206

    .section .data, "aw", @progbits
    .balign 64
    .globl tohost
tohost:
    .zero 64
    .globl fromhost
fromhost:
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00

    .section .region_0, "aw", @progbits
region_0:
    .byte 0x81, 0x13, 0x1b, 0xe9, 0xdd, 0x1e, 0x23, 0xbb, 0xbe, 0xfb, 0x65, 0xef, 0x53, 0xfc, 0xd2, 0x85
    .byte 0xb3, 0x77, 0x24, 0xf0, 0xa1, 0xdc, 0x99, 0xbc, 0xd6, 0xb9, 0x07, 0x93, 0x52, 0xf1, 0x9d, 0x7d

    .section .mem_region, "aw", @progbits
    .balign 16
mem_region:
    .byte 0xc1, 0x3a, 0xdd, 0x76, 0xf2, 0x70, 0xac, 0xef, 0x95, 0xa9, 0xbf, 0x25, 0xf4, 0x68, 0xd0, 0x74
    .byte 0x15, 0xa1, 0x3a, 0xe4, 0xee, 0xfa, 0x43, 0x2b, 0xac, 0x27, 0x5d, 0x54, 0xf0, 0xf9, 0x44, 0x9d
    .byte 0x79, 0x8c, 0x23, 0xd9, 0xc5, 0x36, 0xe4, 0xf8, 0x90, 0xb4, 0xfa, 0x7e, 0xbd, 0x80, 0xa3, 0x91
    .byte 0xad, 0x8b, 0xf7, 0x3f, 0x0f, 0xcd, 0x96, 0xb0, 0x27, 0x57, 0x5b, 0x06, 0xfe, 0xe6, 0xe6, 0x11
    .byte 0x65, 0x1b, 0xc1, 0x5a, 0x6e, 0xee, 0x12, 0x58, 0xa4, 0x13, 0xcd, 0x51, 0x5b, 0xa4, 0xc0, 0x69
    .byte 0x8f, 0xe3, 0xab, 0xfb, 0xdf, 0x8e, 0xae, 0x23, 0x2e, 0xc0, 0x60, 0xc0, 0x05, 0xd4, 0x60, 0x5b
    .byte 0xeb, 0x9f, 0x6e, 0x56, 0x0c, 0x8f, 0xc9, 0xd8, 0x18, 0xc4, 0xd8, 0x57, 0xf8, 0xdb, 0xdc, 0x1c
    .byte 0xa8, 0x7d, 0xe9, 0x01, 0xb8, 0x51, 0xb5, 0xfa, 0xbb, 0xe9, 0xf5, 0xfe, 0x80, 0x5b, 0x56, 0x13
    .byte 0xd8, 0xac, 0x31, 0x9b, 0x75, 0xb2, 0xd0, 0x96, 0x21, 0xfe, 0x83, 0x17, 0x25, 0x81, 0xa3, 0xbf
    .byte 0x81, 0xd9, 0x44, 0xa8, 0xf7, 0x72, 0x83, 0x4d, 0x26, 0xbb, 0xb3, 0xd4, 0x20, 0x4d, 0x50, 0xfb
    .byte 0xa9, 0x03, 0x29, 0x91, 0x4f, 0xc4, 0x5a, 0xbd, 0xfb, 0x6c, 0xa3, 0xf1, 0x15, 0xfb, 0x60, 0x3f
    .byte 0x10, 0x62, 0x58, 0x8a, 0x57, 0xe3, 0x28, 0x60, 0x75, 0x39, 0x26, 0x93, 0x2e, 0x34, 0x86, 0x11
    .byte 0x50, 0x1c, 0xa7, 0xf6, 0x2b, 0x57, 0xc5, 0xa5, 0x13, 0x5f, 0x26, 0x4d, 0x58, 0xa5, 0xdb, 0x7c
    .byte 0x30, 0x40, 0x14, 0x7c, 0xe6, 0x39, 0xdb, 0x09, 0x61, 0xcc, 0x75, 0x49, 0x70, 0xa3, 0x7b, 0xde
    .byte 0x44, 0xff, 0x0d, 0xa5, 0xaa, 0x06, 0xa3, 0x05, 0x47, 0x66, 0xc8, 0x50, 0xdb, 0x58, 0x5f, 0x38
    .byte 0xaa, 0x5b, 0xa3, 0x41, 0x82, 0xcf, 0x81, 0x92, 0x17, 0xa3, 0x1e, 0xf0, 0x8a, 0x59, 0x34, 0xbb
    .byte 0x2c, 0x3e, 0x34, 0xfb, 0x9e, 0x95, 0x3b, 0x3e, 0x42, 0xe8, 0xdf, 0x6a, 0xb2, 0xa7, 0xda, 0x25
    .byte 0x49, 0xfd, 0x15, 0x0a, 0x35, 0x3a, 0x07, 0x8f, 0x54, 0xad, 0x98, 0xcf, 0x47, 0xa9, 0xd7, 0x6a
    .byte 0x50, 0x78, 0x69, 0x72, 0x85, 0x7c, 0xd1, 0x33, 0x1e, 0x25, 0xdb, 0x18, 0x9a, 0x40, 0xe8, 0x5e
    .byte 0x6f, 0x31, 0xe2, 0xdf, 0x4a, 0x40, 0x4e, 0xa7, 0x76, 0xd2, 0x9b, 0xae, 0x07, 0x17, 0x10, 0xd1
    .byte 0x0f, 0xa0, 0xfa, 0x13, 0xee, 0x1a, 0x2b, 0x2e, 0xf2, 0x91, 0x26, 0x9d, 0xbf, 0xfb, 0xd9, 0x77
    .byte 0x09, 0xf0, 0x07, 0x8f, 0x47, 0x73, 0xeb, 0xcb, 0x7d, 0x78, 0xa1, 0xf7, 0x52, 0x34, 0x0e, 0xdb
    .byte 0x33, 0xeb, 0xef, 0x91, 0x73, 0x73, 0xaa, 0x97, 0xc4, 0x6e, 0x02, 0xf5, 0x66, 0x5f, 0xe1, 0xd3
    .byte 0x4c, 0xe1, 0xa6, 0x6e, 0x4f, 0x0d, 0x07, 0x9a, 0xcf, 0x96, 0xc5, 0x49, 0x89, 0x91, 0x99, 0x27
    .byte 0x5b, 0x8c, 0xd7, 0x5c, 0x50, 0x75, 0x99, 0xfe, 0x9d, 0x79, 0x7a, 0x6f, 0xfc, 0x10, 0x90, 0x9a
    .byte 0x92, 0x25, 0xc5, 0x43, 0xd3, 0xc9, 0xce, 0x12, 0x3a, 0xec, 0xe7, 0x80, 0x7d, 0x4c, 0x88, 0x65
    .byte 0x56, 0xd0, 0xbe, 0xaf, 0x40, 0xde, 0xfc, 0x91, 0xf3, 0x26, 0x97, 0x5a, 0x36, 0x00, 0x00, 0x15
    .byte 0x4a, 0x73, 0x89, 0x53, 0x04, 0x22, 0x61, 0x7b, 0x29, 0x5e, 0x2f, 0x25, 0x89, 0x26, 0x82, 0xf0
    .byte 0x11, 0x02, 0x28, 0x7a, 0x3e, 0x32, 0xb5, 0xa6, 0x85, 0x28, 0x07, 0x5f, 0x18, 0x70, 0x31, 0x39
    .byte 0xcc, 0xcc, 0x31, 0x2a, 0xc8, 0x68, 0x01, 0x2f, 0xa3, 0x35, 0x22, 0x76, 0xaa, 0x74, 0x56, 0x26
    .byte 0x84, 0x64, 0xa9, 0x5b, 0xfd, 0x1e, 0xce, 0x37, 0x41, 0x8c, 0x66, 0x8a, 0x5a, 0xd4, 0x9a, 0x17
    .byte 0x00, 0x47, 0x21, 0x58, 0xc7, 0xfd, 0x9b, 0x3b, 0xe2, 0x46, 0xb7, 0x28, 0x13, 0x60, 0x41, 0x80
    .byte 0x14, 0x42, 0xcd, 0x66, 0x97, 0x87, 0x07, 0x20, 0x18, 0x5e, 0x51, 0xcd, 0x9d, 0x2d, 0x29, 0xda
    .byte 0x1d, 0x70, 0xe4, 0xa6, 0xb7, 0xb5, 0xca, 0xc3, 0xce, 0x35, 0x36, 0xf3, 0x52, 0x73, 0x0f, 0x43
    .byte 0x46, 0x73, 0x22, 0xd4, 0x41, 0xad, 0xb7, 0xd0, 0xd9, 0x20, 0xad, 0x72, 0xc1, 0x87, 0x24, 0xe7
    .byte 0x9e, 0x1c, 0x74, 0xfc, 0x18, 0x39, 0x87, 0x0d, 0x5e, 0x72, 0xd2, 0x4f, 0xe9, 0x3b, 0xac, 0x9d
    .byte 0x5f, 0x1d, 0x39, 0xc1, 0x28, 0x3c, 0x15, 0x4d, 0xa3, 0x87, 0x31, 0x06, 0x97, 0xb0, 0x5e, 0x2c
    .byte 0xf2, 0xdc, 0x21, 0x46, 0xca, 0x8a, 0xf2, 0x07, 0x0a, 0xaa, 0x43, 0x08, 0x97, 0xe5, 0x2d, 0x81
    .byte 0x53, 0x92, 0x8e, 0x23, 0x13, 0x3b, 0x7e, 0xcc, 0x9e, 0xfc, 0xe5, 0x7a, 0xf1, 0x6f, 0x11, 0x08
    .byte 0xac, 0x99, 0x14, 0xd6, 0xce, 0x95, 0xd4, 0xf9, 0xd5, 0x59, 0x22, 0x9a, 0x17, 0x68, 0x7a, 0xf7
    .byte 0x92, 0xc7, 0x03, 0x45, 0x5c, 0x93, 0xd9, 0x23, 0xd7, 0x58, 0xd2, 0x5e, 0xff, 0x0e, 0xf2, 0x6e
    .byte 0x44, 0x37, 0x2e, 0xda, 0xe5, 0xb2, 0x16, 0xd7, 0x6b, 0xf6, 0x1b, 0x0b, 0x6f, 0x46, 0xce, 0xbb
    .byte 0xff, 0xb6, 0x56, 0x2f, 0xa4, 0x54, 0xdb, 0xc2, 0xfa, 0x4f, 0x6e, 0x09, 0xbc, 0xc5, 0xcf, 0xcb
    .byte 0xfe, 0x61, 0x47, 0xec, 0x34, 0x06, 0x26, 0xb8, 0xef, 0x16, 0x18, 0xba, 0x4c, 0x0e, 0xf9, 0x44
    .byte 0x74, 0xdf, 0x31, 0x6c, 0xd2, 0x17, 0x09, 0x33, 0xc6, 0x67, 0xb9, 0xa5, 0xc6, 0x49, 0xd4, 0x51
    .byte 0x91, 0x18, 0x48, 0xe3, 0xc6, 0x80, 0xa1, 0x66, 0x3b, 0xe6, 0xa5, 0xec, 0xdb, 0x56, 0x8e, 0xba
    .byte 0x2e, 0x3a, 0x98, 0x22, 0x26, 0x44, 0x6a, 0xe0, 0x03, 0xf6, 0x79, 0xb1, 0x34, 0xfb, 0x00, 0xc1
    .byte 0x9c, 0xcf, 0xfa, 0x8b, 0x94, 0x13, 0x94, 0xce, 0xbf, 0xdf, 0x29, 0xce, 0xc5, 0x68, 0x28, 0x17
    .byte 0x55, 0x25, 0x40, 0x7c, 0x98, 0x95, 0xa4, 0x20, 0xeb, 0x02, 0xcc, 0x1f, 0x7e, 0xa0, 0x98, 0xaf
    .byte 0x07, 0x57, 0xbd, 0xb1, 0xc1, 0x1e, 0xb0, 0x9f, 0xb9, 0x54, 0x84, 0x58, 0x9b, 0xae, 0x5b, 0x06
    .byte 0x6f, 0x8c, 0x7c, 0x27, 0x9c, 0x20, 0xd2, 0x89, 0x8b, 0xf2, 0x45, 0xf2, 0x6e, 0x53, 0x78, 0x98
    .byte 0xa5, 0xa4, 0x43, 0x69, 0xf7, 0x07, 0xe6, 0x5f, 0xef, 0xb2, 0xf7, 0xe1, 0x83, 0x3e, 0xa9, 0xd5
    .byte 0x9c, 0x19, 0xb0, 0xa8, 0x17, 0xad, 0xd1, 0xf2, 0xdf, 0xf7, 0xfc, 0x9d, 0x9e, 0xa8, 0x05, 0xc7
    .byte 0x15, 0x61, 0x9a, 0x60, 0x2d, 0x01, 0xcb, 0xef, 0x60, 0xb4, 0xd4, 0x29, 0x4b, 0xd9, 0x51, 0xb0
    .byte 0xd3, 0x96, 0xb8, 0x48, 0xd6, 0x81, 0x0d, 0x66, 0xac, 0x89, 0x47, 0xf6, 0x09, 0x84, 0xd2, 0xa9
    .byte 0x39, 0x23, 0x81, 0x5b, 0x0f, 0xe9, 0x89, 0xf3, 0x80, 0x3a, 0xb7, 0xeb, 0xe0, 0x0d, 0xe1, 0x9e
    .byte 0xe0, 0x02, 0x0e, 0xbd, 0xda, 0x1f, 0x81, 0x7b, 0x26, 0xcb, 0x7d, 0xdd, 0xc4, 0x6f, 0x74, 0x3b
    .byte 0x30, 0xf4, 0x0d, 0xb1, 0x7b, 0xf1, 0x7d, 0x95, 0x9b, 0xb9, 0xbb, 0x65, 0xc4, 0x39, 0x28, 0x0c
    .byte 0x46, 0xfa, 0x0a, 0x03, 0xbf, 0xc9, 0xd5, 0x4b, 0x3a, 0xd6, 0x56, 0x7f, 0xcf, 0xd7, 0xc0, 0x3a
    .byte 0x3e, 0x1e, 0x60, 0xa9, 0xc3, 0x99, 0xcb, 0xaa, 0xa8, 0x71, 0xb8, 0x7a, 0xed, 0xae, 0x83, 0x5c
    .byte 0xcc, 0xd9, 0xd5, 0x73, 0xab, 0xbf, 0x0a, 0x73, 0xbd, 0x34, 0xa9, 0xa3, 0xab, 0xb6, 0x79, 0x94
    .byte 0xf3, 0xf3, 0xb4, 0xc9, 0x06, 0x6a, 0xc0, 0x9d, 0x75, 0x01, 0xb1, 0xbd, 0x43, 0x11, 0xe0, 0x59
    .byte 0xa2, 0x5f, 0x6d, 0xaa, 0xd3, 0x1c, 0x0a, 0x7e, 0xb1, 0xed, 0xa6, 0x1a, 0xa3, 0xb3, 0xc9, 0x6f
    .byte 0x9b, 0x51, 0xa8, 0xf2, 0x68, 0xbc, 0x63, 0x74, 0xce, 0x34, 0x60, 0xa2, 0xf4, 0xca, 0x7c, 0x37
    .zero 7168
    .globl _end
_end:
mem_region_end:
