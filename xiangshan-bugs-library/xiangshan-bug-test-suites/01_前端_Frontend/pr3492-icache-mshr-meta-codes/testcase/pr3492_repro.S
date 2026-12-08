# #3492 ICache / IPrefetch：MSHR 把 s1 的 miss 改成 hit 时只更新 waymask、
#       不更新 meta_codes，主流水把“对的 waymask + 旧的 ECC 码”当成
#       meta ECC 损坏（parity 打开时表现为取指 access fault）
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3492
# 修复提交：5ce9470816ee7276fb4885224103507d65cc0407
#           "fix(ICache): MSHR also update meta_codes when updating waymasks (#3492)"
#           （2024-09-06 16:17）；出现 bug 的版本 3adbf906（清单第 45 行）
#   IPrefetch.scala（改前）:
#     s1_meta_codes = Mux1H(s1_waymasks, fromMeta.codes)
#     // s1_waymasks 已经先被 MSHR 更新成 hit，但 fromMeta.codes 仍是
#     // 填充前的 SRAM 读出值 → 选中的 code 与 encodeMetaECC(ptag) 不一致
#   IPrefetch.scala（改后）:
#     update_meta_info 在 ptag_same 时同时返回 new_code := encodeMetaECC(ptag)
#
# 缺陷链路（改动全部在 ICache 内部，软件只通过 sfetchctl 打开 parity 才能看见）：
#   IPrefetch s1 处理块 X 时，MissUnit 恰好返回 X 的填充（fromMSHR.valid）
#     → update_waymask 把 s1_waymasks 从 miss 改成 hit，
#       但 s1_meta_codes 仍从填充前的 meta 读出值里 Mux1H → 旧 code；
#   toWayLookup 在 fromMSHR.valid 那一拍被挡住，下一拍把这条“hit+旧 code”
#     的条目写进 WayLookup；
#   ICacheMainPipe s1: hit_num==1 且 encodeMetaECC(ptag) =/= meta_codes
#     → s1_meta_corrupt 置位（假 ECC 错）；
#   sfetchctl[0]（0x9e0）打开时：s1_meta_exception = af → IFU 收到取指异常
#     → 程序在完全合法的代码地址上收到 mcause=1（instruction access fault），
#       同时 io.errors 上报 BEU（0x38010000，bit0 = I_ECC）。
#   改后：MSHR 更新 waymask 的同时把 meta_codes 改成 encodeMetaECC(ptag)，
#     两者一致，不会再有假 af / 假 I_ECC 事件。
#
# 触发窗口：同一个 cache 块 X 的“填充返回”必须与 IPrefetch 对 X 的 s1 处理
#   同拍（或该请求正卡在 s1 的 m_enqWay 等状态里跨过这一拍）。本程序用一个
#   内核只有 addi/bnez 的紧循环（4 字节，落在同一 64B 行）制造密集的
#   “同一块” FTQ 预取流：FTQ 预测器把回边预测为 taken 后，连续多个 FTQ 表项
#   都指向同一行，IPrefetch 连续处理同一 (vSetIdx, ptag) 的请求，其中一条
#   会撞上该行的 MSHR 填充返回；外层每圈 fence.i 把所有行作废，保证每圈都
#   重新产生填充。
#
# 判定：
#   改前 emu：出现 mcause=1 的陷阱（trap_h 计数）且/或 BEU accrued bit0=1
#             → 打印 BUG pr3492；
#   改后 emu：两者都为 0 → PASS pr3492 → HIT GOOD TRAP。
#include "common.inc"

.equ SFETCHCTL,   0x9e0           # sfetchctl, bit0 = ICACHE_PARITY_ENABLE
.equ BEU_BASE,    0x38010000      # BusErrorUnit (L2Top)
.equ SAVE_BASE,   0x80100000      # trap 现场保存区（8B 对齐）
.equ ITER,        20              # 外层圈数（每圈一次 fence.i）
.equ INNER,       32              # 内层紧循环次数（制造同块预取流）

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  li t0, SAVE_BASE
  csrr t1, mcycle                 # 记录起始 mcycle，用于把陷阱时刻换算成相对周期
  sd t1, 104(t0)
  csrw mscratch, t0               # mscratch = 保存区基址（trap_h 用）
  sd zero,  0(t0)
  sd zero,  8(t0)
  sd zero, 16(t0)
  sd zero, 24(t0)
  sd zero, 32(t0)
  sd zero, 40(t0)
  sd zero, 48(t0)
  sd zero, 56(t0)
  sd zero, 64(t0)
  sd zero, 72(t0)
  sd zero, 80(t0)
  sd zero, 88(t0)
  sd zero, 96(t0)
  la t0, trap_h
  csrw mtvec, t0

  # 打开 ICache parity：只有这样 meta ECC 假错才会变成架构可见的取指异常
  li t1, 1
  csrw SFETCHCTL, t1
  csrr t5, SFETCHCTL
  la a0, msg_sfc
  call puts
  mv a0, t5
  call puthex

  # BEU：打印 enable（bit0 应为 1），清 accrued，回读
  li s1, BEU_BASE
  ld t5, 0x10(s1)
  la a0, msg_ben
  call puts
  mv a0, t5
  call puthex
  sd zero, 0x20(s1)
  ld t5, 0x20(s1)
  la a0, msg_acc
  call puts
  mv a0, t5
  call puthex

  li s2, 0
  li s3, ITER
outer:
  fence.i                         # 作废 ICache 全部 valid，迫使每圈重新填充
  li t3, INNER
inner:
  addi t3, t3, -1                 # 内层紧循环：4 字节，和 bnez 同在一条行内
  bnez t3, inner
  addi s2, s2, 1
  blt s2, s3, outer

  la a0, msg_done
  call puts

  # 陷阱计数
  li t5, SAVE_BASE
  ld a0, 56(t5)
  la t6, msg_tcnt
  mv a1, a0
  mv a0, t6
  call puts
  mv a0, a1
  call puthex

  # BEU 汇总：accrued / cause / value
  li s1, BEU_BASE
  ld t5, 0x20(s1)
  la a0, msg_acc
  call puts
  mv a0, t5
  call puthex
  ld t5, 0x00(s1)
  la a0, msg_cause
  call puts
  mv a0, t5
  call puthex
  ld t5, 0x08(s1)
  la a0, msg_value
  call puts
  mv a0, t5
  call puthex

  # 最后的 trap 现场（mcause/mepc/mtval）也打印出来作证据
  li t5, SAVE_BASE
  ld a0, 64(t5)
  la t6, msg_tepc
  mv a1, a0
  mv a0, t6
  call puts
  mv a0, a1
  call puthex
  li t5, SAVE_BASE
  ld a0, 72(t5)
  la t6, msg_ttval
  mv a1, a0
  mv a0, t6
  call puts
  mv a0, a1
  call puthex
  li t5, SAVE_BASE
  ld a0, 96(t5)
  ld t6, 104(t5)
  sub a0, a0, t6                  # 陷阱时刻 - 程序起点 = 相对周期
  la t6, msg_tcyc
  mv a1, a0
  mv a0, t6
  call puts
  mv a0, a1
  call puthex

  # 判定：trap 计数 或 BEU accrued 任意非 0 → BUG
  li t5, SAVE_BASE
  ld t5, 56(t5)
  li s1, BEU_BASE
  ld s4, 0x20(s1)
  or t5, t5, s4
  bnez t5, bad
  la a0, msg_pass
  call puts
  j halt

bad:
  la a0, msg_bug
  call puts
  j halt

trap_abort:
  la a0, msg_abort
  call puts
  li t5, SAVE_BASE
  ld a0, 80(t5)                   # 非 af 的 mcause
  call puthex
  li t5, SAVE_BASE
  ld a0, 88(t5)                   # 非 af 的 mepc
  call puthex
  la a0, msg_bug
  call puts
  j halt

# ---------------------------------------------------------------------------
# trap_h：保存 t 寄存器到 SAVE_BASE，统计 mcause=1（取指 access fault），
# 就地 mret 重试；其它异常视为失败并跳到 trap_abort。
# mscratch = SAVE_BASE；进入时 csrrw 把旧 t0 存进 mscratch、t0 取到基址。
# ---------------------------------------------------------------------------
.balign 4
trap_h:
  csrrw t0, mscratch, t0
  sd t1, 8(t0)
  sd t2, 16(t0)
  sd t3, 24(t0)
  sd t4, 32(t0)
  sd t5, 40(t0)
  sd t6, 48(t0)
  csrr t1, mcycle                  # 记录进陷阱时的周期，供波形开窗
  sd t1, 96(t0)
  csrr t1, mcause
  li t2, 1
  bne t1, t2, 1f
  # instruction access fault：计数并记录现场
  ld t2, 56(t0)
  addi t2, t2, 1
  sd t2, 56(t0)
  csrr t1, mepc
  sd t1, 64(t0)
  csrr t1, mtval
  sd t1, 72(t0)
  j 2f
1:
  # 其它异常：记录并让 mret 跳到 trap_abort
  sd t1, 80(t0)
  csrr t1, mepc
  sd t1, 88(t0)
  la t1, trap_abort
  csrw mepc, t1
2:
  ld t1, 8(t0)
  ld t2, 16(t0)
  ld t3, 24(t0)
  ld t4, 32(t0)
  ld t5, 40(t0)
  ld t6, 48(t0)
  csrrw t0, mscratch, t0
  mret

.section .rodata
msg_sfc:   .asciz "SFC "
msg_ben:   .asciz "BEU_EN "
msg_acc:   .asciz "BEU_ACC "
msg_cause: .asciz "BEU_CAUSE "
msg_value: .asciz "BEU_VALUE "
msg_tcnt:  .asciz "TRAP_CNT "
msg_tepc:  .asciz "TRAP_EPC "
msg_ttval: .asciz "TRAP_TVAL "
msg_tcyc:  .asciz "TRAP_CYC "
msg_done:  .asciz "DONE pr3492\n"
msg_abort: .asciz "UNEXPECTED_TRAP "
msg_pass:  .asciz "PASS pr3492\n"
msg_bug:   .asciz "BUG pr3492\n"

.section .bss
.balign 8
