OUTPUT_ARCH(riscv)
ENTRY(_start)
_start = 0x80000000;
SECTIONS
{
  .text 0x80000000 : { KEEP(*(.text)) }
  .text.startup 0x8000019a : { KEEP(*(.text.startup)) }
  .text._putc 0x800002be : { KEEP(*(.text._putc)) }
  .text._halt 0x800002c2 : { KEEP(*(.text._halt)) }
  .text._trm_init 0x800002dc : { KEEP(*(.text._trm_init)) }
  .text.__am_init_uartlite 0x800002f4 : { KEEP(*(.text.__am_init_uartlite)) }
  .text.__am_uartlite_putchar 0x80000300 : { KEEP(*(.text.__am_uartlite_putchar)) }
  .text._out_null 0x8000032c : { KEEP(*(.text._out_null)) }
  .text._out_rev 0x8000032e : { KEEP(*(.text._out_rev)) }
  .text._ntoa_long 0x800003f2 : { KEEP(*(.text._ntoa_long)) }
  .text._etoa 0x800006be : { KEEP(*(.text._etoa)) }
  .text._ftoa 0x800009a6 : { KEEP(*(.text._ftoa)) }
  .text._out_char 0x80000cc2 : { KEEP(*(.text._out_char)) }
  .text._vsnprintf 0x80000cca : { KEEP(*(.text._vsnprintf)) }
  .text.printf_ 0x80001382 : { KEEP(*(.text.printf_)) }
  .rodata 0x800013b8 : { KEEP(*(.rodata)) }
  .srodata.cst8 0x80001740 : { KEEP(*(.srodata.cst8)) }
  .bss 0x80002000 (NOLOAD) : { *(.bss) }
}
