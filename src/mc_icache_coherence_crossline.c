/*
 * Name:
 *   mc_icache_coherence_crossline.c
 *
 * Description:
 *   Instruction-cache tag-port starvation under a cross-line fetch loop.
 *
 *   Hart 1 executes a code line once so that it is cached in its I$, then
 *   spins on a flag with ld/bltu straddling a 64-byte line boundary. Hart 0
 *   rewrites that code line and waits for the coherent invalidation. The
 *   invalidation cannot win the single-ported tag memory while the cross-line
 *   fetch stream keeps issuing fast tag reads, so inv_ack never returns and
 *   hart 0's store never completes.
 *
 *   Hart 1 must not access the code line through its D$ before the trigger:
 *   the resulting D$ invalidation can introduce a fetch bubble that lets the
 *   tag write through and hides the bug.
 */

#include <stdint.h>
#include <bp_utils.h>
#include "mc_util.h"

#define DELAY 4000

#define F_READY  0
#define F_GO     1
#define F_DONE   4
#define F_RESULT 5
#define F_WARM   24

static volatile uint64_t flags[128] __attribute__((aligned(64)));
static volatile uint32_t codebuf[2048] __attribute__((aligned(4096)));

static inline void fence_rw(void) { __asm__ volatile("fence rw, rw" ::: "memory"); }
static inline void fence_i(void)  { __asm__ volatile("fence.i" ::: "memory"); }

/* ld at line+60, bltu at next line+0 */
static __attribute__((noinline)) void cross_line_wait(volatile uint64_t *go)
{
    __asm__ volatile(
        "  .option push\n"
        "  .option norvc\n"
        "  li   t0, 1\n"
        "  .balign 64\n"
        "  .rept 15\n"
        "    nop\n"
        "  .endr\n"
        "1:\n"
        "  ld   t1, 0(%0)\n"
        "  bltu t1, t0, 1b\n"
        "  .option pop\n"
        : : "r"(go) : "t0", "t1", "memory");
}

static inline uint64_t run_codebuf(void)
{
    return ((uint64_t (*)(void))(void *)(uintptr_t)codebuf)();
}

static inline uint64_t load_sentinel(void)
{
    return *(volatile uint64_t *)((char *)codebuf + 56);
}

uint64_t main(uint64_t argc, char * argv[])
{
    (void)argc;
    (void)argv;

    uint64_t hart;
    __asm__ volatile("csrr %0, mhartid" : "=r"(hart));
    if (hart >= 2) {
        while (1) { __asm__ volatile("wfi"); }
    }

    uint64_t r = 0;

    if (hart == 0) {
        codebuf[0] = 0x5A500513;   /* li a0, 0x5A5 */
        codebuf[1] = 0x00008067;   /* ret */
        *(volatile uint64_t *)((char *)codebuf + 56) = 0x1234;
        fence_rw();
        fence_i();
        flags[F_READY] = 1;
        while (flags[F_WARM] == 0) { }
        for (volatile int i = 0; i < DELAY; i++) { }
        codebuf[0] = 0x6B600513;   /* li a0, 0x6B6 */
        *(volatile uint64_t *)((char *)codebuf + 56) = 0x5678;
        fence_rw();
        fence_i();
        flags[F_GO] = 1;
        fence_rw();
        fence_i();
        if (run_codebuf() != 0x6B6) r = 1;
        if (load_sentinel() != 0x5678) r = 1;
        while (flags[F_DONE] == 0) { }
        r |= flags[F_RESULT];
        return r;
    }

    while (flags[F_READY] == 0) { }
    fence_rw();
    if (run_codebuf() != 0x5A5) r = 1;
    flags[F_WARM] = 1;
    cross_line_wait(&flags[F_GO]);
    fence_rw();
    fence_i();
    if (run_codebuf() != 0x6B6) r = 1;
    if (load_sentinel() != 0x5678) r = 1;
    flags[F_RESULT] = r;
    __sync_synchronize();
    flags[F_DONE] = 1;
    while (1) { __asm__ volatile("wfi"); }
    return 0;
}
