# =====================================================================
# #3502 MMU/L1TLB：sector TLB 的 hit/wbhit 在 level 2/3 上少比了
#       vpn[37:36]（也就是 GPA 的 [49:48]），两个只差高位的 GPA 会误命
#       中同一条 TLB 条目，客户机读到错误物理页的数据
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3502
# 修复提交：98451f8ca4（“fix(MMU): fix the length of tag_match about hit”）
#   src/main/scala/xiangshan/cache/mmu/MMUBundle.scala 的 TlbSectorEntry
#   的 hit 和 wbhit 两个函数（两处改动完全相同）：
#     tag_matchs(0) := tag(vpnnLen-sectortlbwidth-1, 0)
#                      === vpn(vpnnLen-1, sectortlbwidth)
#     // 改前：for (i <- 1 until Level + 1)
#     //   tag_matchs(i) := tag(vpnnLen*(i+1)-sectortlbwidth-1,
#     //                        vpnnLen*i-sectortlbwidth)
#     //                    === vpn(vpnnLen*(i+1)-1, vpnnLen*i)
#     for (i <- 1 until Level) ...        // 改后只到 Level-1
#     tag_matchs(Level) := tag(sectorvpnLen-1, vpnnLen*Level-sectortlbwidth)
#                          === vpn(vpnLen-1, vpnnLen*Level)   // 改后新增
#   vpnLen = 38、vpnnLen = 9、sectortlbwidth = 3（sector = 8 个 4KB 页）、
#   sectorvpnLen = 35、Level = 3。
#   改前：tag_matchs(0) 比 tag[5:0] vs vpn[8:3]；循环 i = 1,2,3 分别比
#   tag[14:6] vs vpn[17:9]、tag[23:15] vs vpn[26:18]、tag[32:24] vs
#   vpn[35:27]。合起来只覆盖 tag[32:0]，而条目 tag 有 35 位
#   （sectorvpnLen = 35），最高的两位 tag[34:33]（= vpn[37:36] =
#   GPA[49:48]）从来不参与比较：任何两个低位 vpn[35:0] 相同的 GPA，
#   在任意 level 的条目上都会误命中（level 只决定 tag_matchs(0..2) 里
#   哪几段参与比较，tag_matchs(3) 对每个 level 都要求成立）。
#   改后：循环只到 Level-1，并显式补 tag_matchs(Level) 为
#   tag[sectorvpnLen-1, vpnnLen*Level-sectortlbwidth] vs
#   vpn[vpnLen-1, vpnnLen*Level]，即 tag[34:24] vs vpn[37:27]（11 位）。
#   PtwRespS2.tag_match 是同一个问题：改前 i = 0 until 4 各比 9 位
#   （tag_match(3) 只比 vpn[35:27]），改后 i = 0 until 3 加
#   tag_match(3) := vpn[vpnLen-1, vpnnLen*3] === s1vpn[同]（11 位）。
#
# 缺陷（架构可见）：两阶段翻译（VS 模式、vsatp=Bare、hgatp=Sv48x4）
#   下，G-stage 的 1GB 叶子（level 2）条目被填进 L1 DTLB 后，再访问一个
#   只在 vpn[37:36]（GPA[49:48]）上不同的 GPA，改前会误命中旧条目，读到
#   的是旧 GPA 对应物理页的数据——客户机发生静默的跨页数据串读。
#
# 触发条件：
#   * VS 模式、vsatp=Bare（只有 G-stage 这一级翻译）、hgatp=Sv48x4
#     （MODE=9），两个 GPA 的低 36 位 vpn 完全相同、只有 vpn[37:36] 不同；
#   * 页表必须是静态的（.pt 段里的常数）：L2TLB 的 PTW 有自己的 TL 节点
#     直接访问 L2，看不到 L1 DCache 里的脏行，运行期写出来的页表它读不到；
#   * G-stage 叶子 PTE 必须 U|R|W|X|A|D 全 1（isGpf 要求 U=1，A/D=0 会
#     走 update 路径报 GPF），非叶子 PTE 只能 V=1（u=a=d=0，isNext 要求）；
#     本程序用 level-2 叶子（1GB 页），PPN 低 18 位必须为 0（unaligned 检查），
#     所以叶子 PA 必须 1GB 对齐；
#   * 先访问 GPA_A 填条目，再访问 GPA_B = GPA_A + 2^48 或 2^49（只有
#     vpn[36] / vpn[37] 不同），中间用数据依赖串起来保证填充先完成。
#
# 本程序（改前应有 3 处错，改后应全对）：
#   组 1（触发）：先读 GPA5 填 level-2 条目，再读只差 vpn[36] 的 GPA6
#       ——改前读到 GPA5 页里的 P5，改后 P6；
#   组 2（触发）：先读 GPA1 填条目，再读只差 vpn[36] 的 GPA2
#       ——改前 P1，改后 P2；
#   组 3（触发）：GPA1 的条目已在，再读只差 vpn[37] 的 GPA4
#       ——改前 P1，改后 P4（vpn[37] 同样没比）；
#   组 4（对照）：GPA3 与 GPA1 差在 vpn[26]（这一位改前也参与比较），
#       两版都应读回 P3。
# 判定：8 个读数全部符合架构期望 → PASS pr3502，否则 BUG pr3502
#       （BADCNT 记录不匹配个数；改前应为 3）。
# =====================================================================
#include "common.inc"

.equ P1, 0x1111111111111111
.equ P2, 0x2222222222222222
.equ P3, 0x3333333333333333
.equ P4, 0x4444444444444444
.equ P5, 0x5555555555555555
.equ P6, 0x6666666666666666

# GPA 取值（低 36 位 vpn 相同，只有 vpn[37:36] 不同）
.equ GPA1, 0x0000000080100000   # vpn = 0x80100            root[0x000]  t1[2]
.equ GPA2, 0x0001000080100000   # vpn = 2^36 + 0x80100     root[0x200]  t2[2]
.equ GPA3, 0x0000004080100000   # vpn = 2^26 + 0x80100     root[0x000]  t1[0x102]
.equ GPA4, 0x0002000080100000   # vpn = 2^37 + 0x80100     root[0x400]  t4[2]
.equ GPA5, 0x0000000080140000   # vpn = 0x80140            root[0x000]  t1[2]
.equ GPA6, 0x0001000080140000   # vpn = 2^36 + 0x80140     root[0x200]  t2[2]

# 打印一个 64 位值
.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

# 从 GPA 读一个 64 位值到 \reg。
# 地址里加上 t6（恒为 0），而 t6 由上一笔 load 的 \reg-\reg 产生，
# 于是这笔 load 必须在上一笔 load 的数据回来之后才能算地址——
# 保证上一笔访问的 TLB 填充已经生效。
.macro LDG reg, addr
  li t2, \addr
  add t2, t2, t6
  ld \reg, 0(t2)
  sub t6, \reg, \reg
  .rept 8
  addi t6, t6, 0
  .endr
.endm

# 检查 \reg == \val，不等则 BADCNT(s10) 加一
.macro CHK reg, val
  li t0, \val
  beq \reg, t0, 9f
  addi s10, s10, 1
9:
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, m_trap_default
  csrw mtvec, t0

  # PMP：入口 0 TOR [0, 2^56)，R/W/X —— S/VS 的访存和取指都放行
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # 把 page fault（12/13/15）委托给 S：VS 里的缺页会进 vstvec
  li t0, (1<<12) | (1<<13) | (1<<15)
  csrw medeleg, t0

  la a0, msg_m
  call puts

  # 进 HS：mstatus.MPP = S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0

  # ---- 预填各物理页的模式值（HS 的 satp=Bare，地址即物理地址）----
  # 叶子是 1GB 页，页内偏移 = GPA 的低 30 位，所以预填地址 = 叶基址 + 偏移
  li t0, 0x80100000           # GPA1 的 PA（叶基址 0x80000000 + 0x100000）
  li t1, P1
  sd t1, 0(t0)
  li t0, 0x80140000           # GPA5 的 PA（同上 1GB 叶，偏移 0x140000）
  li t1, P5
  sd t1, 0(t0)
  li t0, 0xC0100000           # GPA2 的 PA（叶基址 0xC0000000 + 0x100000）
  li t1, P2
  sd t1, 0(t0)
  li t0, 0xC0140000           # GPA6 的 PA（同上 1GB 叶，偏移 0x140000）
  li t1, P6
  sd t1, 0(t0)
  li t0, 0x100100000          # GPA3 的 PA（叶基址 0x100000000 + 0x100000）
  li t1, P3
  sd t1, 0(t0)
  li t0, 0x180100000          # GPA4 的 PA（叶基址 0x180000000 + 0x100000）
  li t1, P4
  sd t1, 0(t0)
  fence

  # ---- 打印页表内容（证据：页表是静态的，内容与下面 hgatp 自洽）----
  la s2, root_tbl
  ld s3, 0(s2)
  PRV msg_root0, s3
  li t0, 0x200*8
  add s4, s2, t0
  ld s5, 0(s4)
  PRV msg_root200, s5
  li t0, 0x400*8
  add s4, s2, t0
  ld s5, 0(s4)
  PRV msg_root400, s5
  la s6, t1_tbl
  ld s7, 16(s6)
  PRV msg_t1_2, s7
  li t0, 0x102*8
  add s4, s6, t0
  ld s5, 0(s4)
  PRV msg_t1_102, s5
  la s6, t2_tbl
  ld s7, 16(s6)
  PRV msg_t2_2, s7
  la s6, t4_tbl
  ld s7, 16(s6)
  PRV msg_t4_2, s7

  # ---- hgatp = Sv48x4 | root 的 PPN；vsatp 保持 Bare ----
  la t0, root_tbl
  srli t0, t0, 12
  li t1, (9 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  csrr s8, hgatp
  PRV msg_hgatp, s8
  csrr s8, vsatp
  PRV msg_vsatp, s8

  # ---- 进 VS：hstatus.SPV=1；sstatus.SPP=1、SIE=0 ----
  li t0, (1<<7)
  csrs hstatus, t0
  li t0, (1<<8)
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  la t0, vs_entry
  csrw sepc, t0
  sret

vs_entry:
  la t0, vs_trap
  csrw stvec, t0
  la a0, msg_vs
  call puts

  li t6, 0

  # 组 1（触发）：GPA5 填条目 → GPA6（只差 vpn[36]）
  LDG s2, GPA5
  LDG s3, GPA6

  # 组 2（触发）：GPA1 填条目 → GPA2（只差 vpn[36]）
  LDG s4, GPA1
  LDG s5, GPA2

  # 组 3（触发）：GPA1 的条目已在 → GPA4（只差 vpn[37]）
  LDG s6, GPA1
  LDG s7, GPA4

  # 组 4（对照）：GPA1 的条目已在 → GPA3（差在 vpn[26]，改前也比）
  LDG s8, GPA1
  LDG s9, GPA3

  PRV msg_g1a, s2
  PRV msg_g1b, s3
  PRV msg_g2a, s4
  PRV msg_g2b, s5
  PRV msg_g3a, s6
  PRV msg_g3b, s7
  PRV msg_g4a, s8
  PRV msg_g4b, s9

  li s10, 0
  CHK s2, P5
  CHK s3, P6
  CHK s4, P1
  CHK s5, P2
  CHK s6, P1
  CHK s7, P4
  CHK s8, P1
  CHK s9, P3

  la a0, msg_bad
  call puts
  mv a0, s10
  call putdec
  beqz s10, pass
  la a0, msg_bug
  call puts
  j halt
pass:
  la a0, msg_pass
  call puts
  j halt

# VS 的陷阱入口（page fault 已 medeleg 给 S）
vs_trap:
  la a0, msg_trap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  j halt

# HS 的陷阱入口（guest page fault 总是进 HS）
hs_trap:
  la a0, msg_hstrap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  j halt

.section .rodata
msg_m:       .asciz "IN_M\n"
msg_hs:      .asciz "IN_HS\n"
msg_vs:      .asciz "IN_VS\n"
msg_root0:   .asciz "ROOT0 "
msg_root200: .asciz "ROOT200 "
msg_root400: .asciz "ROOT400 "
msg_t1_2:    .asciz "T1_2 "
msg_t1_102:  .asciz "T1_102 "
msg_t2_2:    .asciz "T2_2 "
msg_t4_2:    .asciz "T4_2 "
msg_hgatp:   .asciz "HGATP "
msg_vsatp:   .asciz "VSATP "
msg_g1a:     .asciz "G1_GPA5 "
msg_g1b:     .asciz "G1_GPA6 "
msg_g2a:     .asciz "G2_GPA1 "
msg_g2b:     .asciz "G2_GPA2 "
msg_g3a:     .asciz "G3_GPA1 "
msg_g3b:     .asciz "G3_GPA4 "
msg_g4a:     .asciz "G4_GPA1 "
msg_g4b:     .asciz "G4_GPA3 "
msg_bad:     .asciz "BADCNT "
msg_pass:    .asciz "PASS pr3502\n"
msg_bug:     .asciz "BUG pr3502\n"
msg_trap:    .asciz "VS_TRAP\n"
msg_hstrap:  .asciz "HS_TRAP\n"

# ---------------------------------------------------------------------
# 静态 G-stage 页表（Sv48x4，16KB root，index = vpn[37:27]）
#   root[0x000] -> t1 : t1[2]=1GB 叶 PA 0x80000000（GPA1/GPA5）,
#                       t1[0x102]=1GB 叶 PA 0x100000000（GPA3，对照）
#   root[0x200] -> t2 : t2[2]=1GB 叶 PA 0xC0000000（GPA2/GPA6）
#   root[0x400] -> t4 : t4[2]=1GB 叶 PA 0x180000000（GPA4）
# 叶子 PTE 一律 U|R|W|X|A|D = 0xFF（isGpf 要求 U=1；A/D=0 会报 GPF），
# 非叶子 PTE 只有 V=1（u=a=d=0，isNext 的要求）；level-2 叶子的 PPN
# 低 18 位必须为 0（unaligned 检查），所以叶基址都是 1GB 对齐。
# ---------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 16384
root_tbl:
  .dword 0x20005001                 # root[0x000] -> 0x80014000
  .space (0x200-1)*8
  .dword 0x20005401                 # root[0x200] -> 0x80015000
  .space (0x400-0x200-1)*8
  .dword 0x20005801                 # root[0x400] -> 0x80016000
  .space (2048-0x400-1)*8
t1_tbl:
  .dword 0x000000FF                 # [0]     -> 1GB 叶 PA 0x00000000
  .dword 0x100000FF                 # [1]     -> 1GB 叶 PA 0x40000000 (UART)
  .dword 0x200000FF                 # [2]     -> 1GB 叶 PA 0x80000000
  .space (0x102-3)*8
  .dword 0x400000FF                 # [0x102] -> 1GB 叶 PA 0x100000000
  .space (512-0x102-1)*8
t2_tbl:
  .space 2*8
  .dword 0x300000FF                 # [2] -> 1GB 叶 PA 0xC0000000
  .space (512-3)*8
t4_tbl:
  .space 2*8
  .dword 0x600000FF                 # [2] -> 1GB 叶 PA 0x180000000
  .space (512-3)*8
