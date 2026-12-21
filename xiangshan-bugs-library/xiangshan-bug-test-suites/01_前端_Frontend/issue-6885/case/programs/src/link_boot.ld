OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
  . = 0x10000000;
  .text : { KEEP(*(.text .text.*)) }
  /DISCARD/ : { *(.riscv.attributes) *(.comment) *(.note*) *(.eh_frame*) }
}
