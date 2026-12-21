ENTRY(_start)

SECTIONS
{
  . = 0x80000000;
  .text : { *(.text) }

  . = 0x80001470;
  .rodata : { *(.rodata) }

  . = 0x80001778;
  .srodata : { *(.srodata) }

  . = 0x80001810;
  .bss (NOLOAD) : { *(.bss) *(COMMON) }
}
