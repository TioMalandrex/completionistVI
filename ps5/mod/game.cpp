// SPDX-License-Identifier: MIT
// The PS5 side: how the mod reaches the game. Addresses are for PPSA38500 01.002.001.
#include "mod.h"
#include "lua.h"
#include <setjmp.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define AT(type, rva) (*(type *)(shared.base + (rva)))
static const uint32_t FRAME_COUNT = 0x06bc4a40; // MISC::GET_FRAME_COUNT

extern "C" void mod_tick();

void run_native(uint32_t rva, void *call) { ((void (*)(void *))(shared.base + rva))(call); }

bool new_frame() {
    static uint64_t seen = ~0ull;
    uint64_t now[4] = {0};
    game_call(FRAME_COUNT, now, 0, now);
    if ((uint32_t)now[0] == seen) return false;
    seen = (uint32_t)now[0];
    return true;
}

// Where the list is and how long: pack.py fills this in. The PS5 compiler writes the list back to front.
extern "C" {
__attribute__((visibility("default"), used)) struct { void (**list)(); uint64_t n; } volatile constructors = {nullptr, 1};
}
void run_constructors() {
    for (uint64_t i = constructors.n; i > 0; i--) constructors.list[i - 1]();
}

uint64_t now_us() {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000ull + t.tv_nsec / 1000;
}

// The pictures scripts draw in a frame: two lists of 400, one being filled while the other is shown.
struct list { char e[400][0x50]; uint32_t count, pad; };
static_assert(sizeof(list) == 0x7d08);

// The game's manager for memory that both the processor and the graphics chip see, as its vertex buffers use it.
struct manager { struct { void *(*get)(manager *, uint64_t, uint64_t); void *other; void (*give)(manager *, void *); } *f; };
// Asked directly, it says no when it has none left (null). The game's own functions stop the game then.
static manager *memory() { return AT(manager *, 0x0e7911c0); }
void *get_room(uint64_t size) {
    manager *m = memory();
    return m ? m->f->get(m, (size + 127) & ~127ull, 128) : nullptr;
}
void give_room(void *p) {
    if (manager *m = memory()) m->f->give(m, p);
}

// The letter sheet becomes a texture of the game, made by the game's own function. It is made once and never freed:
// the graphics chip may still be showing it. A mod that is loaded again gets the old one from the loader.
struct desc { uint16_t w, h, layers; uint8_t kind, format, tiling, samples, mips, rest[3]; };
struct pixels { const void *data; uint64_t size, zero[3]; };
static_assert(sizeof(desc) == 14 && sizeof(pixels) == 40);
typedef char *make_texture(uint64_t, const desc *, uint32_t, const pixels *, uint32_t, uint32_t, const float *, void *);

bool draw_start() {
    if (shared.atlas) return true;
    uint8_t *to = (uint8_t *)heap_room(); // not in use yet
    const uint8_t *from = (const uint8_t *)shared.load + sheet_at;
    const uint32_t all = SHEET_W * SHEET_H;
    uint32_t n = 0;
    for (uint32_t i = 0; i < sheet_n; i += 2)
        for (int k = from[i]; k >= 0 && n < all; k--) to[n++] = from[i + 1];
    if (n != all) { say("the letter sheet is damaged"); return false; }
    void *room = get_room(all * 2); // making a texture stops the game when there is no room, so try that first
    if (!room) { say("the game has no memory left for the letter sheet"); return false; }
    give_room(room);
    desc d = {SHEET_W, SHEET_H, 1, 1, 0x3d, 0xff, 0, 1, {0}}; // one byte for each pixel
    pixels p = {to, all, {0}};
    static const float none[4] = {0};
    char *t = ((make_texture *)(shared.base + 0x01bcbcd0))(0, &d, 0, &p, 8, 0, none, nullptr);
    if (!t) { say("the game did not take the letter sheet"); return false; }
    // What the graphics chip will read. The size and the order of the colours must be as expected.
    uint32_t *chip = *(uint32_t **)(*(char **)(t + 0x28) + 0x18);
    char line[120];
    snprintf(line, sizeof line, "letters: %08x %08x %08x %08x", chip[0], chip[1], chip[2], chip[3]);
    say(line);
    uint32_t wide = ((chip[1] >> 30) | (chip[2] << 2)) & 0x3fff, high = (chip[2] >> 14) & 0x3fff;
    if (wide != SHEET_W - 1 || high != SHEET_H - 1 || ((chip[1] >> 20) & 0x1ff) != 1 || (chip[3] & 0xfff) != 0x204) { say("the letter sheet came out different"); return false; }
    chip[3] = (chip[3] & ~0xfffu) | 0x849; // white, with the byte as alpha
    shared.atlas = (uint64_t)t;
    return true;
}

bool draw_ready() { return shared.atlas != 0; }

bool draw_piece(const struct piece *p) {
    list &l = AT(list, 0x0c342ee0 + (AT(uint32_t, 0x0e6b6fe8) & 1) * sizeof(list));
    uint32_t n = l.count;
    if (n >= 400 || !shared.atlas) return false;
    char *e = l.e[n];
    float corners[4] = {p->x - p->w / 2, p->y - p->h / 2, p->x + p->w / 2, p->y + p->h / 2};
    uint32_t order = AT(uint32_t, 0x0c342e20), none = ~0u, zero = 0, mode = AT(uint32_t, 0x0a96cc40) | 0x20;
    uint16_t flags;
    memcpy(&flags, e + 0x38, 2);
    flags = (flags & 0xfe00) | (order == 0 ? 0x100 : 0) | 4;
    memcpy(e, &shared.atlas, 8);
    memcpy(e + 0x0c, corners, 16);
    memcpy(e + 0x1c, &p->turn, 4);
    memcpy(e + 0x20, &order, 4);
    memcpy(e + 0x24, &zero, 4);
    memcpy(e + 0x2c, &p->rgba, 4);
    memcpy(e + 0x30, &none, 4);
    memcpy(e + 0x34, &mode, 4);
    memcpy(e + 0x38, &flags, 2);
    memcpy(e + 0x40, &p->u1, 16);
    l.count = n + 1;
    return true;
}

// The loader turns the `call lock` at the start of PLAYER_PED_ID into a jump to this.
// Take the lock as the game wanted, then do our work while holding it, then go on behind that call.
// It starts with the same call because other menus (LeonidaLoader) then see how to share it: they turn this call towards
// themselves, or the loader turns it towards them if they came first. Aligned, so that the call changes in one write.
extern "C" __attribute__((visibility("default"))) uint64_t back;
uint64_t back;
__asm__(".section .text.entry,\"ax\"\n.balign 16\n.globl mod_entry, next_lock\n.protected mod_entry, next_lock\nmod_entry:\n"
        ".byte 0xe8\nnext_lock: .long 0\n"
        "push %rbp; mov %rsp, %rbp; and $-16, %rsp; vzeroupper; call mod_tick; vzeroupper; mov %rbp, %rsp; pop %rbp; jmp *back(%rip)\n"
        // Our own, so that jumping back works on our own stack too.
        ".text\n.globl setjmp\n.hidden setjmp\nsetjmp:\n"
        "mov (%rsp), %rdx; mov %rbx, (%rdi); mov %rbp, 8(%rdi); mov %r12, 16(%rdi); mov %r13, 24(%rdi); mov %r14, 32(%rdi); mov %r15, 40(%rdi)\n"
        "lea 8(%rsp), %rax; mov %rax, 48(%rdi); mov %rdx, 56(%rdi); xor %eax, %eax; ret\n"
        ".globl longjmp\n.hidden longjmp\nlongjmp:\n"
        "mov %esi, %eax; test %eax, %eax; jne 1f; inc %eax; 1:\n"
        "mov (%rdi), %rbx; mov 8(%rdi), %rbp; mov 16(%rdi), %r12; mov 24(%rdi), %r13; mov 32(%rdi), %r14; mov 40(%rdi), %r15\n"
        "mov 48(%rdi), %rsp; jmp *56(%rdi)\n");

// Luau's memory dump is left out; only lua_memorydump would call it.
__attribute__((visibility("hidden"))) void luaC_dump(lua_State *, void *, const char *(*)(lua_State *, uint8_t)) {}
