OUTPUT_ARCH(riscv)
ENTRY(_start)
PHDRS {
  text PT_LOAD FLAGS(5);
  data PT_LOAD FLAGS(7);
}
SECTIONS {
  . = 0x80000000;
  .text.init : { *(.text.init) } :text
  . = 0x80001000;
  .tohost : { *(.tohost) } :data
  . = 0x80002000;
  .text : { *(.text) } :data
  . = 0x80003000;
  .data : { *(.data) } :data
}
