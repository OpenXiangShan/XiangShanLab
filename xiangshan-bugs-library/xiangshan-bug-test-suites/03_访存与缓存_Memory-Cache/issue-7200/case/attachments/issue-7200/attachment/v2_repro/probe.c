/* CASE-004 L2: V=1 && W && !R page-fault PTE, G=1 vs G=0.
 * S-mode, Sv39, virt=0, no stage-2. smblockctl (0x5C3) bit32 is
 * PF_REFRESH_ENABLE. The measured fence is SFENCE.VMA x0, asid
 * (rs2 != x0). SFENCE.VMA x0,x0 is only publish / inter-trial reset /
 * a post-measurement diagnostic.
 */
#include "platform.h"
#include "guest_probe.h"
#include "csr.h"
#include "pte_flags.h"
#include "hpm_perf.h"

#define CSR_SMBLOCKCTL 0x5c3u
#define ASID1 1u
#define ASID2 2u
#define TEST_VA UINT64_C(0x100000000) /* Sv39 VPN2=4, VPN1=0, VPN0=0 */
#define BUF_PAT UINT64_C(0xC0045AFE00000001)
#define CAUSE_LPF 13u
#define PTE_FAULT_BASE (PTE_V | PTE_W)                 /* V=1,R=0,W=1 */
#define PTE_LEGAL (PTE_V | PTE_R | PTE_W | PTE_A | PTE_D) /* G=0 leaf */

extern void hs_enter(uintptr_t entry, uint64_t arg0, uint64_t arg1);
extern void hs_ld_leaf(void);
extern void sfence_vma_asid(uint64_t asid);
extern void sfence_vma_allx(void);
extern volatile platform_guest_result_t *platform_guest_active_result;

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

static void smblock_set_refresh(int enable) {
  uint64_t mask = UINT64_C(1) << 32;
  if (enable)
    __asm__ volatile("csrrs x0, %0, %1" :: "i"(CSR_SMBLOCKCTL), "r"(mask) : "memory");
  else
    __asm__ volatile("csrrc x0, %0, %1" :: "i"(CSR_SMBLOCKCTL), "r"(mask) : "memory");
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
  l1_a[0] = pte_ptr((uint64_t)l0_a);
  root2[4] = pte_ptr((uint64_t)l1_b);
  l1_b[0] = pte_ptr((uint64_t)l0_b);
  l0_b[0] = pte_leaf((uint64_t)buf, PTE_LEGAL);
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

/* klass: 0 setup-bad, 1 second access succeeded, 2 asid-fence left a pf
 * (full fence then succeeds), 3 second pf and full fence still pf. */
static int trial(const char *tag, int g, int refresh, int cross) {
  platform_guest_result_t a, b, c;
  uint64_t cyc0, cyc1, satp, blk, fault;
  int klass, did3 = 0;

  smblock_set_refresh(refresh);
  blk = CSR_READ(CSR_SMBLOCKCTL);
  fault = pte_leaf((uint64_t)buf, PTE_FAULT_BASE | (g ? PTE_G : 0));
  l0_a[0] = fault;
  set_satp(ASID1, root1);
  sfence_vma_allx(); /* publish + wipe; not the measured fence */

  cyc0 = csrr_mcycle();
  hs_load(TEST_VA, &a);
  if (cross) {
    set_satp(ASID2, root2);
    __asm__ volatile("fence rw, rw" ::: "memory");
    sfence_vma_asid(ASID1); /* measured: all VA, ASID1, rs2!=x0 */
  } else {
    l0_a[0] = pte_leaf((uint64_t)buf, PTE_LEGAL);
    __asm__ volatile("fence rw, rw" ::: "memory");
    sfence_vma_asid(ASID1);
  }
  hs_load(TEST_VA, &b);
  cyc1 = csrr_mcycle();
  satp = CSR_READ(CSR_SATP);

  if (!(a.mcause == CAUSE_LPF && a.mtval == TEST_VA)) {
    klass = 0;
  } else if (b.completed && b.value == BUF_PAT) {
    klass = 1;
  } else if (b.mcause == CAUSE_LPF && b.mtval == TEST_VA) {
    sfence_vma_allx();
    hs_load(TEST_VA, &c);
    did3 = 1;
    klass = (c.completed && c.value == BUF_PAT) ? 2 : 3;
  } else {
    klass = 0;
  }

  obs_begin(tag);
  obs_kv("g", (uint64_t)g);
  obs_kv("refresh", (uint64_t)refresh);
  obs_kv("cross", (uint64_t)cross);
  obs_kv("blk", blk);
  obs_kv("bit32", (blk >> 32) & 1u);
  obs_kv("fault", fault);
  obs_kv("pte_now", l0_a[0]);
  obs_kv("satp", satp);
  obs_kv("c1", a.mcause);
  obs_kv("t1", a.mtval);
  obs_kv("m1", a.mstatus);
  obs_kv("ok1", a.completed);
  obs_kv("c2", b.mcause);
  obs_kv("t2", b.mtval);
  obs_kv("v2", b.value);
  obs_kv("m2", b.mstatus);
  obs_kv("ok2", b.completed);
  obs_kv("did3", (uint64_t)did3);
  if (did3) {
    obs_kv("c3", c.mcause);
    obs_kv("v3", c.value);
    obs_kv("ok3", c.completed);
  }
  obs_kv("cyc0", cyc0);
  obs_kv("cyc1", cyc1);
  obs_kv("klass", (uint64_t)klass);
  obs_end();
  return klass;
}

int main(void) {
  platform_guest_result_t idn;
  uint64_t blk0;
  int fails = 0;

  platform_init_uart();
  platform_install_trap();
  platform_trap_premise_check();
  platform_trap_canary();
  platform_guest_prepare_bare(0);

  buf[0] = BUF_PAT;
  map_identity(root1);
  map_identity(root2);
  map_chains();

  blk0 = CSR_READ(CSR_SMBLOCKCTL);
  obs_begin("boot");
  obs_kv("blk", blk0);
  obs_kv("bit32", (blk0 >> 32) & 1u);
  obs_kv("hgatp", CSR_READ(CSR_HGATP));
  obs_kv("vsatp", CSR_READ(CSR_VSATP));
  obs_kv("medeleg", CSR_READ(CSR_MEDELEG));
  obs_end();

  /* Identity control: S-mode load of buf via the 2MiB map, ASID1. */
  set_satp(ASID1, root1);
  sfence_vma_allx();
  hs_load((uint64_t)buf, &idn);
  obs_begin("ctl-id");
  obs_kv("c", idn.mcause);
  obs_kv("ok", idn.completed);
  obs_kv("v", idn.value);
  obs_kv("m", idn.mstatus);
  obs_kv("t", idn.mtval);
  obs_end();
  if (!(idn.completed && idn.value == BUF_PAT)) {
    platform_puts("ctl-id FAIL\n");
    return 2;
  }

  /* Reveal: bit32=0, fix PTE to a legal G=0 leaf, SFENCE.VMA x0, asid1. */
  fails += trial("rev-g1", 1, 0, 0) == 0;
  fails += trial("rev-g0", 0, 0, 0) == 0;
  /* Cross-ASID: do not fix ASID1's PTE; ASID2 leaf is already legal. */
  fails += trial("xas-g1", 1, 0, 1) == 0;
  fails += trial("xas-g0", 0, 0, 1) == 0;
  /* Mask: reset bit32=1. Same PTE pair as reveal. */
  fails += trial("msk-g1", 1, 1, 0) == 0;
  fails += trial("msk-g0", 0, 1, 0) == 0;

  obs_begin("done");
  obs_kv("setup_fails", (uint64_t)fails);
  obs_end();
  return 0;
}
