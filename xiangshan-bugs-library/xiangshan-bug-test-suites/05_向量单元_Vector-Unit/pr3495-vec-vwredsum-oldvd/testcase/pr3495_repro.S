# #3495 rv64v 发射：vwredsum 未被标成“部分写 vd”，在 vl 写回那一拍
#       丢掉对旧 vd 的依赖，vta=0 时目的向量组的尾部元素被写成
#       尚未写回的物理寄存器旧内容（随机值）
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3495
# 修复提交：8122913306c0b0d580943db3dd0fde34b929c9c9
#           “fix(rv64v): set vwredsum instructions always depend on oldvd
#            (#3495)”（2024-09-05 16:54）
#   只改 src/main/scala/xiangshan/backend/decode/DecodeUnit.scala 一行：
#     val isWritePartVd = uopSplitType === VEC_VRED || uopSplitType === VEC_0XV
# +                       || uopSplitType === VEC_VWW
#   vwredsum 的 uopSplitType 是 VEC_VWW（VecDecoder.scala:
#   VWREDSUM_VS -> OPIVV(FuType.vipu, VipuType.vwredsum_vs, ..., VEC_VWW)），
#   改前不会被标成“部分写 vd”。
#
# 缺陷链（issue/EntryBundles.scala 的 ignoreOldVd 优化，源操作数 2 = 旧 vd）：
#   ignoreTail  = vlIsVlmax && (vm =/= 0 || vma) && !isWritePartVd
#   ignoreWhole = !vlIsVlmax && (vm =/= 0 || vma) && vta
#   ignoreOldVd = srcIsVec && vlWakeUpByWb && !isDependOldvd &&
#                 !vlIsZero && (ignoreTail || ignoreWhole)
#   ignoreOldVd 置位时把 srcType(2) 直接改成 SrcType.no，并把该源标成 ready：
#   发射时不再等待旧 vd 的生产者写回，数据通路对 SrcType.no 的源不选
#   向量寄存器堆，得到 0；若恰好在同一拍发射（entry 里登记的 srcType
#   还是 vp），则会用尚未写回的那个物理寄存器读出的陈旧值。
#   vwredsum 是“只写 vd[0]”的归约：目的向量组（EEW=2*SEW，LMUL=1 时
#   占 2 个寄存器）里元素 1.. 是 tail 元素，vta=0（tu）时必须保持旧值，
#   所以它真的依赖旧 vd；但改前 isDependOldvd=false、isWritePartVd=false，
#   于是 vl==VLMAX 时 ignoreTail=1，旧 vd 依赖被丢掉。
#   改后 VEC_VWW 进 isWritePartVd，ignoreTail/ignoreWhole 都变 0，
#   旧 vd 恢复依赖。
#
# 触发条件（本程序实测能稳定复现的配方）：
#   * mstatus.FS=VS=Dirty；SEW=32、LMUL=1 的 vwredsum.vs，vm=1、vma=1、
#     vta=0（tu），vl == VLMAX（本例 4）；
#   * 旧 vd（vd 组的两个寄存器）由一个**紧邻在 vsetvl 之前**的向量
#     load 产生：vle64.v v4, (pat) → vsetivli e32,m1,tu,ma →
#     vwredsum.vs v4,v2,v1；
#   * 关键在于“旧 vd 的生产者还在流水线里、而 vl 写回事件恰好发生在
#     vwredsum 已经在向量发射队列里等待的时候”——此时 ignoreOldVd 置位。
#     若把 vsetvl 的 avl 换成寄存器（ld a1 → vsetvli x0,a1）或把旧 vd
#     换成 vmv/vdiv，实测都不触发（见“对照”）。
#
# 本程序（改前应错，改后应全对）：
#   TRIG k (k=0..7)：vl=4=VLMAX、tu、旧 vd 来自不同的 vle64.v 数据块，
#       期望 vd 组四个 64 位元素 = {110, Pt1, Pt2, Pt3}
#       （vd0 = vs1[0] + Σ vs2 = 100 + 1+2+3+4）；改前 vd[1] 读到的是
#       物理寄存器里的陈旧随机值（每次运行/每轮都可能不同）。
#   对照 A（TA）：同一配方但 vta=1（ta），尾部 agnostic，只检查 vd0=110。
#   对照 B（VL3）：vl=3 < VLMAX、tu，只检查 vd0=106 与尾部保持。
#   对照 C（VMV）：vl=4=VLMAX、tu，旧 vd 由 vmv.v.x 写（早已写回），
#       两版都应正确。
# 判定：所有检查通过 → PASS pr3495，否则 BUG pr3495（BADCNT 计数）。
#include "common.inc"

.equ MSTATUS_FS_VS, 0x6600        # mstatus.FS = mstatus.VS = Dirty(3)

# 打印一个 64 位值
.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

# 读回 v4/v5 两个寄存器（4 个 64 位元素）
.macro STORE_VD
  la s3, out64
  vsetivli x0, 4, e64, m2, ta, ma
  vse64.v v4, (s3)
  ld s4, 0(s3)
  ld s5, 8(s3)
  ld s6, 16(s3)
  ld s7, 24(s3)
.endm

# TRIG：触发例。off = 数据块字节偏移，e1/e2/e3 = 该块的期望 64 位元素 1..3
.macro TRIG k, off, e1, e2, e3
  vsetivli x0, 4, e64, m2, ta, ma
  la s0, pat+\off
  vle64.v v4, (s0)                  # 旧 vd 生产者（紧邻 vsetvl 之前）
  vsetivli x0, 4, e32, m1, tu, ma   # vl=VLMAX，vta=0
  vwredsum.vs v4, v2, v1            # vd[0]=vs1[0]+Σvs2；vd[1..] 是 tail
  STORE_VD
  # 检查四个元素
  li s9, 0x6e
  beq s4, s9, 1f
  addi s8, s8, 1
  j 4f
1:
  li s9, \e1
  beq s5, s9, 2f
  addi s8, s8, 1
  j 4f
2:
  li s9, \e2
  beq s6, s9, 3f
  addi s8, s8, 1
  j 4f
3:
  li s9, \e3
  beq s7, s9, 4f
  addi s8, s8, 1
4:
  la a0, msg_trig
  call puts
  li a0, \k
  call putdec
  PRV msg_0, s4
  PRV msg_1, s5
  PRV msg_2, s6
  PRV msg_3, s7
  la a0, msg_nl
  call puts
.endm

# 对照 A：vta=1（ta），尾部 agnostic，只检查 vd0
.macro CTRL_TA k, off
  vsetivli x0, 4, e64, m2, ta, ma
  la s0, pat+\off
  vle64.v v4, (s0)
  vsetivli x0, 4, e32, m1, ta, ma
  vwredsum.vs v4, v2, v1
  STORE_VD
  li s9, 0x6e
  beq s4, s9, 1f
  addi s8, s8, 1
1:
  la a0, msg_ta
  call puts
  li a0, \k
  call putdec
  PRV msg_0, s4
  PRV msg_1, s5
  PRV msg_2, s6
  PRV msg_3, s7
  la a0, msg_nl
  call puts
.endm

# 对照 B：vl=3 < VLMAX，tu；只写 vd[0]，其余 tail 必须保持
.macro CTRL_VL3 k, off, e1, e2, e3
  vsetivli x0, 4, e64, m2, ta, ma
  la s0, pat+\off
  vle64.v v4, (s0)
  vsetivli x0, 3, e32, m1, tu, ma
  vwredsum.vs v4, v2, v1
  STORE_VD
  li s9, 0x6a
  beq s4, s9, 1f
  addi s8, s8, 1
  j 4f
1:
  li s9, \e1
  beq s5, s9, 2f
  addi s8, s8, 1
  j 4f
2:
  li s9, \e2
  beq s6, s9, 3f
  addi s8, s8, 1
  j 4f
3:
  li s9, \e3
  beq s7, s9, 4f
  addi s8, s8, 1
4:
  la a0, msg_vl3
  call puts
  li a0, \k
  call putdec
  PRV msg_0, s4
  PRV msg_1, s5
  PRV msg_2, s6
  PRV msg_3, s7
  la a0, msg_nl
  call puts
.endm

# 对照 C：旧 vd 由 vmv.v.x 产生（早已写回），两版都应正确
.macro CTRL_VMV k
  vsetivli x0, 4, e64, m2, ta, ma
  li t0, 0xAAAA
  vmv.v.x v4, t0
  vsetivli x0, 4, e32, m1, tu, ma
  vwredsum.vs v4, v2, v1
  STORE_VD
  li s9, 0x6e
  beq s4, s9, 1f
  addi s8, s8, 1
  j 4f
1:
  li s9, 0xAAAA
  beq s5, s9, 2f
  addi s8, s8, 1
  j 4f
2:
  beq s6, s9, 3f
  addi s8, s8, 1
  j 4f
3:
  beq s7, s9, 4f
  addi s8, s8, 1
4:
  la a0, msg_vmv
  call puts
  li a0, \k
  call putdec
  PRV msg_0, s4
  PRV msg_1, s5
  PRV msg_2, s6
  PRV msg_3, s7
  la a0, msg_nl
  call puts
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap_default
  csrw mtvec, t0

  # 打开 FP/Vector（否则向量指令非法）
  li t0, MSTATUS_FS_VS
  csrs mstatus, t0
  csrr s6, mstatus
  la a0, msg_ms
  call puts
  mv a0, s6
  call puthex

  # vs2 := {1,2,3,4}（e32 lanes）
  la s0, vals32
  vsetivli x0, 4, e32, m1, ta, ma
  vle32.v v2, (s0)

  # vs1[0] := 100（64 位）
  vsetivli x0, 1, e64, m1, ta, ma
  li t0, 100
  vmv.v.x v1, t0

  # 打印一次 vtype/vl 作证据（e32/m1 期望 vtype=0xd0，VL=4）
  vsetivli x0, 4, e32, m1, tu, ma
  csrr s6, vtype
  la a0, msg_vt
  call puts
  mv a0, s6
  call puthex
  csrr s7, vl
  la a0, msg_vl
  call puts
  mv a0, s7
  call puthex

  la a0, msg_begin
  call puts

  li s8, 0                              # BADCNT

  # 触发例：8 个不同的数据块（各自 32 字节，64 字节对齐，制造 L1 miss）
  TRIG 0,   0, 0x2000000, 0x3000000, 0x4000000
  TRIG 1,  64, 0x2000001, 0x3000001, 0x4000001
  TRIG 2, 128, 0x2000002, 0x3000002, 0x4000002
  TRIG 3, 192, 0x2000003, 0x3000003, 0x4000003
  TRIG 4, 256, 0x2000004, 0x3000004, 0x4000004
  TRIG 5, 320, 0x2000005, 0x3000005, 0x4000005
  TRIG 6, 384, 0x2000006, 0x3000006, 0x4000006
  TRIG 7, 448, 0x2000007, 0x3000007, 0x4000007

  # 对照
  CTRL_TA  0,   0
  CTRL_TA  1,  64
  CTRL_VL3 0, 128, 0x2000002, 0x3000002, 0x4000002
  CTRL_VL3 1, 192, 0x2000003, 0x3000003, 0x4000003
  CTRL_VMV 0
  CTRL_VMV 1

  la a0, msg_bad
  call puts
  mv a0, s8
  call putdec

  bnez s8, bad
  la a0, msg_pass
  call puts
  j halt

bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
.balign 64
vals32:
  .word 1, 2, 3, 4
  .word 0, 0, 0, 0
.balign 64
# 8 个 32 字节数据块（每块 4 个 64 位元素）：
#   块 k = {0x1000000+k, 0x2000000+k, 0x3000000+k, 0x4000000+k}
pat:
  .dword 0x1000000, 0x2000000, 0x3000000, 0x4000000
  .balign 64
  .dword 0x1000001, 0x2000001, 0x3000001, 0x4000001
  .balign 64
  .dword 0x1000002, 0x2000002, 0x3000002, 0x4000002
  .balign 64
  .dword 0x1000003, 0x2000003, 0x3000003, 0x4000003
  .balign 64
  .dword 0x1000004, 0x2000004, 0x3000004, 0x4000004
  .balign 64
  .dword 0x1000005, 0x2000005, 0x3000005, 0x4000005
  .balign 64
  .dword 0x1000006, 0x2000006, 0x3000006, 0x4000006
  .balign 64
  .dword 0x1000007, 0x2000007, 0x3000007, 0x4000007

msg_ms:    .asciz "MSTATUS "
msg_vt:    .asciz "VTYPE "
msg_vl:    .asciz "VL "
msg_begin: .asciz "BEGIN pr3495\n"
msg_trig:  .asciz "TRIG "
msg_ta:    .asciz "CTRL_TA "
msg_vl3:   .asciz "CTRL_VL3 "
msg_vmv:   .asciz "CTRL_VMV "
msg_0:     .asciz " VD0 "
msg_1:     .asciz " VD1 "
msg_2:     .asciz " VD2 "
msg_3:     .asciz " VD3 "
msg_nl:    .asciz "\n"
msg_bad:   .asciz "BADCNT "
msg_pass:  .asciz "PASS pr3495\n"
msg_bug:   .asciz "BUG pr3495\n"

.section .bss
.balign 16
out64: .space 32
