// SPDX-License-Identifier: MIT
// CompletionistVI, PS5 test. Puts a small image into the running game through ps5debug,
// shows one message with the story progress, then takes its hook out again.
// For PPSA38500 01.002.001 only: it checks the game's code first and writes nothing if that differs.
#include <arpa/inet.h>
#include <netinet/in.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include "shared.h"

#ifdef HOST_TEST
#define LOG_PATH "test.log"
#define PORT 7440
static int find_game(void) { return 1; }
static void notify(const char *s) { printf("NOTIFY: %s\n", s); }
#else
#include <sys/sysctl.h>
#include <sys/types.h>
#include <sys/user.h>
#define LOG_PATH "/data/completionist_test.log"
#define PORT 744
struct notice { char head[45]; char text[3075]; };
int sceKernelGetAppInfo(pid_t, void *);
static void say(const char *, ...);
int sceKernelSendNotificationRequest(int, struct notice *, size_t, int);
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
                int r = sceKernelGetAppInfo(p->ki_pid, app), where = -1;
                for (int i = 0; i < 0x60; i++)
                    if (!memcmp(app + i, "PPSA38500", 9)) where = i;
                say("eboot.bin %d: info %x, title at %d, size %ld", p->ki_pid, r, where, (long)p->ki_rssize);
                if (where >= 0 && (long)p->ki_rssize > most) {
                    pid = p->ki_pid;
                    most = p->ki_rssize;
                }
            }
            at += p->ki_structsize;
        }
    free(b);
    return pid;
}
#endif

// Game addresses (PPSA38500 01.002.001)
#define LOCK 0x401050u
#define PLAYER_PED_ID 0x707c1d0u
#define STAT_FLOAT (0x400000u + 0x06cbd830u)
#define TOAST_POST (0x400000u + 0x06d53a10u)
#define TOAST_HIDE (0x400000u + 0x06d52730u)

extern const uint8_t image_start[], image_end[];

static int s = -1, pid;

static void say(const char *f, ...) {
    char line[256];
    va_list a;
    va_start(a, f); vsnprintf(line, sizeof line, f, a); va_end(a);
    FILE *o = fopen(LOG_PATH, "a");
    if (o) { fprintf(o, "%s\n", line); fclose(o); }
    printf("%s\n", line);
}

static int stop(const char *why) {
    char line[256];
    say("stopped: %s", why);
    snprintf(line, sizeof line, "CompletionistVI test stopped: %s", why);
    notify(line);
    return 1;
}

// ps5debug ------------------------------------------------------------------------------
static bool out(const void *p, size_t n) {
    for (const char *b = p; n;) { ssize_t k = write(s, b, n); if (k <= 0) return false; b += k; n -= k; }
    return true;
}
static bool in(void *p, size_t n) {
    for (char *b = p; n;) { ssize_t k = read(s, b, n); if (k <= 0) return false; b += k; n -= k; }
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
    struct range r = {pid, at, n};
    return ask(0xBDAA0002u, &r, sizeof r) && ok() && in(p, n);
}
static bool set(uint64_t at, const void *p, uint32_t n) {
    struct range r = {pid, at, n};
    return ask(0xBDAA0003u, &r, sizeof r) && ok() && out(p, n) && ok();
}
static bool allow(uint64_t at, uint32_t n) {
    struct guard g = {{pid, at, n}, 7};
    return ask(0xBDAA0008u, &g, sizeof g) && ok();
}
static uint64_t reserve(uint32_t n) {
    struct room r = {pid, n};
    uint64_t at = 0;
    return ask(0xBDAA000Bu, &r, sizeof r) && ok() && in(&at, 8) ? at : 0;
}

// Every game function begins by calling LOCK. Returns where that call is, or 0.
static uint64_t lock_call(uint64_t fn) {
    uint8_t b[0x80];
    if (!get(fn, b, sizeof b)) return 0;
    for (int i = 0; i + 5 <= (int)sizeof b; i++) {
        int32_t rel;
        memcpy(&rel, b + i + 1, 4);
        if (b[i] == 0xe8 && fn + i + 5 + (int64_t)rel == LOCK) return fn + i;
    }
    return 0;
}

static bool command(uint64_t shared, uint32_t cmd, int tenths) {
    if (!set(shared + offsetof(struct shared, cmd), &cmd, 4)) return false;
    for (uint32_t d = 0; tenths-- > 0; usleep(100000))
        if (get(shared + offsetof(struct shared, done), &d, 4) && d == cmd) return true;
    return false;
}

int main(void) {
    remove(LOG_PATH);
    say("CompletionistVI PS5 test");
    if ((pid = find_game()) < 0) return stop("start the game first.");
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(PORT), .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0 || connect(s, (void *)&a, sizeof a)) return stop("ps5debug is not running.");

    // Nothing is written before all of this is right.
    uint64_t site = lock_call(PLAYER_PED_ID);
    if (!lock_call(STAT_FLOAT) || !lock_call(TOAST_POST) || !lock_call(TOAST_HIDE))
        return stop("this game version is not supported. It needs 01.002.001.");
    if (!site) return stop("another menu is using the game. Restart the game and load only this.");
    int32_t old, new;
    if (!get(site + 1, &old, 4)) return stop("could not read the game.");
    say("game found, pid %d, the version is right", pid);

    uint64_t image = reserve(IMAGE_SIZE);
    if (!image) return stop("no room in the game.");
    int64_t far = (int64_t)image - (int64_t)(site + 5);
    if (far != (int32_t)far) return stop("the room is too far away.");
    new = (int32_t)far;

    static uint8_t buf[IMAGE_SIZE];
    memcpy(buf, image_start, image_end - image_start);
    struct shared *sh = (void *)(buf + SHARED_AT);
    sh->lock = LOCK;
    sh->stat_float = STAT_FLOAT;
    sh->toast_post = TOAST_POST;
    sh->toast_hide = TOAST_HIDE;
    static uint8_t back[IMAGE_SIZE];
    if (!allow(image, IMAGE_SIZE) || !set(image, buf, IMAGE_SIZE) || !get(image, back, IMAGE_SIZE) || memcmp(buf, back, IMAGE_SIZE))
        return stop("could not write to the game.");
    say("image at 0x%llx", (unsigned long long)image);

    uint64_t shared = image + SHARED_AT;
    int32_t now = 0;
    if (!set(site + 1, &new, 4)) say("the hook may not be in");
    bool hooked = get(site + 1, &now, 4) && now == new;
    bool shown = hooked && command(shared, CMD_SHOW, 200);
    struct shared r = {0};
    get(shared, &r, sizeof r);
    say("hooked %d, shown %d, ticks %u, found %u, progress %.2f, message %u", hooked, shown, r.ticks, r.found, r.percent, r.handle);
    if (shown) { sleep(11); say("hidden %d", command(shared, CMD_HIDE, 50)); }

    // Take the hook out. The image stays: a thread may still be inside it.
    bool clean = false;
    for (int i = 0; i < 5 && !clean; i++) clean = set(site + 1, &old, 4) && get(site + 1, &now, 4) && now == old;
    say("hook removed %d", clean);
    close(s);
    if (!clean) return stop("the hook is still in. Restart the game.");
    if (!shown) return stop("the game did not answer. Load into the story first.");
    notify(r.found ? "CompletionistVI test: all good." : "CompletionistVI test: message yes, progress no.");
    return 0;
}
