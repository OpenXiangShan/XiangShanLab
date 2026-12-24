OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text : { *(.text.init) *(.text*) }
  . = ALIGN(0x4000);
  .data : { *(.rodata*) *(.data*) *(.sdata*) *(.bss*) *(.sbss*) }
  . = 0x80020000;
  .nc_pages : { *(.nc_pages*) }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
