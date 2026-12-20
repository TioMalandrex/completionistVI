// SPDX-License-Identifier: MIT
// Runs CompletionistVI's own scripts inside the PS5 game: Luau, plus the part of VISE's interface they use.
#include "mod.h"
#include <math.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "lua.h"
#include "lualib.h"

extern "C" {
__attribute__((visibility("default"), used)) struct shared shared = {SHARED_MAGIC};
}

#ifdef __PROSPERO__
// Luau's os.date asks for these. Older system software has no such functions, and the mod shows no dates.
extern "C" __attribute__((visibility("hidden"), used)) struct tm *gmtime_r(const time_t *at, struct tm *out) {
    int64_t day = *at / 86400, s = *at % 86400;
    if (s < 0) { s += 86400; day--; }
    memset(out, 0, sizeof *out);
    out->tm_hour = (int)(s / 3600); out->tm_min = (int)(s / 60 % 60); out->tm_sec = (int)(s % 60);
    out->tm_wday = (int)(((day + 4) % 7 + 7) % 7);
    int64_t z = day + 719468, era = (z >= 0 ? z : z - 146096) / 146097; // years that start in March
    int64_t doe = z - era * 146097, yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365, doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    int64_t m = (5 * doy + 2) / 153, year = yoe + era * 400 + (m >= 10);
    out->tm_mday = (int)(doy - (153 * m + 2) / 5 + 1); out->tm_mon = (int)((m + 2) % 12); out->tm_year = (int)(year - 1900);
    bool leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
    out->tm_yday = (int)(m >= 10 ? doy - 306 : doy + 59 + leap);
    return out;
}
extern "C" __attribute__((visibility("hidden"), used)) struct tm *localtime_r(const time_t *at, struct tm *out) { return gmtime_r(at, out); }
#endif

static lua_State *L;
static int tick_ref, unload_ref;
static uint64_t deadline;

void say(const char *text) {
    uint32_t end = shared.log_end;
    for (int i = 0; i < 2000 && text[i]; i++) shared.log[end++ % LOG_SIZE] = text[i];
    shared.log[end++ % LOG_SIZE] = '\n';
    __atomic_store_n(&shared.log_end, end, __ATOMIC_RELEASE);
}

// Memory: blocks from one piece, joined again when freed ----------------------------------
struct block { uint32_t size, before; }; // both in units of 16 bytes; the top bit of size: in use
static const uint32_t USED = 0x80000000u;
struct free_block { block b; uint32_t next, prev; };
static char *heap;
static uint32_t heap_units, bins[32];

static block *at(uint32_t u) { return (block *)(heap + (uint64_t)u * 16); }
static int bin_of(uint32_t units) { return 31 - __builtin_clz(units); }
static void bin_add(uint32_t u) {
    free_block *f = (free_block *)at(u);
    uint32_t &head = bins[bin_of(f->b.size)];
    f->next = head; f->prev = 0;
    if (head) ((free_block *)at(head))->prev = u;
    head = u;
}
static void bin_remove(uint32_t u) {
    free_block *f = (free_block *)at(u);
    if (f->prev) ((free_block *)at(f->prev))->next = f->next; else bins[bin_of(f->b.size)] = f->next;
    if (f->next) ((free_block *)at(f->next))->prev = f->prev;
}
static void heap_start() {
    shared.heap_used = 0;
    heap = heap_room();
    heap_units = HEAP_SIZE / 16;
    memset(bins, 0, sizeof bins);
    // Unit 0 is kept back so that 0 can mean "none"; each block's header is 8 bytes before a 16-byte boundary.
    heap += 8;
    heap_units -= 2;
    at(1)->size = heap_units - 1; at(1)->before = 0;
    at(heap_units)->size = USED; at(heap_units)->before = heap_units - 1;
    bin_add(1);
}
static void *take(size_t n) {
    uint32_t need = (uint32_t)((n + 8 + 15) / 16);
    if (need < 2) need = 2;
    for (int b = bin_of(need); b < 32; b++)
        for (uint32_t u = bins[b]; u; u = ((free_block *)at(u))->next) {
            uint32_t size = at(u)->size;
            if (size < need) continue;
            bin_remove(u);
            if (size - need >= 2) {
                uint32_t rest = u + need;
                at(rest)->size = size - need; at(rest)->before = need;
                at(u + size)->before = size - need;
                bin_add(rest);
                size = need;
            }
            at(u)->size = size | USED;
            shared.heap_used += size * 16ull;
            return (char *)at(u) + 8;
        }
    return nullptr;
}
static void give(void *p) {
    uint32_t u = (uint32_t)(((char *)p - 8 - heap) / 16), size = at(u)->size & ~USED;
    shared.heap_used -= size * 16ull;
    uint32_t after = u + size;
    if (!(at(after)->size & USED)) { bin_remove(after); size += at(after)->size; }
    uint32_t before = at(u)->before;
    if (before && !(at(u - before)->size & USED)) { u -= before; bin_remove(u); size += before; }
    at(u)->size = size;
    at(u + size)->before = size;
    bin_add(u);
}
static void *alloc(void *, void *p, size_t old, size_t n) {
    if (n == 0) { if (p) give(p); return nullptr; }
    void *q = take(n);
    if (q && p) { memcpy(q, p, old < n ? old : n); give(p); }
    return q;
}

// Game calls -----------------------------------------------------------------------------
static uint64_t fnv(const char *s) {
    uint64_t h = 0xcbf29ce484222325ull;
    for (; *s; s++) h = (h ^ (uint8_t)*s) * 0x100000001b3ull;
    return h;
}
static const struct native *find(const struct native *list, uint32_t n, uint64_t key) {
    uint32_t lo = 0, hi = n;
    while (lo < hi) {
        uint32_t mid = (lo + hi) / 2;
        if (list[mid].key < key) lo = mid + 1; else hi = mid;
    }
    return lo < n && list[lo].key == key ? &list[lo] : nullptr;
}
static const struct native *resolve(const char *name) {
    if (name[0] == '0' && name[1] == 'x') return find(natives_by_hash, natives_by_hash_n, strtoull(name, nullptr, 16));
    return find(natives_by_name, natives_by_name_n, fnv(name));
}

void game_call(uint32_t rva, const uint64_t *args, int n, uint64_t *result) {
    struct { const uint64_t *args; void *result; int32_t count; uint32_t extra; uint64_t room[6]; } c = {args, result, n, 0, {0}};
    run_native(rva, &c);
}

static bool word(const char *&s, char *out) {
    int n = 0;
    while (*s && *s != ',' && *s != '-' && n < 15) out[n++] = *s++;
    out[n] = 0;
    return n > 0;
}

// Text of our own for the game ("text" in a signature; MAP::_BLIP_SET_TEXT takes it). The game wants one of its script's
// text objects: at 0x18 it has another object, whose ninth function gives the characters. The game copies them.
struct speaker { const void *const *functions; const char *says; };
struct text_object { uint64_t unused[3]; speaker *by; };
static const char *speak(speaker *s, int) { return s->says; }

static int l_call(lua_State *L) {
    const char *name = luaL_checkstring(L, 1), *sig = luaL_checkstring(L, 2);
    const struct native *fn = resolve(name);
    if (!fn) luaL_error(L, "%s", "not_found");
    uint64_t args[40] = {0}, result[8] = {0};
    const void *functions[16];
    for (const void *&f : functions) f = (const void *)speak;
    speaker by = {functions, ""};
    text_object text = {{0}, &by};
    int slot = 0, arg = 3;
    char w[16];
    const char *s = sig;
    while (word(s, w)) {
        if (slot > 36) luaL_error(L, "too many arguments");
        if (!strcmp(w, "i32") || !strcmp(w, "u32") || !strcmp(w, "i64")) {
            double v = luaL_checknumber(L, arg++);
            args[slot++] = !strcmp(w, "i64") ? (uint64_t)(int64_t)v : (uint32_t)(int64_t)v;
        } else if (!strcmp(w, "u64")) {
            args[slot++] = lua_type(L, arg) == LUA_TSTRING ? strtoull(lua_tostring(L, arg), nullptr, 16) : (uint64_t)luaL_checknumber(L, arg);
            arg++;
        } else if (!strcmp(w, "b") || !strcmp(w, "bool")) {
            args[slot++] = lua_toboolean(L, arg++);
        } else if (!strcmp(w, "f32")) {
            float f = (float)luaL_checknumber(L, arg++);
            memcpy(&args[slot++], &f, 4);
        } else if (!strcmp(w, "v3") || !strcmp(w, "vec3")) {
            float v[4] = {(float)luaL_checknumber(L, arg), (float)luaL_checknumber(L, arg + 1), (float)luaL_checknumber(L, arg + 2), 0};
            memcpy(&args[slot], v, 16);
            slot += 2; arg += 3;
        } else if (!strcmp(w, "h") || !strcmp(w, "handle")) {
            size_t n;
            const char *h = luaL_checklstring(L, arg++, &n);
            if (n != 16) luaL_error(L, "a handle has 16 bytes");
            memcpy(&args[slot], h, 16);
            slot += 2;
        } else if (!strcmp(w, "str") || !strcmp(w, "string")) {
            args[slot++] = (uint64_t)luaL_checkstring(L, arg++);
        } else if (!strcmp(w, "text")) {
            by.says = luaL_checkstring(L, arg++);
            args[slot++] = (uint64_t)&text;
        } else if (!strcmp(w, "buf") || !strcmp(w, "buffer")) {
            size_t n;
            args[slot++] = (uint64_t)luaL_checkbuffer(L, arg++, &n);
        } else
            luaL_error(L, "bad signature %s", sig);
        if (*s == ',') s++;
    }
    if (s[0] != '-' || s[1] != '>') luaL_error(L, "bad signature %s", sig);
    s += 2;
    game_call(fn->rva, args, slot, result);
    int out = 0, r = 0;
    while (word(s, w)) {
        float f[3];
        if (!strcmp(w, "i32")) lua_pushnumber(L, (int32_t)result[r++]);
        else if (!strcmp(w, "u32")) lua_pushnumber(L, (uint32_t)result[r++]);
        else if (!strcmp(w, "i64")) lua_pushnumber(L, (double)(int64_t)result[r++]);
        else if (!strcmp(w, "b") || !strcmp(w, "bool")) lua_pushboolean(L, (result[r++] & 0xff) != 0);
        else if (!strcmp(w, "f32")) { memcpy(f, &result[r++], 4); lua_pushnumber(L, f[0]); }
        else if (!strcmp(w, "u64")) lua_pushfstring(L, "0x%08X%08X", (unsigned)(result[r] >> 32), (unsigned)result[r]), r++;
        else if (!strcmp(w, "h") || !strcmp(w, "handle")) { lua_pushlstring(L, (char *)&result[r], 16); r += 2; }
        else if (!strcmp(w, "v3") || !strcmp(w, "vec3")) {
            memcpy(f, &result[r], 12);
            for (float v : f) lua_pushnumber(L, v);
            r += 2; out += 2;
        } else luaL_error(L, "bad signature %s", sig);
        out++;
        if (*s == ',') s++;
        if (r > 4) luaL_error(L, "too many results");
    }
    return out;
}

static int l_resolve(lua_State *L) {
    const struct native *fn = resolve(luaL_checkstring(L, 1));
    if (!fn) return 0;
    lua_pushfstring(L, "0x%08X%08X", (unsigned)(fn->hash >> 32), (unsigned)fn->hash);
    return 1;
}

static int l_draw(lua_State *L) { // x, y, w, h (middle, 0..1), turn, r, g, b, a, u1, v1, u2, v2
    struct piece p;
    float *f = &p.x;
    for (int i = 0; i < 5; i++) f[i] = (float)luaL_checknumber(L, i + 1);
    uint32_t c = 0;
    for (int i = 0; i < 4; i++) {
        double v = luaL_checknumber(L, i + 6);
        c |= (uint32_t)(v < 0 ? 0 : v > 255 ? 255 : v) << (i * 8);
    }
    p.rgba = c;
    for (int i = 0; i < 4; i++) (&p.u1)[i] = (float)luaL_checknumber(L, i + 10);
    if (draw_piece(&p)) shared.pieces++;
    return 0;
}

static int l_log(lua_State *L) { say(luaL_checkstring(L, 1)); return 0; }
// The buttons held, straight from the system: on a vehicle the game's controls leave out the D-pad.
static int l_pad(lua_State *L) {
    static int32_t pad = -1;
    static uint32_t calls;
    static bool said;
    uint32_t held = 0;
    if (shared.pad_user && shared.pad_handle && shared.pad_read) {
        int32_t user = -1;
        if (pad < 0 && calls++ % 60 == 0 && ((int32_t (*)(int32_t *))shared.pad_user)(&user) >= 0) {
            pad = ((int32_t (*)(int32_t, int32_t, int32_t))shared.pad_handle)(user, 0, 0);
            if (!said) {
                char line[60];
                snprintf(line, sizeof line, "the controller: %x", (unsigned)pad);
                say(line);
                said = true;
            }
        }
        alignas(16) uint32_t data[256] = {0}; // far more than it fills in
        if (pad >= 0 && ((int32_t (*)(int32_t, void *))shared.pad_read)(pad, data) < 0) pad = -1;
        else if (pad >= 0 && !(data[0] >> 31)) held = data[0]; // the top bit: the system has the controller
    }
    lua_pushunsigned(L, held);
    lua_pushboolean(L, pad >= 0); // is there one to read?
    return 2;
}
static int l_has_atlas(lua_State *L) { lua_pushboolean(L, draw_ready()); return 1; }
static int l_saved(lua_State *L) { lua_pushlstring(L, save_room(), shared.save_len <= SAVE_SIZE ? shared.save_len : 0); return 1; }
static int l_save(lua_State *L) {
    size_t n;
    const char *s = luaL_checklstring(L, 1, &n);
    if (n > SAVE_SIZE) { lua_pushboolean(L, 0); return 1; }
    // An odd number: being written. The loader reads it again if the number changed meanwhile.
    __atomic_fetch_add(&shared.save_seq, 1, __ATOMIC_SEQ_CST);
    memcpy(save_room(), s, n);
    shared.save_len = (uint32_t)n;
    __atomic_fetch_add(&shared.save_seq, 1, __ATOMIC_SEQ_CST);
    lua_pushboolean(L, 1);
    return 1;
}
static int l_joaat(lua_State *L) {
    size_t n;
    const char *s = luaL_checklstring(L, 1, &n);
    uint32_t h = 0;
    for (size_t i = 0; i < n; i++) {
        uint8_t c = (uint8_t)s[i];
        h += c >= 'A' && c <= 'Z' ? c + 32 : c;
        h += h << 10; h ^= h >> 6;
    }
    h += h << 3; h ^= h >> 11; h += h << 15;
    lua_pushnumber(L, h);
    return 1;
}
static bool load(lua_State *L, const char *name) {
    for (uint32_t i = 0; i < scripts_n; i++)
        if (!strcmp(scripts[i].name, name)) {
            char chunk[64] = "=";
            strncat(chunk, name, sizeof chunk - 2);
            return luau_load(L, chunk, (const char *)shared.load + scripts[i].at, scripts[i].size, 0) == 0;
        }
    return false;
}
// The load goes back to the game after the start, so scripts that nothing asked for by then are read in and kept (late_ref).
static int late_ref;
static bool asked[64];
static int l_load(lua_State *L) {
    const char *name = luaL_checkstring(L, 1);
    if (late_ref) {
        lua_getref(L, late_ref);
        lua_getfield(L, -1, name);
        lua_pushnil(L);
        lua_setfield(L, -3, name); // asked for once only
        return 1;
    }
    for (uint32_t i = 0; i < scripts_n; i++) if (!strcmp(scripts[i].name, name)) asked[i] = true;
    return load(L, name) ? 1 : 0;
}
static bool keep_late(lua_State *L) {
    lua_newtable(L);
    for (uint32_t i = 0; i < scripts_n; i++) {
        if (asked[i] || !strcmp(scripts[i].name, "prelude") || !strcmp(scripts[i].name, "completionist")) continue;
        if (!load(L, scripts[i].name)) return false;
        lua_setfield(L, -2, scripts[i].name);
    }
    late_ref = lua_ref(L, -1);
    lua_pop(L, 1);
    return true;
}

static void interrupt(lua_State *L, int gc) {
    if (gc < 0 && now_us() > deadline) {
        deadline = ~0ull;
        luaL_error(L, "it took too long");
    }
}
static void panic(lua_State *, int) { say("the scripts stopped the hard way"); }

// Start, tick, stop ------------------------------------------------------------------------
static bool failed(const char *where) {
    char line[700];
    snprintf(line, sizeof line, "%s: %s", where, lua_tostring(L, -1) ? lua_tostring(L, -1) : "?");
    say(line);
    return false;
}

static bool start() {
    if (sum_of((void *)shared.load, (uint32_t)shared.load_size) != shared.load_sum) { say("the scripts did not arrive in one piece"); return false; }
    if (!draw_start()) return false; // uses the room of the heap, so before it
    run_constructors(); // Luau has tables that are filled in by one
    heap_start();
    if (!(L = lua_newstate(alloc, nullptr))) { say("no memory for the scripts"); return false; }
    lua_callbacks(L)->interrupt = interrupt;
    lua_callbacks(L)->panic = panic;
    lua_gc(L, LUA_GCSETGOAL, 130); // collect early: memory is the game's
    lua_gc(L, LUA_GCSETSTEPMUL, 400);
    static const luaL_Reg libs[] = {{"", luaopen_base}, {LUA_TABLIBNAME, luaopen_table}, {LUA_STRLIBNAME, luaopen_string},
        {LUA_MATHLIBNAME, luaopen_math}, {LUA_DBLIBNAME, luaopen_debug}, {LUA_UTF8LIBNAME, luaopen_utf8}, {LUA_BITLIBNAME, luaopen_bit32},
        {LUA_BUFFERLIBNAME, luaopen_buffer}, {LUA_COLIBNAME, luaopen_coroutine}, {LUA_OSLIBNAME, luaopen_os}};
    for (const luaL_Reg &l : libs) {
        lua_pushcfunction(L, l.func, l.name);
        lua_pushstring(L, l.name);
        if (lua_pcall(L, 1, 0, 0)) return failed("a library");
    }
    if (!load(L, "prelude")) return failed("prelude");
    static const luaL_Reg host[] = {{"call", l_call}, {"resolve", l_resolve}, {"draw", l_draw}, {"log", l_log}, {"has_atlas", l_has_atlas}, {"pad", l_pad},
        {"saved", l_saved}, {"save", l_save}, {"joaat", l_joaat}, {"load", l_load}};
    lua_newtable(L);
    for (const luaL_Reg &h : host) { lua_pushcfunction(L, h.func, h.name); lua_setfield(L, -2, h.name); }
    if (lua_pcall(L, 1, 2, 0)) return failed("prelude");
    unload_ref = lua_ref(L, -1);
    tick_ref = lua_ref(L, -2);
    lua_pop(L, 2);
    if (!load(L, "completionist")) return failed("completionist");
    if (lua_pcall(L, 0, 0, 0)) return failed("completionist");
    if (!keep_late(L)) return failed("a script");
    lua_gc(L, LUA_GCCOLLECT, 0);
    return true;
}

static uint64_t last, after_collect, stopping;
static void tick_body(void *) {
    uint64_t begin = now_us();
    if (shared.state == STATE_ROOM) {
        deadline = begin + 10000000;
        after_collect = 0;
        bool good = start();
        shared.state = good ? STATE_RUNNING : STATE_FAILED;
        shared.load_us = (uint32_t)(now_us() - begin);
        last = now_us();
        return;
    }
    shared.pieces = 0;
    deadline = begin + 1000000;
    if (shared.stop) {
        lua_getref(L, unload_ref);
        if (!stopping) stopping = begin;
        if (lua_pcall(L, 0, 1, 0)) failed("stopping");
        else if (!lua_toboolean(L, -1)) { // some pins need another of the game's scripts
            lua_pop(L, 1);
            if (begin - stopping < 3000000) return;
            say("some pins stay on the map");
        }
        lua_close(L);
        L = nullptr;
        shared.state = STATE_UNLOADED;
        return;
    }
    double dt = (begin - last) / 1e6;
    last = begin;
    // Luau does not collect when memory runs out, it just fails. Near the end of the room, collect
    // in full first. Not again until it grew by 512 KB, so a big list does not cost every frame.
    if (shared.heap_used > HEAP_SIZE / 4 * 3 && shared.heap_used > after_collect + 0x80000) {
        lua_gc(L, LUA_GCCOLLECT, 0);
        after_collect = shared.heap_used;
    }
    lua_getref(L, tick_ref);
    lua_pushnumber(L, dt > 0.25 ? 0.25 : dt);
    if (lua_pcall(L, 1, 0, 0)) { failed("the mod stopped"); shared.state = STATE_FAILED; }
    shared.frames++;
    uint32_t us = (uint32_t)(now_us() - begin);
    shared.last_us = us;
    if (us > shared.worst_us) shared.worst_us = us;
    if (shared.pieces > shared.worst_pieces) shared.worst_pieces = shared.pieces;
}

// The scripts get a stack of their own: the game's script threads have small ones.
extern "C" void on_stack(void (*f)(void *), void *arg, void *top);
__asm__(".text\n.globl on_stack\n.hidden on_stack\non_stack:\n"
        "push %rbp; mov %rsp, %rbp; mov %rdi, %rax; mov %rsi, %rdi; mov %rdx, %rsp; call *%rax; mov %rbp, %rsp; pop %rbp; ret\n");

static void mail() {
    uint32_t seq = __atomic_load_n(&shared.mail_seq, __ATOMIC_ACQUIRE), at = shared.mail_at, n = shared.mail_n, kind = shared.mail_kind;
    if (seq == shared.mail_done) return;
    char *to = kind == MAIL_LOAD ? (char *)shared.load : shared.arena ? save_room() : nullptr;
    uint32_t size = kind == MAIL_LOAD ? (uint32_t)shared.load_size : SAVE_SIZE;
    if (to && n <= MAIL_SIZE && at <= size && n <= size - at) {
        if (kind == MAIL_GET_SAVE) memcpy(shared.mail, to + at, n);
        else memcpy(to + at, shared.mail, n);
    }
    __atomic_store_n(&shared.mail_done, seq, __ATOMIC_RELEASE);
}

// Called each time the game asks for the player, on a script thread that holds the game's script lock.
extern "C" __attribute__((used)) void mod_tick() {
    if (__atomic_exchange_n(&shared.busy, 1, __ATOMIC_ACQUIRE)) return;
    shared.ticks++;
    mail();
    if (shared.state == STATE_NEW) {
        if (!shared.arena) shared.arena = (uint64_t)get_room(SAVE_SIZE + STACK_SIZE + HEAP_SIZE);
        if (shared.arena) shared.load = (uint64_t)get_room(shared.load_size);
        if (shared.load) shared.state = STATE_ROOM;
        else { say("the game has no memory left for it"); shared.state = STATE_FAILED; }
    } else if (((shared.state == STATE_ROOM && shared.go) || shared.state == STATE_RUNNING) && (new_frame() || (shared.stop && shared.state == STATE_RUNNING))) { // stopping: under every script
        on_stack(tick_body, nullptr, stack_room() + STACK_SIZE);
        if (shared.load && shared.state != STATE_ROOM) { // loaded, one way or the other
            give_room((void *)shared.load);
            shared.load = 0;
        }
    }
    __atomic_store_n(&shared.busy, 0, __ATOMIC_RELEASE);
}
