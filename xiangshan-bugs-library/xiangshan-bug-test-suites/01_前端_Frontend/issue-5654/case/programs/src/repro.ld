OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
  . = 0x80000000;
  .text : {
    *(.text.init)
    *(.rodata)
  }

  . = 0x80001000;
  .alias : {
    *(.alias)
  }

  . = 0x80004000;
  .pt : {
    *(.pt)
  }

  /DISCARD/ : {
    *(.comment)
    *(.note*)
    *(.riscv.attributes)
  }
}
