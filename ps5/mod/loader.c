// SPDX-License-Identifier: MIT
// CompletionistVI for PS5. Puts the mod into the running game through ps5debug and stays, to keep its log and its saved ticks.
// For PPSA38500 01.002.001 only: it checks the game's code first and writes nothing if that differs.
// Started again while the mod runs: the old one is stopped and this one takes its place.
#include <sys/time.h>
#include <errno.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include "shared.h"

#ifdef HOST_TEST
#define DIR "data"
#define PORT 7440
static int find_game(void) { return getppid(); }
static void notify(const char *s) { printf("NOTIFY: %s\n", s); fflush(stdout); }
static uint64_t import(const char *name) {
    char n[64]; // written by the fake game: see sim.cpp
    unsigned long long a;
    uint64_t found = 0;
    FILE *f = fopen("imports", "r");
    while (f && fscanf(f, "%63s %llx", n, &a) == 2) if (!strcmp(n, name)) found = a;
    if (f) fclose(f);
    return found;
}
#else
#include <sys/sysctl.h>
#include <sys/types.h>
#include <sys/user.h>
#include <ps5/kernel.h>
#define DIR "/data/completionist"
#define PORT 744
struct notice { char head[45]; char text[3075]; };
int sceKernelSendNotificationRequest(int, struct notice *, size_t, int);
int sceKernelGetAppInfo(pid_t, void *);
static void notify(const char *s) {
    struct notice n = {0};
    snprintf(n.text, sizeof n.text, "%s", s);
    sceKernelSendNotificationRequest(0, &n, sizeof n, 0);
}
static int find_game(void) {
    int q[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PROC, 0}, pid = -1;
    long most = -1;
    size_t n = 0;
    if (sysctl(q, 4, 0, &n, 0, 0)) return -1;
    n += n / 4;
    char *b = malloc(n);
    if (b && !sysctl(q, 4, b, &n, 0, 0))
        for (size_t at = 0; at + sizeof(struct kinfo_proc) <= n;) {
            struct kinfo_proc *p = (void *)(b + at);
            if (p->ki_structsize < (int)sizeof *p) break;
            // Other apps are called eboot.bin too, so look for the game's title.
            if (!strcmp(p->ki_comm, "eboot.bin")) {
                _Alignas(8) char app[0x100] = {0};
                sceKernelGetAppInfo(p->ki_pid, app);
                for (int i = 0; i < 0x60; i++)
                    if (!memcmp(app + i, "PPSA38500", 9) && (long)p->ki_rssize > most) { pid = p->ki_pid; most = p->ki_rssize; }
            }
            at += p->ki_structsize;
        }
    free(b);
    return pid;
}
static int pid;
static uint64_t import(const char *name) {
    static const char *const libs[] = {"libSceLibcInternal.sprx", "libkernel.sprx", "libkernel_sys.sprx", "libkernel_web.sprx", "libScePad.sprx", "libSceUserService.sprx"};
    for (int i = 0; i < 6; i++) {
        uint32_t h;
        intptr_t a;
        if (!kernel_dynlib_handle(pid, libs[i], &h) && (a = kernel_dynlib_dlsym(pid, h, name)) > 0) return a;
    }
    return 0;
}
#endif

// Game addresses (PPSA38500 01.002.001)
#define GAME 0x400000ull
#define LOCK (GAME + 0x1050)
#define PLAYER_PED_ID (GAME + 0x06c7c1d0)
static const uint32_t CHECKED[] = {0x06cbd830, 0x06b7f5f0, 0x06d165a0, 0x06d14060, 0x06c315f0};
static const struct { uint32_t at; uint8_t n, code[16]; } SAME[] = {
    {0x06b7f692, 14, {0x48, 0x63, 0x0d, 0x4f, 0x79, 0xb3, 0x07, 0x48, 0x8d, 0x1d, 0x40, 0x38, 0x7c, 0x05}}, // where pictures go
    {0x01bcbcd0, 16, {0x55, 0x48, 0x89, 0xe5, 0x41, 0x57, 0x41, 0x56, 0x41, 0x55, 0x41, 0x54, 0x53, 0x48, 0x83, 0xec}}, // new texture
};

#define IMAGE_ROOM 0x40000u // the game gives little more than this (VI-Patch takes as much)

extern const uint8_t mod_bin[], mod_load[], mod_load_end[];

#ifndef PLACE
#define PLACE 8 // goes up when the letter sheet changes: an older version's is not used again
#endif
struct place { uint32_t magic, pid; uint64_t image, shared; }; // kept in DIR/running
#ifdef HOST_TEST
static int pid;
#endif
static int s = -1;
static uint32_t me; // our number, see `owner`

static void say(const char *f, ...) {
    char line[512];
    va_list a;
    va_start(a, f); vsnprintf(line, sizeof line, f, a); va_end(a);
    FILE *o = fopen(DIR "/log.txt", "a");
    if (o) { fprintf(o, "%s\n", line); fclose(o); }
    printf("%s\n", line);
    fflush(stdout);
}
static int stop(const char *why) {
    char line[300];
    say("stopped: %s", why);
    snprintf(line, sizeof line, "CompletionistVI: %s", why);
    notify(line);
    return 1;
}

// ps5debug ------------------------------------------------------------------------------
static bool out(const void *p, size_t n) {
    for (const char *b = p; n;) { ssize_t k = write(s, b, n); if (k <= 0) return false; b += k; n -= k; }
    return true;
}
static bool in(void *p, size_t n) {
    for (char *b = p; n;) {
        ssize_t k = read(s, b, n);
        if (k < 0 && errno == EAGAIN) { // see SO_RCVTIMEO
            stop("ps5debug stopped answering. Restart the PS5.");
            exit(1);
        }
        if (k <= 0) return false;
        b += k; n -= k;
    }
    return true;
}
static bool ok(void) { uint32_t v = 0; return in(&v, 4) && v == 0x80000000u; }
static bool ask(uint32_t cmd, const void *body, uint32_t n) {
    uint32_t head[3] = {0xFFAABBCCu, cmd, n};
    return out(head, 12) && out(body, n);
}
#pragma pack(push, 1)
struct range { uint32_t pid; uint64_t at; uint32_t n; };
struct guard { struct range r; uint32_t mode; };
struct room { uint32_t pid, n; };
#pragma pack(pop)
static bool get(uint64_t at, void *p, uint32_t n) {
    for (char *b = p; n;) {
        uint32_t k = n < 0x10000 ? n : 0x10000;
        struct range r = {pid, at, k};
        if (!ask(0xBDAA0002u, &r, sizeof r) || !ok() || !in(b, k)) return false;
        at += k; b += k; n -= k;
    }
    return true;
}
static bool set(uint64_t at, const void *p, uint32_t n) {
    for (const char *b = p; n;) {
        uint32_t k = n < 0x10000 ? n : 0x10000;
        struct range r = {pid, at, k};
        if (!ask(0xBDAA0003u, &r, sizeof r) || !ok() || !out(b, k) || !ok()) return false;
        at += k; b += k; n -= k;
    }
    return true;
}
static bool release(uint64_t at, uint32_t n) {
    struct range r = {pid, at, n};
    return !at || (ask(0xBDAA000Cu, &r, sizeof r) && ok());
}
// The game's memory map. With `at`: is all of it there, and may it be read, written and run? Without: an empty area of
// this size that an earlier start left below the game (nothing else of the game is there).
static uint64_t in_map(uint64_t at, uint32_t n) {
    uint32_t who = pid, count = 0;
    if (!ask(0xBDAA0004u, &who, 4) || !ok() || !in(&count, 4) || !count || count > 100000) return 0;
    struct __attribute__((packed)) { char name[32]; uint64_t from, to, offset; uint16_t mode; } *m = malloc(count * sizeof *m);
    if (!m || !in(m, count * sizeof *m)) { free(m); return 0; }
    uint64_t found = 0;
    for (uint32_t i = 0; i < count && !found; i++) {
        if ((m[i].mode & 7) != 7) continue;
        if (at ? m[i].from <= at && m[i].to >= at + n : m[i].to <= GAME && m[i].to - m[i].from == n) found = at ? at : m[i].from;
    }
    free(m);
    if (found && !at) {
        uint8_t *b = malloc(n);
        bool empty = b && get(found, b, n);
        for (uint32_t i = 0; empty && i < n; i++) empty = !b[i];
        free(b);
        if (!empty) return 0;
    }
    return found;
}
static uint64_t reserve(uint32_t n) {
    struct room r = {pid, n};
    struct guard g = {{pid, 0, n}, 7};
    uint64_t left = in_map(0, n);
    if (left) { say("using the room that an earlier start left"); return left; }
    if (!ask(0xBDAA000Bu, &r, sizeof r)) return 0;
    if (!ok()) { // some versions send an address after a refusal too
        char rest[8];
        usleep(100000);
        while (recv(s, rest, sizeof rest, MSG_DONTWAIT) > 0) {}
        return 0;
    }
    if (!in(&g.r.at, 8) || !g.r.at) return 0;
    if (!ask(0xBDAA0008u, &g, sizeof g)) return 0;
    ok(); // it can say no although the room is fine, so the map decides
    if (in_map(g.r.at, n)) return g.r.at;
    say("the room at 0x%llx cannot be used", (unsigned long long)g.r.at);
    release(g.r.at, n);
    return 0;
}

// Every game function begins by calling LOCK. Returns where the call (or our jump) is that goes to `want`, or at most `room` bytes after it.
static uint64_t call_into(uint64_t fn, uint64_t want, uint32_t room, int window) {
    uint8_t b[0x80];
    if (!get(fn, b, window)) return 0;
    for (int i = 0; i + 5 <= window; i++) {
        int32_t rel;
        memcpy(&rel, b + i + 1, 4);
        if ((b[i] == 0xe8 || (b[i] == 0xe9 && room)) && fn + i + 5 + (int64_t)rel - want <= room) return fn + i;
    }
    return 0;
}
static uint64_t lock_call(uint64_t fn, uint64_t want, int window) { return call_into(fn, want, 0, window); }
static uint64_t goes_to(uint64_t at, uint8_t *how) { // where the call (0xe8) or jump (0xe9) at `at` leads; 0: neither
    uint8_t b[5];
    int32_t rel;
    if (!get(at, b, 5) || (b[0] != 0xe8 && b[0] != 0xe9)) return 0;
    memcpy(&rel, b + 1, 4);
    if (how) *how = b[0];
    return at + 5 + (int64_t)rel;
}
// Puts a call or a jump to `to` at `site`. The game may run it at any time, so it changes in one aligned write of 8 bytes.
static bool point(uint64_t site, uint8_t how, uint64_t to) {
    int64_t far = (int64_t)to - (int64_t)(site + 5);
    int32_t rel = (int32_t)far;
    uint64_t at = site & ~7ull;
    uint8_t b[8], now[8];
    if (far != rel || site - at > 3 || !get(at, b, 8)) return false;
    b[site - at] = how;
    memcpy(b + (site - at) + 1, &rel, 4);
    for (int i = 0; i < 5; i++)
        if (set(at, b, 8) && get(at, now, 8) && !memcmp(b, now, 8)) return true;
    return false;
}
// LeonidaLoader's piece of code: push rdi; call [its menu]; pop rdi; jmp LOCK. Whoever calls it gets the lock, as from LOCK.
static bool leonida(uint64_t at) {
    static const uint8_t code[9] = {0x57, 0xff, 0x15, 0x39, 0, 0, 0, 0x5f, 0xe9};
    uint8_t b[9];
    return in_map(at, 0x48) && get(at, b, 9) && !memcmp(b, code, 9) && goes_to(at + 8, 0) == LOCK;
}
// Takes the mod at `image` out, if the game still goes to it, and leaves what was there without it: the game's own call,
// or the one to a menu that shares it.
static bool take_out(uint64_t site, uint64_t image) {
    uint8_t how = 0;
    uint64_t to = goes_to(site, &how), next = LOCK;
    if (to - image >= IMAGE_ROOM) return true;
    if (how == 0xe9 && !(next = goes_to(to, 0))) return false;
    return point(site, 0xe8, next);
}

static uint32_t word(uint64_t at) { uint32_t v = 0; get(at, &v, 4); return v; }
#define FIELD(name) (p.shared + offsetof(struct shared, name))

// One piece through the mail, at most `patience` seconds (the mod runs only while the game's scripts do).
static bool mail(uint64_t shared, uint32_t kind, uint32_t at, void *b, uint32_t n, int patience) {
    struct place p = {.shared = shared};
    static uint32_t seq;
    for (int i = 0; word(FIELD(mail_done)) != seq; i++) { if (i == patience * 100) return false; usleep(10000); } // an old one
    uint32_t what[3] = {kind, at, n}, next = seq + 1;
    if (word(FIELD(owner)) != me) return false;
    if (kind != MAIL_GET_SAVE && !set(FIELD(mail), b, n)) return false;
    if (!set(FIELD(mail_kind), what, sizeof what) || !set(FIELD(mail_seq), &next, 4)) return false;
    seq = next;
    for (int i = 0; word(FIELD(mail_done)) != seq; i++) { if (i == patience * 100) return false; usleep(10000); }
    return kind != MAIL_GET_SAVE || get(FIELD(mail), b, n);
}
static bool mail_all(uint64_t shared, uint32_t kind, void *b, uint32_t n, int patience) {
    for (uint32_t at = 0; at < n; at += MAIL_SIZE)
        if (!mail(shared, kind, at, (char *)b + at, n - at < MAIL_SIZE ? n - at : MAIL_SIZE, patience)) return false;
    return true;
}

// Ticks from the other copy of the mod (a PC's completionist.json, put here as import.json): its texts "ticked", "ticked2"
// and so on go into the saved file as "import", which the mod adds to its own ticks. Used once, then renamed.
static uint32_t add_import(char *b, uint32_t len) {
    static char in[SAVE_SIZE + 1];
    FILE *f = fopen(DIR "/import.json", "r");
    if (!f) return len;
    size_t n = fread(in, 1, SAVE_SIZE, f);
    fclose(f);
    in[n] = 0;
    rename(DIR "/import.json", DIR "/import.used.json");
    static char v[SAVE_SIZE + 4]; // all of them as one text, with its quotes
    uint32_t vl = 1, at = 0;
    v[0] = '"';
    for (int piece = 1;; piece++) {
        char key[24];
        if (piece == 1) strcpy(key, "\"ticked\""); else snprintf(key, sizeof key, "\"ticked%d\"", piece);
        char *t = strstr(in, key);
        if (!t) break;
        for (t += strlen(key); *t == ' ' || *t == '\t' || *t == '\r' || *t == '\n' || *t == ':'; t++) {}
        if (*t != '"') break;
        char *e = ++t;
        while (*e && *e != '"') e += e[0] == '\\' && e[1] ? 2 : 1;
        if (*e != '"') break;
        if (vl > 1) { v[vl++] = '\\'; v[vl++] = 'n'; }
        memcpy(v + vl, t, e - t); // together never longer than the file they come from
        vl += e - t;
    }
    if (vl == 1) { say("import.json has no ticks"); return len; }
    v[vl++] = '"';
    static const char head[] = "{\"import\":";
    uint32_t hl = sizeof head - 1;
    while (at < len && b[at] != '{') at++;
    uint32_t rest = at < len ? len - at - 1 : 0; // what follows the old file's "{"
    uint32_t i = at + 1;
    while (i < len && (b[i] == ' ' || b[i] == '\n' || b[i] == '\r' || b[i] == '\t')) i++;
    bool empty = rest == 0 || i >= len || b[i] == '}';
    if (hl + vl + 1 + (empty ? 1 : rest) > SAVE_SIZE) { say("import.json is too big"); return len; }
    if (empty) { rest = 0; b[hl + vl] = '}'; }
    else { memmove(b + hl + vl + 1, b + at + 1, rest); b[hl + vl] = ','; }
    memcpy(b, head, hl);
    memcpy(b + hl, v, vl);
    say("ticks from import.json added");
    return hl + vl + 1 + rest;
}

// The game gave the memory: the saved file, the scripts and the letters go in, then the mod may start.
static bool fill(uint64_t shared) {
    struct place p = {.shared = shared};
    static char b[SAVE_SIZE];
    uint32_t len = 0, one = 1;
    FILE *f = fopen(DIR "/completionist.json", "r");
    if (f) { len = fread(b, 1, SAVE_SIZE, f); fclose(f); }
    len = add_import(b, len);
    say("sending the scripts");
    return mail_all(shared, MAIL_SAVE, b, len, 60) && set(FIELD(save_len), &len, 4)
        && mail_all(shared, MAIL_LOAD, (void *)mod_load, mod_load_end - mod_load, 60) && set(FIELD(go), &one, 4);
}

static void keep(uint64_t shared, uint32_t *log_at, uint32_t *save_at) {
    struct place p = {.shared = shared};
    static char b[SAVE_SIZE];
    uint32_t end = word(FIELD(log_end)), n = end - *log_at;
    if (n > LOG_SIZE) { *log_at = end - LOG_SIZE; n = LOG_SIZE; }
    if (n) {
        uint32_t from = *log_at % LOG_SIZE, first = n < LOG_SIZE - from ? n : LOG_SIZE - from;
        if (get(FIELD(log) + from, b, first) && get(FIELD(log), b + first, n - first)) {
            FILE *o = fopen(DIR "/log.txt", "a");
            if (o) { fwrite(b, 1, n, o); fclose(o); }
            fwrite(b, 1, n, stdout); fflush(stdout);
            *log_at = end;
        }
    }
    uint32_t seq = word(FIELD(save_seq));
    if (seq == *save_at || (seq & 1)) return;
    uint32_t len = word(FIELD(save_len));
    if (len > SAVE_SIZE || !mail_all(shared, MAIL_GET_SAVE, b, len, 2) || word(FIELD(save_seq)) != seq) return;
    // A new file first, then the old one is replaced: the ticks survive a power cut.
    FILE *o = fopen(DIR "/completionist.json.new", "w");
    if (!o) return;
    bool good = fwrite(b, 1, len, o) == len;
    good = !fclose(o) && good;
    if (good && !rename(DIR "/completionist.json.new", DIR "/completionist.json")) *save_at = seq;
}

// What a start in the game ended with.
enum { DONE, FAILED, GONE, NO_DEBUG, NOT_YET };
static bool waiting; // started before the game (Payload Manager's autoload): runs again at each start of the game

static int quiet(int why, const char *text) { // while waiting, some faults are only "not yet"
    if (waiting) { say("not yet: %s", text); return why; }
    stop(text);
    return FAILED;
}

static int session(void) {
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(PORT), .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0 || connect(s, (void *)&a, sizeof a)) return quiet(NO_DEBUG, "ps5debug is not running.");
    int one = 1;
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
    struct timeval patience = {15, 0};
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &patience, sizeof patience);

    for (unsigned i = 0; i < sizeof CHECKED / sizeof *CHECKED; i++)
        if (!lock_call(GAME + CHECKED[i], LOCK, 0x80)) return quiet(NOT_YET, "this game version is not supported. It needs 01.002.001.");

    for (unsigned i = 0; i < sizeof SAME / sizeof *SAME; i++) {
        uint8_t b[16];
        if (!get(GAME + SAME[i].at, b, SAME[i].n) || memcmp(b, SAME[i].code, SAME[i].n))
            return quiet(NOT_YET, "this game version is not supported. It needs 01.002.001.");
    }

    // Is ours already in? Then stop it and use its room again.
    struct place p = {0};
    FILE *f = fopen(DIR "/running", "rb");
    if (f) { if (fread(&p, sizeof p, 1, f) != 1) p.magic = 0; fclose(f); }
    uint64_t arena = 0, atlas = 0, magic = 0, next = LOCK, site = lock_call(PLAYER_PED_ID, LOCK, 0x40);
    bool ours = p.magic >= 3 && p.magic <= PLACE && p.pid == (uint32_t)pid && get(FIELD(magic), &magic, 8) && magic == SHARED_MAGIC;
    struct { uint32_t size, used, relocs, imports, entry, next_lock, back, shared; } h; // see pack.py
    memcpy(&h, mod_bin, sizeof h);
    if (h.size > IMAGE_ROOM) return stop("the mod is too big.");
    uint64_t entry = ours ? p.image + h.entry : 0;
    bool runs = ours && !site && (site = call_into(PLAYER_PED_ID, p.image, IMAGE_ROOM - 1, 0x40)); // versions start at different places
    if (runs) {
        say("stopping the one that runs");
        set(FIELD(stop), &one, 4);
        for (int i = 0; i < 50 && word(FIELD(state)) == STATE_RUNNING; i++) usleep(100000);
        // The mod still brings the old loader the last ticks. Versions with 3 do not say when they are done.
        for (int i = 0; i < 80 && (p.magic == 3 ? i < 50 : !word(FIELD(left))); i++) usleep(100000);
        if (!take_out(site, p.image)) return stop("could not take the old one out. Restart the game.");
        next = goes_to(site, 0);
        sleep(1);
    }
    for (uint64_t at = PLAYER_PED_ID, to; !site && at < PLAYER_PED_ID + 0x3b; at++)
        if ((to = goes_to(at, 0)) && leonida(to)) { site = at; next = to; }
    if (!site) return stop("another menu is using the game. Restart the game and load only this.");
    if (next != LOCK) say("LeonidaLoader is there too: sharing the game with it");
    say("the game: %d, the version is right", pid);

    if (!ours) {
        memset(&p, 0, sizeof p);
        p.pid = pid;
        if (!(p.image = reserve(IMAGE_ROOM))) return stop("the game has no memory left for it.");
        entry = p.image + h.entry;
        int64_t far = (int64_t)entry - (int64_t)(site + 5);
        if (far != (int32_t)far) { release(p.image, IMAGE_ROOM); return stop("its place in the game is too far away."); }
    }

    uint8_t *m = calloc(1, h.size);
    if (!m) return stop("no memory.");
    const uint8_t *r = mod_bin + sizeof h + h.used;
    memcpy(m, mod_bin + sizeof h, h.used);
    for (uint32_t i = 0; i < h.relocs; i++, r += 8) {
        uint32_t at, v;
        memcpy(&at, r, 4); memcpy(&v, r + 4, 4);
        uint64_t full = p.image + v;
        memcpy(m + at, &full, 8);
    }
    bool all = true;
    for (uint32_t i = 0; i < h.imports; i++, r += 32) {
        uint32_t at;
        memcpy(&at, r, 4);
        uint64_t v = import((const char *)r + 4);
        if (!v) { say("missing: %s", (const char *)r + 4); all = false; } // all of them in the log, not only the first
        memcpy(m + at, &v, 8);
    }
    if (!all) return stop("this system software is missing a function.");
    int32_t rel = (int32_t)(next - (p.image + h.next_lock + 4));
    uint64_t back = site + 5;
    memcpy(m + h.next_lock, &rel, 4);
    memcpy(m + h.back, &back, 8);
    struct shared *sh = (void *)(m + h.shared);
    if (sh->magic != SHARED_MAGIC) return stop("the mod is damaged.");
    sh->base = GAME;
    sh->owner = me = ((uint32_t)time(0) << 12 ^ (uint32_t)getpid()) | 1;
    sh->load_size = mod_load_end - mod_load;
    sh->load_sum = sum_of(mod_load, sh->load_size);
    sh->pad_user = import("sceUserServiceGetInitialUser"); // without these the mod only knows what the game's controls say
    sh->pad_handle = import("scePadGetHandle");
    sh->pad_read = import("scePadReadState");
    if (ours) { // its memory stays in the game, and so does its letter sheet
        // p.shared is still the old one's: another version may keep it somewhere else.
        if (!get(FIELD(arena), &arena, 8) || !get(FIELD(atlas), &atlas, 8)) return stop("could not read the game.");
        sh->arena = arena;
        sh->atlas = p.magic == PLACE ? atlas : 0;
    }
    p.magic = PLACE;
    p.shared = p.image + h.shared;

    uint8_t *check = malloc(h.size);
    if (!check || !set(p.image, m, h.size) || !get(p.image, check, h.size) || memcmp(m, check, h.size)) return stop("could not write to the game.");
    free(check); free(m);
    if ((f = fopen(DIR "/running", "wb"))) { fwrite(&p, sizeof p, 1, f); fclose(f); }
    say("in place at 0x%llx", (unsigned long long)p.image);
    if (!point(site, 0xe9, entry)) { take_out(site, p.image); return stop("could not start it."); }

    uint32_t log_at = 0, save_at = 0, state = STATE_NEW;
    for (int i = 0;; i++) {
        if (word(FIELD(owner)) != me) return find_game() == pid ? DONE : GONE; // another one took over, or the game is gone
        keep(p.shared, &log_at, &save_at);
        uint32_t now = word(FIELD(state));
        if (now != state) {
            state = now;
            if (state == STATE_ROOM) {
                if (!fill(p.shared)) { take_out(site, p.image); return stop("could not write to the game."); }
            } else if (state == STATE_RUNNING) {
                say("running: loaded in %u ms", word(FIELD(load_us)) / 1000);
                notify("CompletionistVI is ready: R3 + Down.");
            } else if (state == STATE_FAILED) {
                keep(p.shared, &log_at, &save_at); // why
                take_out(site, p.image);
                return stop("it failed. See /data/completionist/log.txt");
            } else if (state == STATE_UNLOADED) {
                keep(p.shared, &log_at, &save_at);
                set(FIELD(left), &one, 4);
                return 0;
            }
        }
        if (state == STATE_NEW && i == 300) say("the game has not called it yet: load into the story");
        if (i % 100 == 99) {
            uint64_t now_magic = 0;
            if (!get(FIELD(magic), &now_magic, 8) || now_magic != SHARED_MAGIC || find_game() != pid) { say("the game is gone"); return GONE; }
            if (i % 1500 == 1499) say("ticks %u, frames %u, tick %u us (worst %u), pieces up to %u, scripts use %u KB", word(FIELD(ticks)),
                word(FIELD(frames)), word(FIELD(last_us)), word(FIELD(worst_us)), word(FIELD(worst_pieces)), word(FIELD(heap_used)) >> 10);
        }
        usleep(200000);
    }
}

// Started while the game runs: one start in it. Started before the game (autoload): waits for the game, and again after
// each time it closes, until another copy takes over. Only the newest waiting copy stays.
int main(void) {
    mkdir(DIR, 0777);
    remove(DIR "/log.txt");
    say("CompletionistVI for PS5");
    int tries = 0;
    for (;;) {
        if ((pid = find_game()) < 0) {
            if (!waiting) {
                waiting = true;
                FILE *f = fopen(DIR "/waiting", "w");
                if (f) { fprintf(f, "%d", getpid()); fclose(f); }
                say("waiting for the game");
            }
            int who = 0;
            FILE *f = fopen(DIR "/waiting", "r");
            if (f) { if (fscanf(f, "%d", &who) != 1) who = 0; fclose(f); }
            if (who != getpid()) { say("a newer copy waits now"); return 0; }
            tries = 0;
            sleep(3);
            continue;
        }
        if (waiting && tries == 0) { say("the game started"); sleep(30); } // let it start up
        int r = session();
        if (s >= 0) { close(s); s = -1; }
        if (!waiting) return r == FAILED;
        if (r == DONE || r == FAILED) return r == FAILED;
        if (r == GONE) { tries = 0; while (find_game() == pid) sleep(3); continue; }
        if (++tries > 20) { stop("gave up: see /data/completionist/log.txt"); return 1; }
        sleep(10); // ps5debug or the game is not ready yet
    }
}
