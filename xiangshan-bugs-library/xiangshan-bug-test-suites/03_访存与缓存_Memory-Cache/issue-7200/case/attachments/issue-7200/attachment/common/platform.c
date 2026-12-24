#include "platform.h"

#define UARTLITE_BASE      ((uintptr_t)0x40600000)
#define UARTLITE_TX_FIFO   ((uintptr_t)0x4)
#define UARTLITE_STAT_REG  ((uintptr_t)0x8)
#define UARTLITE_CTRL_REG  ((uintptr_t)0xc)
#define UARTLITE_RST_FIFO  ((uint8_t)0x03)
#define UARTLITE_TX_FULL   ((uint8_t)0x08)

static inline void uart_write8(uintptr_t offset, uint8_t value) {
  *(volatile uint8_t *)(UARTLITE_BASE + offset) = value;
}

static inline uint8_t uart_read8(uintptr_t offset) {
  return *(volatile uint8_t *)(UARTLITE_BASE + offset);
}

void platform_init_uart(void) {
  uart_write8(UARTLITE_CTRL_REG, UARTLITE_RST_FIFO);
}

void platform_putc(char ch) {
  if (ch == '\n') {
    platform_putc('\r');
  }
  while ((uart_read8(UARTLITE_STAT_REG) & UARTLITE_TX_FULL) != 0) {
  }
  uart_write8(UARTLITE_TX_FIFO, (uint8_t)ch);
}

void platform_puts(const char *text) {
  while (*text != '\0') {
    platform_putc(*text++);
  }
}

void platform_mark(char ch) {
  platform_putc(ch);
  platform_putc('\n');
}

void platform_put_hex(uint64_t value) {
  static const char digits[] = "0123456789abcdef";
  unsigned int shift;
  for (shift = 60; ; shift -= 4) {
    platform_putc(digits[(value >> shift) & 0xf]);
    if (shift == 0) {
      break;
    }
  }
}

void platform_put_label_hex(const char *label, uint64_t value) {
  platform_puts(label);
  platform_put_hex(value);
  platform_putc('\n');
}

__attribute__((noreturn)) void platform_halt(uint64_t status) {
  __asm__ volatile(
      "mv a0, %0\n"
      ".word 0x0005006b\n"   /* expect: platform.halt rs1=x10 */
      :
      : "r"(status)
      : "memory");
  for (;;) {
  }
}

uint64_t platform_read_mhartid(void) {
  uint64_t value;
  __asm__ volatile("csrr %0, 0xf14" : "=r"(value));
  return value;
}

uint64_t platform_read_hcounteren(void) {
  uint64_t value;
  __asm__ volatile("csrr %0, 0x606" : "=r"(value));
  return value;
}

void enc_gate_pte_log(const char *table, unsigned int index, uint64_t word) {
  char digits[10];
  unsigned int n = 0;
  platform_puts("ENC-GATE-PTE ");
  platform_puts(table);
  platform_putc(' ');
  if (index == 0) {
    platform_putc('0');
  } else {
    while (index != 0 && n < sizeof(digits)) {
      digits[n++] = (char)('0' + (index % 10));
      index /= 10;
    }
    while (n != 0) {
      platform_putc(digits[--n]);
    }
  }
  platform_puts(" 0x");
  platform_put_hex(word);
  platform_putc('\n');
}

void obs_begin(const char *tag) {
  platform_puts("OBS ");
  platform_puts(tag);
}

void obs_kv(const char *key, uint64_t value) {
  platform_putc(' ');
  platform_puts(key);
  platform_puts("=0x");
  platform_put_hex(value);
}

void tf_begin(uint64_t cause) {
  platform_puts("TF");
  platform_put_hex(cause);
}

static void tf_field(char mark, uint64_t value) {
  platform_putc(mark);
  platform_put_hex(value);
}

void tf_mtval(uint64_t v) { tf_field('v', v); }
void tf_mepc(uint64_t v) { tf_field('e', v); }
void tf_a0(uint64_t v) { tf_field('a', v); }
void tf_mtval2(uint64_t v) { tf_field('2', v); }
void tf_mstatus(uint64_t v) { tf_field('m', v); }
void tf_hstatus(uint64_t v) { tf_field('h', v); }
void tf_mtinst(uint64_t v) { tf_field('i', v); }
void tf_htinst(uint64_t v) { tf_field('t', v); }

void tf_end(void) {
  platform_putc('\n');
}

void obs_end(void) {
  platform_putc('\n');
}
