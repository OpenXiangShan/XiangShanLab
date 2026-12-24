/* Linker script for the constructed minimal probe-min image. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS {
  .text.entry 0x80000000 : ALIGN(4) { KEEP(*(.text.entry)) }
  .text 0x80000044 : ALIGN(4) { *(.text) }
  .rodata 0x800011c0 : ALIGN(8) { *(.rodata) }
  .srodata.cst8 0x80001270 : ALIGN(8) { *(.srodata.cst8) }
  .data 0x80001278 : ALIGN(8) { *(.data) }
  .tohost 0x80001280 : ALIGN(64) { KEEP(*(.tohost)) }
  .bss 0x80002000 (NOLOAD) : ALIGN(4096) { *(.bss) }
  .stack 0x8000b060 (NOLOAD) : ALIGN(16) { *(.stack) }
}
