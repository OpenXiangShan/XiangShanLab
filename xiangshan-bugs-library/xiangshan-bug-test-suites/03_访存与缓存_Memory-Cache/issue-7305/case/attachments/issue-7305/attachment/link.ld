OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text.init : { *(.text.init) }
  .text : { *(.text*) }
  . = 0x80010000;
  .rodata : { *(.rodata*) }
  .data : { *(.data*) }
  .bss : { *(.bss*) }
  . = 0x80030000;
  .target_nc : { . += 0x1000; }
  . = 0x80060000;
  .target_ways : { . += 0x10000; }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
