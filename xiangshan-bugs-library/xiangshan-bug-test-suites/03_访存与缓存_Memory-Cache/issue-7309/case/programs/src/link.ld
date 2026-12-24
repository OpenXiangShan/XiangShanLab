OUTPUT_ARCH("riscv")
ENTRY(_start)

SECTIONS
{
  . = 0x80000000;
  .text.init : { *(.text.init) }

  . = 0x80001000;
  .text : { *(.text*) }

  . = 0x80004000;
  .rodata : { *(.rodata*) }

  . = 0x80005000;
  .stub_p0 : { *(.stub_p0) }

  . = 0x80006000;
  .stub_p1 : { *(.stub_p1) }

  . = 0x80007000;
  .stub_p2 : { *(.stub_p2) }

  . = 0x80008000;
  .data : ALIGN(4096) { *(.data*) }

  /DISCARD/ : { *(.comment) *(.riscv.attributes) }
}
