
// This test verifies that the LSU throws appropriate misaligned exceptions
//

#include <stdint.h>
#include "bp_utils.h"

// Set by the trap handlers; checked by EXPECT_TRAP and EXPECT_NO_TRAP
volatile uint64_t trapped;
volatile uint64_t trap_tval;

// Return past the trapping instruction, whatever its length
static void skip_instruction(void) {
    uint64_t mepc;
    __asm__ __volatile__ ("csrr %0, mepc" : "=r" (mepc));
    uint16_t parcel = *(volatile uint16_t *) mepc;
    mepc += ((parcel & 0x3) == 0x3) ? 4 : 2;
    __asm__ __volatile__ ("csrw mepc, %0" : : "r" (mepc));
}

__attribute__((interrupt, aligned(4))) void trap_store(void) {
    uint64_t mcause;
    __asm__ __volatile__ ("csrr %0, mcause" : "=r" (mcause));

    if (mcause != 6) bp_finish(1);

    __asm__ __volatile__ ("csrr %0, mtval" : "=r" (trap_tval));
    skip_instruction();
    trapped = 1;
}

__attribute__((interrupt, aligned(4))) void trap_load(void) {
    uint64_t mcause;
    __asm__ __volatile__ ("csrr %0, mcause" : "=r" (mcause));

    if (mcause != 4) bp_finish(1);

    __asm__ __volatile__ ("csrr %0, mtval" : "=r" (trap_tval));
    skip_instruction();
    trapped = 1;
}

uint64_t *misaligned_addr_1 = (uint64_t *) 0x80100001;
uint64_t *misaligned_addr_2 = (uint64_t *) 0x80100002;
uint64_t *misaligned_addr_3 = (uint64_t *) 0x80100003;
uint64_t *misaligned_addr_4 = (uint64_t *) 0x80100004;
uint64_t *misaligned_addr_7 = (uint64_t *) 0x80100007;

// Run one access to addr and check whether it trapped, and that a trap
//   reports addr in mtval
#define EXPECT(should_trap, insn, addr)                               \
    do {                                                              \
        trapped = 0;                                                  \
        trap_tval = 0;                                                \
        __asm__ __volatile__ ("" ::: "memory");                       \
        __asm__ __volatile__ (insn : : "r" (addr));                   \
        __asm__ __volatile__ ("" ::: "memory");                       \
        if (trapped != (should_trap)) bp_finish(1);                   \
        if (trapped && trap_tval != (uint64_t) (addr)) bp_finish(1);  \
    } while (0)
#define EXPECT_TRAP(insn, addr)    EXPECT(1, insn, addr)
#define EXPECT_NO_TRAP(insn, addr) EXPECT(0, insn, addr)

int main(uint64_t argc, char * argv[]) {
    // Set up trap to alternate handler
    __asm__ __volatile__ ("csrw mtvec, %0": : "r" (&trap_store));

    __asm__ __volatile__ ("fmv.d.x f0, x0" ::);

    // Check store alignment
    // Store bytes should not trap
    EXPECT_NO_TRAP("sb x0, 0(%0)", misaligned_addr_1);
    EXPECT_NO_TRAP("sb x0, 0(%0)", misaligned_addr_2);
    EXPECT_NO_TRAP("sb x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("sb x0, 0(%0)", misaligned_addr_4);
    EXPECT_NO_TRAP("sb x0, 0(%0)", misaligned_addr_7);

    // Store halves should trap on certain alignments
    EXPECT_TRAP("sh x0, 0(%0)", misaligned_addr_1);
    EXPECT_NO_TRAP("sh x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("sh x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("sh x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("sh x0, 0(%0)", misaligned_addr_7);

    // Store words should trap on certain alignments
    EXPECT_TRAP("sw x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("sw x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("sw x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("sw x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("sw x0, 0(%0)", misaligned_addr_7);

    // Store double should trap on certain alignments
    EXPECT_TRAP("sd x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("sd x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("sd x0, 0(%0)", misaligned_addr_3);
    EXPECT_TRAP("sd x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("sd x0, 0(%0)", misaligned_addr_7);

    // Check amo alignment
    // AMO words should trap on certain alignments
    EXPECT_TRAP("amoadd.w x0, x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("amoadd.w x0, x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("amoadd.w x0, x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("amoadd.w x0, x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("amoadd.w x0, x0, 0(%0)", misaligned_addr_7);

    // AMO doubles should trap on certain alignments
    EXPECT_TRAP("amoadd.d x0, x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("amoadd.d x0, x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("amoadd.d x0, x0, 0(%0)", misaligned_addr_3);
    EXPECT_TRAP("amoadd.d x0, x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("amoadd.d x0, x0, 0(%0)", misaligned_addr_7);

    // Check fstore alignment
    // fstore words should trap on certain alignments
    EXPECT_TRAP("fsw f0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("fsw f0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("fsw f0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("fsw f0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("fsw f0, 0(%0)", misaligned_addr_7);

    // fstore doubles should trap on certain alignments
    EXPECT_TRAP("fsd f0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("fsd f0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("fsd f0, 0(%0)", misaligned_addr_3);
    EXPECT_TRAP("fsd f0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("fsd f0, 0(%0)", misaligned_addr_7);

    // Check load alignment
    __asm__ __volatile__ ("csrw mtvec, %0": : "r" (&trap_load));
    // Load bytes should not trap
    EXPECT_NO_TRAP("lb x0, 0(%0)", misaligned_addr_1);
    EXPECT_NO_TRAP("lb x0, 0(%0)", misaligned_addr_2);
    EXPECT_NO_TRAP("lb x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("lb x0, 0(%0)", misaligned_addr_4);
    EXPECT_NO_TRAP("lb x0, 0(%0)", misaligned_addr_7);

    // Load halves should trap on certain alignments
    EXPECT_TRAP("lh x0, 0(%0)", misaligned_addr_1);
    EXPECT_NO_TRAP("lh x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("lh x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("lh x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("lh x0, 0(%0)", misaligned_addr_7);

    // Load words should trap on certain alignments
    EXPECT_TRAP("lw x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("lw x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("lw x0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("lw x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("lw x0, 0(%0)", misaligned_addr_7);

    // Load double should trap on certain alignments
    EXPECT_TRAP("ld x0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("ld x0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("ld x0, 0(%0)", misaligned_addr_3);
    EXPECT_TRAP("ld x0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("ld x0, 0(%0)", misaligned_addr_7);

    // fload words should trap on certain alignments
    EXPECT_TRAP("flw f0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("flw f0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("flw f0, 0(%0)", misaligned_addr_3);
    EXPECT_NO_TRAP("flw f0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("flw f0, 0(%0)", misaligned_addr_7);

    // fload double should trap on certain alignments
    EXPECT_TRAP("fld f0, 0(%0)", misaligned_addr_1);
    EXPECT_TRAP("fld f0, 0(%0)", misaligned_addr_2);
    EXPECT_TRAP("fld f0, 0(%0)", misaligned_addr_3);
    EXPECT_TRAP("fld f0, 0(%0)", misaligned_addr_4);
    EXPECT_TRAP("fld f0, 0(%0)", misaligned_addr_7);

    return 0;
}

