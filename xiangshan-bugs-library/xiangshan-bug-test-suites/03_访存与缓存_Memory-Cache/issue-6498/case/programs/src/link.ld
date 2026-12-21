OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY {
    ROM (rw) : ORIGIN = 0x80000000, LENGTH = 2048K
}

SECTIONS {
    . = 0x80000000;

    .image : {
        *(.image .image.*)
    } > ROM

    /DISCARD/ : {
        *(.comment)
        *(.riscv.attributes)
        *(.debug_*)
        *(.eh_frame)
        *(.eh_frame_hdr)
        *(.note .note.*)
        *(.note.gnu.build-id)
    }
}
