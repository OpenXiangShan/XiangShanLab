# #3458 StoreQueue / SimMMIO: 访问“空洞”物理地址的 uncache store 必须报
#       store access fault（cause 7），且 mtval 必须是该 store 的虚拟地址
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3458
# 修复侧由 4 个提交组成（缺陷 emu 052738a7 不含其中任何一个，
# 修复 emu f018fe86 全含）：
#   7054ad47a0 StoreQueue: fix bug in updating non-data error into `uncacheUop`
#     mmioState 里 nderr 时改写的是 uop(deqPtr).exceptionVec，
#     而不是真正会被送去提交的 uncacheUop.exceptionVec —— 非数据错误
#     （SoC 侧 DECERR）因此被整个丢掉。
#   d880df45de SimMMIO: add AXI4Error to handle void address space
#     SimMMIO 原来只例化 flash/UART/SD/intrGen 四个从设备；落在
#     0x0–0x7fff_ffff 中未映射区间的访问没有人应答（AXI 永远不返回），
#     新增 AXI4Error 错误从设备，对读/写都回 RESP_DECERR。
#   ea7797f5ca StoreQueue: write vaddr into exception buffer when SoC af is detected
#     uncache 通路检测到 SoC 侧错误后，向 StoreExceptionBuffer 追加第
#     (2*StorePipelineWidth + VecStorePipelineWidth + 1) 个入队口，
#     把 vaddr 与 uncacheUop 一起写入，使最终异常带上正确的 mtval。
#   5334e133a8 submodule(CoupledL2): denial of access must assert corrupt
#     L2 拒绝访问（denied）时必须置 corrupt，保证错误能沿总线上报。
#
# 触发：uncache（MMIO，pma 判定 c=0）store 打到 SimMMIO 的 illegalRange，
#   即 0x0–0x7fff_ffff 除去片上外设/UART/flash/SD/intrGen 之后的空洞。
#   本程序用 0x5000_0000（在 0x3800_0000–0x3fff_ffff 片上外设之外的
#   空洞区，也远离 0x4000_2000 SD 与 0x4007_0000 intrGen）。
#
# 期望：
#   改前：该 store 被静默退休，不产生任何异常（打印 no-fault）；
#   改后：mcause=7（store access fault）、mepc=该 store 的 PC、
#         mtval=0x5000_0000，且前面的 cached store/load 自检值为 0。
#
# 注意（emu 行为，写进 README 备注）：
#   1) uncache FSM 在收到错误后进入 s_wait，只有一条普通 cached store
#      提交（rob.scommit>0）才会离开；所以 trap handler 的第一条 store
#      必须先是一条普通 cached store，之后 UART 才能输出。
#   2) 这些 emu 构建在每次进入 trap 时都会把 x8(s0) 覆盖成 sp+K，
#      所以跨 trap 的自检值放在内存（ctl_res）里，不用 s0。
#include "common.inc"

.equ VOID_A,   0x50000000       # SimMMIO 空洞地址（AXI4Error，改前无人应答）
.equ CTL_A,    0x80101000       # 普通可缓存缓冲区

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  # --- 对照 1：cached store/load 往返，结果存入 ctl_res ---
  li t0, CTL_A
  li t1, 0x0123456789abcdef
  sd t1, 0(t0)
  fence
  ld t2, 0(t0)
  sub t2, t2, t1
  la t3, ctl_res
  sd t2, 0(t3)

  # --- 对照 2：合法的 uncache（MMIO）store：UART 打印 'G' ---
  li t0, UART
  li t1, 71
  sb t1, 0(t0)

  # --- 触发：store 到空洞物理地址 ---
  li t0, VOID_A
  li t1, 0x3456
trig_store:
  sd t1, 0(t0)

  # 没有异常 -> 改前路径
  la a0, msg_nofault
  call puts
  la t3, ctl_res
  ld a0, 0(t3)
  call puthex
  j halt

# ---------------------------------------------------------------------------
# trap handler：期望 store access fault（cause 7），mtval = VOID_A
# ---------------------------------------------------------------------------
trap_m:
  csrr s1, mcause
  csrr s2, mepc
  csrr s3, mtval
  la t0, ctl_res
  ld s5, 0(t0)
  # 必须先用一条普通 cached store 提交，uncache FSM 才会离开 s_wait，
  # 之后的 UART（uncache）store 才能被发送
  li t0, CTL_A + 64
  sd zero, 0(t0)

  la a0, msg_trap
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  mv a0, s5
  call puthex

  li t0, 7
  bne s1, t0, bad
  li t0, VOID_A
  bne s3, t0, bad
  la t0, trig_store
  bne s2, t0, bad
  bnez s5, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  li s6, 1
  mv a0, s6
  call putdec
  j halt

.section .rodata
msg_trap:   .asciz "\nTRAP cause/mepc/mtval/ctl:\n"
msg_pass:   .asciz "PASS pr3458\n"
msg_bug:    .asciz "BUG pr3458 fails="
msg_nofault:.asciz "\nBUG pr3458 no-fault ctl="

.section .bss
.balign 8
ctl_res: .zero 8
