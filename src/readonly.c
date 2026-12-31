#include <stdint.h>
#include <bp_utils.h>

// Set by the trap handlers; checked by EXPECT_TRAP and EXPECT_NO_TRAP
volatile uint64_t trapped;

// Return past the trapping instruction, whatever its length
static void skip_instruction(void) {
    uint64_t mepc;
    __asm__ __volatile__ ("csrr %0, mepc" : "=r" (mepc));
    uint16_t parcel = *(volatile uint16_t *) mepc;
    mepc += ((parcel & 0x3) == 0x3) ? 4 : 2;
    __asm__ __volatile__ ("csrw mepc, %0" : : "r" (mepc));
}

__attribute__((interrupt, aligned(4))) void trap_continue(void) {
    uint64_t mcause;
    __asm__ __volatile__ ("csrr %0, mcause" : "=r" (mcause));

    if (mcause != 2) bp_finish(1);

    skip_instruction();
    trapped = 1;
}

// Run one access and check whether it trapped
#define EXPECT(should_trap, access)                      \
    do {                                                 \
        trapped = 0;                                     \
        __asm__ __volatile__ ("" ::: "memory");          \
        access;                                          \
        __asm__ __volatile__ ("" ::: "memory");          \
        if (trapped != (should_trap)) bp_finish(1);      \
    } while (0)
#define EXPECT_TRAP(access)    EXPECT(1, access)
#define EXPECT_NO_TRAP(access) EXPECT(0, access)

int main(uint64_t argc, char * argv[]) {
    // MPP bits are set as 01 (supervisor) and MPRV bit is set to 1
    uint64_t mstatus = ((1 << 17) | (1 << 11));
    // satp has the PPN as 0 and mode = sv39
    uint64_t satp = 0x8000000000000000;

    // Set up trap to alternate handler
    __asm__ __volatile__ ("csrw mtvec, %0": : "r" (&trap_continue));

    // Attempt to write read-only CSRs
    EXPECT_TRAP(__asm__ __volatile__ ("csrw mvendorid, %0": : "r" (-1)));
    EXPECT_TRAP(__asm__ __volatile__ ("csrw marchid, %0": : "r" (-1)));
    EXPECT_TRAP(__asm__ __volatile__ ("csrw mimpid, %0": : "r" (-1)));
    EXPECT_TRAP(__asm__ __volatile__ ("csrw mhartid, %0": : "r" (-1)));

    return 0;
}
