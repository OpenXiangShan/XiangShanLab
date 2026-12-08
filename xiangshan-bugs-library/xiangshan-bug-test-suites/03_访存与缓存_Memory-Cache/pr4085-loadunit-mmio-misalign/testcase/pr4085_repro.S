# PR #4085: LoadUnit 的 s2_check_mmio 没有考虑已经存在的 pf/af，导致
#           “带访问异常的 MMIO 非对齐 load”被错误报到 loadAddrMisaligned
#           （cause 4），而正确结果应是 loadAccessFault（cause 5）。
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4085
# 缺陷 RTL：75ed9f4b（父提交）；修复 RTL：6aee9d0b
#
# 修复点（src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala）：
#   新增 s2_un_misalign_exception = s2_vecActive && (debug ||
#       selectByFuAndUnSelect(s2_exception_vec, LduCfg, Seq(loadAddrMisaligned)).orR)
#   并令 s2_check_mmio 末尾 && !s2_un_misalign_exception。
#   随后 s2_real_exceptionVec(loadAddrMisaligned) := s2_out.isMisalign && s2_check_mmio
#   在“已有 pf/af”时不再置位。
#
# 触发分析（本程序）：
#   XiangShan 的向量单元步长（unit-stride）load 在 VSplit 里被折算成
#   16B 对齐的块访问（alignedType=0b100，genUSSplitAddr 清低 4 位），
#   LoadUnit 永远看不到非对齐地址。只有 strided/indexed 的向量 load
#   才把元素地址（含非对齐低位）送进 LoadUnit（alignedType=eew），
#   因此用 vlse64.v 制造“非对齐 + 落在同一 16B 内”的元素访问：
#     base = 0x4060_0004，stride = 8，vl = 1
#   0x4060_0000..0x7FFF_FFFF 在 pma_init 里是 TOR 区间
#   [0x3A00_0000, 0x8000_0000)，w=r=1、c=0 → pmp.mmio=1（UART/设备区）。
#   向量访问 uncache 地址本来就带 loadAccessFault：
#     s2_exception_vec(loadAccessFault) := s2_vecActive &&
#       ((s2_isvec||s2_frm_mabuf) && s2_actually_uncache && ...)
#   改前：check_mmio=1（不排除已有 af）→ 同时置 loadAddrMisaligned，
#         异常优先级 misalign(4) > accessFault(5) → mcause=4；
#   改后：un_misalign_exception=1 → check_mmio=0 → 不置 misalign，
#         只剩 loadAccessFault → mcause=5。
#   两版都在 s2 就产生异常（s2_exception=1），不会真的发出 MMIO 读，
#   因此与 emu 的 UART 读模型无关。
#
#   对照：同一指令、base=0x4060_0000（8B 对齐）→ 两版都是 mcause=5，
#   证明 PMA 把该地址判成 MMIO 且“向量访问 uncache 必须报 accessFault”。
#
# 判定：
#   改后（6aee9d0b）：C0=0x5，C1=0x5 → PASS pr4085
#   改前（75ed9f4b）：C0=0x5，C1=0x4 → BUG pr4085
#include "common.inc"
.option norvc

.equ MMIO_BASE, 0x40600000

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # 打开向量扩展：mstatus.VS = Dirty (0b11 << 9)
  li t0, 0x600
  csrs mstatus, t0

  # phase = 0，causes[0..1] = 0
  la t0, phase
  sd zero, 0(t0)
  la t0, causes
  sd zero, 0(t0)
  sd zero, 8(t0)

  la a0, msg_m
  call puts

  # ---- 对照：对齐的 strided 向量 load 读 MMIO（期望 cause 5）----
  li a0, 1
  vsetvli t1, a0, e64, m1, ta, ma
  li t0, MMIO_BASE
  li t2, 8
  vlse64.v v1, (t0), t2

  # ---- 触发：非对齐（且在同一 16B 内）的 strided 向量 load 读 MMIO ----
  li a0, 1
  vsetvli t1, a0, e64, m1, ta, ma
  li t0, MMIO_BASE + 4
  li t2, 8
  vlse64.v v1, (t0), t2

  # ---- 打印两段 mcause ----
  la a0, msg_c0
  call puts
  la t0, causes
  ld a0, 0(t0)
  call puthex
  la a0, msg_c1
  call puts
  la t0, causes
  ld a0, 8(t0)
  call puthex

  # ---- 判定 ----
  la a1, causes
  ld s2, 0(a1)                # cause0（对照）
  ld s3, 8(a1)                # cause1（触发）
  li t3, 5
  bne s2, t3, verdict_err     # 对照不是 5：环境假设不成立
  beq s3, t3, verdict_pass    # 改后：5
  li t3, 4
  beq s3, t3, verdict_bug     # 改前：4
  j verdict_err

verdict_pass:
  la a0, msg_pass
  call puts
  j halt

verdict_bug:
  la a0, msg_bug
  call puts
  j halt

verdict_err:
  la a0, msg_err
  call puts
  j halt

# ---- M 模式 trap handler ------------------------------------------------
# phase 0/1 对应的 cause 记进 causes[]，跳过 4 字节后 mret；
# phase >= 2 的 trap 视为程序错误。
trap:
  csrr t4, mcause
  csrr t5, mepc
  la t0, phase
  ld t1, 0(t0)
  li t2, 2
  bgeu t1, t2, trap_unexpected
  la t2, causes
  slli t3, t1, 3
  add t2, t2, t3
  sd t4, 0(t2)
  addi t1, t1, 1
  sd t1, 0(t0)
  addi t5, t5, 4
  csrw mepc, t5
  mret

trap_unexpected:
  la a0, msg_unexp
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

.section .rodata
msg_m:     .asciz "IN_M\n"
msg_c0:    .asciz "C0 "
msg_c1:    .asciz "C1 "
msg_unexp: .asciz "UNEXPECTED_TRAP "
msg_pass:  .asciz "PASS pr4085 misaligned MMIO vector load reports loadAccessFault (cause 5)\n"
msg_bug:   .asciz "BUG pr4085 misaligned MMIO vector load reports loadAddrMisaligned (cause 4)\n"
msg_err:   .asciz "ERROR pr4085 control case did not report cause 5\n"

.section .bss
.balign 8
phase:   .space 8
causes:  .space 16
