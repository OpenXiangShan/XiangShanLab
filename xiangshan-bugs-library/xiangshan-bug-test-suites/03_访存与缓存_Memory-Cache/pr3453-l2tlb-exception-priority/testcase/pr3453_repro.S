# #3453 L2TLB: 异常生成逻辑修正——同一响应的 pf/gpf/af 只能有一个，
#       优先级 pmp_af > {pf | gpf} > ppn_af；onlyStage1 不做 G-stage 的 gpf 检查
#
# 修复提交 6962b4ffc13bc76153ccaffad4a64a78fe234efb（2024-09-12 23:16:04，
#   "fix(L2TLB): Fix exception generation logic (#3453)"）
# 改动：L2TLB.scala / MMUBundle.scala / PageTableCache.scala /
#       PageTableWalker.scala，+140/−47
#
# 改前（052738a7，修复提交的直接父提交）：
#   PageTableWalker.scala:143
#     ppn_af = Mux(enableS2xlate, Mux(onlyS1xlate,
#                pte.isAf() && !pte.isStage1Gpf(vsatp.mode), false.B), pte.isAf())
#   PageTableWalker.scala:198
#     ptw_resp.apply(pf = pageFault && !accessFault && !ppn_af,
#                    af = accessFault || ppn_af, ...)
#   LLPTW: entries(i).af := onlyStage1 ? (isAf && !isStage1Gpf) : isAf
#          entries(i).hptw_resp.gpf := (allStage || onlyStage1) && isStage1Gpf
# 改后：
#     ppn_af = Mux(enableS2xlate, Mux(onlyS1xlate, pte.isAf(), false.B), pte.isAf())
#     ptw_resp.apply(pf = pageFault && !accessFault,
#                    af = accessFault || (ppn_af && !(pte_valid && (pageFault || guestFault))), ...)
#
#   本程序验证其中两条：
#     1) pf 与 ppn_af 同时成立时：改前 ppn_af 压过 pf -> access fault；
#        改后 pf 优先 -> page fault。
#     2) onlyStage1（hgatp=Bare、vsatp=Sv39）下 PTE 的 PPN 超出 GPA 宽度时：
#        改前用 isStage1Gpf 把 ppn_af 屏蔽掉 -> 翻译“成功”（高位 PPN 被丢，
#        读到低 36 位地址）；改后按 isAf 报 access fault
#        （onlyStage1 不应做 G-stage 的 gpf 检查，因此也不能用 gpf 屏蔽 af）。
#
# isPf / isAf / isStage1Gpf 判据（MMUBundle.scala，PteBundle）：
#   isPf：V=0，或 (W=1 且 R=0) 等 -> page fault
#   isAf：ppn_high(=PTE[53:46]，即 PPN[43:36]) != 0 && V=1 -> access fault
#   isStage1Gpf(Sv39)：Cat(ppn_high, ppn) >> (GPAddrSv39x4−12) != 0 && V=1
#
# 四个访存阶段（S/HS 侧异常全部回 M 模式记录，medeleg=mideleg=0）：
#   A（S 模式，satp=Sv39）：2MB 叶，PPN=0x1000080400（bit36 -> isAf=1），
#       flags=V|W（R=0 -> isPf=1）
#       改前：cause 5（load access fault，ppn_af 压过 pf）
#       改后：cause 13（load page fault，pf 优先）
#   B（S 模式对照）：2MB 叶 PPN=0x80400、flags=0xCF -> 读 PA 0x80400000
#       两版都应读到 MARKER（0xbadc0de）
#   P（HS 模式 HLV，hgatp=Sv39x4，vsatp=Sv39）：合法 allStage 访问
#       两版都应成功；同时产生一次真实的 HPTW 响应（gaf=0）。
#       注：fixed emu 的 hptw_resp.gaf 寄存器上电为 1（Verilator 未复位），
#       onlyStage1 会把它当成 g_perm.af，故先做一次真实 allStage 访问清零。
#   C（HS 模式 HLV，hgatp=Bare -> onlyStage1，vsatp=Sv39）：2MB 叶，
#       PPN=0x1000080400、flags=0xCF（合法叶）
#       改前：翻译“成功”，PPN[43:36] 被丢掉 -> 读 PA 0x80400000 = MARKER
#       改后：cause 5（access fault，isAf 生效）
#   D（HS 模式 HLV，对照）：与 B 相同的叶 -> 两版都应读到 MARKER
#
# 期望：
#   改后：A=0xd、B=MARKER、P 无异常、C=0x5、D=MARKER、收尾 ecall=0x9 -> PASS
#   改前：A=0x5、B=MARKER、P 无异常、C 无异常（val_c=MARKER）、D=MARKER
#         -> BUG pr3453 fails=3

#include "common.inc"
#include "mmu.inc"

.equ VA_A,    0x40000000        # VPN1=0：pf + ppn_af
.equ VA_C,    0x40200000        # VPN1=1：onlyStage1 合法叶 + ppn_af
.equ VA_B,    0x40400000        # VPN1=2：S 模式对照
.equ VA_D,    0x40600000        # VPN1=3：onlyStage1 对照
.equ VA_P,    0x40800000        # VPN1=4：allStage 预热
.equ MARKER,  0xbadc0de
.equ PPN_AF,  0x1000080400      # bit36 置 1（isAf / isStage1Gpf），低 36 位 = 0x80400
.equ PPN_CTL, 0x80400           # PA 0x80400000
.equ PPN_P,   0x80200           # PA 0x80200000
.equ ROOT_PPN, 0x80010          # root 表在 0x80010000
.equ HLVD_T1_T0, 0x6c02c373     # hlv.d t1,(t0)（-march 不含 H，用 .word）

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  # PMP 全开、所有异常/中断回 M
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  # M 模式直接写标记字 PA 0x80400000
  li t0, 0x80400000
  li t1, MARKER
  sd t1, 0(t0)
  # satp = Sv39 | ROOT_PPN
  li t0, 8
  slli t0, t0, 60
  li t1, ROOT_PPN
  or t0, t0, t1
  csrw satp, t0
  sfence.vma zero, zero
  # phase = 0，清 rec
  la t0, phase
  sd zero, 0(t0)
  la t0, rec
  li t1, 320
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t1, t1, -8
  bnez t1, 1b
  call wave_begin
  la a0, s_entry
  call enter_s
  j halt

# ---------------------------------------------------------------------------
# M -> S 入口（a0 = S 模式目标 VA）
# ---------------------------------------------------------------------------
enter_s:
  mv s0, a0
  li t0, (1 << 11)           # mstatus.MPP = S
  csrw mstatus, t0
  la t0, .Lboot_s
  csrw mepc, t0
  mret
.Lboot_s:
  li t0, (1 << 8)            # sstatus.SPP = S
  csrw sstatus, t0
  csrw sepc, s0
  sret

# M -> HS 入口（a0 = HS 目标 VA），hstatus.SPV=0
enter_hs:
  mv s0, a0
  li t0, (1 << 11)           # mstatus.MPP = S
  csrw mstatus, t0
  csrw mepc, s0
  mret

# ---------------------------------------------------------------------------
# S 模式阶段 A / B
# ---------------------------------------------------------------------------
.balign 64
s_entry:
  li t0, 0
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_A
  ld t1, 0(t0)               # A：pf + ppn_af
s_after_a:
  li t0, 1
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_B
  ld t1, 0(t0)               # B：对照，读 MARKER
  la t2, val_b
  sd t1, 0(t2)
s_after_b:
  li t0, 2
  la t1, phase
  sd t0, 0(t1)
  ecall                      # cause 9 -> 切到 HS + allStage

# ---------------------------------------------------------------------------
# HS 模式阶段 P（allStage 预热）/ C / D（hgatp=Bare -> onlyStage1）
# ---------------------------------------------------------------------------
.balign 64
hs_p:
  li t0, 3
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_P
  .word HLVD_T1_T0           # allStage：真实 HPTW 响应（gaf=0）
  li t0, 4
  la t1, phase
  sd t0, 0(t1)
  ecall

.balign 64
hs_c:
  li t0, 5
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_C
  .word HLVD_T1_T0           # onlyStage1：合法叶 + ppn_af
  la t2, val_c
  sd t1, 0(t2)               # 改前翻译“成功”才会走到这里
  li t0, 6
  la t1, phase
  sd t0, 0(t1)
  ecall

.balign 64
hs_d:
  li t0, 7
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_D
  .word HLVD_T1_T0           # 对照，读 MARKER
  la t2, val_d
  sd t1, 0(t2)
  li t0, 8
  la t1, phase
  sd t0, 0(t1)
  ecall

# ---------------------------------------------------------------------------
# M 模式 trap handler（按 phase 记账并重入下一段）
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  la t0, phase
  ld s7, 0(t0)
  slli t2, s7, 5             # rec[i] 32 字节：cause / mepc / mtval
  la t3, rec
  add t3, t3, t2
  sd s4, 0(t3)
  sd s5, 8(t3)
  sd s6, 16(t3)
  beqz s7, h_a
  li t2, 2
  beq s7, t2, h_p_go
  li t2, 3
  beq s7, t2, h_p_fault
  li t2, 4
  beq s7, t2, h_p_ok
  li t2, 5
  beq s7, t2, h_c_fault
  li t2, 6
  beq s7, t2, h_c_ok
  j report                   # phase 1/7/8（B 异常不应该出现；D 结束）
h_a:
  la a0, s_after_a
  call enter_s
  j halt
h_p_go:                      # S 模式 ecall：hgatp=Sv39x4, vsatp=Sv39
  la a0, Groot
  srli a0, a0, 12            # hgatp.PPN 是物理页号（Groot 在 0x80014000 -> 0x80014）
  li a1, ROOT_PPN
  call mmu_setup
  la a0, hs_p
  call enter_hs
  j halt
h_p_fault:                   # P 阶段异常（不应出现）：仍继续做 C
h_p_ok:                      # P 阶段 ecall：hgatp=Bare -> onlyStage1
  li a0, 0
  li a1, ROOT_PPN
  call mmu_setup
  la a0, hs_c
  call enter_hs
  j halt
h_c_fault:                   # C 阶段 access fault（改后）
h_c_ok:                      # C 阶段 ecall（改前）
  la a0, hs_d
  call enter_hs
  j halt

# ---------------------------------------------------------------------------
# 报告 + 判定（M 模式）
# ---------------------------------------------------------------------------
report:
  call wave_end
  la s3, rec                 # puthex/puts 改 t0，指针放 s 寄存器
  la s7, val_b
  la s8, val_c
  la s9, val_d
  la a0, msg_ac
  call puts
  ld a0, 0(s3)
  call puthex                # A cause
  la a0, msg_as
  call puts
  ld a0, 16(s3)
  call puthex                # A stval
  la a0, msg_bv
  call puts
  ld a0, 0(s7)
  call puthex                # B 读回值
  la a0, msg_cc
  call puts
  ld a0, 160(s3)
  call puthex                # C cause
  la a0, msg_cs
  call puts
  ld a0, 176(s3)
  call puthex                # C stval
  la a0, msg_cv
  call puts
  ld a0, 0(s8)
  call puthex                # C 读回值（改前才有）
  la a0, msg_dv
  call puts
  ld a0, 0(s9)
  call puthex                # D 读回值
  la a0, msg_ec
  call puts
  ld a0, 256(s3)
  call puthex                # 收尾 ecall cause（phase 8）

  # ---- 判定：s2 = 不满足的检查数 ----
  li s2, 0
  mv t0, s3
  # A：load page fault 0xd
  ld t1, 0(t0)
  li t2, 0x0d
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # A：stval = VA_A
  ld t1, 16(t0)
  li t2, VA_A
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # B：读到 MARKER
  ld t1, 0(s7)
  li t2, MARKER
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # C：load access fault 0x5
  ld t1, 160(t0)
  li t2, 0x05
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # C：stval = VA_C
  ld t1, 176(t0)
  li t2, VA_C
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # D：读到 MARKER
  ld t1, 0(s9)
  li t2, MARKER
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # 收尾 ecall = 9
  ld t1, 256(t0)
  li t2, 0x09
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  bnez s2, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  mv a0, s2
  call putdec
  j halt

.section .rodata
msg_ac:   .asciz "A cause="
msg_as:   .asciz "A stval="
msg_bv:   .asciz "B val="
msg_cc:   .asciz "C cause="
msg_cs:   .asciz "C stval="
msg_cv:   .asciz "C val="
msg_dv:   .asciz "D val="
msg_ec:   .asciz "E cause="
msg_pass: .asciz "\nPASS pr3453\n"
msg_bug:  .asciz "\nBUG pr3453 fails="

.section .data
.balign 64
phase:  .dword 0
val_b:  .dword 0
val_c:  .dword 0
val_d:  .dword 0
.balign 64
rec:    .zero 320

# ---------------------------------------------------------------------------
# 页表（.pt 段固定在 0x80010000 起）
#   root 0x80010000: [1] -> L1t（VPN2=1），[2] -> L1c（VPN2=2，identity）
#   L1t  0x80011000: [0] A  pf + ppn_af（U=0）
#                    [1] C  合法叶 + ppn_af（U=1，HLV 的权限是 U）
#                    [2] B  对照（U=0）
#                    [3] D  对照（U=1）
#                    [4] P  allStage 预热（U=1）
#   L1c  0x80012000: [0] 2MB identity 0x80000000-0x801fffff（代码/数据/栈/页表）
#   Groot 0x80014000 (16 KiB 对齐): [2] 1GiB identity 叶 0x80000000-0xbfffffff
# 2MB 叶要求 PPN[8:0]=0（0x80400、0x80200、0x80000 满足）；
# Sv39x4 G-root 索引取 GPA[40:30]，1GiB 叶要求 PPN[17:0]=0（0x80000 满足）。
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root:
  PTZERO 1
  PTEW 0x80011, PTE_V
  PTEW 0x80012, PTE_V
  PTZERO 509
.balign 4096
L1t:
  PTEW PPN_AF, (PTE_V | PTE_W)                                  # [0] A
  PTEW PPN_AF, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_U|PTE_A|PTE_D)      # [1] C
  PTEW PPN_CTL, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_A|PTE_D)           # [2] B
  PTEW PPN_CTL, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_U|PTE_A|PTE_D)     # [3] D
  PTEW PPN_P, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_U|PTE_A|PTE_D)       # [4] P
  PTZERO 507
.balign 4096
L1c:
  PTEW 0x80000, (PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D)
  PTZERO 511
.balign 16384
Groot:
  PTZERO 2
  PTEW 0x80000, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_U|PTE_A|PTE_D)
  PTZERO 2045
