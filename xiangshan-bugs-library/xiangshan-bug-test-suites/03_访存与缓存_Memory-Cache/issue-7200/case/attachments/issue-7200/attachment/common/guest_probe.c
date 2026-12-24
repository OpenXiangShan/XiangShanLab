#include "guest_probe.h"
#include "csr.h"

extern void platform_guest_enter(uint64_t mode, uintptr_t entry, uint64_t arg0,
                                 uint64_t arg1);

volatile platform_guest_result_t *platform_guest_active_result;
volatile platform_guest_bulk_context_t platform_guest_bulk_context;

static void initialize_bulk_result(platform_guest_bulk_result_t *result) {
  for (unsigned int index = 0; index < PLATFORM_GUEST_BULK_MAX; ++index) {
    platform_guest_bulk_item_t *item = &result->items[index];
    item->attempted = 0;
    item->completed = 0;
    item->trap_taken = 0;
    item->value = 0;
    item->mcause = ~(uint64_t)0;
    item->mepc = ~(uint64_t)0;
    item->mtval = ~(uint64_t)0;
    item->mstatus = 0;
  }
}

static void initialize_bulk_summary(const platform_guest_bulk_plan_t *plan,
                                    platform_guest_bulk_summary_t *summary) {
  summary->requested_mode = plan == 0 ? ~(uint64_t)0 : plan->mode;
  summary->target_count = plan == 0 ? 0 : plan->target_count;
  summary->completed = 0;
  summary->protocol_error = 0;
  summary->recovered_traps = 0;
  summary->completion_mcause = ~(uint64_t)0;
  summary->completion_mepc = ~(uint64_t)0;
  summary->completion_mtval = ~(uint64_t)0;
  summary->completion_mstatus = 0;
  summary->abort_index = ~(uint64_t)0;
  summary->abort_mcause = ~(uint64_t)0;
  summary->abort_mepc = ~(uint64_t)0;
  summary->abort_mtval = ~(uint64_t)0;
  summary->abort_mstatus = 0;
}

void platform_guest_prepare_bare(platform_guest_setup_t *observed) {
  CSR_WRITE(CSR_MIE, 0);
  CSR_WRITE(CSR_MIDELEG, 0);
  CSR_WRITE(CSR_MEDELEG, 0);
  CSR_WRITE(CSR_HIDELEG, 0);
  CSR_WRITE(CSR_HEDELEG, 0);
  CSR_WRITE(CSR_HGATP, 0);
  CSR_WRITE(CSR_VSATP, 0);
  CSR_WRITE(CSR_PMPADDR0, ~(uint64_t)0);
  CSR_WRITE(CSR_PMPCFG0, 0x1f);

  if (observed == 0) {
    return;
  }
  observed->mie = CSR_READ(CSR_MIE);
  observed->mideleg = CSR_READ(CSR_MIDELEG);
  observed->medeleg = CSR_READ(CSR_MEDELEG);
  observed->hideleg = CSR_READ(CSR_HIDELEG);
  observed->hedeleg = CSR_READ(CSR_HEDELEG);
  observed->hgatp = CSR_READ(CSR_HGATP);
  observed->vsatp = CSR_READ(CSR_VSATP);
  observed->pmpaddr0 = CSR_READ(CSR_PMPADDR0);
  observed->pmpcfg0 = CSR_READ(CSR_PMPCFG0);
}

int platform_guest_run(uint64_t mode, uintptr_t entry, uint64_t arg0,
                       uint64_t arg1, platform_guest_result_t *result) {
  result->requested_mode = mode;
  result->completed = 0;
  result->value = 0;
  result->mcause = ~(uint64_t)0;
  result->mepc = 0;
  result->mtval = 0;
  result->mstatus = 0;
  result->guest_a7 = 0;
  platform_guest_active_result = result;
  platform_guest_enter(mode, entry, arg0, arg1);
  platform_guest_active_result = 0;
  return result->completed ? 0 : 1;
}

int platform_guest_run_bulk(const platform_guest_bulk_plan_t *plan,
                            platform_guest_bulk_result_t *result,
                            platform_guest_bulk_summary_t *summary) {
  if (result == 0 || summary == 0) {
    return 2;
  }
  initialize_bulk_result(result);
  initialize_bulk_summary(plan, summary);
  if (plan == 0 ||
      (plan->mode != PLATFORM_GUEST_VS && plan->mode != PLATFORM_GUEST_VU) ||
      plan->entry_pc == 0 || plan->resume_pc == 0 ||
      plan->completion_pc == 0 || plan->target_pcs == 0 ||
      plan->target_count == 0 ||
      plan->target_count > PLATFORM_GUEST_BULK_MAX) {
    summary->protocol_error = PLATFORM_GUEST_BULK_ERROR_PLAN;
    return 2;
  }

  platform_guest_bulk_context.plan = *plan;
  platform_guest_bulk_context.result = result;
  platform_guest_bulk_context.summary = summary;
  platform_guest_bulk_context.active = 1;
  platform_guest_enter(plan->mode, plan->entry_pc, (uintptr_t)result,
                       plan->target_count);
  platform_guest_bulk_context.active = 0;
  platform_guest_bulk_context.result = 0;
  platform_guest_bulk_context.summary = 0;
  return summary->completed && summary->protocol_error == 0 ? 0 : 1;
}
