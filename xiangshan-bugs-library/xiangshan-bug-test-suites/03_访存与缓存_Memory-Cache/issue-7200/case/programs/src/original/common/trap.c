#include "platform.h"
#include "csr.h"
#include "guest_probe.h"

extern void trap_entry(void);
extern void platform_guest_resume(void);
extern volatile platform_guest_result_t *platform_guest_active_result;
extern volatile platform_guest_bulk_context_t platform_guest_bulk_context;

void platform_install_trap(void) {
  uintptr_t entry = (uintptr_t)&trap_entry;
  CSR_WRITE(CSR_MTVEC, entry);
}

static uint64_t expected_trap_cause = ~(uint64_t)0;
static uint64_t expected_trap_tval = 0;
static uint64_t expected_trap_tval_mask = 0;

void platform_expect_trap(uint64_t cause, uint64_t tval, uint64_t tval_mask) {
  expected_trap_cause = cause;
  expected_trap_tval = tval;
  expected_trap_tval_mask = tval_mask;
}

void platform_trap_report(uint64_t cause, uint64_t epc, uint64_t tval) {
  platform_put_label_hex("trap.mcause=0x", cause);
  platform_put_label_hex("trap.mepc=0x", epc);
  platform_put_label_hex("trap.mtval=0x", tval);
  if (cause == expected_trap_cause &&
      ((tval ^ expected_trap_tval) & expected_trap_tval_mask) == 0) {
    platform_puts("trap.expected=yes\n");
    platform_halt(0);
  }
  platform_puts("trap.expected=no\n");
  platform_halt(0x80 | (cause & 0x7f));
}

static void recover_host(void) {
  CSR_WRITE(CSR_MEPC, (uintptr_t)&platform_guest_resume);
  uint64_t mstatus = CSR_READ(CSR_MSTATUS);
  mstatus &= ~MSTATUS_MPP_MASK;
  mstatus &= ~MSTATUS_MPV;
  mstatus &= ~MSTATUS_MPRV;
  mstatus &= ~(UINT64_C(1) << 3);   /* MIE */
  mstatus &= ~(UINT64_C(1) << 7);   /* MPIE */
  mstatus |= MSTATUS_MPP_M;
  CSR_WRITE(CSR_MSTATUS, mstatus);
}

static int source_mode_matches(uint64_t mstatus, uint64_t mode) {
  uint64_t mpv = (mstatus >> 39) & 1;
  uint64_t mpp = (mstatus >> 11) & 3;
  return mpv == 1 && mpp == mode;
}

static uint64_t bulk_register_errors(
    const platform_guest_bulk_context_t *context,
    const platform_trap_frame_t *frame) {
  uint64_t errors = 0;
  if (frame->s0 != (uintptr_t)context->result ||
      frame->s2 != (uintptr_t)context->plan.target_pcs ||
      frame->s3 != context->plan.target_count ||
      frame->s4 != PLATFORM_GUEST_BULK_COOKIE) {
    errors |= PLATFORM_GUEST_BULK_ERROR_REGISTERS;
  }
  if (!source_mode_matches(frame->mstatus, context->plan.mode)) {
    errors |= PLATFORM_GUEST_BULK_ERROR_SOURCE_MODE;
  }
  if ((frame->mcause >> 63) != 0) {
    errors |= PLATFORM_GUEST_BULK_ERROR_ASYNC_TRAP;
  }
  return errors;
}

static void abort_bulk(platform_guest_bulk_context_t *context,
                       platform_trap_frame_t *frame, uint64_t errors) {
  platform_guest_bulk_summary_t *summary = context->summary;
  summary->protocol_error |= errors;
  summary->abort_index = frame->s1;
  summary->abort_mcause = frame->mcause;
  summary->abort_mepc = frame->mepc;
  summary->abort_mtval = frame->mtval;
  summary->abort_mstatus = frame->mstatus;
  context->active = 0;
  recover_host();
}

static uint64_t pending_item_errors(
    const platform_guest_bulk_context_t *context) {
  uint64_t errors = 0;
  for (uint64_t index = 0; index < context->plan.target_count; ++index) {
    const platform_guest_bulk_item_t *item = &context->result->items[index];
    if (item->attempted != 1 || item->completed != 1) {
      errors |= PLATFORM_GUEST_BULK_ERROR_ITEMS_PENDING;
    }
  }
  return errors;
}

static void dispatch_bulk(platform_trap_frame_t *frame) {
  platform_guest_bulk_context_t *context =
      (platform_guest_bulk_context_t *)&platform_guest_bulk_context;
  platform_guest_bulk_summary_t *summary = context->summary;
  uint64_t errors = bulk_register_errors(context, frame);

  if (frame->a7 == PLATFORM_GUEST_ECALL_MAGIC) {
    uint64_t expected_cause = context->plan.mode == PLATFORM_GUEST_VS ? 10 : 8;
    if (frame->mcause != expected_cause ||
        frame->mepc != context->plan.completion_pc) {
      errors |= PLATFORM_GUEST_BULK_ERROR_COMPLETION;
    }
    if (frame->s1 != context->plan.target_count) {
      errors |= PLATFORM_GUEST_BULK_ERROR_INDEX;
    }
    errors |= pending_item_errors(context);
    if (errors != 0) {
      abort_bulk(context, frame, errors);
      return;
    }

    summary->completed = 1;
    summary->completion_mcause = frame->mcause;
    summary->completion_mepc = frame->mepc;
    summary->completion_mtval = frame->mtval;
    summary->completion_mstatus = frame->mstatus;
    context->active = 0;
    recover_host();
    return;
  }

  uint64_t index = frame->s1;
  if (index >= context->plan.target_count) {
    errors |= PLATFORM_GUEST_BULK_ERROR_INDEX;
  } else {
    platform_guest_bulk_item_t *item = &context->result->items[index];
    if (item->attempted != 1 || item->completed != 0 ||
        item->trap_taken != 0) {
      errors |= PLATFORM_GUEST_BULK_ERROR_ITEM_STATE;
    }
    if (frame->mepc != context->plan.target_pcs[index]) {
      errors |= PLATFORM_GUEST_BULK_ERROR_TARGET_PC;
    }
    if (frame->ra != context->plan.resume_pc) {
      errors |= PLATFORM_GUEST_BULK_ERROR_RESUME_PC;
    }
  }

  if (errors != 0) {
    abort_bulk(context, frame, errors);
    return;
  }

  platform_guest_bulk_item_t *item = &context->result->items[index];
  item->trap_taken = 1;
  item->mcause = frame->mcause;
  item->mepc = frame->mepc;
  item->mtval = frame->mtval;
  item->mstatus = frame->mstatus;
  summary->recovered_traps += 1;

  CSR_WRITE(CSR_MEPC, context->plan.resume_pc);
  uint64_t mstatus = frame->mstatus;
  mstatus &= ~(UINT64_C(1) << 3);
  mstatus &= ~(UINT64_C(1) << 7);
  CSR_WRITE(CSR_MSTATUS, mstatus);
}


volatile uint64_t platform_trap_canary_armed;
volatile uint64_t platform_trap_canary_hit;
volatile uint64_t platform_trap_canary_cause;
volatile uint64_t platform_trap_canary_mepc;
volatile uint64_t platform_trap_canary_mtval;

void platform_trap_dispatch(platform_trap_frame_t *frame) {
  if (platform_trap_canary_armed) {
    /* Canary window: exactly one instruction sits between arm and disarm;
     * any trap in that window IS the canary. Record, skip it, continue. */
    platform_trap_canary_armed = 0;
    platform_trap_canary_hit = 1;
    platform_trap_canary_cause = frame->mcause;
    platform_trap_canary_mepc = frame->mepc;
    platform_trap_canary_mtval = frame->mtval;
    CSR_WRITE(CSR_MEPC, frame->mepc + 4);
    return;
  }

  if (platform_guest_bulk_context.active != 0) {
    dispatch_bulk(frame);
    return;
  }

  if (platform_guest_active_result != 0) {
    platform_guest_result_t *result =
        (platform_guest_result_t *)platform_guest_active_result;
    result->mcause = frame->mcause;
    result->mepc = frame->mepc;
    result->mtval = frame->mtval;
    result->mstatus = frame->mstatus;
    result->value = frame->a0;
    result->guest_a7 = frame->a7;
    result->completed = (frame->a7 == PLATFORM_GUEST_ECALL_MAGIC) &&
                        (frame->mcause == 8 || frame->mcause == 9 ||
                         frame->mcause == 10);
    platform_guest_active_result = 0;
    recover_host();
    return;
  }

  platform_trap_report(frame->mcause, frame->mepc, frame->mtval);
}

/* --- Trap premise gate ---
 * trap 可能的探针不得在未装 trap 路径的情况下进入判定相：mtvec=0 会把任何
 * trap 重定向到地址 0（取指 fault 自锁），表现为零输出的假挂死。
 * premise_check = 寄存器级门（mtvec 回读，PRE 响亮失败）；
 * canary = 路径级门：一条必然非法、无副作用的指令（写只读 cycle CSR），
 * handler 记录并跳过，证明完整交付往返可用。
 */

void platform_trap_premise_check(void) {
  uint64_t mtvec = CSR_READ(CSR_MTVEC);
  platform_put_label_hex("trap.premise.mtvec=0x", mtvec);
  if (mtvec == 0) {
    platform_puts(
        "trap.premise=FAIL mtvec is 0: trap-possible probes require an "
        "installed trap path first (platform_install_trap)\n");
    platform_halt(UINT64_C(0xE1));
  }
  platform_puts("trap.premise=PASS\n");
}

void platform_trap_canary(void) {
  platform_trap_canary_hit = 0;
  platform_trap_canary_cause = 0;
  platform_trap_canary_mepc = 0;
  platform_trap_canary_mtval = 0;
  platform_trap_canary_armed = 1;
  /* csrrw x0, cycle, x0：rd=x0（无读取副作用），rs1=x0 向只读 cycle CSR
   * 写零 -> illegal-instruction；不修改任何架构状态。 */
  __asm__ volatile("csrrw x0, %0, x0" : : "i"(CSR_CYCLE) : "memory");
  platform_trap_canary_armed = 0;
  platform_put_label_hex("trap.canary.cause=0x", platform_trap_canary_cause);
  platform_put_label_hex("trap.canary.mepc=0x", platform_trap_canary_mepc);
  platform_put_label_hex("trap.canary.mtval=0x", platform_trap_canary_mtval);
  if (platform_trap_canary_hit == 1 && platform_trap_canary_cause == 2) {
    platform_puts("trap.canary=PASS full trap delivery round-trip\n");
    return;
  }
  if (platform_trap_canary_hit == 0) {
    platform_puts(
        "trap.canary=FAIL canary instruction did not trap (cycle CSR "
        "writable on this hart? pick another RO CSR)\n");
  } else {
    platform_puts("trap.canary=FAIL unexpected cause (see fields above)\n");
  }
  platform_halt(UINT64_C(0xE2));
}
