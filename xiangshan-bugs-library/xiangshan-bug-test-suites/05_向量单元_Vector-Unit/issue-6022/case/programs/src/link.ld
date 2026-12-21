OUTPUT_ARCH(riscv)
ENTRY(_start)
_start = 0x80000000;
SECTIONS
{
  .text 0x80000000 : { KEEP(*(.text)) }
  .data 0x80002000 : { KEEP(*(.data)) }
  .region_0 0x80002048 : { KEEP(*(.region_0)) }
  .mem_region 0x80100000 : { KEEP(*(.mem_region)) }
}
