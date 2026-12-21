#include <klib.h>
#include <riscv.h>

#define PGSIZE 4096UL
#define PTE_PPN(pa) ((((uintptr_t)(pa)) >> 12) << 10)
#define SATP_SV39 (8UL << 60)

#define VA_LOW_PAGE 0x0000003FFFFFF000UL
#define VA_HI_PAGE  0xFFFFFFC000000000UL

extern void irq_handler_reg(uintptr_t code, _Context *(*handler)(_Event *, _Context *));
extern int g_config_disable_timer;

static uint8_t pages[7][PGSIZE] __attribute__((aligned(4096)));
#define P_ROOT ((uint64_t *)pages[0])
#define P_L1A  ((uint64_t *)pages[1])
#define P_L0A  ((uint64_t *)pages[2])
#define P_L1B  ((uint64_t *)pages[3])
#define P_L0B  ((uint64_t *)pages[4])
#define P_LOW  (pages[5])
#define P_HI   (pages[6])

static _Context *trap_handler(_Event *ev, _Context *c)
{
    c->sepc += ((*(uint8_t *)c->sepc) & 3) != 3 ? 2 : 4;
    return c;
}

static void build_page_tables(void)
{
    memset(pages, 0, sizeof(pages));
    P_ROOT[0] = PTE_PPN(0x00000000UL) | PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D;
    P_ROOT[1] = PTE_PPN(0x40000000UL) | PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D;
    P_ROOT[2] = PTE_PPN(0x80000000UL) | PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D;
    P_ROOT[255] = PTE_PPN(P_L1A) | PTE_V;
    P_L1A[511]  = PTE_PPN(P_L0A) | PTE_V;
    P_L0A[511]  = PTE_PPN(P_LOW) | PTE_V | PTE_R | PTE_W | PTE_A | PTE_D;
    P_ROOT[256] = PTE_PPN(P_L1B) | PTE_V;
    P_L1B[0]    = PTE_PPN(P_L0B) | PTE_V;
    P_L0B[0]    = PTE_PPN(P_HI)  | PTE_V | PTE_R | PTE_W | PTE_A | PTE_D;
    asm volatile("fence" ::: "memory");
}

int main(void)
{
    g_config_disable_timer = 1;
    _cte_init(NULL);
    for (int code = 0; code < 16; code++) {
        irq_handler_reg(code, trap_handler);
    }

    build_page_tables();
    *(volatile uint64_t *)P_HI = 0x2222222222222222UL;
    *(volatile uint64_t *)(P_LOW + 0xFF8) = 0x1111111111111111UL;
    asm volatile("fence" ::: "memory");

    unsigned long satp = SATP_SV39 | (((uintptr_t)P_ROOT) >> 12);
    asm volatile("csrw satp, %0; sfence.vma" : : "r"(satp) : "memory");

    unsigned long addr = VA_LOW_PAGE + 0xFFC;
    unsigned long data = 0x8877665544332211UL;
    asm volatile("sd %0, 0(%1)" : : "r"(data), "r"(addr) : "memory");

    asm volatile("csrw satp, zero; sfence.vma" ::: "memory");
    return 0;
}
