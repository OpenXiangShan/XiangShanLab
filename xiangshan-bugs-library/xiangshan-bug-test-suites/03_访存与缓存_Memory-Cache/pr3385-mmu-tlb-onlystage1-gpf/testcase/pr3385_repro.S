# #3385 L1TLB, RVH: fix the wrong gpf because checking s2 when ptw resp is onlystage1
#
# 修复提交 cfa0c5064e34b371e8c85e8ac060241fb339ef12（2024-08-16 10:48）
# diff（src/main/scala/xiangshan/cache/mmu/TLB.scala，perm_check 内）：
#
#   val hasS2xlate = s2xlate =/= noS2xlate
# + val onlyS1 = s2xlate === onlyStage1
#   val onlyS2 = s2xlate === onlyStage2
#   ...
# - val s2_valid = hasS2xlate && portTranslateEnable(idx)
# + val s2_valid = hasS2xlate && !onlyS1 && portTranslateEnable(idx)
#
# 缺陷机理：
#   1) 改前 s2_valid 把 onlyStage1 也算成“需要做 stage-2 检查”，于是
#      gpf.ld := (ldGpf || g_ldUpdate) && s2_valid && !af && !hasPf
#      会对一条只经过 stage-1 翻译的访存做 stage-2 的 gpf/A-D 判定。
#   2) onlyStage1 请求根本不会调用 HPTW（PageTableWalker：to_hptw_req 只在
#      s2xlate === allStage 时发起），所以 PTW 响应里的 h_resp
#      （PageTableWalker.scala:251  io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)）
#      取的是寄存器 hptw_resp —— 它只在 io.hptw.resp.fire 时被写
#      （PageTableWalker.scala:396-402），即“上一次 stage-2 走表的残留值”。
#   3) L1TLB refill 时无条件搬运它（MMUBundle.scala:342
#      this.g_perm.applyS2(item.s2)），于是残留的 g_perm.pf / r / a 直接参与
#      本次 onlyStage1 访存的判定，把上一次 G-stage 走表的结果“串”到本次访问上。
#
# 触发条件（从上面推导）：
#   a) 先制造一次真实的 G-stage page fault，让 hptw_resp 里留下 gpf=1；
#      ——用 VS 模式 load 一个 G-stage 未映射的 GPA（本程序 0x80020000）；
#   b) 立刻把 hgatp 置 Bare，用 HS 模式的 HLV.D 访问一个全新的 VA
#      （本程序 0x80050000）。此时 s2xlate = onlyStage1，PTW 响应的 h_resp
#      仍是 a) 留下的 gpf=1；
#   c) 改前版本据此报 load guest-page fault（cause 21），改后版本正常完成。
#
# 对照（证明“串值”确实是原因）：
#   d) 再用一次成功的 allStage 走表（VS load 0x80040000，G-stage 有 0xCF 叶）
#      把 hptw_resp 刷成 r=1/a=1/gpf=0；
#   e) 对另一个新 VA（0x80060000）重做 b) 的 HLV.D —— 两版都不应报错。
#
# 另一个关键点：onlyStage1 的 s2xlate 来源（TLB.scala 的 req_out_s2xlate：
#   hgatp.mode === 0 || req_need_gpa -> onlyStage1），所以 hgatp=Bare 时
#   HS 模式的 hyperinst（HLV）就是 onlyStage1。
#
# HLV.D 编码（-march 不含 H，用 .word 写）：
#   HLV_D = b011011000000?????100?????1110011（rocket-chip Instructions.scala）
#   hlv.d t1, (t0) = 0x6c02c373
#
# 期望：poison=1（case A 的 G-stage 故障）、
#       trigger=1（改前）/ 0（改后）、rearmfault=0、ctrlfault=0、unexp=0。

#include "common.inc"
#include "mmu.inc"

.equ VSATPPN, (0x80010000 >> 12)      # 两级 4K stage-1 表（vs_l1 直接用 4K 一页）
.equ HGATPPPN, (0x80018000 >> 12)     # Sv39x4 三级 G-stage 表根（16K 对齐）
.equ HLV_D_T1_T0, 0x6c02c373

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  li t0, (1 << 19)                    # 清 mstatus.MXR（G-stage 判 r 用）
  csrc mstatus, t0
  li s1, 0                            # poison  次数（期望 1）
  li s3, 0                            # trigger onlyStage1 误报 gpf 次数（改前 1）
  li s5, 0                            # rearm 阶段异常（期望 0）
  li s7, 0                            # control onlyStage1 误报 gpf 次数（期望 0）
  li s9, 0                            # 其它意外异常（期望 0）

  # ================= case A：VS 模式，G-stage 未映射 -> 真实 gpf ==========
  li a0, HGATPPPN
  li a1, VSATPPN
  call mmu_setup
  la t0, trap_a
  csrw mtvec, t0
  la a0, vs_poison
  call mmu_enter_vs
  j fail

.balign 64
vs_poison:
  li t0, 0x80020000                   # stage-1 有 0xCF 叶，G-stage 无映射
  ld t1, 0(t0)                        # 期望 cause 21（guest-page fault）
  ecall                               # cause 10 -> M
  j fail

.balign 64
trap_a:
  csrr t1, mcause
  li t2, 10
  beq t1, t2, stage2
  li t2, 21
  bne t1, t2, unexp
  addi s1, s1, 1                      # 真实的 G-stage 故障，同时把 hptw_resp 污染成 gpf=1
  csrr t1, mepc
  addi t1, t1, 4
  csrw mepc, t1
  mret

  # ================= case B：hgatp=Bare -> onlyStage1 HLV.D ==============
stage2:
  li a0, 0                            # hgatp = Bare
  li a1, VSATPPN
  call mmu_setup
  la t0, trap_b
  csrw mtvec, t0
  la t0, hs_trigger
  csrw mepc, t0
  li t0, (1 << 11)                    # MPP = S
  csrw mstatus, t0
  li t0, (1 << 8)                     # hstatus.SPVP = 1（stage-1 按 S 权限查）
  csrw hstatus, t0
  mret

.balign 64
hs_trigger:
  li t0, 0x80050000                   # 全新 VA，stage-1 有 0xCF 叶
  .word HLV_D_T1_T0                   # onlyStage1；改前用残留 h_resp 判 gpf
  ecall                               # cause 9
  j fail

.balign 64
trap_b:
  csrr t1, mcause
  li t2, 9
  beq t1, t2, stage3
  li t2, 21
  bne t1, t2, unexp
  addi s3, s3, 1                      # 改前在这里误报 cause 21
  csrr t1, mepc
  addi t1, t1, 4
  csrw mepc, t1
  mret

  # ================= case C：成功的 allStage 走表，把 hptw_resp 刷成可访问 ==
stage3:
  li a0, HGATPPPN
  li a1, VSATPPN
  call mmu_setup
  la t0, trap_c
  csrw mtvec, t0
  la a0, vs_rearm
  call mmu_enter_vs
  j fail

.balign 64
vs_rearm:
  li t0, 0x80040000                   # G-stage 有 0xCF 叶 -> 正常完成
  ld t1, 0(t0)
  ecall
  j fail

.balign 64
trap_c:
  csrr t1, mcause
  li t2, 10
  beq t1, t2, stage4
  addi s5, s5, 1
  csrr t1, mepc
  addi t1, t1, 4
  csrw mepc, t1
  mret

  # ================= case D：对照，同一 onlyStage1 路径不应报错 ===========
stage4:
  li a0, 0
  li a1, VSATPPN
  call mmu_setup
  la t0, trap_d
  csrw mtvec, t0
  la t0, hs_ctrl
  csrw mepc, t0
  li t0, (1 << 11)
  csrw mstatus, t0
  li t0, (1 << 8)
  csrw hstatus, t0
  mret

.balign 64
hs_ctrl:
  li t0, 0x80060000
  .word HLV_D_T1_T0
  ecall
  j fail

.balign 64
trap_d:
  csrr t1, mcause
  li t2, 9
  beq t1, t2, done
  li t2, 21
  bne t1, t2, unexp
  addi s7, s7, 1
  csrr t1, mepc
  addi t1, t1, 4
  csrw mepc, t1
  mret

unexp:
  addi s9, s9, 1
  csrr t1, mepc
  addi t1, t1, 4
  csrw mepc, t1
  mret

done:
  la a0, msg_poison
  call puts
  mv a0, s1
  call putdec
  la a0, msg_trig
  call puts
  mv a0, s3
  call putdec
  la a0, msg_rearm
  call puts
  mv a0, s5
  call putdec
  la a0, msg_ctrl
  call puts
  mv a0, s7
  call putdec
  la a0, msg_unexp
  call puts
  mv a0, s9
  call putdec
  la a0, msg_nl
  call puts
  li t0, 1
  bne s1, t0, fail                    # 前置污染必须成立
  bnez s3, fail                       # 规范：onlyStage1 不得报 gpf
  bnez s5, fail
  bnez s7, fail
  bnez s9, fail
pass:
  la a0, msg_pass
  call puts
  j halt
fail:
  la a0, msg_fail
  call puts
  j halt

.section .rodata
msg_poison: .asciz "poison="
msg_trig:   .asciz " trigger="
msg_rearm:  .asciz " rearmfault="
msg_ctrl:   .asciz " ctrlfault="
msg_unexp:  .asciz " unexp="
msg_nl:     .asciz "\n"
msg_pass:   .asciz "PASS pr3385\n"
msg_fail:   .asciz "FAIL pr3385\n"

# ---------------- stage-1（Sv39，0x80010000 起） ----------------
.section .pt,"aw",@progbits
.balign 4096
vs_root:                              # 0x80010000：[2] -> vs_l1
  .zero 16
  .quad ((0x80011 << 10) | 0x1)
  .zero (4096 - 24)
.balign 4096
vs_l1:                                # 0x80011000：[0] -> vs_l0
  .quad ((0x80012 << 10) | 0x1)
  .zero (4096 - 8)
.balign 4096
vs_l0:                                # 0x80012000：2MB 内 512 个 identity 4K 叶
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr

# ---------------- 占位，把 g_root 推到 0x80018000 ----------------
.balign 4096
pad0: .zero 4096
.balign 4096
pad1: .zero 4096
.balign 4096
pad2: .zero 4096
.balign 4096
pad3: .zero 4096
.balign 4096
pad4: .zero 4096

# ---------------- G-stage（Sv39x4，0x80018000 起） ----------------
# 3 级表是必须的：stage-1 页表页本身也要经 G-stage 读取，
# 若用 1GB 叶整体标记“未映射”，连页表都读不到，无法只针对数据页造故障。
.balign 16384
g_root:                               # 0x80018000：[2] -> g_l1（16K 根，索引按 2 位扩展）
  .zero 16
  .quad ((0x8001c << 10) | 0x1)
  .zero (16384 - 24)
.balign 4096
g_l1:                                 # 0x8001c000：[0] -> g_l0（GPA 0x80000000 起 2MB）
  .quad ((0x8001d << 10) | 0x1)
  .zero (4096 - 8)
.balign 4096
g_l0:                                 # 0x8001d000：VPN[0] 索引 0x20-0x3f 未映射
  .set k, 0
  .rept 512
    .if (k >= 0x20) && (k < 0x40)
      .quad 0                                   # GPA 0x80020000-0x8003ffff：gpf
    .else
      .quad (((0x80000 + k) << 10) | 0xCF)      # 其余 identity 0xCF（含页表页、代码）
    .endif
    .set k, k + 1
  .endr
