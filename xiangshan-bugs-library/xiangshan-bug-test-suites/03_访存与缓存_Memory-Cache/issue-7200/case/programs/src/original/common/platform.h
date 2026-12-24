#ifndef XSVERIFY_PLATFORM_BASE_H
#define XSVERIFY_PLATFORM_BASE_H

#include <stdint.h>

void platform_init_uart(void);
void platform_putc(char ch);
/* Single-character phase marker THAT ALWAYS ENDS THE LINE. A bare putc
 * marker glues onto the next protocol line ("UTF…" incident, amo2st r14:
 * fline_parse silently undercounted TF records). All one-char markers go
 * through this, never bare putc; protocol-line builders use putc
 * internally. */
void platform_mark(char ch);
void platform_puts(const char *text);
void platform_put_hex(uint64_t value);
void platform_put_label_hex(const char *label, uint64_t value);

/* 编码插件（后续批次）运行时桥（check-pte --from-log 合同）：prints the
 * single-line form `ENC-GATE-PTE <table> <idx> 0x<16hex>` exactly as the gate
 * parses it. The format string lives here ONCE — do not hand-print this line
 * (stlf-memdep fault-r03 incident: a reused newline-appending hex printer
 * split the line and check-pte rejected all 7 entries). */
void enc_gate_pte_log(const char *table, unsigned int index, uint64_t word);

/* OBS record printing（core/observe.py 的 obs 族）. Same
 * rationale as enc_gate_pte_log: protocol line formats live here ONCE, not
 * hand-assembled per call site (guest-pt r01 incident: missing newlines
 * concatenated four OBS records into one malformed line). */
void obs_begin(const char *tag);              /* "OBS <tag>" */
void obs_kv(const char *key, uint64_t value); /* " <key>=0x<hex>" */
void obs_end(void);                           /* newline */

/* trapframe 观测行（族: trapframe; 解析器 core/observe.py）。字段必须按下方声明顺序调用
   （canonical: v,e,a,2,m,h,i,t——解析器对乱序/重复响亮报 malformed）;
   只打需要的字段。手写 TF 行会漂移, 与 obs_* 同理禁止
   (prov: guest-pt r01 手拼 OBS 无换行事故)。 */
void tf_begin(uint64_t cause);   /* "TF<cause:16hex>" */
void tf_mtval(uint64_t v);       /* v 字段 */
void tf_mepc(uint64_t v);        /* e 字段 */
void tf_a0(uint64_t v);          /* a 字段 */
void tf_mtval2(uint64_t v);      /* 2 字段 */
void tf_mstatus(uint64_t v);     /* m 字段 */
void tf_hstatus(uint64_t v);     /* h 字段 */
void tf_mtinst(uint64_t v);      /* i 字段 */
void tf_htinst(uint64_t v);      /* t 字段 */
void tf_end(void);               /* newline */

__attribute__((noreturn)) void platform_halt(uint64_t status);

/* trap canary 单元（trap.c 定义）：供 workload 读取 canary 结果作
 * 参与证据（如 sentinel_report("trap-canary", 1, platform_trap_canary_hit)）。 */
extern volatile uint64_t platform_trap_canary_armed;
extern volatile uint64_t platform_trap_canary_hit;
extern volatile uint64_t platform_trap_canary_cause;
extern volatile uint64_t platform_trap_canary_mepc;
extern volatile uint64_t platform_trap_canary_mtval;
void platform_install_trap(void);
uint64_t platform_read_mhartid(void);
uint64_t platform_read_hcounteren(void);
void platform_expect_trap(uint64_t cause, uint64_t tval, uint64_t tval_mask);
void platform_trap_report(uint64_t cause, uint64_t epc, uint64_t tval);
/* trap_entry.S 保存的 35 个 uint64 帧（偏移与 trap_entry.S 锁步）。 */
typedef struct {
  uint64_t ra;
  uint64_t sp;
  uint64_t gp;
  uint64_t tp;
  uint64_t t0;
  uint64_t t1;
  uint64_t t2;
  uint64_t s0;
  uint64_t s1;
  uint64_t a0;
  uint64_t a1;
  uint64_t a2;
  uint64_t a3;
  uint64_t a4;
  uint64_t a5;
  uint64_t a6;
  uint64_t a7;
  uint64_t s2;
  uint64_t s3;
  uint64_t s4;
  uint64_t s5;
  uint64_t s6;
  uint64_t s7;
  uint64_t s8;
  uint64_t s9;
  uint64_t s10;
  uint64_t s11;
  uint64_t t3;
  uint64_t t4;
  uint64_t t5;
  uint64_t t6;
  uint64_t mcause;
  uint64_t mepc;
  uint64_t mtval;
  uint64_t mstatus;
} platform_trap_frame_t;

void platform_trap_premise_check(void);
void platform_trap_canary(void);

#endif
