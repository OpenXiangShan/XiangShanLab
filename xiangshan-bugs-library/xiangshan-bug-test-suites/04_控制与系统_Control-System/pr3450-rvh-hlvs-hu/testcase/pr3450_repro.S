# #3450 NewCSR, RVH: U 模式 HLV/HSV 的 hstatus.HU 判断反了
#       （hstatus.HU=0 时 HLV/HSV 本应非法，RTL 却放行；HU=1 本应放行，
#        RTL 反而报非法指令）
#
# 修复提交 e252fdaed57134f62de288efb07ed03295eeba80（2024-08-30 18:29:26，
#   "fix(NewCSR, RVH): fix the check of hypervisor load/store instruction
#    when hstatus.hu is valid"）
# 改动：src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala，+1/−1
#
#   io.toDecode.illegalInst.hlsv := isModeHU &&  hstatus.regOut.HU   # 改前
#   io.toDecode.illegalInst.hlsv := isModeHU && !hstatus.regOut.HU   # 改后
#
#   isModeHU      = U 模式且 V=0（CSRBundles.scala:128，非虚拟 U 态）
#   hstatus.HU    = hstatus bit9（HypervisorLevel.scala:237, RW(9)），
#                   "Permit virtual load and store instructions in U-mode
#                    when set."
#   DecodeUnit.scala:912-913 把 illegalInst.hlsv 落到 HLV/HLVX/HSV 上：
#     io.fromCSR.illegalInst.hlsv && FuType.ldu && LSUOpType.isHlv/isHlvx
#     io.fromCSR.illegalInst.hlsv && FuType.stu && LSUOpType.isHsv
#   规范（H 扩展）：U 模式下执行 HLV/HSV 只有 hstatus.HU=1 才合法；
#   HU=0 必须报非法指令（cause 2）。改前条件取反，行为整个反过来。
#
# 本程序（V=0，M 模式搭台后 mret 进 U 模式；medeleg=mideleg=0 全部 trap
#   回 M）分四段，每段只做一条 HLV/HSV 然后 ecall（U 模式 ecall cause 8）：
#   A：HU=0，hlv.d t1,(t0)   改后：非法指令 cause 2；改前：正常执行 -> ecall
#   B：HU=1，hlv.d t1,(t0)   改后：正常执行 -> ecall；改前：非法指令 cause 2
#   C：HU=0，hsv.d t1,(t0)   改后：非法指令 cause 2；改前：正常执行（写入）
#   D：HU=1，hsv.d t1,(t0)   改后：正常执行（写入）；改前：非法指令 cause 2
#
#   编码（rocket-chip Instructions.scala 位图手算，-march=rv64gcv 不含 H，
#   只能用 .word）：
#     hlv.d t1,(t0) = 0x36<<25 | rs2=0 | rs1=5<<15 | 4<<12 | rd=6<<7 | 0x73
#                    = 0x6c02c373
#     hsv.d t1,(t0) = 0x37<<25 | rs2=6<<20 | rs1=5<<15 | 4<<12 | 0<<7 | 0x73
#                    = 0x6e62c073
#
# 期望：
#   改后：cause[0..3] = {2, 8, 2, 8}，A/C 的 mtval = 指令字，
#         B 的 load 值 == 目标字，D 的 store 生效 -> PASS
#   改前：cause[0..3] = {8, 2, 8, 2}，A/C 是 ecall（mtval=0），
#         B 的 HLV 非法（load 值没写），D 的 HSV 非法（目标字仍是 C 写的值）
#         -> BUG fails=8

#include "common.inc"

.equ HLVD_T1_T0, 0x6c02c373   # hlv.d t1, (t0)
.equ HSVD_T1_T0, 0x6e62c073   # hsv.d t1, (t0)
.equ TARGET_INIT, 0xdeadbeef  # 目标字初值

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  # PMP 全开（U 模式也能访存/取指）
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  # 所有异常/中断都回 M
  csrw medeleg, zero
  csrw mideleg, zero
  la t0, seg
  sd zero, 0(t0)
  call wave_begin
  la a0, u_seg0
  li a1, 0                   # A：hstatus.HU=0
  call enter_u
  j halt

# ---------------------------------------------------------------------------
# M -> U 入口（a0 = U 模式入口 PC，a1 = hstatus.HU）
# ---------------------------------------------------------------------------
enter_u:
  mv s0, a0
  slli t0, a1, 9             # hstatus.HU 是 bit9
  csrw 0x600, t0             # hstatus（-march 不含 H，用 CSR 号）
  csrw mstatus, zero         # MPP=U(0)，MIE=0
  csrw mepc, s0
  mret

# ---------------------------------------------------------------------------
# U 模式四段（每段一条 HLV/HSV + ecall），段间由 M 侧 handler 重入
# ---------------------------------------------------------------------------
.balign 64
u_seg0:                      # A：HU=0，hlv.d（改后应 cause 2）
  la t0, target
  .word HLVD_T1_T0
  ecall                      # cause 8（HLV 合法时走到这里）

.balign 64
u_seg1:                      # B：HU=1，hlv.d（改后应成功，值写 hlv_val）
  la t0, target
  .word HLVD_T1_T0
  la t2, hlv_val
  sd t1, 0(t2)               # 只有 HLV 真的执行了才会走到这里
  ecall

.balign 64
u_seg2:                      # C：HU=0，hsv.d（改后应 cause 2）
  la t0, target
  li t1, 0x1234
  .word HSVD_T1_T0
  ecall

.balign 64
u_seg3:                      # D：HU=1，hsv.d（改后应成功，写入 0x5678）
  la t0, target
  li t1, 0x5678
  .word HSVD_T1_T0
  ecall

# ---------------------------------------------------------------------------
# M 模式 trap handler：按 seg 记账，seg+1 后重入下一段；seg==4 收尾
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  la t0, seg
  ld t1, 0(t0)
  slli t2, t1, 5             # rec[i] 32 字节：cause / mepc / mtval
  la t3, rec
  add t3, t3, t2
  sd s4, 0(t3)
  sd s5, 8(t3)
  sd s6, 16(t3)
  addi t1, t1, 1
  sd t1, 0(t0)
  li t2, 4
  beq t1, t2, report
  la t3, u_tab
  slli t2, t1, 3
  add t3, t3, t2
  ld a0, 0(t3)
  andi a1, t1, 1             # 奇数段 HU=1
  call enter_u
  j halt

# ---------------------------------------------------------------------------
# 报告 + 判定（M 模式）
# ---------------------------------------------------------------------------
report:
  call wave_end
  la s3, rec                 # puthex/puts 会改 t0，指针放 s 寄存器
  la s7, hlv_val
  la s8, target
  la a0, msg_c0
  call puts
  ld a0, 0(s3)
  call puthex                # A cause
  la a0, msg_v0
  call puts
  ld a0, 16(s3)
  call puthex                # A mtval
  la a0, msg_c1
  call puts
  ld a0, 32(s3)
  call puthex                # B cause
  la a0, msg_c2
  call puts
  ld a0, 64(s3)
  call puthex                # C cause
  la a0, msg_v2
  call puts
  ld a0, 80(s3)
  call puthex                # C mtval
  la a0, msg_c3
  call puts
  ld a0, 96(s3)
  call puthex                # D cause
  la a0, msg_hv
  call puts
  ld a0, 0(s7)
  call puthex                # B 的 HLV 结果
  la a0, msg_tg
  call puts
  ld a0, 0(s8)
  call puthex                # D 的 HSV 结果

  # ---- 判定：s2 = 不满足的检查数 ----
  li s2, 0
  mv t0, s3
  # A：非法指令 cause 2 + mtval = hlv.d 指令字
  ld t1, 0(t0)
  li t2, 2
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 16(t0)
  li t2, HLVD_T1_T0
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # B：HU=1，HLV 成功 -> ecall cause 8
  ld t1, 32(t0)
  li t2, 8
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # C：非法指令 cause 2 + mtval = hsv.d 指令字
  ld t1, 64(t0)
  li t2, 2
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 80(t0)
  li t2, HSVD_T1_T0
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # D：HU=1，HSV 成功 -> ecall cause 8
  ld t1, 96(t0)
  li t2, 8
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # B 的 load 值 == 目标字初值
  la t0, hlv_val
  ld t1, 0(t0)
  li t2, TARGET_INIT
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  # D 的 store 生效（0x5678），覆盖掉 C 快速路径写的 0x1234
  la t0, target
  ld t1, 0(t0)
  li t2, 0x5678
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

# ---------------------------------------------------------------------------
# 数据
# ---------------------------------------------------------------------------
.section .rodata
msg_c0:   .asciz "A cause="
msg_v0:   .asciz "A mtval="
msg_c1:   .asciz "B cause="
msg_c2:   .asciz "C cause="
msg_v2:   .asciz "C mtval="
msg_c3:   .asciz "D cause="
msg_hv:   .asciz "B hlvd="
msg_tg:   .asciz "D tgt="
msg_pass: .asciz "\nPASS pr3450\n"
msg_bug:  .asciz "\nBUG pr3450 fails="

.section .data
.balign 64
seg:      .dword 0
hlv_val:  .dword 0
.balign 64
rec:      .zero 128
.balign 64
target:   .dword TARGET_INIT

.section .rodata
.balign 8
u_tab:
  .dword u_seg0, u_seg1, u_seg2, u_seg3
