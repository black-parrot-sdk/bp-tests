/*
 * Name:
 *   mc_uncached_store_deadlock.c
 *
 * Description:
 *   Four harts continuously share cached data lines through the coherent
 *   LCE-to-CCE request network. Harts 0 and 1 also issue a single-beat
 *   uncached store to the L1-uncached DRAM alias (0x1_0010_0000). The
 *   uncached store becomes a stream-type packet in the wormhole receiver;
 *   when a normal packet header is already at the head of the receiver
 *   queue, the stream packet's data beat can retire that header and leave
 *   its data beats orphaned. The receiver then stops accepting requests,
 *   the CCE goes idle, and the harts hang instead of reaching the final
 *   barrier.
 */

#include <stdint.h>
#include "bp_utils.h"
#include "mc_util.h"
#include "bp_aviary.h"

#define ROUNDS      64
#define PING_STRIDE 32 /* 256 bytes: four distinct 64-byte lines */

static volatile uint64_t shared[8192] __attribute__((aligned(4096)));
static volatile uint64_t barrier_mem __attribute__((aligned(64)));

#ifdef CONTROL
#define UC_TARGET (&shared[0])
#else
#define UC_TARGET ((volatile uint64_t *)0x0000000100100000ULL)
#endif

static inline void short_delay(void)
{
    for (volatile uint64_t i = 0; i < (mc_rand() & 31); i++) { }
}

uint64_t main(uint64_t argc, char * argv[])
{
    (void)argc;
    (void)argv;

    uint64_t core_id = bp_get_hart();
    uint64_t num_cores = bp_param_get(PARAM_CC_X_DIM) * bp_param_get(PARAM_CC_Y_DIM);

    if (core_id >= num_cores) {
        while (1) { }
    }

    for (uint64_t r = 0; r < ROUNDS; r++) {
        /* Every hart touches the shared ping lines, then upgrades its own. */
        for (uint64_t i = 0; i < num_cores; i++) {
            (void)shared[i * PING_STRIDE];
        }
        shared[core_id * PING_STRIDE] = r + 1;

        /* Harts 0 and 1 add one single-data-beat uncached store. */
        if (core_id < 2) {
            *UC_TARGET = 0;
            (void)*UC_TARGET;
        }

        short_delay();
    }

    sync_barrier(&barrier_mem, 1);

    if (core_id == 0) {
        return 0;
    }

    while (1) { }
    return 0;
}
