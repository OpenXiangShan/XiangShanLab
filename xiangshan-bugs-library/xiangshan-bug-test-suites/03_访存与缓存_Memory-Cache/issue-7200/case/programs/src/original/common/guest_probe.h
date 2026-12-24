#ifndef XSVERIFY_GUEST_PROBE_H
#define XSVERIFY_GUEST_PROBE_H

#include "platform.h"

#define PLATFORM_GUEST_VU 0
#define PLATFORM_GUEST_VS 1
#define PLATFORM_GUEST_ECALL_MAGIC ((uint64_t)0x4755455354434b31ULL)
#define PLATFORM_GUEST_BULK_COOKIE ((uint64_t)0x42554c4b50524f31ULL)
#define PLATFORM_GUEST_BULK_MAX 32

#define PLATFORM_GUEST_BULK_ERROR_PLAN          ((uint64_t)1 << 0)
#define PLATFORM_GUEST_BULK_ERROR_REGISTERS     ((uint64_t)1 << 1)
#define PLATFORM_GUEST_BULK_ERROR_INDEX         ((uint64_t)1 << 2)
#define PLATFORM_GUEST_BULK_ERROR_ITEM_STATE    ((uint64_t)1 << 3)
#define PLATFORM_GUEST_BULK_ERROR_TARGET_PC     ((uint64_t)1 << 4)
#define PLATFORM_GUEST_BULK_ERROR_RESUME_PC     ((uint64_t)1 << 5)
#define PLATFORM_GUEST_BULK_ERROR_SOURCE_MODE   ((uint64_t)1 << 6)
#define PLATFORM_GUEST_BULK_ERROR_COMPLETION    ((uint64_t)1 << 7)
#define PLATFORM_GUEST_BULK_ERROR_ITEMS_PENDING ((uint64_t)1 << 8)
#define PLATFORM_GUEST_BULK_ERROR_ASYNC_TRAP    ((uint64_t)1 << 9)

/* platform_trap_frame_t 定义在 platform.h（与 trap_entry.S 锁步）。 */
_Static_assert(sizeof(platform_trap_frame_t) == 35 * sizeof(uint64_t),
               "trap frame offsets must match trap_entry.S");

typedef struct {
  uint64_t medeleg;
  uint64_t mideleg;
  uint64_t hedeleg;
  uint64_t hideleg;
  uint64_t hgatp;
  uint64_t vsatp;
  uint64_t mie;
  uint64_t pmpaddr0;
  uint64_t pmpcfg0;
} platform_guest_setup_t;

typedef struct {
  uint64_t requested_mode;
  uint64_t completed;
  uint64_t value;
  uint64_t mcause;
  uint64_t mepc;
  uint64_t mtval;
  uint64_t mstatus;
  uint64_t guest_a7;
} platform_guest_result_t;

typedef struct {
  uint64_t attempted;
  uint64_t completed;
  uint64_t trap_taken;
  uint64_t value;
  uint64_t mcause;
  uint64_t mepc;
  uint64_t mtval;
  uint64_t mstatus;
} platform_guest_bulk_item_t;

_Static_assert(sizeof(platform_guest_bulk_item_t) == 64,
               "bulk item offsets must match guest workload assembly");

typedef struct {
  platform_guest_bulk_item_t items[PLATFORM_GUEST_BULK_MAX];
} platform_guest_bulk_result_t;

typedef struct {
  uint64_t mode;
  uintptr_t entry_pc;
  uintptr_t resume_pc;
  uintptr_t completion_pc;
  const uintptr_t *target_pcs;
  uint64_t target_count;
} platform_guest_bulk_plan_t;

typedef struct {
  uint64_t requested_mode;
  uint64_t target_count;
  uint64_t completed;
  uint64_t protocol_error;
  uint64_t recovered_traps;
  uint64_t completion_mcause;
  uint64_t completion_mepc;
  uint64_t completion_mtval;
  uint64_t completion_mstatus;
  uint64_t abort_index;
  uint64_t abort_mcause;
  uint64_t abort_mepc;
  uint64_t abort_mtval;
  uint64_t abort_mstatus;
} platform_guest_bulk_summary_t;

typedef struct {
  uint64_t active;
  platform_guest_bulk_plan_t plan;
  platform_guest_bulk_result_t *result;
  platform_guest_bulk_summary_t *summary;
} platform_guest_bulk_context_t;

void platform_guest_prepare_bare(platform_guest_setup_t *observed);
int platform_guest_run(uint64_t mode, uintptr_t entry, uint64_t arg0,
                       uint64_t arg1, platform_guest_result_t *result);
int platform_guest_run_bulk(const platform_guest_bulk_plan_t *plan,
                            platform_guest_bulk_result_t *result,
                            platform_guest_bulk_summary_t *summary);
void platform_trap_dispatch(platform_trap_frame_t *frame);

#endif
