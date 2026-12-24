# VFEX0 write-back collision: vfmin.vv (Vfmac) and vfmv.f.s (VMove)
# complete in the same cycle on VFEX0.
# Build: riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib \
#          -Ttext=0x80000000 vfex0_collision.S -o vfex0_collision.elf
#        riscv64-unknown-elf-objcopy -O binary vfex0_collision.elf vfex0_collision.bin
.option norelax
.option norvc
.section .text
.globl _start
_start:
  li   t0, 0x6000          # mstatus.FS = Dirty
  csrs mstatus, t0
  li   t0, 0x600           # mstatus.VS = Dirty
  csrs mstatus, t0
  la   a0, buf
  la   a1, out
  vsetvli t0, x0, e64, m1, tu, mu
  vl1re8.v v1, (a0)
  vl1re8.v v2, (a0)
  vl1re8.v v3, (a0)
  vl1re8.v v4, (a0)
  vfadd.vv  v5, v1, v2
  vfsub.vv  v6, v1, v2
  vfmul.vv  v7, v1, v2
  vfdiv.vv  v8, v1, v2
  vfmacc.vv v5, v1, v2
  vfsqrt.v  v9, v1
  vfsgnj.vv v10, v1, v2
  vfmin.vv  v11, v1, v2    # Vfmac, writes the vector RF
  vfmax.vv  v12, v1, v2
  vfcvt.x.f.v v13, v5
  vfmv.f.s  fa0, v1        # VMove, writes the FP RF
  vse64.v   v13, (a1)
done:
  j    done
  .balign 16
buf:
  .dword 0x3ff0000000000000  # 1.0
  .dword 0x4000000000000000  # 2.0
  .dword 0x3fe0000000000000  # 0.5
  .dword 0x4010000000000000  # 4.0
  .balign 16
out:
  .space 64
