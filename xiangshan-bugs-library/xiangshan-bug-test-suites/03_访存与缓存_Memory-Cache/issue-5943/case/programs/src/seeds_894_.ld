OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
    . = 0x80000000;
    .text 0x80000000 : ALIGN(0x1000) {
        KEEP(*(.text .text.*))
    }

    . = 0x80004000;
    .data 0x80004000 : ALIGN(0x40) {
        KEEP(*(.data .data.*))
    }

    . = 0x80004048;
    .region_0 0x80004048 : {
        KEEP(*(.region_0))
    }

    . = 0x80100000;
    .mem_region 0x80100000 : ALIGN(0x10) {
        KEEP(*(.mem_region))
    }
}
