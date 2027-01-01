
#include "bp_utils.h"
#include "bp_aviary.h"
#include "bp_l2_cache.h"

// Sends each L2 command once; it checks only that they complete. The tag ops
//   use the last slice, bank and way of the first CCE, which every
//   configuration has, and flush the line before overwriting its tag

uint64_t data;

int main(int argc, char** argv) {
    uintptr_t addr = ((uintptr_t)&data);
    uint64_t slice = bp_param_get(PARAM_L2_SLICES) - 1;
    uint64_t bank  = bp_param_get(PARAM_L2_BANKS) - 1;
    uint64_t way   = bp_param_get(PARAM_L2_ASSOC) - 1;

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

