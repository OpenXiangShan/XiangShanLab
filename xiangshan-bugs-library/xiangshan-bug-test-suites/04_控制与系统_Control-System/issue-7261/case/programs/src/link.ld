OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text.init : { *(.text.init) }
  .text : { *(.text*) }
  . = 0x80001000;
  .tohost : {
    tohost = .;
    QUAD(0);
    fromhost = .;
    QUAD(0);
  }
  . = 0x80002000;
  .sig : {
    begin_signature = .;
    *(.sig*)
    end_signature = .;
  }
  . = 0x80010000;
  .data : { *(.data*) *(.bss*) }
  . = 0x80003000;
  .rodata : { *(.rodata*) }
}
