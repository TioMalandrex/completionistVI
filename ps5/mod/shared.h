// SPDX-License-Identifier: MIT
// What the loader and the mod inside the game share. The loader finds it by `magic`.
#pragma once
#include <stdint.h>

#define SHARED_MAGIC 0x3353504e4f495443ull // "CTIONPS3"
#define LOG_SIZE 0x2000u
#define MAIL_SIZE 0x4000u
#define SAVE_SIZE 0x40000u
#define STACK_SIZE 0x40000u
#define HEAP_SIZE 0x800000u

// The game has next to no memory to spare outside its own memory manager, so the program itself is small and asks that
// manager for the rest: once for good (save + stack + heap), and once for the load (scripts and letters), given back after.
// ps5debug gets stuck for good when it touches that memory. So only the mod does: the loader puts a piece in `mail`, or asks
// for one, and the mod copies it.
enum mail { MAIL_LOAD = 1, MAIL_SAVE, MAIL_GET_SAVE }; // a piece of the load, of the saved file; give a piece of the save

enum state {
    STATE_NEW,      // put in by the loader
    STATE_ROOM,     // the game gave the memory; the loader now writes the load and then `go`
    STATE_RUNNING,
    STATE_FAILED,
    STATE_UNLOADED,
};

struct shared {
    uint64_t magic;
    uint64_t base;                  // where the game is (0x400000)
    uint64_t arena;                 // save, stack, heap; stays when the mod is loaded again
    uint64_t load, load_size;       // scripts and letters
    uint64_t atlas;                 // the letter sheet, once it is there
    volatile uint32_t state;
    volatile uint32_t go;           // loader: 1 = the load and the saved file are in place
    volatile uint32_t stop;         // loader: 1 = clean up and stop
    volatile uint32_t busy, ticks, frames;
    volatile uint32_t last_us, worst_us, load_us;
    volatile uint32_t pieces, worst_pieces;
    volatile uint64_t heap_used;
    volatile uint32_t log_end;      // bytes written so far; the text is at log[end % LOG_SIZE]
    volatile uint32_t save_seq;     // goes up after each change of the save
    volatile uint32_t save_len;
    uint32_t load_sum;              // the mod checks the load with it (sum_of)
    volatile uint32_t mail_kind, mail_at, mail_n;
    volatile uint32_t mail_seq;     // loader: goes up when a piece is ready or wanted
    volatile uint32_t mail_done;    // mod: the last one it did
    char log[LOG_SIZE];
    char mail[MAIL_SIZE];
    // Only one loader may use the mail. It stays after the start, so the next one waits until it has `left`; and one that
    // finds another `owner` here goes away without touching anything.
    volatile uint32_t owner, left;
    uint64_t pad_user, pad_handle, pad_read; // the system's functions for the controller; 0: not there
};

static inline uint32_t sum_of(const void *p, uint32_t n) {
    uint32_t h = 2166136261u;
    for (uint32_t i = 0; i < n; i++) h = (h ^ ((const uint8_t *)p)[i]) * 16777619u;
    return h;
}
