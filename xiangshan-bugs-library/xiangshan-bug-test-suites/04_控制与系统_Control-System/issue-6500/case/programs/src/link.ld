OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text : { KEEP(*(.text*)) }
  .rodata : { *(.rodata*) }
  .data : { *(.data*) }
}
