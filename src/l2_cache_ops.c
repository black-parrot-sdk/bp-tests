
#include "bp_utils.h"
#include "bp_l2_cache.h"

// Sends each L2 command once; it checks only that they complete. The tag ops
//   use the last slice, bank and way of the first CCE, which every
//   configuration has, and flush the line before overwriting its tag.
//   libperch reads them from the parameter ROM at boot (perch_tethered.specs)

uint64_t data;

int main(int argc, char** argv) {
    uintptr_t addr = ((uintptr_t)&data);
    uint64_t slice = bp_l2_params.l2_slices - 1;
    uint64_t bank  = bp_l2_params.l2_banks - 1;
    uint64_t way   = bp_l2_params.l2_assoc - 1;

    l2cache_afl(addr);
    l2cache_aflinv(addr);
    l2cache_ainv(addr);
    l2cache_alock(addr);
    l2cache_aunlock(addr);
    l2cache_tagfl(0, slice, bank, way, 4);
    (void) l2cache_taglv(0, slice, bank, way, 4);
    (void) l2cache_tagla(0, slice, bank, way, 4);
    l2cache_tagst(0, slice, bank, way, 4, 0xdead);

    return 0;
}

