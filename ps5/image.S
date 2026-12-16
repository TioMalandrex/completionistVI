.section .rodata
.globl image_start, image_end
.balign 16
image_start: .incbin "build/game.bin"
image_end:
#ifdef __linux__
.section .note.GNU-stack,"",@progbits
#endif
