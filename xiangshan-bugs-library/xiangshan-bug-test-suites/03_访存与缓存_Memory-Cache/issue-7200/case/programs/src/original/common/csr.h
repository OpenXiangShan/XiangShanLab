/* GENERATED FILE — 由 encoding/enc.py gen 生成，禁止手改。
 * 事实源：encoding/enc_data.py（CSR_TABLE 带出处；与 spike 提取的二源
 * csr_second_source.txt 三方互核，见 encoding/tests/run_selftest.py）。
 * 汇编可用（.S 经 CPP 包含时只有数字宏）。
 */
#ifndef XSVERIFY_ENCODING_CSR_H
#define XSVERIFY_ENCODING_CSR_H

#ifndef __ASSEMBLER__
#include <stdint.h>
#else
#ifndef UINT64_C
#define UINT64_C(x) x
#endif
#endif

/* ---- CSR 编号（全部经命名常量引用，禁止裸数字） ---- */
#define CSR_CYCLE                0xC00u
#define CSR_FCSR                 0x3u
#define CSR_FFLAGS               0x1u
#define CSR_FRM                  0x2u
#define CSR_HCONTEXT             0x6A8u
#define CSR_HCOUNTEREN           0x606u
#define CSR_HEDELEG              0x602u
#define CSR_HEDELEGH             0x612u
#define CSR_HENVCFG              0x60Au
#define CSR_HGATP                0x680u
#define CSR_HGEIP                0xE12u
#define CSR_HIDELEG              0x603u
#define CSR_HIE                  0x604u
#define CSR_HIP                  0x644u
#define CSR_HPMCOUNTER3          0xC03u
#define CSR_HPMCOUNTER31         0xC1Fu
#define CSR_HSTATEEN0            0x60Cu
#define CSR_HSTATUS              0x600u
#define CSR_HTIMEDELTA           0x605u
#define CSR_HTIMEDELTAH          0x615u
#define CSR_HTINST               0x64Au
#define CSR_HTVAL                0x643u
#define CSR_HVICTL               0x609u
#define CSR_HVIEN                0x608u
#define CSR_HVIP                 0x645u
#define CSR_INSTRET              0xC02u
#define CSR_MCAUSE               0x342u
#define CSR_MCONTEXT             0x7A8u
#define CSR_MCOUNTEREN           0x306u
#define CSR_MCOUNTINHIBIT        0x320u
#define CSR_MCYCLE               0xB00u
#define CSR_MCYCLECFG            0x321u
#define CSR_MEDELEG              0x302u
#define CSR_MENVCFG              0x30Au
#define CSR_MEPC                 0x341u
#define CSR_MHARTID              0xF14u
#define CSR_MHPMCOUNTER3         0xB03u
#define CSR_MHPMEVENT3           0x323u
#define CSR_MIDELEG              0x303u
#define CSR_MIE                  0x304u
#define CSR_MINSTRET             0xB02u
#define CSR_MINSTRETCFG          0x322u
#define CSR_MIP                  0x344u
#define CSR_MIREG                0x351u
#define CSR_MISA                 0x301u
#define CSR_MISELECT             0x350u
#define CSR_MNCAUSE              0x742u
#define CSR_MNEPC                0x741u
#define CSR_MNSCRATCH            0x740u
#define CSR_MNSTATUS             0x744u
#define CSR_MSCRATCH             0x340u
#define CSR_MSECCFG              0x747u
#define CSR_MSTATEEN0            0x30Cu
#define CSR_MSTATUS              0x300u
#define CSR_MTINST               0x34Au
#define CSR_MTOPI                0xFB0u
#define CSR_MTVAL                0x343u
#define CSR_MTVAL2               0x34Bu
#define CSR_MTVEC                0x305u
#define CSR_MVIEN                0x308u
#define CSR_MVIP                 0x309u
#define CSR_PMAADDR0             0x7C8u
#define CSR_PMAADDR1             0x7C9u
#define CSR_PMAADDR11            0x7D3u
#define CSR_PMAADDR12            0x7D4u
#define CSR_PMAADDR13            0x7D5u
#define CSR_PMAADDR18            0x7DAu
#define CSR_PMAADDR19            0x7DBu
#define CSR_PMAADDR29            0x7E5u
#define CSR_PMAADDR30            0x7E6u
#define CSR_PMAADDR31            0x7E7u
#define CSR_PMACFG0              0x7C0u
#define CSR_PMACFG2              0x7C2u
#define CSR_PMACFG4              0x7C4u
#define CSR_PMACFG6              0x7C6u
#define CSR_PMPADDR0             0x3B0u
#define CSR_PMPADDR1             0x3B1u
#define CSR_PMPADDR2             0x3B2u
#define CSR_PMPADDR3             0x3B3u
#define CSR_PMPCFG0              0x3A0u
#define CSR_PMPCFG2              0x3A2u
#define CSR_PMPCFG4              0x3A4u
#define CSR_PMPCFG6              0x3A6u
#define CSR_SATP                 0x180u
#define CSR_SCAUSE               0x142u
#define CSR_SCONTEXT             0x5A8u
#define CSR_SCOUNTEREN           0x106u
#define CSR_SCOUNTINHIBIT        0x120u
#define CSR_SCOUNTOVF            0xDA0u
#define CSR_SENVCFG              0x10Au
#define CSR_SEPC                 0x141u
#define CSR_SIE                  0x104u
#define CSR_SIP                  0x144u
#define CSR_SIREG                0x151u
#define CSR_SISELECT             0x150u
#define CSR_SPFCTL               0x5C0u
#define CSR_SRNCTL               0x5C4u
#define CSR_SSCRATCH             0x140u
#define CSR_SSTATEEN0            0x10Cu
#define CSR_SSTATUS              0x100u
#define CSR_STIMECMP             0x14Du
#define CSR_STIMECMPH            0x15Du
#define CSR_STOPEI               0x15Cu
#define CSR_STOPI                0xDB0u
#define CSR_STVAL                0x143u
#define CSR_STVEC                0x105u
#define CSR_TIME                 0xC01u
#define CSR_VSATP                0x280u
#define CSR_VSCAUSE              0x242u
#define CSR_VSEPC                0x241u
#define CSR_VSIE                 0x204u
#define CSR_VSIP                 0x244u
#define CSR_VSIREG               0x251u
#define CSR_VSISELECT            0x250u
#define CSR_VSSCRATCH            0x240u
#define CSR_VSSTATUS             0x200u
#define CSR_VSTIMECMP            0x24Du
#define CSR_VSTIMECMPH           0x25Du
#define CSR_VSTOPEI              0x25Cu
#define CSR_VSTOPI               0xEB0u
#define CSR_VSTVAL               0x243u
#define CSR_VSTVEC               0x205u

/* ---- mstatus 位宏 ---- */
#define MSTATUS_MPP_MASK (UINT64_C(3) << 11)  /* 恰好 3<<11：7<<11 会误清 bit13(FS) */
#define MSTATUS_MPP_U    (UINT64_C(0) << 11)
#define MSTATUS_MPP_S    (UINT64_C(1) << 11)
#define MSTATUS_MPP_M    (UINT64_C(3) << 11)
#define MSTATUS_MPRV     (UINT64_C(1) << 17)
#define MSTATUS_MPV      (UINT64_C(1) << 39)
#define MSTATUS_FS_MASK  (UINT64_C(3) << 13)
#define MSTATUS_SUM      (UINT64_C(1) << 18)
#define MSTATUS_MXR      (UINT64_C(1) << 19)

/* ---- pmpcfg 字节域 ---- */
#define PMP_R       (UINT64_C(1) << 0)
#define PMP_W       (UINT64_C(1) << 1)
#define PMP_X       (UINT64_C(1) << 2)
#define PMP_L       (UINT64_C(1) << 7)
#define PMP_A_OFF   UINT64_C(0)
#define PMP_A_TOR   (UINT64_C(1) << 3)
#define PMP_A_NA4   (UINT64_C(2) << 3)
#define PMP_A_NAPOT (UINT64_C(3) << 3)
#define PMP_CFG(rwx, a) ((uint64_t)(rwx) | (uint64_t)(a))
#define PMP_CFG_CSR(idx) (CSR_PMPCFG0 + ((idx) / 8) * 2)

/* ---- 访问宏（"i" 约束要求编译期常量编号；仅 C 侧） ---- */
#ifndef __ASSEMBLER__
#define CSR_READ(reg) ({                          \
    uint64_t csr_read_v_;                         \
    __asm__ volatile("csrr %0, %1"                \
                     : "=r"(csr_read_v_) : "i"(reg)); \
    csr_read_v_; })

#define CSR_WRITE(reg, val)                       \
    __asm__ volatile("csrw %0, %1"                \
                     :: "i"(reg), "r"((uint64_t)(val)) : "memory")
#endif

#endif /* XSVERIFY_ENCODING_CSR_H */
