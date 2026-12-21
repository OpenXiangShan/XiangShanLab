OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS
{
    .text.init 0x80000000 : ALIGN(4) {
        KEEP(*(.text.init))
    }

    .tohost 0x80001000 : ALIGN(64) {
        KEEP(*(.tohost))
    }

    .text 0x80002000 : ALIGN(4) {
        KEEP(*(.text))
    }

    .data 0x80003000 : ALIGN(256) {
        KEEP(*(.data))
    }

    .sdata 0x80004000 : ALIGN(8) {
        KEEP(*(.sdata))
    }

    .bss 0x80005000 (NOLOAD) : ALIGN(4096) {
        KEEP(*(.bss))
    }

    .sbss 0x8000a000 (NOLOAD) : ALIGN(8) {
        KEEP(*(.sbss))
    }

    .data.random0 0x80010000 : ALIGN(256) {
        KEEP(*(.data.random0))
    }

    .data.random1 0x80020000 : ALIGN(256) {
        KEEP(*(.data.random1))
    }

    .data.random2 0x80030000 : ALIGN(256) {
        KEEP(*(.data.random2))
    }

    .data.random3 0x80040000 : ALIGN(256) {
        KEEP(*(.data.random3))
    }

    .data.random4 0x80050000 : ALIGN(256) {
        KEEP(*(.data.random4))
    }

    .data.random5 0x80060000 : ALIGN(256) {
        KEEP(*(.data.random5))
    }
}
