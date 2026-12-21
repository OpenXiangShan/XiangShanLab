OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
    .text 0x80000000 : {
        KEEP(*(.text))
    }
    .text.startup 0x80000322 : {
        KEEP(*(.text.startup))
    }
    .text._putc 0x800005bc : {
        KEEP(*(.text._putc))
    }
    .text._halt 0x800005be : {
        KEEP(*(.text._halt))
    }
    .text._trm_init 0x800005d8 : {
        KEEP(*(.text._trm_init))
    }
    .text.__am_init_uartlite 0x800005f0 : {
        KEEP(*(.text.__am_init_uartlite))
    }
    .text.__am_uartlite_putchar 0x80000600 : {
        KEEP(*(.text.__am_uartlite_putchar))
    }
    .text._out_null 0x8000063e : {
        KEEP(*(.text._out_null))
    }
    .text._out_rev 0x80000640 : {
        KEEP(*(.text._out_rev))
    }
    .text._ntoa_long 0x8000070e : {
        KEEP(*(.text._ntoa_long))
    }
    .text._etoa 0x80000abe : {
        KEEP(*(.text._etoa))
    }
    .text._ftoa 0x80000ddc : {
        KEEP(*(.text._ftoa))
    }
    .text._out_char 0x8000111c : {
        KEEP(*(.text._out_char))
    }
    .text._vsnprintf 0x80001126 : {
        KEEP(*(.text._vsnprintf))
    }
    .text.printf_ 0x800017fc : {
        KEEP(*(.text.printf_))
    }
    .rodata 0x80001840 : {
        KEEP(*(.rodata))
    }
    .srodata.cst8 0x80001da8 : {
        KEEP(*(.srodata.cst8))
    }
}
