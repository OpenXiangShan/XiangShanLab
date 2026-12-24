OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text : { *(.text.init) *(.text*) }

  . = 0x80010000;
  .data : { *(.rodata*) *(.data*) *(.sdata*) *(.sbss*) *(.bss*) }

  .vs_prep  0x400c0000 : AT(0x800c0000) { *(.vs_prep*) }
  .vs_pcode 0x400d0000 : AT(0x800d0000) { *(.vs_pcode*) }
  .vs_code  0x400f0000 : AT(0x800f0000) { *(.vs_code*) }

  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
