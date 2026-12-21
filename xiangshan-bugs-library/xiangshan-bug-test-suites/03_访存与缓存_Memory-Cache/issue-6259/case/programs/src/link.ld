OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
  .text 0x80000000 : { KEEP(*(.text)) }
  .rodata 0x80001580 : { KEEP(*(.rodata)) }
  .bss 0x80001bb0 (NOLOAD) : { *(.bss) }
}
