/* Rebuild linker script mirroring the original image section VMAs/sizes. */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY {
  ram (rwx) : ORIGIN = 0x80000000, LENGTH = 16M
}

SECTIONS {
  .text.entry 0x80000000 : ALIGN(4) {
    KEEP(*(.text.entry))
  } > ram

  .text 0x80000044 : ALIGN(4) {
    *(.text)
  } > ram

  .rodata 0x800017f8 : ALIGN(8) {
    *(.rodata)
  } > ram

  .srodata.cst8 0x80001b90 : ALIGN(8) {
    *(.srodata.cst8)
  } > ram

  .srodata.groups.0 0x80001bb8 : ALIGN(8) {
    *(.srodata.groups.0)
  } > ram

  .data 0x80001bc0 : ALIGN(8) {
    *(.data)
  } > ram

  .tohost 0x80001c00 : ALIGN(64) {
    KEEP(*(.tohost))
  } > ram

  .bss 0x80002000 (NOLOAD) : ALIGN(4096) {
    *(.bss)
  } > ram

  .stack 0x8000b040 (NOLOAD) : ALIGN(16) {
    *(.stack)
  } > ram
}
