/* SPDX-License-Identifier: Apache-2.0 */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  ram (rwx) : ORIGIN = 0x80000000, LENGTH = 0x80000000
}

SECTIONS
{
  .text.init : { KEEP(*(.text.init)) } > ram
  .text : { *(.text .text.*) } > ram
  .rodata : { *(.rodata .rodata.*) } > ram
  .data : { *(.data .data.*) } > ram
  .bss (NOLOAD) : { *(.bss .bss.*) *(COMMON) } > ram
  .tohost : ALIGN(8) { KEEP(*(.tohost)) } > ram
  /DISCARD/ : { *(.comment) *(.note*) }
}
