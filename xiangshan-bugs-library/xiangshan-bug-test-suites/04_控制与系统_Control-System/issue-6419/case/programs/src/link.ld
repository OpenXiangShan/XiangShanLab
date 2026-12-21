OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text : { *(.text.init) *(.text*) }
  . = 0x80002000;
  .debug_code : { *(.debug_code*) }
  . = 0x80003000;
  .data : { *(.rodata*) *(.data*) *(.sdata*) *(.bss*) *(.sbss*) }
}
