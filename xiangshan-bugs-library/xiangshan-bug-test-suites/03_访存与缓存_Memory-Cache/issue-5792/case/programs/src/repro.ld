OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
  . = 0x80000000;
  .text : {
    *(.text.init)
    *(.rodata)
  }

  . = 0x80008000;
  .pt : {
    *(.pt)
  }

  /DISCARD/ : {
    *(.comment)
    *(.note*)
    *(.riscv.attributes)
  }
}
