.section .rodata
.globl mod_bin, mod_load, mod_load_end
.balign 16
#ifdef OTHER // see test.sh
mod_bin: .incbin "build/ps5/other.bin"
#else
mod_bin: .incbin "build/ps5/mod.bin"
#endif
.balign 16
mod_load:
#ifdef OLD // see sim.cpp
.incbin "build/ps5/old.bin"
#else
.incbin "build/ps5/load.bin"
#endif
mod_load_end:
#ifdef __linux__
.section .note.GNU-stack,"",@progbits
#endif
