#include "bp_utils.h"
#include "bp_aviary.h"

// This test verifies that we can read from the aviary ROM, provided by the
//   BlackParrot environment. It checks only a few fields that have the same
//   value in every configuration and are unlikely to change, spread across
//   the ROM so that a wrong offset in bp_aviary.h is caught, and the sentinel
//   word after the last field, which catches a change in the ROM's length
int main(uint64_t argc, char * argv[]) {
    if (bp_param_get(PARAM_VADDR_WIDTH)        != 39) return -1;
    if (bp_param_get(PARAM_ASID_WIDTH)         != 1 ) return -1;
    if (bp_param_get(PARAM_DTLB_ELS_4K)        != 8 ) return -1;
    if (bp_param_get(PARAM_DCACHE_DATA_WIDTH)  != 64) return -1;
    if (bp_param_get(PARAM_COMPRESSED_SUPPORT) != 1 ) return -1;

    if (bp_param_get(PARAM_SENTINEL) != 0x4c415354) return -1; // "LAST"

    return 0;
}
