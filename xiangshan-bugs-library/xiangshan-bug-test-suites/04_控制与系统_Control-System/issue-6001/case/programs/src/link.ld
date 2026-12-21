OUTPUT_ARCH(riscv)
ENTRY(_start)
_start = 0x80000000;
SECTIONS
{
  .text 0x80000000 : { KEEP(*(.text)) }
  .text.startup 0x800001e6 : { KEEP(*(.text.startup)) }
  .text._putc 0x80000322 : { KEEP(*(.text._putc)) }
  .text._halt 0x80000324 : { KEEP(*(.text._halt)) }
  .text._trm_init 0x8000033e : { KEEP(*(.text._trm_init)) }
  .text.__am_init_uartlite 0x80000356 : { KEEP(*(.text.__am_init_uartlite)) }
  .text.__am_uartlite_putchar 0x80000362 : { KEEP(*(.text.__am_uartlite_putchar)) }
  .text._out_null 0x8000039a : { KEEP(*(.text._out_null)) }
  .text._out_rev 0x8000039c : { KEEP(*(.text._out_rev)) }
  .text._ntoa_long 0x8000045c : { KEEP(*(.text._ntoa_long)) }
  .text._etoa 0x800007c6 : { KEEP(*(.text._etoa)) }
  .text._ftoa 0x80000aa0 : { KEEP(*(.text._ftoa)) }
  .text._out_char 0x80000ddc : { KEEP(*(.text._out_char)) }
  .text._vsnprintf 0x80000de4 : { KEEP(*(.text._vsnprintf)) }
  .text.printf_ 0x800014b6 : { KEEP(*(.text.printf_)) }
  .rodata 0x800014e8 : { KEEP(*(.rodata)) }
  .srodata.cst8 0x80001840 : { KEEP(*(.srodata.cst8)) }
  .sdata 0x800018d8 : { KEEP(*(.sdata)) }
  .bss 0x800018e0 (NOLOAD) : { *(.bss) }
}
