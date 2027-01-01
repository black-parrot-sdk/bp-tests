#include <stdint.h>

#include "bp_utils.h"

// Self-modifying code: write a function into data memory, fence.i, and call it.
//   Rewrite it each round, so the I$ holds the previous version, and check
//   that the new one runs.

#define ROUNDS 8

// addi a0, zero, imm
#define LI_A0(imm) ((uint32_t)(imm) << 20 | 0x513)
// jalr zero, 0(ra)
#define RET        0x00008067

static volatile uint32_t code[16] __attribute__((aligned(64)));

uint64_t main(uint64_t argc, char *argv[]) {
    uint64_t (*func)(void) = (uint64_t (*)(void))code;

    for (uint64_t i = 1; i <= ROUNDS; i++) {
        code[0] = LI_A0(i);
        code[1] = RET;
        __asm__ volatile("fence.i" ::: "memory");
        if (func() != i)
            bp_finish(1);
    }

    return 0;
}
