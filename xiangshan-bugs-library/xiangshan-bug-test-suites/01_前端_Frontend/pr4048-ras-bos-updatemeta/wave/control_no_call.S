# 阴性对照：不执行任何 call/ret，也不产生 jmp/call 类取指块提交。
# 窗口内 RAS 的 update.valid 始终为 0，缺陷版和修复版无从产生
# commit_meta 更新；判据应输出 PASS，证明脚本不会凭空造事件。
# 说明：本 PR 的缺陷条件就是“发生一次非 call/ret 的 RAS 更新”，
# 因此有更新时必然能观察到差异（见 README 的诚实说明）。
#include "common.inc"

.section .text.init
.globl _start
_start:
    li sp, 0x80100000
    li t0, UART
    li t1, 'D'
    sb t1, 0(t0)
    li t1, 'O'
    sb t1, 0(t0)
    li t1, 'N'
    sb t1, 0(t0)
    li t1, 'E'
    sb t1, 0(t0)
    li t1, '\n'
    sb t1, 0(t0)
    li a0, 0
    .word 0x0000006b
    j .
