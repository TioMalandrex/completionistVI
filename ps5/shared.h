// SPDX-License-Identifier: MIT
// What the loader and the part inside the game share.
#pragma once
#include <stdint.h>

#define IMAGE_SIZE 0x4000
#define SHARED_AT 0x2000 // where `shared` sits in the image (see game.ld)

enum { CMD_NONE, CMD_SHOW, CMD_HIDE };

struct shared {
    uint64_t lock;       // the call we stand in for: every game function starts with it
    uint64_t stat_float; // STATS::STAT_ID_GET_FLOAT
    uint64_t toast_post, toast_hide;
    volatile uint32_t cmd;  // set by the loader
    volatile uint32_t done; // the last command that finished
    volatile uint32_t ticks;
    volatile uint32_t busy;
    volatile uint32_t found; // 1: the game gave a percentage
    volatile float percent;
    uint32_t handle;
};
