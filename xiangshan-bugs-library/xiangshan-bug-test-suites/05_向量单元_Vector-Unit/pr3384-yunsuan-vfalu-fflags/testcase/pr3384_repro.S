# #3384 bump yunsuan: fix fflags update（向量浮点加法器 sNaN 误置 NV）
#
# 修复提交 44af22172d（2024-08-16，"bump yunsuan: fix fflags update"），
# 主仓 diff 只是子模块指针 yunsuan c3cd26b0 -> de7d6f2e；真正改动在
# YunSuan 的 src/main/scala/yunsuan/vector/VectorFloatAdder.scala，三处同样的
# 括号修正（FloatAdderF32WidenF16MixedPipeline ~698、FloatAdderF64WidenPipeline
# ~1981、FloatAdderF16Pipeline ~2652）：
#
#   // bug
#   ((is_fmax_re | is_fmin_re) & (io.maskForReduction(0) & fp_a_is_SNAN)
#                               | (io.maskForReduction(1) & fp_b_is_SNAN))
#   // fix
#   ((is_fmax_re | is_fmin_re) & ((io.maskForReduction(0) & fp_a_is_SNAN)
#                               | (io.maskForReduction(1) & fp_b_is_SNAN)))
#
# Scala 里 & 的优先级高于 |，所以 bug 版实际解析为
#
#   ((is_fmax_re|is_fmin_re) & (mask0 & a_snan)) | (mask1 & b_snan)
#
# fp_b（即 vs1）的 sNaN 项没有经过 is_fmax_re/is_fmin_re 门控。该表达式是
# fflags_NV_stage0，而 io.fflags 对“非 add/sub/未屏蔽归约”的指令取
# RegEnable(fflags_stage0)（VectorFloatAdder.scala:703-704）。于是任何走
# fflags_stage0 的指令（比较、min/max、sgnj、merge、move、class、被屏蔽的
# 归约）只要 fp_b 出现 sNaN 且 maskForReduction(1)=1，就会误置 NV——哪怕
# 这条指令根本不会做非法运算（例如 vfsgnj 规定永不置异常标志）。
#
# maskForReduction 的来源（XiangShan VFALU.scala:66-73,158-166,237）：
#   srcMaskRShiftForReduction = ((srcMask & vlMask) >> shift)(8*numVecModule-1,0)
# 每个 64bit 子加法器拿到 8bit：低 4 位是 vs2（fp_a）各 lane，高 4 位是
# vs1（fp_b）各 lane；子加法器内部 2bit 为 [fp_b_active, fp_a_active]
# （VectorFloatAdder.scala:201/223-227）。要置上 maskForReduction(1)
# （fp_b 活跃），8bit 切片的高 4 位必须非 0。VLEN=128、e32、vl=4（m1 的
# VLMAX）时 vlMask 只有低 4 位，高 4 位恒 0，所以 m1/vl=4 触发不了；
# 用 e32/m2、vl=8 时切片为 0xFF，fp_b 侧位全 1。F64 同理用 e64/m4、vl=8。
#
# 本程序（两版应不同；差异只允许出现在 fflags，结果数据必须一致）：
#   case 1: e32/m2 vl=8 vfsgnj.vv，vs1[0]=sNaN
#   case 2: e32/m2 vl=8 vfsgnj.vv，vs1[4]=sNaN（第二个 uop）
#   case 3: e32/m2 vl=8 vfsgnj.vv，sNaN 在 vs2（对照，a 侧项有门控）
#   case 4: e32/m2 vl=8 vfsgnj.vv，vs1[0]=qNaN（对照，只有 sNaN 才该触发）
#   case 5: e32/m2 vl=8 vfadd.vv，vs1[0]=sNaN（正对照，NV=0x10 两版都应置）
#   case 6: e64/m4 vl=8 vfsgnj.vv，vs1[0]=sNaN（F64 流水线）
#   data  : case 1 的 vd 逐 lane 检查，应全为 1.0（0x3f800000）
#
# 期望：case 1/2/6 = 0（vfsgnj 不得置 NV）；case 3/4 = 0；case 5 = 0x10；
# data 错 lane 数 = 0。bug 版 case 1/2/6 实测 0x10。

#include "common.inc"

.macro FFLAGS reg
  csrr \reg, fflags
  andi \reg, \reg, 0x1f
.endm

.macro SHOW id, reg
  la a0, msg_case
  call puts
  li a0, \id
  call putdec
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap_default
  csrw mtvec, t0
  # FS/VS = Dirty，向量浮点与 fflags CSR 才可访问
  li t0, 0x6600
  csrs mstatus, t0

  la a0, msg_begin
  call puts

  # ================= case 1：e32/m2 vl=8, vs1[0] = sNaN =============
  la s2, one8
  la s3, snan8_0
  li a0, 8
  vsetvli t0, a0, e32, m2, ta, ma
  vle32.v v4, (s2)              # vs2 = 1.0
  vle32.v v6, (s3)              # vs1[0] = sNaN, 其余 1.0
  la a0, msg_c1b                # 波形窗口起（仅标记 case 1 的触发指令）
  call puts
  csrw fflags, zero
  vfsgnj.vv v2, v4, v6
  FFLAGS s6
  la a0, msg_c1e
  call puts
  la s3, out8
  vse32.v v2, (s3)              # 存结果，验证数据通路不受影响
  SHOW 1, s6

  # ================= case 2：vs1[4] = sNaN（第二个 uop） ============
  la s3, snan8_4
  li a0, 8
  vsetvli t0, a0, e32, m2, ta, ma
  vle32.v v4, (s2)
  vle32.v v6, (s3)
  csrw fflags, zero
  vfsgnj.vv v2, v4, v6
  FFLAGS s7
  SHOW 2, s7

  # ================= case 3：sNaN 在 vs2（fp_a 侧对照） =============
  la s3, snan8_0
  li a0, 8
  vsetvli t0, a0, e32, m2, ta, ma
  vle32.v v6, (s2)              # vs1 全 1.0
  vle32.v v4, (s3)              # vs2[0] = sNaN
  csrw fflags, zero
  vfsgnj.vv v2, v4, v6
  FFLAGS s8
  SHOW 3, s8

  # ================= case 4：vs1[0] = qNaN（对照） =================
  la s3, qnan8_0
  li a0, 8
  vsetvli t0, a0, e32, m2, ta, ma
  vle32.v v4, (s2)
  vle32.v v6, (s3)
  csrw fflags, zero
  vfsgnj.vv v2, v4, v6
  FFLAGS s9
  SHOW 4, s9

  # ================= case 5：vfadd.vv + sNaN（正对照） =============
  la s3, snan8_0
  li a0, 8
  vsetvli t0, a0, e32, m2, ta, ma
  vle32.v v4, (s2)
  vle32.v v6, (s3)
  csrw fflags, zero
  vfadd.vv v2, v4, v6
  FFLAGS s10
  SHOW 5, s10

  # ================= case 6：e64/m4 vl=8, vs1[0] = sNaN ============
  la s2, d64one
  la s3, d64snan0
  li a0, 8
  vsetvli t0, a0, e64, m4, ta, ma
  vle64.v v8, (s2)
  vle64.v v12, (s3)
  csrw fflags, zero
  vfsgnj.vv v4, v8, v12
  FFLAGS s11
  SHOW 6, s11

  # ================= 结果数据检查：out8 应全为 1.0 =================
  la s3, out8
  li s1, 0                      # 错 lane 数
  li s2, 8
  li s4, 0x3f800000
rc_loop:
  lw t0, 0(s3)
  beq t0, s4, rc_next
  addi s1, s1, 1
rc_next:
  addi s3, s3, 4
  addi s2, s2, -1
  bnez s2, rc_loop
  la a0, msg_bad
  call puts
  mv a0, s1
  call putdec

  # ================= 自检（按规范期望） ============================
  bnez s6, fail
  bnez s7, fail
  bnez s8, fail
  bnez s9, fail
  li t0, 0x10
  bne s10, t0, fail
  bnez s11, fail
  bnez s1, fail
  la a0, msg_pass
  call puts
  j halt

fail:
  la a0, msg_fail
  call puts
  j halt

.section .rodata
msg_begin: .asciz "BEGIN pr3384\n"
msg_c1b:   .asciz "CASE1B\n"
msg_c1e:   .asciz "CASE1E\n"
msg_case:  .asciz "case "
msg_bad:   .asciz "badlanes="
msg_pass:  .asciz "PASS pr3384\n"
msg_fail:  .asciz "FAIL pr3384\n"

.section .data
.balign 64
one8:      .word 0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000
snan8_0:   .word 0x7f800001,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000
snan8_4:   .word 0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x7f800001,0x3f800000,0x3f800000,0x3f800000
qnan8_0:   .word 0x7fc00000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000,0x3f800000
.balign 64
d64one:    .dword 0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000
d64snan0:  .dword 0x7ff0000000000001,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000,0x3ff0000000000000
.balign 64
out8:      .zero 64
