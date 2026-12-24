OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text.init : { *(.text.init) }
  .text : { *(.text*) }
  . = 0x80001000;
  .data : { *(.data*) *(.bss*) }
  . = 0x80002000;
  .rodata : { *(.rodata*) *(.srodata*) }
}
