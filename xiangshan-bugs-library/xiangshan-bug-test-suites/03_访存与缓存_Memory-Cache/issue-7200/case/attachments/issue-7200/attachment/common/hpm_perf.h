/* RV64 machine performance counters, using CSR immediates with gcc 10.2.0.
 * hpm_read and hpm_set_event accept constant counter indices 3..31.
 * The event word passes through unchanged, including privilege/filter bits.
 * Kunminghu-v3@3c75c53c9 groups counters by frontend (3..10), backend
 * (11..18), LSU (19..26) and L2 (27..31). Frontend event 0 means no event.
 * Look up event indices per DUT in the RTL event tables, and check mcountinhibit.
 */
#ifndef XSVERIFY_HPM_PERF_H
#define XSVERIFY_HPM_PERF_H

#include <stdint.h>

static inline uint64_t csrr_mcycle(void) {
  uint64_t value;
  __asm__ volatile("csrr %0, mcycle" : "=r"(value) :: "memory");
  return value;
}

static inline uint64_t csrr_minstret(void) {
  uint64_t value;
  __asm__ volatile("csrr %0, minstret" : "=r"(value) :: "memory");
  return value;
}

#define XS_HPM_CHECK(idx) \
  _Static_assert((idx) >= 3 && (idx) <= 31, "HPM index must be a constant in 3..31")

#define hpm_read(idx) ({ \
  XS_HPM_CHECK(idx); \
  uint64_t value; \
  __asm__ volatile("csrr %0, %1" : "=r"(value) : "i"(0xb00 + (idx)) : "memory"); \
  value; \
})

#define hpm_set_event(idx, event_id) do { \
  XS_HPM_CHECK(idx); \
  __asm__ volatile("csrw %0, %1" :: "i"(0x320 + (idx)), "rK"((uint64_t)(event_id)) : "memory"); \
} while (0)

#endif
