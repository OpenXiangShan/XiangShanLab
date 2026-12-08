OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text : { *(.text.init) *(.text*) }
  .rodata : { *(.rodata*) *(.srodata*) }
  .data : { *(.data*) *(.sdata*) }
  .bss : { *(.bss*) *(.sbss*) *(COMMON) }
  /* Page tables live at a fixed address so their PPNs can be encoded as
     constants in PTE entries.  Only tests that define .pt use this. */
  . = 0x80010000;
  .pt : { *(.pt) }
  /DISCARD/ : { *(.note*) *(.comment*) *(.riscv.attributes) }
}
