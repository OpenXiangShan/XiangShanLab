# PR #3424 / RTL 3fbc86fc 复现程序：PA48（48 位物理地址）缺陷
#
# 改前（3fbc86fc）:
#   * PMA.scala 默认 DDR 区间只有 0x0 ~ 0x1000000000L（2^36），
#     所以 PA >= 2^36 的 load/store 在 M 模式就直接 access fault（cause 5/7）；
#   * MMUBundle.scala 的 PteBundle.isAf()（EnableSv48 = false 时同样）为
#     !(ppn_high === 0)，而 Sv39 分支上还额外要求 ppn(ppnLen-1, vpnnLen*3) === 0，
#     即 PPN[35:27] = 0（PA < 2^39）；不满足时叶 PTE 在 PTW 阶段被判成 af。
# 改后（4e811ad7）: PMA 默认区间扩到 2^48，isAf() 只检查 PPN[43:36]（PA >= 2^48
# 才 fault）。
#
# 本程序（32 项顺序）：
#   slot0  S 模式 Sv39: VA 0x40000000 -> PA 512 GiB（PPN[35:27] != 0，触发 MMU af）
#   slot1  S 模式 Sv39: VA 0x40200000 -> PA 8 GiB   （同一条 walk 路径、低 PPN，对照）
#   slot2  M 模式 store: PA 64 GiB   （>= 2^36，触发 PMA）
#   slot3  M 模式 store: PA 512 GiB  （>= 2^36，触发 PMA）
#   slot4  M 模式 load : PA 8 GiB    （< 2^36，对照）
#
# 期望（同一 bin）：
#   改前 3fbc86fc: slot0 cause=5 (mtval=VA), slot1 OK, slot2/3 cause=7, slot4 OK
#                   -> 打印 BUG pr3424
#   改后 4e811ad7 系: 五个 slot 全部 reached=1、没有 trap -> 打印 PASS pr3424
#   两版都要 HIT GOOD TRAP。
#
# 注：本.emulator 的 L2 TemporalPrefetch 在"记录到 >= 2^36 的地址"时断言
# （TemporalPrefetch.scala:262），而它只在第二次及以后的 data load 上录制。
# 所以本程序只安排了一次高地址 load（slot0，必须是全程序第一条 data load），
# 其余高地址访问都用 store（store 不触发该预取器训练）。见 README 备注。
#
# 页表（.pt 固定在 0x80010000）：
#   root[1] -> l1；root[2] = 1 GiB identity 0x80000000（S 模式的代码/数据/页表）
#   l1[0] = PA 512 GiB 叶（PPN[35:27] != 0）
#   l1[1] = PA 8 GiB 叶
#   l1[3] = UART 0x40600000 4K identity（S 模式打印用）
# satp = Sv39 | PPN(0x80010000) = 0x8000000000080010；pmpcfg0 = 0x1f 打开 PMP。

.section .text.init,"ax",@progbits
.globl _start
_start:
  li    sp, 0x80100000
  la    t0, trap
  csrw  mtvec, t0
  # open PMP（S 模式访问用）
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0
  li    s2, 0
  li    s3, 0
  la    s5, panic

  # Sv39 根表 + 进入 S 模式
  li    t0, 0x8000000000080010
  csrw  satp, t0
  sfence.vma zero, zero
  li    t0, (1 << 11)              # mstatus.MPP = S
  csrw  mstatus, t0
  la    t0, s_entry
  csrw  mepc, t0
  mret

# ---------------------------------------------------------------------------
# 回到 M 模式后的 PMA 部分
m_return:
  la    s5, panic
  # slot2: M 模式 store PA 64 GiB
  li    s2, 0
  li    s3, 0
  li    s0, 0x1000000000
  li    s6, 0
  la    s5, 0f
  sd    zero, 0(s0)
  li    s6, 1
0:
  la    s5, panic
  call  rec2
  # slot3: M 模式 store PA 512 GiB
  li    s2, 0
  li    s3, 0
  li    s0, 0x8000000000
  li    s6, 0
  la    s5, 0f
  sd    zero, 0(s0)
  li    s6, 1
0:
  la    s5, panic
  call  rec3
  # slot4: M 模式 load PA 8 GiB（对照）
  li    s2, 0
  li    s3, 0
  li    s0, 0x200000000
  li    s6, 0
  la    s5, 0f
  ld    t1, 0(s0)
  li    s6, 1
0:
  la    s5, panic
  call  rec4
  j     report

# ---------------------------------------------------------------------------
# S 模式部分（identity 映射，两条 Sv39 翻译的 load）
.balign 4
s_entry:
  # slot0: VA 0x40000000 -> PA 512 GiB（全程序第一条 data load）
  li    s2, 0
  li    s3, 0
  li    s0, 0x40000000
  li    s6, 0
  la    s5, 0f
  ld    t1, 0(s0)
  li    s6, 1
0:
  la    s5, panic
  call  rec0
  # slot1: VA 0x40200000 -> PA 8 GiB（对照）
  li    s2, 0
  li    s3, 0
  li    s0, 0x40200000
  li    s6, 0
  la    s5, 0f
  ld    t1, 0(s0)
  li    s6, 1
0:
  la    s5, panic
  call  rec1
  ecall                            # cause 9 -> 回 M 模式

# ---------------------------------------------------------------------------
report:
  li    s7, 0x80090000
  li    s11, 0
  li    s8, 1
1:
  slli  t0, s11, 5
  add   s9, s7, t0
  ld    t0, 0(s9)
  and   s8, s8, t0
  la    a0, msg_slot
  call  puts
  mv    a0, s11
  call  putdec
  la    a0, msg_reach
  call  puts
  ld    a0, 0(s9)
  call  puthex
  la    a0, msg_cause
  call  puts
  ld    a0, 8(s9)
  call  puthex
  la    a0, msg_mtval
  call  puts
  ld    a0, 16(s9)
  call  puthex
  addi  s11, s11, 1
  li    t0, 5
  blt   s11, t0, 1b
  bnez  s8, pass
  la    a0, msg_bug
  call  puts
  j     halt
pass:
  la    a0, msg_pass
  call  puts
  j     halt

# ---------------------------------------------------------------------------
.macro REC_ n
  li    t5, 0x80090000
  addi  t6, t5, 32*\n
  sd    s6, 0(t6)
  sd    s2, 8(t6)
  sd    s3, 16(t6)
.endm
rec0: REC_ 0; ret
rec1: REC_ 1; ret
rec2: REC_ 2; ret
rec3: REC_ 3; ret
rec4: REC_ 4; ret

# ---------------------------------------------------------------------------
.balign 4
trap:
  csrr  s2, mcause
  csrr  s3, mtval
  li    t0, 9
  beq   s2, t0, back_to_m          # S 模式 ecall
  csrw  mepc, s5                   # 其它 trap：回到该 case 的 resume 标签
  mret
back_to_m:
  li    t0, 0x1800                 # mstatus.MPP = M
  csrrs zero, mstatus, t0
  la    t0, m_return
  csrw  mepc, t0
  mret

panic:
  la    a0, msg_panic
  call  puts
  mv    a0, s2
  call  puthex
  j     halt

#include "common.inc"
.section .rodata
msg_slot:  .asciz "slot "
msg_reach: .asciz "  reach "
msg_cause: .asciz "  cause "
msg_mtval: .asciz "  mtval "
msg_pass:  .asciz "PASS pr3424"
msg_bug:   .asciz "BUG pr3424"
msg_panic: .asciz "PANIC mcause="

# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root:                               # 0x80010000
  .zero 8
  .quad ((0x80011 << 10) | 0x1)     # [1] -> l1 (VA 0x4000_0000..0x7fff_ffff)
  .quad ((0x80000 << 10) | 0xCF)    # [2] 1 GiB identity 0x8000_0000
  .zero (4096 - 24)
.balign 4096
l1:                                 # 0x80011000
  .quad ((0x8000000 << 10) | 0xCF)  # [0] VA 0x4000_0000 -> PA 512 GiB（高 PPN）
  .quad ((0x200000 << 10) | 0xCF)   # [1] VA 0x4020_0000 -> PA 8 GiB
  .zero 8
  .quad ((0x40600 << 10) | 0xCF)    # [3] VA 0x4060_0000 -> UART
  .zero (4096 - 32)
