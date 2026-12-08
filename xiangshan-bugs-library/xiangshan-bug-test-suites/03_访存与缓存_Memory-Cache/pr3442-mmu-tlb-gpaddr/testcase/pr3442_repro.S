# #3442 MMU, RVH: TLB 在 guest-page fault 时算 gpaddr（-> mtval2/htval）用错了
#       offset——s1 响应不是叶 PTE（fake pte / 非叶 PTE）时，gpaddr 仍然拿
#       vaddr[11:0] 当页内偏移，而规范要求的是“出错的那次隐式访存（PTE 读）的
#       guest 物理地址”
#
# 修复提交 ad8d4021d9297793156e26769f14f3fec4bd68c7（2024-08-29 21:14，
#   "fix(MMU, RVH): correct the gpaddr computation in TLB (#3442)"）
# 改动文件：TLB.scala / MMUBundle.scala / PageTableWalker.scala
#
# 关键 diff（TLB.scala，TLBRead 的 gpaddr 生成）：
#   改前（250c01cd）：
#     gvpn(d) := Mux(hasGpf(i), Mux(p_hit, p_gvpn, need_gpa_gvpn), 0.U)
#     val gpaddr = Cat(gvpn(d), get_off(req_out(i).vaddr))
#   改后（ad8d4021）：
#     gvpn(d) := Mux(p_hit, p_gvpn, resp_gpa_gvpn)
#     // level/isLeaf/isFakePte 也随响应一起带过来（p_s1_* / resp_s1_*）
#     val vpn_idx = Mux1H(Seq(
#       (isFakePte(d) && vsatp.mode === Sv39) -> 2.U,
#       (isFakePte(d) && vsatp.mode === Sv48) -> 3.U,
#       (!isFakePte(d)) -> (level(d) - 1.U)))
#     val gpaddr_offset = Mux(isLeaf(d), get_off(vaddr),
#                             Cat(getVpnn(get_pn(vaddr), vpn_idx), 0.U(3.W)))
#     val gpaddr = Cat(gvpn(d), gpaddr_offset)
#   以及 PageTableWalker.scala 的 gpf_level 语义修正（Sv39 初值 2->0、
#   MMUBundle.scala fake_pte.perm.v true->false、ptw_resp.v := resp_pte.perm.v），
#   让 L1TLB 能区分“这次 s1 响应是假 PTE（VS 根页表都没读出来）”。
#
# 缺陷机理：
#   发生 guest-page fault 时，htval/mtval2 = 出错的 guest 物理地址 >> 2。
#   如果出错的是 stage-1 页表遍历过程中的一次**隐式 PTE 读**，这个 GPA 就是
#   那条 PTE 本身的地址 = (表页基址 << 12) | (VPN[level] << 3)，页内偏移是
#   “第几个 PTE * 8”，不是被访问 VA 的 vaddr[11:0]。
#   改前 TLB 无论 s1 响应是什么都用 get_off(vaddr) 拼页内偏移，于是：
#     - s1 是叶 PTE（真正的访问页 GPA 错）：vaddr[11:0] 恰好就是页内偏移，对；
#     - s1 是 fake pte（G-stage 翻译 VS 根页表页就失败了，一个 VS PTE 都还没
#       读到）：页内偏移应该是 VPN[2]<<3，改前却填成了 VA 的页内偏移；
#   同时改前 fake pte 的 level 被标成 2（PageTableWalker 里 Sv39 的 gpf_level
#   初值），genPPN 按 level=2 拼出来的“表基址”把 satp.ppn 的低位替换成
#   VPN[17:0]，连基址都是错的。
#
# 本程序（全部 trap 回 M：medeleg = mideleg = 0）分三段：
#   A（触发，取指）：vsatp 根页表放在 GPA 0x30000000——G-stage 完全没映射这块
#     地址。进 VS 模式后第一条取指就要读 VS 根 PTE（GPA 0x30000008），G-stage
#     遍历在第一级就 invalid -> gpf；PTW 一个 VS PTE 都没读到，回 fake pte。
#       VA 0x40003000（VPN2=1，VPN1=0，VPN0=3，页内偏移 0）
#       规范值：mtval2 = (0x30000000 + 1*8) >> 2 = 0xC000002
#       改前  ：mtval2 = 0xC00（“GPA 0x3000”，纯垃圾）
#   B（对照，load）：vsatp 根页表放回 GPA 0x80010000（G-stage 映射），
#      VA 0x80015000 的 stage-1 叶 PTE 指向 GPA 0x80040000，该 GPA 的
#      G-stage 叶 invalid -> load guest-page fault。s1 是真正的叶，页内偏移
#      用 vaddr[11:0]，两版应算得一样：mtval2 = 0x80040000>>2 = 0x20010000。
#   C（对照，ecall）：VS 模式 ecall -> mcause=0xa，mtval/mtval2 = 0。
#
# 期望：
#   A：mcause=0x14 / mepc=0x40003000 / mtval=0x40003000
#      改后 mtval2=0xC000002；改前 mtval2=0xC00
#   B：mcause=0x15 / mtval=0x80015000 / mtval2=0x20010000（两版相同）
#   C：mcause=0x0a / mtval=0 / mtval2=0（两版相同）

#include "common.inc"
#include "mmu.inc"

.equ VA_A,      0x40003000   # phase A：VPN2=1,VPN1=0,VPN0=3,off=0
.equ GPA_ROOT_A, 0x30000000  # phase A 的 VS 根页表 GPA：G-stage 未映射
.equ VA_B,      0x80015000   # phase B：VPN0=0x15 -> GPA 0x80040000（G 未映射）

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  la t0, phase
  sd zero, 0(t0)

  # ---- phase A 装置 ----
  # hgatp 根 = 0x80018000（Sv39x4）；vsatp 根 PPN = 0x30000（GPA 0x30000000，
  # G-stage 下完全没有映射 —— 只要 VS 模式一取指，根 PTE 的 G-stage 翻译就 gpf）
  li a0, 0x80018
  li a1, 0x30000
  call mmu_setup
  li a0, VA_A
  call mmu_enter_vs          # 进入 VS -> 第一条取指 gpf -> trap_m
  j halt

# ---------------------------------------------------------------------------
# M 模式 trap handler
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  csrr s7, 0x34b               # mtval2（= htval）
  la t0, phase
  ld t1, 0(t0)
  beqz t1, tr_a
  li t2, 1
  beq t1, t2, tr_b
  li t2, 2
  beq t1, t2, tr_c
  # 意外 trap（多出来的）：记到 x_val 后直接判定
  la t0, x_val
  sd s4, 0(t0)
  sd s5, 8(t0)
  sd s6, 16(t0)
  sd s7, 24(t0)
  j report

tr_a:
  # phase A 的 trap：记录后搭好 phase B 的页表再进 VS
  la t0, a_val
  sd s4, 0(t0)
  sd s5, 8(t0)
  sd s6, 16(t0)
  sd s7, 24(t0)
  li a0, 0x80018             # hgatp 根不变
  li a1, 0x80010             # vsatp 根 = 0x80010000（G-stage 已映射）
  call mmu_setup
  li t1, 1
  la t0, phase
  sd t1, 0(t0)
  la a0, vs_code
  call mmu_enter_vs
  j halt

tr_b:
  # phase B 的 load gpf：记录后重入 VS，执行 ecall
  la t0, b_val
  sd s4, 0(t0)
  sd s5, 8(t0)
  sd s6, 16(t0)
  sd s7, 24(t0)
  li t1, 2
  la t0, phase
  sd t1, 0(t0)
  la a0, vs_ecall
  call mmu_enter_vs
  j halt

tr_c:
  la t0, c_val
  sd s4, 0(t0)
  sd s5, 8(t0)
  sd s6, 16(t0)
  sd s7, 24(t0)
  j report

# ---------------------------------------------------------------------------
# 报告 + 判定（M 模式）
# ---------------------------------------------------------------------------
report:
  la a0, msg_a_c
  call puts
  la t0, a_val
  ld a0, 0(t0)
  call puthex                  # A: mcause
  la a0, msg_a_e
  call puts
  la t0, a_val
  ld a0, 8(t0)
  call puthex                  # A: mepc
  la a0, msg_a_t
  call puts
  la t0, a_val
  ld a0, 16(t0)
  call puthex                  # A: mtval
  la a0, msg_a_t2
  call puts
  la t0, a_val
  ld a0, 24(t0)
  call puthex                  # A: mtval2（bug/fix 不同）

  la a0, msg_b_c
  call puts
  la t0, b_val
  ld a0, 0(t0)
  call puthex
  la a0, msg_b_e
  call puts
  la t0, b_val
  ld a0, 8(t0)
  call puthex
  la a0, msg_b_t
  call puts
  la t0, b_val
  ld a0, 16(t0)
  call puthex
  la a0, msg_b_t2
  call puts
  la t0, b_val
  ld a0, 24(t0)
  call puthex

  la a0, msg_c_c
  call puts
  la t0, c_val
  ld a0, 0(t0)
  call puthex
  la a0, msg_c_t2
  call puts
  la t0, c_val
  ld a0, 24(t0)
  call puthex

  # ---- 判定：s2 = 不满足的检查数 ----
  li s2, 0
  la t0, a_val
  ld t1, 0(t0)
  li t2, 0x14
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 8(t0)
  li t2, 0x40003000
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 16(t0)
  li t2, 0x40003000
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 24(t0)
  li t2, 0xc000002            # 规范值：VS 根 PTE 的 GPA >> 2
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  la t0, b_val
  ld t1, 0(t0)
  li t2, 0x15
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 16(t0)
  li t2, 0x80015000
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 24(t0)
  li t2, 0x20010000           # 叶 PTE 路径：两版应相同
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  la t0, c_val
  ld t1, 0(t0)
  li t2, 0x0a
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 24(t0)
  beq t1, zero, 1f
  addi s2, s2, 1
1:
  bnez s2, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  mv a0, s2
  call putdec                 # 不满足的检查数
  j halt

.section .rodata
msg_a_c:  .asciz "A mcause="
msg_a_e:  .asciz "A mepc="
msg_a_t:  .asciz "A mtval="
msg_a_t2: .asciz "A mtval2="
msg_b_c:  .asciz "B mcause="
msg_b_e:  .asciz "B mepc="
msg_b_t:  .asciz "B mtval="
msg_b_t2: .asciz "B mtval2="
msg_c_c:  .asciz "C mcause="
msg_c_t2: .asciz "C mtval2="
msg_pass: .asciz "\nPASS pr3442\n"
msg_bug:  .asciz "\nBUG pr3442 fails="

.section .data
.balign 64
phase:  .dword 0
a_val:  .zero 32
b_val:  .zero 32
c_val:  .zero 32
x_val:  .zero 32

# ---------------------------------------------------------------------------
# 页表（.pt 段固定到 0x80010000）
#   stage-1（Sv39，vsatp 根 = 0x80010000）：0x80000000 起的 2MB 内 4K 叶 0xCF
#     （V|R|W|X|A|D，U=0：VS 模式是 S 态，合法）。只有 [0x15] 指向 GPA
#     0x80040000（G-stage 未映射），即 phase B 的 load 触发页；其余 identity。
#   G-stage（Sv39x4，hgatp 根 = 0x80018000）：只映射 GPA 0x80000000-0x801fffff
#     （g_l1[0] -> g_l0），g_l0 里除 [0x40] 外全部 identity 0xDF（U=1）。
#     - [0x40] = GPA 0x80040000 无效 -> phase B 的 gpf
#     - 其它 GPA（0x30000000 / 0x40000000 ...）在 g_root[0]/[1] 就没有映射
#        -> phase A 的 VS 根 PTE 读在第一级就 gpf
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
vs_root:                            # 0x80010000
  .zero 16
  .quad ((0x80011 << 10) | 0x1)     # [2] -> vs_l1（VA 0x800...）
  .zero (4096 - 24)
.balign 4096
vs_l1:                              # 0x80011000
  .quad ((0x80012 << 10) | 0x1)     # [0] -> vs_l0
  .zero (4096 - 8)
.balign 4096
vs_l0:                              # 0x80012000：4K 叶
  .set k, 0
  .rept 512
    .if (k == 0x15)
      .quad ((0x80040 << 10) | 0xCF)          # VA 0x80015000 -> GPA 0x80040000
    .else
      .quad (((0x80000 + k) << 10) | 0xCF)    # identity
    .endif
    .set k, k + 1
  .endr

# ---------------------------------------------------------------------------
# VS 模式代码页（VA = GPA = 0x80013000）
# ---------------------------------------------------------------------------
.balign 4096
vs_code:                            # 0x80013000
  li t0, VA_B
  ld t1, 0(t0)                      # phase B：页内偏移 0，gpf
  j halt
.balign 64
vs_ecall:                           # 0x80013040
  ecall                             # phase C：cause 0xa

.balign 4096
  .zero 4096                        # 0x80014000（占位）
.balign 4096
  .zero 4096                        # 0x80015000（占位）
.balign 4096
  .zero 4096                        # 0x80016000（占位）
.balign 4096
  .zero 4096                        # 0x80017000（占位）

.balign 16384
g_root:                             # 0x80018000（Sv39x4 根，2048 项 = 16 KiB）
  .zero 16
  .quad ((0x8001c << 10) | 0x1)     # [2]：GPA 0x80000000-0xbfffffff
  .zero (16384 - 24)
.balign 4096
g_l1:                               # 0x8001c000（2MB 粒度）
  .quad ((0x8001d << 10) | 0x1)     # [0]：GPA 0x80000000-0x801fffff
  .zero (4096 - 8)
.balign 4096
g_l0:                               # 0x8001d000（4K 粒度）
  .set k, 0
  .rept 512
    .if (k == 0x40)
      .quad 0                                  # GPA 0x80040000：未映射（phase B 触发）
    .else
      .quad (((0x80000 + k) << 10) | 0xDF)     # identity，U=1
    .endif
    .set k, k + 1
  .endr
