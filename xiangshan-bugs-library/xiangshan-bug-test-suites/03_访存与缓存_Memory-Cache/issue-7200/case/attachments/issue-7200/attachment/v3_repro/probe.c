/* kunminghu-v3 targeted probe: faulting PTE G propagation, zero custom CSR.
 * S-mode Sv39, no stage-2 translation. No read or write of smblockctl or any
 * other XiangShan custom CSR. Only standard RISC-V instructions/CSRs are used.
 *
 * A: level-0 V=1,R=0,W=1 (reserved W-without-R encoding).
 * B: level-0 V=1,R=W=X=0 (non-leaf at the last level).
 * C: level-1 V=1,R=1,W=X=0,A=1, PPN[0]=1 (misaligned 2 MiB superpage).
 * Each has G=1 and G=0 variants, and two independent measurements:
 *   xas: ASID1 fault -> satp(ASID2) -> load, with NO SFENCE.VMA in between;
 *        ASID2's legal non-global PTE is initialized once and never modified.
 *   rev: repair ASID1 -> SFENCE.VMA x0,ASID1 -> load; then x0,x0 -> load.
 */
#include "platform.h"
#include "guest_probe.h"
#include "csr.h"
#include "pte_flags.h"
#include "xs_roi.h"

#define ASID1 1u
#define ASID2 2u
#define TEST_VA UINT64_C(0x100000000) /* Sv39 VPN2=4, VPN1=0, VPN0=0 */
#define BUF_PAT UINT64_C(0xC0045AFE00000001)
#define CAUSE_LPF 13u
#define PTE_FAULT_A (PTE_V | PTE_W)                 /* V=1,R=0,W=1 */
#define PTE_FAULT_B (PTE_V)                         /* V=1,R=W=X=0 */
#define PTE_FAULT_C (PTE_V | PTE_R | PTE_A)         /* read, A=1; W=X=0 */
#define PTE_LEGAL (PTE_V | PTE_R | PTE_W | PTE_A | PTE_D) /* G=0 leaf */

extern void hs_enter(uintptr_t entry, uint64_t arg0, uint64_t arg1);
extern void hs_ld_leaf(void);
extern void sfence_vma_asid(uint64_t asid);
extern void sfence_vma_allx(void);
extern volatile platform_guest_result_t *platform_guest_active_result;

/* Spike consumes the standard HTIF exit value; Kunminghu treats it as RAM. */
volatile uint64_t tohost __attribute__((section(".tohost"), aligned(64), used));
volatile uint64_t fromhost __attribute__((section(".tohost"), aligned(64), used));

static volatile uint64_t root1[512] __attribute__((aligned(4096)));
static volatile uint64_t root2[512] __attribute__((aligned(4096)));
static volatile uint64_t l1_id[512] __attribute__((aligned(4096)));
static volatile uint64_t l1_a[512] __attribute__((aligned(4096)));
static volatile uint64_t l0_a[512] __attribute__((aligned(4096)));
static volatile uint64_t l1_b[512] __attribute__((aligned(4096)));
static volatile uint64_t l0_b[512] __attribute__((aligned(4096)));
static volatile uint64_t buf[512] __attribute__((aligned(4096)));

static uint64_t pte_leaf(uint64_t pa, uint64_t flags) {
  return ((pa >> 12) << 10) | flags;
}

static uint64_t pte_ptr(uint64_t pa) {
  return ((pa >> 12) << 10) | PTE_V;
}

static void map_identity(volatile uint64_t *root) {
  root[2] = pte_ptr((uint64_t)l1_id);
  for (int i = 0; i < 8; i++) {
    uint64_t pa = UINT64_C(0x80000000) + ((uint64_t)i << 21);
    l1_id[i] = pte_leaf(pa, PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D);
  }
}

static void map_chains(void) {
  root1[4] = pte_ptr((uint64_t)l1_a);
  root2[4] = pte_ptr((uint64_t)l1_b);
  l1_b[0] = pte_ptr((uint64_t)l0_b);
  l0_b[0] = pte_leaf((uint64_t)buf, PTE_LEGAL); /* always legal, G=0 */
}

static void set_satp(uint64_t asid, volatile uint64_t *root) {
  uint64_t v = (UINT64_C(8) << 60) | ((asid & 0xFFFFu) << 44) |
               ((uint64_t)root >> 12);
  CSR_WRITE(CSR_SATP, v);
}

static void hs_load(uint64_t va, platform_guest_result_t *r) {
  r->requested_mode = 1;
  r->completed = 0;
  r->value = 0;
  r->mcause = ~(uint64_t)0;
  r->mepc = 0;
  r->mtval = 0;
  r->mstatus = 0;
  r->guest_a7 = 0;
  platform_guest_active_result = r;
  hs_enter((uintptr_t)hs_ld_leaf, va, 0);
  platform_guest_active_result = 0;
}

static uint64_t fault_pte(int group, int g) {
  uint64_t flags = g ? PTE_G : 0;
  if (group == 0)
    return pte_leaf((uint64_t)buf, PTE_FAULT_A | flags);
  if (group == 1)
    return pte_leaf((uint64_t)buf, PTE_FAULT_B | flags);
  /* Force PPN[0]=1 regardless of buf's link address: misaligned level-1 leaf. */
  return pte_leaf(((uint64_t)buf | UINT64_C(0x1000)), PTE_FAULT_C | flags);
}

static void install_fault(int group, int g) {
  l0_a[0] = pte_leaf((uint64_t)buf, PTE_LEGAL);
  if (group == 2)
    l1_a[0] = fault_pte(group, g);
  else {
    l1_a[0] = pte_ptr((uint64_t)l0_a);
    l0_a[0] = fault_pte(group, g);
  }
}

static void repair_asid1(void) {
  /* Uniformly repair every group to a legal 4 KiB, non-global ASID1 leaf. */
  l0_a[0] = pte_leaf((uint64_t)buf, PTE_LEGAL);
  l1_a[0] = pte_ptr((uint64_t)l0_a);
}

/* Return nonzero only for a broken premise/control, not for a non-reproduction. */
static int trial(const char *tag, int group, int g, int cross) {
  platform_guest_result_t a, b, c;
  uint64_t satp_after, fault;
  int fails = 0, klass;

  fault = fault_pte(group, g);
  install_fault(group, g);
  set_satp(ASID1, root1);
  __asm__ volatile("fence rw, rw" ::: "memory");
  sfence_vma_allx(); /* publish and clean setup; before the measured sequence */

  if (group == 2 && g && cross)
    xs_roi_begin("c_xas_g1");

  hs_load(TEST_VA, &a); /* every trial must start with ASID1 load page fault */

  if (cross) {
    /* No PTE write and no SFENCE.VMA between a and b. satp is not a fence. */
    set_satp(ASID2, root2);
  } else {
    repair_asid1();
    __asm__ volatile("fence rw, rw" ::: "memory");
    sfence_vma_asid(ASID1); /* measured directed fence: rs1=x0, rs2=ASID1 */
  }

  hs_load(TEST_VA, &b);
  satp_after = CSR_READ(CSR_SATP);

  /* Diagnostic/recovery only, after b: full fence must make the legal map win. */
  sfence_vma_allx();
  hs_load(TEST_VA, &c);

  if (group == 2 && g && cross)
    xs_roi_end("c_xas_g1");

  if (!(a.mcause == CAUSE_LPF && a.mtval == TEST_VA && !a.completed))
    fails++;
  if (b.completed && b.value == BUF_PAT)
    klass = 1;
  else if (b.mcause == CAUSE_LPF && b.mtval == TEST_VA && !b.completed)
    klass = 2;
  else {
    klass = 0;
    fails++;
  }
  if (!g && klass != 1)
    fails++; /* G=0 cross-ASID and directed-fence controls must succeed at b. */
  if (!(c.completed && c.value == BUF_PAT))
    fails++; /* both address spaces have a legal map when c executes. */

  obs_begin(tag);
  obs_kv("group", (uint64_t)(group == 0 ? 3 : group == 1 ? 4 : 6));
  obs_kv("g", (uint64_t)g);
  obs_kv("cross", (uint64_t)cross);
  obs_kv("fault", fault);
  obs_kv("pte_l1_now", l1_a[0]);
  obs_kv("pte_l0_now", l0_a[0]);
  obs_kv("asid2_pte", l0_b[0]);
  obs_kv("satp", satp_after);
  obs_kv("c1", a.mcause);
  obs_kv("t1", a.mtval);
  obs_kv("ok1", a.completed);
  obs_kv("c2", b.mcause);
  obs_kv("t2", b.mtval);
  obs_kv("v2", b.value);
  obs_kv("ok2", b.completed);
  obs_kv("c3", c.mcause);
  obs_kv("t3", c.mtval);
  obs_kv("v3", c.value);
  obs_kv("ok3", c.completed);
  obs_kv("klass", (uint64_t)klass);
  obs_kv("fails", (uint64_t)fails);
  obs_end();
  return fails;
}

int main(void) {
  platform_guest_result_t idn;
  int fails = 0;
  static const char groups[3] = {'a', 'b', 'c'};

  platform_init_uart();
  platform_install_trap();
  platform_trap_premise_check();
  platform_trap_canary();
  platform_guest_prepare_bare(0);

  buf[0] = BUF_PAT;
  map_identity(root1);
  map_identity(root2);
  map_chains();

  /* Identity-map control: standard S-mode load returns the fixed magic. */
  set_satp(ASID1, root1);
  sfence_vma_allx();
  hs_load((uint64_t)buf, &idn);
  obs_begin("ctl-id");
  obs_kv("c", idn.mcause);
  obs_kv("t", idn.mtval);
  obs_kv("v", idn.value);
  obs_kv("ok", idn.completed);
  obs_end();
  if (!(idn.completed && idn.value == BUF_PAT))
    return 2;

  /* Order: main cross-ASID measurement, then directed-fence measurement. */
  for (int group = 0; group < 3; group++) {
    for (int g = 1; g >= 0; g--) {
      char xas[] = {'x', 'a', 's', '-', groups[group], '-', 'g', (char)('0' + g), 0};
      char rev[] = {'r', 'e', 'v', '-', groups[group], '-', 'g', (char)('0' + g), 0};
      fails += trial(xas, group, g, 1);
      fails += trial(rev, group, g, 0);
    }
  }

  obs_begin("done");
  obs_kv("setup_fails", (uint64_t)fails);
  obs_kv("custom_csr_accesses", 0);
  obs_end();

  tohost = 1; /* clean Spike exit; harmless data write on Kunminghu */
  return fails ? 3 : 0;
}
