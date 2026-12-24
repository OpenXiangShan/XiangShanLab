OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY {
  ram (rwx) : ORIGIN = 0x80000000, LENGTH = 16M
}

SECTIONS {
  . = ORIGIN(ram);

  .text.entry : ALIGN(4) {
    KEEP(*(.text.entry))
  } > ram

  .text : ALIGN(4) {
    *(.text.trap)
    *(.text .text.*)
  } > ram

  .rodata : ALIGN(8) {
    *(.rodata .rodata.*)
  } > ram

  .data : ALIGN(8) {
    *(.data .data.*)
    *(.sdata .sdata.*)
  } > ram

  .bss (NOLOAD) : ALIGN(8) {
    _bss_start = .;
    *(.bss .bss.*)
    *(.sbss .sbss.*)
    *(COMMON)
    . = ALIGN(8);
    _bss_end = .;
  } > ram

  .stack (NOLOAD) : ALIGN(16) {
    . += 0x10000;
    _stack_top = .;
  } > ram

  _image_end = .;
}

ASSERT((_bss_start & 7) == 0, "BSS start must be 8-byte aligned")
ASSERT((_bss_end & 7) == 0, "BSS end must be 8-byte aligned")
ASSERT(_stack_top < (ORIGIN(ram) + LENGTH(ram)), "stack exceeds RAM")
