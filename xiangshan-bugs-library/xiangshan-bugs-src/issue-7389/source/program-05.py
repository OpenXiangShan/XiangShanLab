import struct

def enc_i(imm, rs1, f3, rd, op): return ((imm & 0xfff) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 0x7f)
def enc_u(imm20, rd, op): return ((imm20 & 0xfffff) << 12) | ((rd & 31) << 7) | (op & 0x7f)
def enc_vsetivli(uimm, vtypei, rd=0): return (3 << 30) | ((vtypei & 0x3ff) << 20) | ((uimm & 0x1f) << 15) | (7 << 12) | ((rd & 31) << 7) | 0x57
def enc_vop(f6, vm, vs2, vs1, f3, vd): return ((f6 & 0x3f) << 26) | ((vm & 1) << 25) | ((vs2 & 31) << 20) | ((vs1 & 31) << 15) | ((f3 & 7) << 12) | ((vd & 31) << 7) | 0x57
def enc_vle(width_f3, vd, rs1, vm=1): return (vm << 25) | ((rs1 & 31) << 15) | ((width_f3 & 7) << 12) | ((vd & 31) << 7) | 0x07

words = [
    # Enable FS=Dirty | VS=Dirty, clear fcsr/vcsr/vstart
    enc_u(0x7, 1, 0x37),           # lui      x1, 7
    enc_i(-0xa00, 1, 0, 1, 0x13),  # addi     x1, x1, -0xa00       (0x6600)
    enc_i(0x300, 1, 2, 0, 0x73),   # csrs     mstatus, x1
    enc_i(0x003, 0, 1, 0, 0x73),   # csrw     fcsr, x0
    enc_i(0x00f, 0, 1, 0, 0x73),   # csrw     vcsr, x0
    enc_i(0x008, 0, 1, 0, 0x73),   # csrw     vstart, x0
    # Initialize v0..v23 with 1.0f from 0x80000800
    enc_u(0, 3, 0x17),             # auipc    x3, 0
    enc_i(0x7e8, 3, 0, 3, 0x13),   # addi     x3, x3, 0x7e8        (0x80000800)
    enc_vsetivli(16, 0x01b, 0),    # vsetivli x0, 16, e64, m8, tu, mu
    enc_vle(7, 0, 3),              # vle64.v  v0, (x3)
    enc_vle(7, 8, 3),              # vle64.v  v8, (x3)
    enc_vle(7, 16, 3),             # vle64.v  v16, (x3)
    # Trigger: vfdiv.vv on VFEX1 + vmv8r.v occupying VFEX0 + 5x vfadd.vv routed to VFEX1
    enc_vsetivli(4, 0x10, 0),      # vsetivli x0, 4, e32, m1, tu, mu
    enc_vop(0x20, 1, 2, 1, 1, 5),  # vfdiv.vv v5, v2, v1
    enc_vop(0x27, 1, 8, 7, 3, 16), # vmv8r.v  v16, v8
    enc_vop(0x00, 1, 4, 3, 1, 6),  # vfadd.vv v6, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 7),  # vfadd.vv v7, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 8),  # vfadd.vv v8, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 9),  # vfadd.vv v9, v4, v3
    enc_vop(0x00, 1, 4, 3, 1, 10), # vfadd.vv v10, v4, v3
    0x0000006b,                    # nemu_trap
]

buf = bytearray(0x1000)
for i, w in enumerate(words):
    struct.pack_into("<I", buf, i * 4, w)
for off in range(0, 512, 8):
    struct.pack_into("<Q", buf, 0x800 + off, 0x3f8000003f800000) # 1.0f
open("poc_bugA_vfex1_multi_wb.bin", "wb").write(buf)
