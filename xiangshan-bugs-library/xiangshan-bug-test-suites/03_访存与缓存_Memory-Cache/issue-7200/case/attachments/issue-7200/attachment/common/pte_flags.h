#ifndef PTE_FLAGS_H
#define PTE_FLAGS_H

/* RISC-V page-table entry flag bits and battle-tested flag combinations.
 * Bit positions per the privileged manual Sv32/Sv39/Sv48 PTE format:
 * V=0, R=1, W=2, X=3, U=4, G=5, A=6, D=7. */

#include <stdint.h>

#define PTE_V UINT64_C(0x01)
#define PTE_R UINT64_C(0x02)
#define PTE_W UINT64_C(0x04)
#define PTE_X UINT64_C(0x08)
#define PTE_U UINT64_C(0x10)
#define PTE_G UINT64_C(0x20)
#define PTE_A UINT64_C(0x40)
#define PTE_D UINT64_C(0x80)

/* Verified combinations (vsatp object round, 2026-09-17/18):
 *
 * PTE_FLAGS_VU (0xDF = V|R|W|X|U|A|D): pages for effective-VU access and for
 * identity-mapping the image when guest INSTRUCTION FETCH is also translated
 * (fetch needs X and, under VU semantics, U=1).
 *
 * PTE_FLAGS_VS (0xCF = V|R|W|X|A|D, no U): pages for effective-VS DATA access
 * when sstatus.SUM=0 — a VS data access to a U=1 page faults. Note SUM only
 * helps data access, never instruction fetch.
 *
 * PTE_FLAGS_A0 (0x0F = V|R|W|X, no U, A=0/D=0): leaf for observing
 * hardware-vs-software A/D update behavior. */
#define PTE_FLAGS_VU UINT64_C(0xdf)
#define PTE_FLAGS_VS UINT64_C(0xcf)
#define PTE_FLAGS_A0 UINT64_C(0x0f)

/* Compose a leaf PTE from a physical address and flags. */
#define PTE_LEAF(pa, flags) ((((uint64_t)(pa) >> 12) << 10) | (flags))
/* Compose a pointer (non-leaf) PTE to the next-level table. */
#define PTE_PTR(next_table_pa) ((((uint64_t)(next_table_pa) >> 12) << 10) | PTE_V)

/* Compose a satp/vsatp/hgatp value: MODE in bits 63:60, root PPN below.
 * Sv39 = 8, Sv48 = 9, Bare = 0. ASID left zero. */
#define ATP_SV39(root_pa) ((UINT64_C(8) << 60) | ((uint64_t)(root_pa) >> 12))
#define ATP_SV48(root_pa) ((UINT64_C(9) << 60) | ((uint64_t)(root_pa) >> 12))
/* hgatp: Sv39x4 is mode 8, same mode number as Sv39 in satp — the CSR field
 * is per-CSR, do not reuse ATP_SV39 for hgatp by name confusion. The Sv39x4
 * root is 16 KiB (2048 entries) and MUST be 16 KiB aligned. */
#define HGATP_SV39X4(root_pa) ((UINT64_C(8) << 60) | ((uint64_t)(root_pa) >> 12))
/* Sv48x4 is mode 9 in hgatp (2-bit widened Sv48, 50-bit GPA, 16 KiB root;
 * privileged 20260120 Table 48 printed 170 / §22.5.1 printed 182). */
#define HGATP_SV48X4(root_pa) ((UINT64_C(9) << 60) | ((uint64_t)(root_pa) >> 12))
#define ATP_BARE          UINT64_C(0)

/* ---- G-stage (Sv39x4/Sv48x4) leaf roles (ifetch-frontend pins, 2026-09-21) ----
 * Privileged manual 20260120 §22.5:
 *  - "when checking the U bit, the current privilege mode is always taken to
 *    be U-mode"  -> a stage-2 leaf with U=0 ALWAYS guest-page-faults;
 *  - "The G bit in all G-stage PTEs is currently not used ... must be
 *    ignored by hardware" -> G must be clear by software convention.
 * PTE_LEAF_S2 refuses, at compile time, the exact 0xEF incident shape
 * (missing U + stray G) of ifetch2 r01-r11. */

#define PTE_FLAGS_S2_FULL (PTE_V | PTE_R | PTE_W | PTE_X | PTE_U | PTE_A | PTE_D) /* = 0xDF */
#define PTE_FLAGS_S2_RXA  (PTE_V | PTE_R | PTE_X | PTE_U | PTE_A)                 /* leaf, no W/D */

#define PTE_LEAF_S2(pa, flags) __extension__ ({                           \
    _Static_assert(((flags) & PTE_U) != 0,                                \
        "stage-2 leaf must set U (G-stage U-check always runs as U-mode)");\
    _Static_assert(((flags) & PTE_G) == 0,                                \
        "stage-2 leaf must clear G (unused in G-stage PTEs, ignored by HW)");\
    PTE_LEAF((pa), (flags)); })

/* S1 leaf for VS-mode executable guest pages: U must be clear — "Irrespective
 * of SUM, the supervisor may not execute code on pages with U=1" (§12.3;
 * pin direction-corrected in ifetch1 r01, P7). */
#define PTE_LEAF_VS_CODE(pa, flags) __extension__ ({                      \
    _Static_assert(((flags) & PTE_U) == 0,                                \
        "VS-mode code page must clear U (S never executes U pages, SUM cannot rescue)");\
    PTE_LEAF((pa), (flags)); })


/* ---- Svpbmt/PMA leaf-bit additions (pinned 2026-09-28) ----
 * Svpbmt leaf-PTE bits 62:61 (privileged 20260120 ch14 Table 43, printed
 * p145 / physical p152, page_ref.py verified): NC=01 non-cacheable
 * idempotent weakly-ordered RVWMO main memory; IO=10 non-cacheable
 * non-idempotent strongly-ordered channel-0 I/O; 11 reserved (leaf -> pf).
 * Compose into a leaf as PTE_LEAF(pa, PTE_FLAGS_VS | PTE_PBMT_IO).
 * r05 correction: field-value encoding — the 2-bit PBMT field lives at
 * bits 62:61, so NC (field=01) is bit 61 and IO (field=10) is bit 62.
 * The first revision wrote NC as 1<<62 (= IO) and IO as 2<<61 (= IO);
 * both forms collapse to the same value — compose by field value, not by
 * shift of the symbol. PBMT bits are only usable when menvcfg.PBMTE=1
 * (v3 gate: L2TLB.scala mPBMTE; spec ch14) — else they are reserved -> pf. */
#define PTE_PBMT_NC (UINT64_C(1) << 61) /* PBMT field 01 */
#define PTE_PBMT_IO (UINT64_C(1) << 62) /* PBMT field 10 */

#endif /* PTE_FLAGS_H */
