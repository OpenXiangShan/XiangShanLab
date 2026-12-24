OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text ALIGN(16) : { *(.text) *(.text.*) }
  .rodata : { *(.rodata) *(.rodata.*) }
  .eh_frame : { *(.eh_frame) }
  . = ALIGN(0x40);
  .bss (NOLOAD) : { *(.bss) *(.bss.*) }
  .riscv.attributes : { *(.riscv.attributes) }
  .comment : { *(.comment) }
}
