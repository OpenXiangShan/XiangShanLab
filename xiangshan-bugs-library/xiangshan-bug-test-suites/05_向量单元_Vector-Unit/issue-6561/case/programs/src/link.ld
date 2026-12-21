OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS
{
    .text 0x80000000 : ALIGN(4096) { KEEP(*(.text)) }
    .data 0x80002000 : ALIGN(64) { KEEP(*(.data)) }
    .region_0 0x80002048 : ALIGN(1) { KEEP(*(.region_0)) }
    .vector_init 0x80002070 : ALIGN(16) { KEEP(*(.vector_init)) }
    .mem_region 0x80100000 : ALIGN(16) { KEEP(*(.mem_region)) }
}
