#include <stdint.h>

#include "bp_utils.h"

// Checks that fence.i makes code written through the D$ visible to the I$.
// Each payload is copied into code_buf and run from there. Payloads make no
//   calls and use only absolute addresses, so they run from any location,
//   and must fit in code_buf.

#pragma GCC push_options
#pragma GCC optimize ("align-functions=16")
uint64_t payload_one(void) {
    return 1;
}

uint64_t payload_two(void) {
    return 2;
}

uint64_t payload_hello(void) {
    volatile char *out = PUTCHAR_BASE_ADDR;
    *out = 'h';
    *out = 'e';
    *out = 'l';
    *out = 'l';
    *out = 'o';
    *out = '\n';
    return 3;
}
#pragma GCC pop_options

#define CODE_DWORDS 32
static uint64_t code_buf[CODE_DWORDS] __attribute__((aligned(64)));

static void install(void *payload) {
    uint64_t *src = (uint64_t *)payload;
    for (int i = 0; i < CODE_DWORDS; i++) {
        code_buf[i] = src[i];
    }
    __asm__ volatile("fence.i" ::: "memory");
}

uint64_t main(uint64_t argc, char *argv[]) {
    uint64_t (*run)(void) = (uint64_t (*)(void))code_buf;

    install(payload_one);
    if (run() != 1)
        bp_finish(1);

    // code_buf has now been fetched; a stale fetch would return 1 again
    install(payload_two);
    if (run() != 2)
        bp_finish(1);

    install(payload_hello);
    if (run() != 3)
        bp_finish(1);

    return 0;
}
