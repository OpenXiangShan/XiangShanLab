/* Flat bare-metal image for the XiangShan difftest emu (and NEMU).
 * The emu copies the .bin to the start of RAM (0x8000_0000); the built-in flash stub at the reset vector
 * 0x1000_0000 jumps to 0x8000_0000, so _start must be the first byte of the image. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
  . = 0x80000000;
  .text   : { *(.text.init) *(.text .text.*) }
  . = ALIGN(8);
  .rodata : { *(.rodata .rodata.*) *(.srodata .srodata.*) }
  . = ALIGN(8);
  .data   : { *(.data .data.*) *(.sdata .sdata.*) }
  . = ALIGN(8);
  .bss    : { *(.bss .bss.*) *(.sbss .sbss.*) *(COMMON) }
  . = ALIGN(16);
  _end = .;
}
