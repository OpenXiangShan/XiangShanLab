# PR #4048: RAS commit_meta 在非 call/ret 提交时仍使用陈旧 updateMeta
#
# 架构结果两版相同（都 HIT GOOD TRAP），差异只出现在 RAS 内部：
#   * call/ret 取指块提交时，两版都把 meta 锁存进 commit_meta_ssp/TOSW；
#   * 非 call/ret 取指块提交时，修复版把 commit_meta_ssp/TOSW 更新为当前
#     块的 meta，缺陷版保持上一条 call/ret 的旧值。
#
# 程序依次执行 wave_begin -> call f -> wave_end -> puts。任何一次 call
# 之后，被调函数第一个非 call/ret 取指块提交时就会暴露上述差异；本程序
# 实测首个差异块是 puts 入口 0x8000003c（由 wave_end 调用）。
#include "common.inc"

.section .text.init
.globl _start
_start:
    li sp, 0x80100000
    la t0, m_trap_default
    csrw mtvec, t0

    call wave_begin
    call f
    call wave_end

    la a0, str_done
    call puts
    j halt

f:
    li t0, 0
    beqz t0, 1f
    nop
1:
    ret

.section .rodata
str_done: .asciz "DONE pr4048\n"
