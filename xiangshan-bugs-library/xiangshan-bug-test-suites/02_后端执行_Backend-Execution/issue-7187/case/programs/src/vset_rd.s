  .globl _start
_start:
  li t0, 0x200
  csrs mstatus, t0               # mstatus.VS = Initial
  li x2, 5                       # AVL
  li x17, 0xd0                   # vtype e32, m1, ta, ma
  li x18, 0x9fa84399d55d2534     # unsupported vtype (vill)
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x2, x17             # 1: commit trace shows wen 0
  addi x20, x9, 0                #    x20 = 4: the register was written
  li x9, 0x5555aaaa5555aaaa
  vsetvli x9, x2, e32, m1, ta, ma  # 2: same vl via vsetvli: wen 1 dst 09
  addi x20, x9, 0
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x0, x17             # 3: rs1 = x0 (vl = VLMAX): wen 0
  addi x20, x9, 0
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x2, x18             # 4: vill (x9 = 0): wen 0
  addi x20, x9, 0
  li a0, 0
  .word 0x0005006b               # good trap
1:
  j 1b
