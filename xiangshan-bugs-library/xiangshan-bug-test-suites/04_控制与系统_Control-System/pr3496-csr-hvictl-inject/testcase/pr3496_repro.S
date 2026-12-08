# #3496 NewCSR/H 扩展：hvictl.VTI 注入的虚拟中断不会被投递
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3496
#   “fix(csr): add support virtual interrupt for hvictl csr injection”
# 实际 RTL 修复提交：9205730d4e（2024-09-04 18:16）
#   （PR 里另一个 37e0d55e 的 assert 修改变更已在 PR 合并前单独合入，
#    清单里“出现 Bug 时的 RTL 版本号”37e0d55e 就是 9205730d4e 的直接
#    父提交；紧随其后的 c8581ad66e 只是 difftest 子模块 bump）
#
# 缺陷链（InterruptFilter.scala，37e0d55e）：
#   Candidate1..3：VSEIP 相关的三条路径（vsip.VSEIP & vsie.VSEIE）
#   Candidate4   ：hvictl.VTI == 0 时 vsie & vsip 有任意中断
#   Candidate5   ：hvictl.VTI == 1 && hvictl.IID != 9
#                   —— hypervisor 通过 hvictl 注入的虚拟中断
#   改前只有 Candidate1..4 能造成 vsIRVec，再经 normalIntrVec 让
#   interruptVec.valid 置位；Candidate5 只算出了 vstopi 的 IID/IPRIO，
#   却没有任何一条路径把它送进 `normalIntrVec`：
#       io.out.interruptVec.valid := delayedIntrVec.orR
#   于是当 VTI=1、IID!=9、且 vsip/vsie 没有别的中断时，这份“注入的
#   虚拟中断”永远不投递——VS 里的客户机挂死。改后：
#       val viIsHvictlInjectReg = RegInit(false.B)
#       viIsHvictlInjectReg := vsIRModeCond && SelectCandidate5
#       io.out.interruptVec.valid := delayedIntrVec.orR || delayedVIIsHvictlInjectReg
#       io.out.virtualInterruptIsHvictlInject := delayedVIIsHvictlInjectReg & !delayedNMI
#   再由 TrapHandleModule（vsHasIR |= hasIR && virtualInterruptIsHvictlInject）
#   把陷入目标定为 VS，TrapEntryVSEvent 把 vscause.ExceptionCode 换成
#   hvictl.IID（改前恒为 highPrioTrapNO），并跳过“VS 只认 VSEI/VSTI/
#   VSSI/local”的断言。
#
# 触发条件：
#   * M 模式启动：配 PMP（TOR 覆盖全部物理地址，R/W/X），mstatus.MPP=S，
#     mret 进 HS 模式；
#   * HS 模式：hvictl = VTI(bit30)=1 | IID(27:16)=5（VSTI，≠9）；
#     hstatus.SPV=1、sstatus.SPP=1、sstatus.SIE=0，sret 进 VS 模式；
#   * VS 模式：vstvec 指向本程序的 vs_handler；
#     相位 A：vsstatus.SIE=0，空转 2000 次——不应陷入（注入受
#             vsIRModeCond = VS && vsstatus.SIE 门控）；
#     相位 B：csrsi sstatus,2（置 vsstatus.SIE=1）后空转——改前永不
#             陷入（BUG：超时），改后立即陷入 vstvec，vscause =
#             {Interrupt=1, code=hvictl.IID=5}，sepc 落在相位 B 的循环里。
#   注意 vsip/vsie 全程为 0，Candidate1..4 全不成立，只可能靠
#   Candidate5 注入。
#
# 判定：相位 B 在超时前陷入、vscause == 0x8000000000000005、相位标记
#       为 B → PASS pr3496；否则 BUG pr3496（NO_TRAP / 相位 A 误陷 /
#       scause 不符 都算 BAD）。
#include "common.inc"

.equ MSTATUS_FS_VS, 0x6600        # mstatus.FS = mstatus.VS = Dirty(3)
.equ HVICTL_VTI_IID5, 0x40050000  # VTI=1(bit30) | IID=5(27:16)
.equ SCAUSE_VSTI, 0x8000000000000005  # Interrupt=1, code=5(VSTI)

# 打印一个 64 位值
.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap_default
  csrw mtvec, t0
  li t0, MSTATUS_FS_VS
  csrs mstatus, t0

  # PMP：入口 0 TOR [0, 2^56)，R/W/X —— S/VS 模式访存和取指都放行
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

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

  # hvictl：VTI=1、IID=5
  li t0, HVICTL_VTI_IID5
  csrw hvictl, t0
  csrr s3, hvictl
  PRV msg_hvictl, s3
  csrr s2, hstatus
  PRV msg_hstatus, s2

  # hstatus.SPV=1；sstatus.SPP=1、SIE=0，然后 sret 进 VS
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
  la a0, msg_vs
  call puts
  csrr s4, sstatus
  PRV msg_sstatus, s4
  csrr s5, scause
  PRV msg_scause, s5

  # vstvec = vs_handler
  la t0, vs_handler
  csrw stvec, t0
  csrr s7, stvec
  PRV msg_stvec, s7

  # ---- 相位 A：SIE=0，不应陷入 ----
  li s11, 0
  li s10, 2000
1:
  addi s10, s10, -1
  bnez s10, 1b
  la a0, msg_phase_a
  call puts

  # ---- 相位 B：置 SIE=1，应立即被注入的虚拟中断陷入 ----
  li s11, 1
  csrsi sstatus, 2
loopB_start:
  li s10, 2000
2:
  addi s10, s10, -1
  bnez s10, 2b
loopB_end:
  la a0, msg_notrap
  call puts
  la a0, msg_bug
  call puts
  j halt

vs_handler:
  la a0, msg_trap
  call puts
  csrr s4, scause
  PRV msg_scause, s4
  csrr s5, sepc
  PRV msg_sepc, s5
  csrr s6, stval
  PRV msg_stval, s6
  la a0, msg_phase
  call puts
  mv a0, s11                     # 0 = 相位A, 1 = 相位B
  call putdec
  # 必须是相位 B 被陷入
  li t0, 1
  bne s11, t0, bad
  # vscause 必须是 {Interrupt, VSTI}
  li t0, SCAUSE_VSTI
  bne s4, t0, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:       .asciz "IN_M\n"
msg_hs:      .asciz "IN_HS\n"
msg_vs:      .asciz "IN_VS\n"
msg_hstatus: .asciz "HSTATUS "
msg_hvictl:  .asciz "HVICTL "
msg_sstatus: .asciz "SSTATUS "
msg_scause:  .asciz "SCAUSE "
msg_stvec:   .asciz "STVEC "
msg_phase_a: .asciz "PHASE_A_DONE\n"
msg_notrap:  .asciz "NO_TRAP\n"
msg_trap:    .asciz "VS_TRAP\n"
msg_sepc:    .asciz "SEPC "
msg_stval:   .asciz "STVAL "
msg_phase:   .asciz "PHASE "
msg_pass:    .asciz "PASS pr3496\n"
msg_bug:     .asciz "BUG pr3496\n"
