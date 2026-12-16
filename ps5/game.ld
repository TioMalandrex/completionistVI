SECTIONS {
    . = 0;
    .text : { *(.entry) *(.text*) *(.rodata*) }
    . = 0x2000;
    .shared : { *(.shared) }
    .data : { *(.data*) *(.bss*) *(COMMON) }
    ASSERT(. <= 0x4000, "too big")
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
