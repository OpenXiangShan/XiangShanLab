OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text : { *(.text*) }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
