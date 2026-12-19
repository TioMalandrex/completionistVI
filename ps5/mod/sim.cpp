// SPDX-License-Identifier: MIT
// A stand-in for the game, to run the PS5 mod on a PC. usage: sim <script of buttons> <out file>
// Built with -DWHOLE it plays the whole console instead: code at the game's real addresses and a ps5debug, so that the
// real loader can put the real PS5 image into it. usage: whole <script of buttons> <out file> <loader> [version|menu|dead|first|after|first-update|after-update|first-full|again|update|slow|retry|left|nomem|full]
// The script: lines "<frame> <control name>" = that control is held during that frame. Every drawn piece goes to the out file.
#include "mod.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <errno.h>
#include <map>
#include <vector>
#include <set>
#include <string>
#include <thread>

extern "C" void mod_tick();
struct call { const uint64_t *args; uint64_t *result; int32_t count; };
static uint32_t frame;
static FILE *out;
static std::map<uint64_t, std::string> names;
static std::map<uint32_t, std::set<uint32_t>> held;
static std::map<std::string, int> calls;
static bool waypoint; static float way[4], me[4] = {-100, 200, 10, 0};
static int blips, who; static std::map<int, int> pins; // pin: the game script that made it

static uint32_t joaat(const char *s) {
    uint32_t h = 0;
    for (; *s; s++) { h += *s >= 'A' && *s <= 'Z' ? *s + 32 : *s; h += h << 10; h ^= h >> 6; }
    h += h << 3; h ^= h >> 11; return h + (h << 15);
}
static float f(uint64_t v) { float x; memcpy(&x, &v, 4); return x; }

void run_native(uint32_t rva, void *p) {
    call *c = (call *)p;
    const std::string &n = names[rva];
    calls[n]++;
    uint64_t *r = c->result;
    if (n == "MISC::GET_FRAME_COUNT") *r = frame;
    else if (n == "PLAYER::PLAYER_PED_ID") r[0] = 7, r[1] = 9;
    else if (n == "PLAYER::IS_PLAYER_CONTROL_ON") *r = 1;
    else if (n == "PAD::GET_CONTROL_UNBOUND_NORMAL") { // in a vehicle the game has the button too, and later
        uint32_t c1 = (uint32_t)c->args[1]; const char *b = c1 == joaat("INPUT_VEH_AIM") ? "PAD_L1" : c1 == joaat("INPUT_VEH_ATTACK") ? "PAD_R1" : c1 == joaat("INPUT_PLAYER_MENU") ? "PAD_LEFT" : "";
        float v = getenv("CAR") && frame > 6 && held[frame - 6].count(joaat(b)); *r = 0; memcpy(r, &v, 4);
    }
    else if (n == "PED::GET_VEHICLE_PED_IS_USING") r[0] = r[1] = getenv("CAR") ? 5 : 0; // CAR=1: in one
    else if (n == "ENTITY::GET_ENTITY_COORDS") { if (const char *e = getenv("ME")) sscanf(e, "%f,%f", &me[0], &me[1]); memcpy(r, me, 16); } // ME=x,y: stand there
    else if (n == "GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION") *(int *)c->args[0] = 1920, *(int *)c->args[1] = 1080;
    else if (n == "PAD::IS_CONTROL_PRESSED") *r = held[frame].count((uint32_t)c->args[1]);
    else if (n == "STATS::STAT_ID_GET_FLOAT") {
        const uint32_t *id = (uint32_t *)c->args[0];
        float v = 0;
        if (id[0] == joaat("totalprogressmade")) v = id[1] ? (float)(id[1] % 101) : 74.57f;
        else v = (float)(id[1] % 12);
        if (const char *e = getenv("GYM")) if (id[0] == joaat("gymmembershipowned")) v = frame < (uint32_t)atoi(e) ? 5 : 6; // GYM=frame: joined then
        *(float *)c->args[1] = v;
        *r = 1;
    } else if (n == "HUD::_SET_NEW_WAYPOINT_AT_COORD") {
        waypoint = true;
        for (int i = 0; i < 3; i++) way[i] = f(c->args[i]);
        printf("frame %u: destination %.1f %.1f %.1f\n", frame, way[0], way[1], way[2]);
    } else if (n == "MAP::IS_WAYPOINT_ACTIVE") *r = waypoint;
    else if (n == "MAP::_GET_WAYPOINT_COORDS") memcpy(r, way, 16);
    else if (n == "MAP::SET_WAYPOINT_OFF") waypoint = false;
    else if (n == "MAP::BLIP_ADD_MODIFIER") *r = 1, printf("pin %d: faded %x\n", (int)c->args[0], (unsigned)c->args[1]);
    else if (n.rfind("MAP::BLIP_ADD", 0) == 0) *r = 100 + blips, pins[100 + blips++] = who;
    else if (n == "MAP::DOES_BLIP_EXIST") { auto p = pins.find((int)c->args[0]); *r = p != pins.end() && p->second == who; }
    else if (n == "MAP::GET_BLIP_COORDS") { float v[4] = {pins.count((int)c->args[0]) ? 1.f : 0.f}; memcpy(r, v, 16); }
    else if (n == "MAP::REMOVE_BLIP") { // only for the script that made it
        int *id = (int *)c->args[0]; auto p = pins.find(*id);
        if (p != pins.end() && p->second == who) pins.erase(p), *id = 0;
    }
    else if (n == "MAP::_BLIP_SET_TEXT") { // as the game does it: 0x3878af0
        void *by = *(void **)(c->args[1] + 0x18);
        const char *s = (*(const char *(***)(void *, int))by)[8](by, 1);
        printf("pin %d: %s\n", (int)c->args[0], s);
    }
}
// The system's controller. In the script of buttons: PAD_ and the name, for what the game's controls leave out.
extern "C" int32_t sceUserServiceGetInitialUser(int32_t *u) { *u = 0x1234; return 0; }
extern "C" int32_t scePadGetHandle(int32_t u, int32_t type, int32_t index) { return u == 0x1234 && !type && !index ? 0x55 : -1; }
extern "C" int32_t scePadReadState(int32_t h, void *d) {
    static const struct { const char *name; uint32_t bit; } all[] = {{"PAD_L3", 2}, {"PAD_R3", 4}, {"PAD_UP", 0x10}, {"PAD_RIGHT", 0x20}, {"PAD_DOWN", 0x40},
        {"PAD_LEFT", 0x80}, {"PAD_L1", 0x400}, {"PAD_R1", 0x800}, {"PAD_EXTRA", 0x1000}, {"PAD_BACK", 0x2000}, {"PAD_ACCEPT", 0x4000}, {"PAD_ALT", 0x8000}, {"PAD_SYSTEM", 1u << 31}};
    if (h != 0x55) return -1;
    memset(d, 0, 0x100);
    for (auto &b : all) if (held[frame].count(joaat(b.name))) *(uint32_t *)d |= b.bit;
    return 0;
}
static uint32_t read_files(const char *buttons, const char *pieces) {
    FILE *t = fopen(getenv("NATIVES"), "r");
    char a[200], b[40], d[40];
    while (fgets(a, sizeof a, t)) if (a[0] != '#') { char n[200]; sscanf(a, "%199s %39s %39s", n, b, d); names[strtoul(d, 0, 16)] = n; }
    fclose(t);
    uint32_t last = 0, at;
    t = fopen(buttons, "r");
    while (fscanf(t, "%u %199s", &at, a) == 2) { if (strcmp(a, "end")) held[at].insert(a[0] == '0' ? strtoul(a, 0, 16) : joaat(a)); if (at > last) last = at; }
    fclose(t);
    out = fopen(pieces, "w");
    return last;
}

#ifndef WHOLE
void run_constructors() {} // the PC did it
void *get_room(uint64_t n) { void *p = aligned_alloc(128, (n + 127) & ~127ull); memset(p, 0xcd, n); return p; }
void give_room(void *p) { memset(p, 0xee, shared.load_size); free(p); }
bool draw_start() { return true; }
bool draw_ready() { return true; }
bool draw_piece(const piece *p) {
    if (shared.pieces >= 400) return false;
    fprintf(out, "%u %g %g %g %g %g %u %g %g %g %g\n", frame, p->x, p->y, p->w, p->h, p->turn, p->rgba, p->u1, p->v1, p->u2, p->v2);
    return true;
}
bool new_frame() { static uint32_t seen = ~0u; bool n = frame != seen; seen = frame; return n; }
uint64_t now_us() { // real time inside a tick, 1/30 s from one frame to the next
    timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
    static uint32_t at = ~0u; static uint64_t base;
    uint64_t real = t.tv_sec * 1000000ull + t.tv_nsec / 1000;
    if (at != frame) { at = frame; base = real; }
    return frame * 33333ull + (real - base);
}

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    uint32_t last = read_files(argv[1], argv[2]);
    FILE *f = fopen("load.bin", "rb");
    fseek(f, 0, SEEK_END); shared.load_size = ftell(f); rewind(f);
    shared.pad_user = (uint64_t)sceUserServiceGetInitialUser; shared.pad_handle = (uint64_t)scePadGetHandle; shared.pad_read = (uint64_t)scePadReadState;
    mod_tick(); // asks for memory, as in the game; then this does the loader's part
    if (fread((void *)shared.load, 1, shared.load_size, f) != shared.load_size) return 3;
    fclose(f);
    shared.load_sum = sum_of((void *)shared.load, shared.load_size);
    if ((f = fopen("save.json", "r"))) { shared.save_len = fread(save_room(), 1, SAVE_SIZE, f); fclose(f); }
    shared.go = 1;
    uint32_t load_heap = 0, worst_heap = 0;
    for (frame = 1; frame <= last; frame++) {
        who = frame % 3 == 0;
        mod_tick(); mod_tick();
        if (frame == 1) load_heap = shared.heap_used;
        if (shared.heap_used > worst_heap) worst_heap = shared.heap_used;
    }
    printf("pins before the stop: %d\n", (int)pins.size());
    shared.stop = 1;
    for (int i = 0; i < 400 && shared.state == STATE_RUNNING; i++) { if (i % 2) frame++; who = i % 3 == 0; mod_tick(); }
    printf("pins after the stop: %d\n", (int)pins.size());
    fclose(out);
    fwrite(shared.log, 1, shared.log_end < LOG_SIZE ? shared.log_end : LOG_SIZE, stdout);
    if (shared.save_seq) { FILE *s = fopen("save.json", "w"); fwrite(save_room(), 1, shared.save_len, s); fclose(s); }
    printf("state %u, loaded in %u us, worst tick %u us, worst pieces %u, heap %u KB after load, %u KB worst, %llu bytes after the stop, saves %u\n",
           shared.state, shared.load_us, shared.worst_us, shared.worst_pieces, load_heap >> 10, worst_heap >> 10,
           (unsigned long long)shared.heap_used, shared.save_seq / 2);
    for (auto &c : calls) printf("%7d %s\n", c.second, c.first.c_str());
    return shared.state != STATE_UNLOADED;
}
#else
#include <arpa/inet.h>
#include <dlfcn.h>
#include <pthread.h>
#include <netinet/tcp.h>
#include <signal.h>
#include <ucontext.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#include <atomic>
static const uint64_t GAME = 0x400000;
static std::atomic<int> writes;
static std::map<void *, uint64_t> given; // the game's own memory
static pthread_mutex_t given_lock = PTHREAD_MUTEX_INITIALIZER;
static void check_range(uint64_t at, uint64_t n) { // ps5debug never comes back from there
    pthread_mutex_lock(&given_lock);
    for (auto &g : given) if (at < (uint64_t)g.first + g.second && (uint64_t)g.first < at + n) { puts("BAD: ps5debug would get stuck"); fflush(stdout); _exit(5); }
    pthread_mutex_unlock(&given_lock);
}
static std::atomic<bool> over;
static const char *mode = "";
static pthread_mutex_t lock = PTHREAD_RECURSIVE_MUTEX_INITIALIZER_NP;

static void pages(uint64_t from, uint64_t n) {
    for (uint64_t a = from & ~0xfffull; a < from + n; a += 0x1000)
        if (mmap((void *)a, 0x1000, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0) == MAP_FAILED && __builtin_expect(errno != EEXIST, 0)) { perror("mmap"); _exit(9); }
}
static void leave() { pthread_mutex_unlock(&lock); }
static void enter() { pthread_mutex_lock(&lock); }
// Each game function: push rdi; align; call lock; pop rdi; mov esi, rva; jump to handler
static void handler(void *c, uint32_t rva) {
    if (names[rva] == "GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV") puts("UNEXPECTED: the game's sprite call");
    run_native(rva, c);
    leave();
}
static void plain(void *c, uint32_t rva) { run_native(rva, c); }
static void put_native(uint32_t rva, bool locks) {
    uint8_t b[32] = {0x57}, *p = b + 1;
    if (locks) { *p++ = 0xe8; int32_t r = 0x1050 - (int32_t)(rva + 6); memcpy(p, &r, 4); p += 4; }
    *p++ = 0x5f; *p++ = 0xbe; memcpy(p, &rva, 4); p += 4;
    *p++ = 0x48; *p++ = 0xb8;
    void *f = locks ? (void *)handler : (void *)plain;
    memcpy(p, &f, 8); p += 8; *p++ = 0xff; *p++ = 0xe0;
    memcpy((void *)(GAME + rva), b, sizeof b);
}
static bool rd(int s, void *p, size_t n) { for (char *b = (char *)p; n;) { ssize_t k = read(s, b, n); if (k <= 0) return false; b += k; n -= k; } return true; }
static bool wr(int s, const void *p, size_t n) { for (const char *b = (const char *)p; n;) { ssize_t k = write(s, b, n); if (k <= 0) return false; b += k; n -= k; } return true; }
static void serve_one(int s) {
    int quick = 1; setsockopt(s, IPPROTO_TCP, TCP_NODELAY, &quick, sizeof quick);
    uint32_t h[3]; uint8_t b[64]; const uint32_t OK = 0x80000000u;
    while (rd(s, h, 12) && h[0] == 0xFFAABBCC && h[2] <= sizeof b && rd(s, b, h[2])) {
        uint64_t at; uint32_t n;
        memcpy(&at, b + 4, 8); memcpy(&n, b + 12, 4);
        if (h[1] == 0xBDAA0004) {
            struct __attribute__((packed)) { char name[32]; uint64_t from, to, offset; uint16_t mode; } m = {};
            std::vector<decltype(m)> all; unsigned long long a, z; char c[5], line[500];
            FILE *f = fopen("/proc/self/maps", "r");
            while (fgets(line, sizeof line, f)) if (sscanf(line, "%llx-%llx %4s", &a, &z, c) == 3) {
                m.from = a; m.to = z; m.mode = (c[0] == 'r') | (c[1] == 'w') << 1 | (c[2] == 'x') << 2; all.push_back(m);
            }
            fclose(f);
            uint32_t count = all.size(); wr(s, &OK, 4); wr(s, &count, 4); wr(s, all.data(), count * sizeof m);
            continue;
        }
        if (h[1] == 0xBDAA0002 || h[1] == 0xBDAA0003) check_range(at, n);
        if (h[1] == 0xBDAA0002) { wr(s, &OK, 4); wr(s, (void *)at, n); }
        else if (h[1] == 0xBDAA0003) { char *t = (char *)malloc(n); wr(s, &OK, 4); rd(s, t, n); memcpy((void *)at, t, n); free(t); writes++; wr(s, &OK, 4); }
        else if (h[1] == 0xBDAA0008) { const uint32_t NO = 0xF0000001u; wr(s, &NO, 4); } // as seen on the console, though the room was fine
        else if (h[1] == 0xBDAA000C) { munmap((void *)at, n); wr(s, &OK, 4); }
        else if (h[1] == 0xBDAA000B) { if (!strcmp(mode, "left")) { puts("BAD: asks again"); _exit(5); } memcpy(&n, b + 4, 4); if (n > 0x40000) { puts("BAD: asks for too much"); _exit(5); } void *p = mmap(0, n, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_32BIT, -1, 0); wr(s, &OK, 4); wr(s, &p, 8); }
    }
    close(s);
}
static void *serve(void *) {
    int l = socket(AF_INET, SOCK_STREAM, 0), one = 1;
    setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, 4);
    sockaddr_in a = {}; a.sin_family = AF_INET; a.sin_port = htons(7440); a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(l, (sockaddr *)&a, sizeof a) || listen(l, 4)) { perror("bind"); _exit(7); }
    for (;;) std::thread(serve_one, accept(l, 0, 0)).detach();
}
// LeonidaLoader as v0.5b does it: a small piece of code that calls its menu and then goes on to the lock. It takes the game's
// own call, or the call at the start of a piece of code that the game jumps to. Anything else is "blocked".
static std::atomic<int> leonida_ticks;
__attribute__((force_align_arg_pointer)) static void leonida_menu() {
    if (((uint64_t)__builtin_frame_address(0) & 15)) { puts("BAD STACK"); _exit(5); }
    leonida_ticks++;
}
static void leonida() {
    uint64_t site = GAME + 0x06c7c1d1; int32_t rel;
    auto to = [&](uint64_t at) { memcpy(&rel, (void *)(at + 1), 4); return at + 5 + (int64_t)rel; };
    if (*(uint8_t *)site == 0xe9 && *(uint8_t *)to(site) == 0xe8) { site = to(site); puts("LEONIDA CHAINS"); }
    if (*(uint8_t *)site != 0xe8 || to(site) != GAME + 0x1050) { puts("LEONIDA IS BLOCKED"); return; }
    uint8_t *t = (uint8_t *)mmap(0, 0x4000, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_32BIT, -1, 0);
    const uint8_t code[9] = {0x57, 0xff, 0x15, 0x39, 0, 0, 0, 0x5f, 0xe9};
    memcpy(t, code, 9); rel = (int32_t)(GAME + 0x1050 - (uint64_t)(t + 13)); memcpy(t + 9, &rel, 4);
    void *f = (void *)leonida_menu; memcpy(t + 0x40, &f, 8);
    rel = (int32_t)((uint64_t)t - (site + 5)); enter(); memcpy((void *)(site + 1), &rel, 4); leave();
    puts("LEONIDA IS IN"); fflush(stdout);
}
static void *script(void *) {
    char small[1]; (void)small;
    while (!over) {
        usleep(strcmp(mode, "slow") ? 2000 : 60000); // slow: as seldom as on the console, so the scripts take seconds to go in
        if (!strcmp(mode, "dead")) continue;
        uint64_t a[4] = {0}, r[4] = {0};
        call c = {a, r, 0};
        ((void (*)(void *))(GAME + 0x06c7c1d0))(&c);
        if (r[0] != 7 || r[1] != 9) { puts("PLAYER BROKEN"); _exit(4); }
    }
    return nullptr;
}
static uint64_t texture; static int textures;
static void *take_memory(void *, uint64_t n, uint64_t align) {
    printf("GAME GIVES %llu KB\n", (unsigned long long)n >> 10);
    static int asked; // retry: no the first time, then yes
    if (!strcmp(mode, "nomem") || (!strcmp(mode, "retry") && !asked++) || (strstr(mode, "full") && n == 0x400000)) return nullptr;
    void *p = aligned_alloc(align, n); memset(p, 0xcd, n); pthread_mutex_lock(&given_lock); given[p] = n; pthread_mutex_unlock(&given_lock); return p;
}
static void give_memory(void *, void *p) {
    if (!given.count(p)) { puts("BAD: not the game's memory"); _exit(5); }
    printf("GAME GETS BACK %llu KB\n", (unsigned long long)given[p] >> 10); memset(p, 0xee, given[p]); pthread_mutex_lock(&given_lock); given.erase(p); pthread_mutex_unlock(&given_lock); free(p);
}
static char *new_texture(uint64_t name, const uint16_t *d, uint32_t heap, uint64_t *px, uint32_t bind, uint32_t zero, const float *clear, void *old) {
    const uint8_t *b = (const uint8_t *)d; bool grey = b[7] == 0x3d;
    uint64_t n = d[0] * d[1] * (grey ? 1 : 4);
    if (name || heap || zero || old || bind != 8 || clear[0] || d[2] != 1 || b[6] != 1 || (b[7] != 0x1c && !grey) || b[8] != 0xff || b[9] || b[10] != 1 || px[1] != n || px[2] || px[3] || px[4]) { puts("BAD TEXTURE"); _exit(5); }
    FILE *f = fopen("texture.bin", "wb"); fwrite((void *)px[0], 1, n, f); fclose(f);
    printf("GAME MAKES A TEXTURE %ux%u %s\n", d[0], d[1], grey ? "grey" : "colour");
    if (strstr(mode, "full")) { puts("BAD: the game would stop here"); _exit(5); }
    char *t = (char *)calloc(1, 0x100); uint32_t *chip = (uint32_t *)(t + 0xa0);
    *(char **)(t + 0x28) = t + 0x60; *(uint32_t **)(t + 0x78) = chip;
    uint32_t w = d[0] - 1, h = d[1] - 1;
    chip[1] = (grey ? 0x00100000 : 0x03800000) | (w << 30); chip[2] = (w >> 2) | (h << 14); chip[3] = grey ? 0x90500204 : 0x90500fac; // as on the console
    texture = (uint64_t)t; textures++;
    return t;
}
static void next_frame() { // what the game does with the list of pictures
    uint32_t &which = *(uint32_t *)(GAME + 0x0e6b6fe8);
    char *l = (char *)(GAME + 0x0c342ee0 + which * 0x7d08);
    uint32_t n = *(uint32_t *)(l + 0x7d00);
    for (uint32_t i = 0; i < n; i++) {
        char *e = l + i * 0x50; float f[4], turn, uv[4]; uint64_t tex; uint32_t rgba, none;
        memcpy(&tex, e, 8); memcpy(f, e + 0xc, 16); memcpy(&turn, e + 0x1c, 4); memcpy(&rgba, e + 0x2c, 4); memcpy(&none, e + 0x30, 4); memcpy(uv, e + 0x40, 16);
        if (tex != texture || none != ~0u) { puts("BAD PIECE"); _exit(5); }
        fprintf(out, "%u %g %g %g %g %g %u %g %g %g %g\n", frame, (f[0] + f[2]) / 2, (f[1] + f[3]) / 2, f[2] - f[0], f[3] - f[1], turn, rgba, uv[0], uv[1], uv[2], uv[3]);
    }
    which ^= 1;
    *(uint32_t *)(GAME + 0x0c342ee0 + which * 0x7d08 + 0x7d00) = 0;
    frame++;
}

static void crash(int sig, siginfo_t *i, void *u) { // where it was, as an address in mod.so
    const greg_t *r = ((ucontext_t *)u)->uc_mcontext.gregs;
    uint64_t image = 0;
    if (FILE *f = fopen("data/running", "rb")) { uint64_t p[5] = {0}; if (fread(p, 8, 5, f) == 5) image = p[2]; fclose(f); }
    printf("CRASH %d at %p, code %llx (image+%llx), touching %p\n", sig, (void *)r[REG_RIP], (long long)r[REG_RIP], (long long)r[REG_RIP] - (long long)image, i->si_addr);
    for (int k = 0; k < 400; k++) { uint64_t v = ((uint64_t *)r[REG_RSP])[k]; if (v - image < 0x400000) printf(" +%llx", (long long)(v - image)); }
    puts("");
    uint64_t p[5] = {0}; if (FILE *f = fopen("data/running", "rb")) { if (fread(p, 8, 5, f) != 5) p[3] = 0; fclose(f); }
    for (uint32_t u = 1, k = 0; p[3] && k < 12; k++) { uint32_t *h = (uint32_t *)(p[3] + 8 + u * 16ull); printf("block %x: size %x before %x next %x prev %x\n", u, h[0], h[1], h[2], h[3]); u += h[0] & 0x7fffffff; if (u > 0xc0000) break; }
    fflush(stdout); _exit(6);
}

int main(int argc, char **argv) {
    if (argc < 4) return 2;
    struct sigaction sa = {}; sa.sa_sigaction = crash; sa.sa_flags = SA_SIGINFO;
    sigaction(SIGSEGV, &sa, 0); sigaction(SIGILL, &sa, 0); sigaction(SIGBUS, &sa, 0); sigaction(SIGTRAP, &sa, 0);
    if (argc > 4) mode = argv[4];
    uint32_t last = read_files(argv[1], argv[2]);
    pages(GAME + 0x1000, 0x1000);
    for (int i = 0; i < 2; i++) {
        uint8_t b[12] = {0x48, 0xb8}; void *f = i ? (void *)enter : (void *)leave;
        memcpy(b + 2, &f, 8); b[10] = 0xff; b[11] = 0xe0;
        memcpy((void *)(GAME + 0x1000 + i * 0x50), b, 12);
        if (i) memcpy((void *)(GAME + 0x1150), b, 12); // where another menu would be
    }
    pages(GAME + 0x0c342e00, 0x10000 + 0xe0); pages(GAME + 0x0e6b6f00, 0x200); pages(GAME + 0x0a96cc40, 4);
    pages(GAME + 0x01bcbcd0, 64); pages(GAME + 0x0e7911c0, 8);
    static struct { void *f; char rest[0x18]; } memory;
    static void *f[3] = {(void *)take_memory, nullptr, (void *)give_memory};
    memory.f = f; ((char *)&memory)[0x18] = 1; // as on the console
    *(void **)(GAME + 0x0e7911c0) = &memory;
    {
        uint8_t b[] = {0x55, 0x48, 0x89, 0xe5, 0x41, 0x57, 0x41, 0x56, 0x41, 0x55, 0x41, 0x54, 0x53, 0x48, 0x83, 0xec, 0x48, 0x48, 0x8d, 0x65, 0xd8,
                       0x5b, 0x41, 0x5c, 0x41, 0x5d, 0x41, 0x5e, 0x41, 0x5f, 0x5d, 0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0};
        void *f = (void *)new_texture; memcpy(b + 33, &f, 8); memcpy((void *)(GAME + 0x01bcbcd0), b, sizeof b);
        const uint8_t q[] = {0x48, 0x63, 0x0d, 0x4f, 0x79, 0xb3, 0x07, 0x48, 0x8d, 0x1d, 0x40, 0x38, 0x7c, 0x05};
        pages(GAME + 0x06b7f692, 14); memcpy((void *)(GAME + 0x06b7f692), q, 14);
    }
    for (auto &n : names) pages(GAME + n.first, 64);
    for (auto &n : names) put_native(n.first, n.second != "MISC::GET_FRAME_COUNT");
    if (!strcmp(mode, "left") && mmap((void *)0x10000, 0x40000, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0) == MAP_FAILED) { perror("left"); return 9; }
    if (!strcmp(mode, "version")) *(uint8_t *)(GAME + 0x06cbd830 + 1) = 0x90;
    if (!strcmp(mode, "menu")) *(int32_t *)(GAME + 0x06c7c1d0 + 2) += 0x100;
    // Where the game's own library functions are
    FILE *t = fopen("imports", "w");
    for (char *s = strtok(strdup(getenv("IMPORTS")), " "); s; s = strtok(nullptr, " "))
        fprintf(t, "%s %p\n", s, strcmp(s, "__stdoutp") ? dlsym(RTLD_DEFAULT, s) : (void *)&stdout);
    for (const char *s : {"sceUserServiceGetInitialUser", "scePadGetHandle", "scePadReadState"})
        if (!getenv("NOPAD")) fprintf(t, "%s %p\n", s, dlsym(RTLD_DEFAULT, s));
    fclose(t);
    if (!strncmp(mode, "first", 5)) leonida(); // before our loader
    pthread_t a, b, c;
    pthread_create(&a, 0, serve, 0); pthread_create(&b, 0, script, 0); pthread_create(&c, 0, script, 0);
    usleep(200000);
    auto run = [&](const char *what) { pid_t p = fork(); if (!p) { execl(what, what, (char *)0); _exit(3); } return p; };
    pid_t first = run(!strcmp(mode, "slow") ? "./host_old" : !strcmp(mode, "renew") ? "./host_5" : argv[3]), second = 0;
    int how = 0;
    for (frame = 1; frame <= last;) {
        usleep(16000);
        enter(); next_frame(); leave();
        if (frame == last / 3 && !strncmp(mode, "after", 5)) leonida(); // once ours runs
        if (frame == last / 2 && (!strcmp(mode, "again") || !strcmp(mode, "first-update") || !strcmp(mode, "after-update") || !strcmp(mode, "retry") || !strcmp(mode, "update") || !strcmp(mode, "renew") || !strcmp(mode, "slow"))) {
            if (!strcmp(mode, "slow")) kill(first, SIGSTOP); // it notices late that another one took over
            second = run(strcmp(mode, "update") ? argv[3] : "./host_other");
        }
        if (!strcmp(mode, "slow") && second && frame == last / 2 + atoi(getenv("LATE"))) { puts("THE FIRST LOADER WAKES UP"); fflush(stdout); kill(first, SIGCONT); }
        if ((!strcmp(mode, "version") || !strcmp(mode, "menu") || !strcmp(mode, "full") || !strcmp(mode, "first-full") || !strcmp(mode, "nomem")) && waitpid(first, &how, WNOHANG) == first) break;
    }
    sleep(1);
    bool hooked = *(int32_t *)(GAME + 0x06c7c1d0 + 2) != 0x1050 - (0x06c7c1d0 + 6);
    if (leonida_ticks) { int n = leonida_ticks; usleep(500000); printf("LEONIDA %s\n", leonida_ticks > n ? "STILL RUNS" : "STOPPED"); }
    if (second) { int w = waitpid(first, &how, WNOHANG); printf("the first loader %s\n", w == first ? "left" : "IS STILL THERE"); }
    over = true;
    printf("END writes %d, %s, frames %u, textures %d\n", writes.load(), hooked ? "the mod is in" : "the game's own code", frame, textures);
    for (auto &c : calls) printf("%7d %s\n", c.second, c.first.c_str());
    fflush(stdout); fclose(out);
    kill(first, 9); if (second) kill(second, 9);
    _exit(0);
}
#endif
