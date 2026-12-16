// SPDX-License-Identifier: MIT
#pragma once
#include <stddef.h>
#include <stdint.h>
extern "C" {
#include "shared.h"
}
extern "C" struct shared shared;

struct native { uint64_t key, hash; uint32_t rva; };
extern const struct native natives_by_name[], natives_by_hash[]; // sorted by key (generated)
extern const uint32_t natives_by_name_n, natives_by_hash_n;
struct script { const char *name; uint32_t at, size; };
extern const struct script scripts[]; // compiled Luau, in the load (generated)
extern const uint32_t scripts_n;

extern const uint32_t sheet_at, sheet_n; // the letters, as runs of pixels, in the load (generated)
enum { SHEET_W = 2048, SHEET_H = 1024 };

struct piece { float x, y, w, h, turn, u1, v1, u2, v2; uint32_t rgba; };

inline char *save_room() { return (char *)shared.arena; }
inline char *stack_room() { return save_room() + SAVE_SIZE; }
inline char *heap_room() { return stack_room() + STACK_SIZE; }

void say(const char *text);
void game_call(uint32_t rva, const uint64_t *args, int n, uint64_t *result);
// One of each in game.cpp (PS5) and sim.cpp (PC)
void run_native(uint32_t rva, void *call);
bool draw_piece(const struct piece *p);
void *get_room(uint64_t size); // from the game's memory manager; null when it has none
void give_room(void *p);
void run_constructors(); // what a system does for a program before main
bool draw_start(); // puts the letter sheet into the game
bool draw_ready();
bool new_frame(); // true once per frame of the game
uint64_t now_us();
