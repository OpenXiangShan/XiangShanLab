    .option norvc

    .section .text, "ax", @progbits
    .p2align 2
    .globl _start
_start:
    csrrsi  zero, 0x744, 8      # mnstatus.nmie = 1   (0x74446073)
    addiw   t0, zero, 1         # t0 = 1              (0x0010029b)
    slli    t1, t0, 42          # t1 = 1 << 42        (0x02a29313)
    csrrc   zero, mstatus, t1   # mstatus.mdt = 0     (0x30033073)
    slli    t0, t0, 31          # t0 = 0x80000000     (0x01f29293)
    jr      t0                  # jump to DRAM entry  (0x00028067)
