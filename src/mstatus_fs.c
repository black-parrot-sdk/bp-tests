
/*
 * This test checks that FP instructions and FP CSR accesses trap
 *   while mstatus.FS is Off
 */
#include <stdint.h>
#include "bp_utils.h"

volatile uint64_t num_traps = 0;

// FS is Off, so the handler must not touch FP state: it makes no calls,
//   so the interrupt attribute saves only the integer registers it uses
__attribute__((interrupt, aligned(4))) void trap_continue(void) {
    uint64_t mcause, mepc;

    __asm__ __volatile__ ("csrr %0, mcause" : "=r" (mcause));
    if (mcause == 2) num_traps++;

    // Return past the trapping instruction, whatever its length
    __asm__ __volatile__ ("csrr %0, mepc" : "=r" (mepc));
    uint16_t parcel = *(volatile uint16_t *) mepc;
    mepc += ((parcel & 0x3) == 0x3) ? 4 : 2;
    __asm__ __volatile__ ("csrw mepc, %0" : : "r" (mepc));
}

void trap_fail() {
    bp_finish(1);
}

void main(uint64_t argc, char * argv[]) {
   // Set up trap to alternate handler
   __asm__ __volatile__ ("csrw mtvec, %0": : "r" (&trap_continue));
   // Clear FS
   uint64_t mstatus_fs = 3 << 13;
   __asm__ __volatile__ ("csrc mstatus, %0" : : "r" (mstatus_fs));

   // Test reading/writing registers traps
   __asm__ __volatile__ ("fadd.d f0, f0, f0");
   // Test reading/writing registers traps
   __asm__ __volatile__ ("fld f0, 0(x0)");
   // Test reading/writing fcsr traps
   __asm__ __volatile__ ("frcsr x0");
   // Test reading/writing frm traps
   __asm__ __volatile__ ("frrm x0");
   // Test reading/writing fflags traps
   __asm__ __volatile__ ("frflags x0");
   // Test writing fcsr
   __asm__ __volatile__ ("csrw fcsr, %0" : : "r" (-1));

   if (num_traps != 6)
     bp_finish(1);

   bp_finish(0);
}

