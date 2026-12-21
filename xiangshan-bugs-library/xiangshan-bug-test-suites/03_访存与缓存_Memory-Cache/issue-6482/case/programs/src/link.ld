OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
    . = 0x80000000;
    .text 0x80000000 : ALIGN(0x1000) {
        KEEP(*(.text .text.*))
    }

    . = 0x80002000;
    .data 0x80002000 : ALIGN(0x40) {
        KEEP(*(.data .data.*))
    }

    .region_0 0x80002048 : {
        KEEP(*(.region_0))
    }

    .vector_init 0x80002070 : ALIGN(0x10) {
        KEEP(*(.vector_init))
    }

    .mem_region 0x80100000 : ALIGN(0x10) {
        KEEP(*(.mem_region))
    }
}
