// SPDX-License-Identifier: MIT
// Runs inside the game, on its script thread, once each time the game asks for the player.
// The message's layout comes from the ML6 SDK (MIT, Copyright (c) 2026 ClumsyPandali & ML6 Contributors).
#include "shared.h"

__attribute__((section(".shared"), used)) struct shared shared = {0};

// The game's functions all take one of these.
struct call { const uint64_t *args; void *result; int32_t count; uint32_t extra; uint64_t room[6]; };

static uint64_t call(uint64_t fn, const uint64_t *args, int n) {
    uint64_t result[4] = {0};
    struct call c = {args, result, n, 0, {0}};
    ((void (*)(struct call *))fn)(&c);
    return result[0];
}

static uint32_t joaat(const char *s) {
    uint32_t h = 0;
    for (; *s; s++) { h += (uint8_t)*s; h += h << 10; h ^= h >> 6; }
    h += h << 3; h ^= h >> 11;
    return h + (h << 15);
}

struct text_in { void *table; const char *text; };
struct text { uint64_t pad[3]; struct text_in *in; };
struct kind { uint64_t pad[3]; uint32_t hash, pad2; struct kind *parent; };
struct toast { struct kind *kind; uint8_t data[0x40]; };

static struct {
    void *table[9];
    struct text_in title_in, body_in;
    struct text title, body;
    struct kind parent, kind;
    struct toast toast;
    char line[64];
} ui;

static const char *get_text(const struct text_in *in, int unused) { (void)unused; return in->text; }

static char *put(char *p, const char *s) { while (*s) *p++ = *s++; return p; }

static void show(void) {
    uint32_t id[16] = {joaat("totalprogressmade"), 0, joaat("story000")};
    float out[16] = {0};
    uint64_t args[2] = {(uint64_t)id, (uint64_t)out};
    float v = (call(shared.stat_float, args, 2) & 0xff) ? out[0] : -1;
    shared.percent = v;
    shared.found = v >= 0 && v <= 100;

    char *p = ui.line;
    if (shared.found) {
        uint32_t t = (uint32_t)(v * 10 + 0.5f), w = t / 10;
        p = put(p, "The PS5 test works. Your progress: ");
        if (w >= 100) *p++ = '0' + w / 100;
        if (w >= 10) *p++ = '0' + w / 10 % 10;
        *p++ = '0' + w % 10; *p++ = '.'; *p++ = '0' + t % 10; *p++ = '%';
    } else {
        p = put(p, "The message works, the progress does not.");
    }
    *p = 0;

    ui.table[8] = (void *)get_text;
    ui.title_in = (struct text_in){ui.table, "CompletionistVI"};
    ui.body_in = (struct text_in){ui.table, ui.line};
    ui.title.in = &ui.title_in;
    ui.body.in = &ui.body_in;
    ui.parent.hash = UI_PARENT_HASH;
    ui.kind.hash = UI_KIND_HASH;
    ui.kind.parent = &ui.parent;
    ui.toast.kind = &ui.kind;
    *(struct text **)(ui.toast.data + UI_TITLE_AT) = &ui.title;
    *(struct text **)(ui.toast.data + UI_BODY_AT) = &ui.body;
    *(float *)(ui.toast.data + UI_SECONDS_AT) = 10.0f;
    uint64_t arg = (uint64_t)&ui.toast;
    shared.handle = (uint32_t)call(shared.toast_post, &arg, 1);
}

static void hide(void) {
    uint64_t args[2] = {1, shared.handle};
    if (shared.handle) call(shared.toast_hide, args, 2);
    shared.handle = 0;
}

__attribute__((used)) void tick(void) {
    if (__atomic_exchange_n(&shared.busy, 1, __ATOMIC_ACQUIRE)) return;
    shared.ticks++;
    uint32_t cmd = shared.cmd;
    if (cmd != shared.done) {
        if (cmd == CMD_SHOW) show();
        if (cmd == CMD_HIDE) hide();
        __atomic_store_n(&shared.done, cmd, __ATOMIC_RELEASE);
    }
    __atomic_store_n(&shared.busy, 0, __ATOMIC_RELEASE);
}

// The first bytes of the image. Keeps every argument register, then goes on to the call it replaced.
__asm__(".section .entry,\"ax\"\n"
        "push %rax; push %rdi; push %rsi; push %rdx; push %rcx; push %r8; push %r9; push %r10; push %r11\n"
        "push %rbp; mov %rsp, %rbp; and $-16, %rsp; sub $128, %rsp\n"
        "movaps %xmm0, 0(%rsp); movaps %xmm1, 16(%rsp); movaps %xmm2, 32(%rsp); movaps %xmm3, 48(%rsp)\n"
        "movaps %xmm4, 64(%rsp); movaps %xmm5, 80(%rsp); movaps %xmm6, 96(%rsp); movaps %xmm7, 112(%rsp)\n"
        "call tick\n"
        "movaps 0(%rsp), %xmm0; movaps 16(%rsp), %xmm1; movaps 32(%rsp), %xmm2; movaps 48(%rsp), %xmm3\n"
        "movaps 64(%rsp), %xmm4; movaps 80(%rsp), %xmm5; movaps 96(%rsp), %xmm6; movaps 112(%rsp), %xmm7\n"
        "mov %rbp, %rsp; pop %rbp\n"
        "pop %r11; pop %r10; pop %r9; pop %r8; pop %rcx; pop %rdx; pop %rsi; pop %rdi; pop %rax\n"
        "jmp *shared(%rip)\n");
