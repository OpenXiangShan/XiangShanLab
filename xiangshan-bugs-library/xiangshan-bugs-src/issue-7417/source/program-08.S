# Minimal standalone RV64 bare-metal reproducer for non-VU MRET while
# !(menvcfg.DTE && henvcfg.DTE) clobbering stored VSstatus.reg.SDT (1 -> 0).
# (Exercises MretEvent directly; MNretEvent.scala:65,74 and DretEvent.scala:56,65
# share the identical unconditional out.vsstatus.valid := valid wiring.)
#
# Structure:
#   Control 0 (paired toggle-only control):
#     menvcfg.DTE: 1 -> 0 -> 1 with NO intervening mret (stored henvcfg.DTE = 1).
#     Result in s1 (expect bit 24 = 1 on Spike, Sail, NEMU, unpatched XS, and patched XS).
#     Fail code: a0 = 0x10.
#
#   Subtest A (menvcfg.DTE: 1 -> 0 -> 1 WITH intervening legal M->M mret):
#     Result in s2 (bit 24):
#       - Official Spike 1.1.1-dev (measured live):   1 (0x0000000201000000)
#       - Sail master (source audit):                 1
#       - OpenXiangShan/NEMU b7302526 (source audit): 1
#       - Unpatched XiangShan 015c647a (source):      0 -> fails A (a0 = 0x11)
#       - Patched XiangShan (source):                 1 -> PASS (a0 = 0)
#       - QEMU master (source audit):                 0 (via write_menvcfg->write_henvcfg,
#                                                       already clears on Control 0 -> a0 = 0x10)
#
#   Subtest B (henvcfg.DTE: 1 -> 0 -> 1 WITH intervening legal M->M mret):
#     Enabled by default for Spike/standalone builds (!USE_NEMU_TRAP) or with
#     -DENABLE_SUBTEST_B; omitted from default -DUSE_NEMU_TRAP builds so XiangShan + NEMU
#     difftest tests Subtest A cleanly without hitting NEMU's pre-existing CSR_HENVCFG clear
#     (priv.c:2472-2474).
#     Result in s3 (bit 24):
#       - Official Spike 1.1.1-dev (measured live):   1 (0x0000000201000000) -> PASS (a0 = 0)
#       - Sail master / Patched XS (source):          1
#       - Unpatched XS / NEMU / QEMU (source):        0 (XS via mret; NEMU/QEMU via henvcfg write)
#
# Feature assumptions: RV64 + H + Smdbltrp + Ssdbltrp.
# The -DUSE_NEMU_TRAP variant additionally writes mnstatus (0x744), assuming Smrnmi.

.section .text.init
.globl _start
.option norvc

# Numeric CSR addresses for broad assembler compatibility:
#   0x200 = vsstatus (SDT = bit 24)
#   0x30a = menvcfg  (DTE = bit 59)
#   0x60a = henvcfg  (DTE = bit 59)
#   0x744 = mnstatus (NMIE = bit 3; reset 0 on XiangShan and NEMU XS config via CONFIG_NMIE_INIT)

_start:
#ifdef USE_NEMU_TRAP
    # Enable mnstatus.NMIE=1 so normal traps do not enter Smrnmi criticalError (assumes Smrnmi)
    csrsi   0x744, 8
#endif

    # Clear mstatus.MDT (bit 42) and disable maskable interrupts defensively (mie = 0)
    li      t0, (1 << 42)
    csrc    mstatus, t0
    csrw    mie, zero

    # Enable both menvcfg.DTE (bit 59) and henvcfg.DTE (bit 59)
    li      t4, (1 << 59)
    csrs    0x30a, t4               # menvcfg.DTE = 1
    csrs    0x60a, t4               # henvcfg.DTE = 1

    # Write vsstatus.SDT = 1 (bit 24) and confirm initial enabled readback
    li      t5, (1 << 24)
    csrw    0x200, t5
    csrr    s0, 0x200               # expect bit 24 = 1 (Spike: 0x0000000201000000)
    and     t0, s0, t5
    beqz    t0, fail_unexpected

    # ------------------------------------------------------------------
    # Control 0: toggle menvcfg.DTE 1 -> 0 -> 1 with NO intervening mret
    # ------------------------------------------------------------------
    csrc    0x30a, t4               # menvcfg.DTE = 0 (stored henvcfg.DTE remains 1)
    csrs    0x30a, t4               # re-enable menvcfg.DTE = 1 immediately
    csrr    s1, 0x200               # expect bit 24 = 1 (proves toggle alone retains SDT)

    # ------------------------------------------------------------------
    # Subtest A: toggle menvcfg.DTE 1 -> 0 -> 1 around a legal M->M mret
    # ------------------------------------------------------------------
    csrc    0x30a, t4               # menvcfg.DTE = 0 (effective henvcfg.DTE reads 0)

    # Clear MPV (bit 39) and MPIE (bit 7) so MIE stays 0 after mret; set MPP = M (3 << 11)
    li      t0, (1 << 39)
    ori     t0, t0, (1 << 7)
    csrc    mstatus, t0
    li      t0, (3 << 11)
    csrs    mstatus, t0
    la      t0, after_mret_a
    csrw    mepc, t0
    mret

after_mret_a:
    csrs    0x30a, t4               # re-enable menvcfg.DTE = 1
    csrr    s2, 0x200               # read vsstatus (expect bit 24 = 1; unpatched XS predicts 0)

#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
    # ------------------------------------------------------------------
    # Subtest B: toggle henvcfg.DTE 1 -> 0 -> 1 around a legal M->M mret
    # (Re-asserts both DTE enables and verifies seed so B is independent of A)
    # ------------------------------------------------------------------
    csrs    0x30a, t4               # ensure menvcfg.DTE = 1
    csrs    0x60a, t4               # ensure henvcfg.DTE = 1 (independent of Subtest A)
    csrw    0x200, t5               # re-seed vsstatus.SDT = 1
    csrr    t1, 0x200
    and     t0, t1, t5
    beqz    t0, fail_unexpected

    csrc    0x60a, t4               # henvcfg.DTE = 0 (menvcfg.DTE remains 1)

    li      t0, (1 << 39)
    ori     t0, t0, (1 << 7)        # clear MPV and MPIE so MIE stays 0 after mret
    csrc    mstatus, t0
    li      t0, (3 << 11)
    csrs    mstatus, t0
    la      t0, after_mret_b
    csrw    mepc, t0
    mret

after_mret_b:
    csrs    0x60a, t4               # re-enable henvcfg.DTE = 1
    csrr    s3, 0x200               # read vsstatus (expect bit 24 = 1 on Spike/Sail/patched XS)
#endif

    # Evaluate results in strict order: Control 0 -> Subtest A -> Subtest B (when enabled)
    and     t0, s1, t5
    beqz    t0, fail_control_toggle_only
    and     t0, s2, t5
    beqz    t0, fail_menvcfg_mret
#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
    and     t0, s3, t5
    beqz    t0, fail_henvcfg_mret
#endif
    li      a0, 0                   # PASS
    j       exit_test

fail_control_toggle_only:
    li      a0, 0x10                # Control 0 observed SDT=0 on menvcfg.DTE toggle alone (no mret)
    j       exit_test

fail_menvcfg_mret:
    li      a0, 0x11                # Subtest A observed SDT=0 after menvcfg.DTE toggle + non-VU mret
    j       exit_test

#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
fail_henvcfg_mret:
    li      a0, 0x12                # Subtest B observed SDT=0 after henvcfg.DTE toggle (XS: via mret; NEMU: via CSR_HENVCFG write)
    j       exit_test
#endif

fail_unexpected:
    li      a0, 0xFF
    j       exit_test

exit_test:
#ifdef USE_NEMU_TRAP
    # XiangShan / NEMU custom TRAP instruction (rs1=a0; note: under emu --no-diff,
    # XiangShan's xstrap reports trap.code=0 regardless of a0, so inspect s1/s2/a0 or run with difftest)
    .word   0x0005006b
1:  j       1b
#else
    # Standard Spike HTIF termination: tohost = (exit_code << 1) | 1 (1 = PASS)
    slli    t1, a0, 1
    ori     t1, t1, 1
    la      t0, tohost
    sd      t1, 0(t0)
1:  j       1b
#endif

.section .tohost,"aw",@progbits
.align 6
.globl tohost
tohost:   .dword 0
.globl fromhost
fromhost: .dword 0
